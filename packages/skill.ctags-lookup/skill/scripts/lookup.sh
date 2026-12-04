#!/usr/bin/env bash
# ctags-lookup using rg + jq
# Usage:
#   lookup.sh --name "Dispose"
#   lookup.sh --generate
#   lookup.sh --generate --name "Dispose"

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

TAGS_FILE=""
ROOT_DIR="."
NAME=""
MATCH_MODE="exact"
IGNORE_CASE=0
KIND_FILTER=""
LIMIT=0
AUTO_GENERATE=0
REGENERATE=0

usage() {
    cat <<'EOF'
Usage: lookup.sh [OPTIONS]

Search symbol definitions in a Universal Ctags tags file, or generate one.

Options:
  --name <symbol>       Symbol name to look up (required unless --generate/--regenerate)
  --prefix              Match symbols starting with --name (default: exact match)
  -i, --ignore-case     Case-insensitive symbol matching
  --kind <kind>         Filter by symbol kind (e.g. class, method, function, field)
  --tags-file <path>    Path to tags file (default: search ./tags up to repo root)
  --root <dir>          Directory to index/search from (default: .)
  --generate            Generate tags file if missing (can run with or without --name)
  --regenerate          Force (re)generation of tags file even if it exists
  --limit <n>           Maximum number of results to return
  -h, --help            Show this help message
EOF
}

require_arg() {
    if [[ $# -lt 2 || -z "${2:-}" ]]; then
        echo "Error: $1 requires a value" >&2
        exit 1
    fi
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --name)
            require_arg "$@"; NAME="$2"; shift 2 ;;
        --prefix)
            MATCH_MODE="prefix"; shift ;;
        -i|--ignore-case)
            IGNORE_CASE=1; shift ;;
        --kind)
            require_arg "$@"; KIND_FILTER="$2"; shift 2 ;;
        --tags-file)
            require_arg "$@"; TAGS_FILE="$2"; shift 2 ;;
        --root)
            require_arg "$@"; ROOT_DIR="$2"; shift 2 ;;
        --generate)
            AUTO_GENERATE=1; shift ;;
        --regenerate)
            REGENERATE=1; AUTO_GENERATE=1; shift ;;
        --limit)
            require_arg "$@"
            if [[ ! "$2" =~ ^[1-9][0-9]*$ ]]; then
                echo "Error: --limit must be a positive integer" >&2
                exit 1
            fi
            LIMIT="$2"; shift 2 ;;
        -h|--help)
            usage; exit 0 ;;
        *)
            echo "Error: Unknown argument: $1 (use --help for usage)" >&2
            exit 1 ;;
    esac
done

if [[ ! -d "$ROOT_DIR" ]]; then
    echo "Error: --root directory not found: $ROOT_DIR" >&2
    exit 1
fi

if [[ -z "$NAME" && "$AUTO_GENERATE" -eq 0 ]]; then
    echo "Error: --name is required (or pass --generate / --regenerate to build tags)" >&2
    exit 1
fi

# Resolve default tags file without ever falling back to $SCRIPT_DIR/tags
if [[ -z "$TAGS_FILE" ]]; then
    if [[ "$AUTO_GENERATE" -eq 1 ]]; then
        TAGS_FILE="${ROOT_DIR%/}/tags"
    else
        dir="$(cd "$ROOT_DIR" && pwd)"
        while true; do
            if [[ -f "$dir/tags" ]]; then
                TAGS_FILE="$dir/tags"
                break
            fi
            if [[ -e "$dir/.git" || "$dir" == "/" ]]; then
                break
            fi
            parent="$(dirname "$dir")"
            [[ "$parent" == "$dir" ]] && break
            dir="$parent"
        done
        if [[ -z "$TAGS_FILE" ]]; then
            TAGS_FILE="${ROOT_DIR%/}/tags"
        fi
    fi
fi

generate_tags() {
    if ! command -v ctags &>/dev/null; then
        echo "Error: ctags not found on PATH. Install Universal Ctags to generate tags." >&2
        exit 1
    fi
    local ver
    ver="$(ctags --version 2>&1 || true)"
    if [[ "$ver" != *"Universal Ctags"* ]]; then
        echo "Error: Universal Ctags is required (found incompatible ctags: ${ver%%$'\n'*})." >&2
        exit 1
    fi
    echo "Generating tags file '$TAGS_FILE' from '$ROOT_DIR'..." >&2
    mkdir -p "$(dirname "$TAGS_FILE")"
    ctags -R --fields=+lKnZ --extras=+f \
        --exclude=.git --exclude=node_modules --exclude=bin --exclude=obj \
        --exclude=dist --exclude=build --exclude=target --exclude=.venv --exclude=__pycache__ \
        -o "$TAGS_FILE" "$ROOT_DIR"
}

if [[ "$REGENERATE" -eq 1 ]]; then
    generate_tags
elif [[ ! -f "$TAGS_FILE" ]]; then
    if [[ "$AUTO_GENERATE" -eq 1 ]]; then
        generate_tags
    else
        echo "Error: tags file not found: $TAGS_FILE (pass --generate or run: ctags -R --fields=+lKnZ --extras=+f -o \"$TAGS_FILE\" \"$ROOT_DIR\")" >&2
        exit 1
    fi
fi

# Generate-only mode when --name was not supplied
if [[ -z "$NAME" ]]; then
    echo "Tags ready: $TAGS_FILE" >&2
    exit 0
fi

if ! command -v rg &>/dev/null; then
    echo "Error: ripgrep (rg) not found on PATH." >&2
    exit 1
fi

if ! command -v jq &>/dev/null; then
    echo "Error: jq not found on PATH." >&2
    exit 1
fi

ESCAPED=$(printf '%s' "$NAME" | sed 's/[][\\.^$*+?{}()|]/\\&/g')
if [[ "$MATCH_MODE" == "prefix" ]]; then
    RG_PATTERN="^${ESCAPED}"
else
    RG_PATTERN="^${ESCAPED}\t"
fi

RG_ARGS=(--no-filename --no-line-number)
if [[ "$IGNORE_CASE" -eq 1 ]]; then
    RG_ARGS+=(-i)
fi

export CTAGS_QUERY_NAME="$NAME"
export CTAGS_MATCH_MODE="$MATCH_MODE"
export CTAGS_IGNORE_CASE="$IGNORE_CASE"
export CTAGS_KIND="$KIND_FILTER"
export CTAGS_LIMIT="$LIMIT"

set +o pipefail
rg "${RG_ARGS[@]}" -e "$RG_PATTERN" "$TAGS_FILE" 2>/dev/null \
    | jq -nMRf "$SCRIPT_DIR/parse-ctags.jq"
PIPE_STATUS=("${PIPESTATUS[@]}")
set -o pipefail

rg_status="${PIPE_STATUS[0]}"
jq_status="${PIPE_STATUS[1]}"

# rg exits 1 on no matches (expected; jq produces [])
if [[ "$rg_status" -gt 1 ]]; then
    echo "Error: ripgrep failed with exit code $rg_status reading '$TAGS_FILE'" >&2
    exit "$rg_status"
fi
if [[ "$jq_status" -ne 0 ]]; then
    echo "Error: jq failed with exit code $jq_status" >&2
    exit "$jq_status"
fi
