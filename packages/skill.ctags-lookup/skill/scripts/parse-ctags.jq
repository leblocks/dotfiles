# parse-ctags.jq
# Reads raw rg output (one ctags line per input line), produces a JSON array of symbol objects.
# Usage: rg ... | jq -nMRf parse-ctags.jq
#
# ctags format: {name}\t{file}\t{pattern};"\t{kind}\t{ext_fields...}
# The pattern field may contain tabs or ;" inside strings/comments, so we locate
# the ;" terminator immediately preceding the kind field (which has no ":").

def kind_map:
  {
    "c": "class",
    "m": "method",
    "f": "field",
    "p": "property",
    "i": "interface",
    "n": "namespace",
    "e": "enumerator",
    "g": "enum",
    "s": "struct",
    "E": "event",
    "d": "macro",
    "t": "typedef",
    "F": "file"
  };

# Non-scope extension field prefixes in Universal Ctags
def non_scope_field:
  test("^(line|language|typeref|signature|access|file|roles|end|inherits|epoch|nth|properties|extras):");

# Find the index of the field ending with ;" that precedes the kind field
def find_pattern_end:
  . as $fields |
  [
    range(2; ($fields | length) - 1)
    | select(
        ($fields[.] | endswith(";\""))
        and (($fields[. + 1] | contains(":")) | not)
      )
  ] | first // (
    [range(2; $fields | length) | select($fields[.] | endswith(";\""))] | first // 2
  );

def match_name($name; $query; $mode; $ignore_case):
  if $query == "" then true
  else
    (if $ignore_case then ($name | ascii_downcase) else $name end) as $n
    | (if $ignore_case then ($query | ascii_downcase) else $query end) as $q
    | if $mode == "prefix" then ($n | startswith($q))
      else ($n == $q)
      end
  end;

def extract_scope:
  (
    map(select(startswith("scope:"))) | first // "" | ltrimstr("scope:")
  ) as $explicit
  | if $explicit != "" then $explicit
    else
      map(select(contains(":") and (non_scope_field | not))) | first // ""
    end;

($ENV.CTAGS_QUERY_NAME // $ENV.CTAGS_EXACT_NAME // "") as $query
| ($ENV.CTAGS_MATCH_MODE // "exact") as $mode
| (($ENV.CTAGS_IGNORE_CASE // "0") == "1") as $ignore_case
| (($ENV.CTAGS_KIND // "") | ascii_downcase) as $kind_filter
| (($ENV.CTAGS_LIMIT // "0") | tonumber? // 0) as $limit
| [
  inputs
  | select(startswith("!_TAG") | not)
  | split("\t")
  | select(length >= 4)
  | . as $fields
  | find_pattern_end as $pat_end
  | {
      name: $fields[0],
      file: $fields[1],
      kind_raw: $fields[$pat_end + 1],
      ext: $fields[$pat_end + 2:]
    }
  | select(match_name(.name; $query; $mode; $ignore_case))
  | .kind = (kind_map[.kind_raw] // .kind_raw)
  | select(
      $kind_filter == ""
      or ((.kind | ascii_downcase) == $kind_filter)
      or ((.kind_raw | ascii_downcase) == $kind_filter)
    )
  | .line = (.ext | map(select(startswith("line:"))) | first // "" | ltrimstr("line:"))
  | .scope = (.ext | extract_scope)
  | .language = (.ext | map(select(startswith("language:"))) | first // "" | ltrimstr("language:"))
  | {
      Name: .name,
      Kind: .kind,
      File: .file,
      Line: .line,
      Scope: .scope,
      Language: .language
    }
]
| if $limit > 0 then .[:$limit] else . end
