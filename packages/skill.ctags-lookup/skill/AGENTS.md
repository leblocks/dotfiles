# ctags-lookup

Quick reference for the `ctags-lookup` skill. See [SKILL.md](SKILL.md) for full documentation, options, and `tags` generation guidance.

## Prerequisites

- `rg` (ripgrep) and `jq` on `PATH`
- **Universal Ctags** (`ctags --version` -> `Universal Ctags`) on `PATH` when generating/refreshing `tags`

## Commands

Run from the target repository root using the installed skill directory `<skill-dir>`:

```bash
# Exact lookup (searches ./tags up to .git root)
bash "<skill-dir>/scripts/lookup.sh" --name "SymbolName"

# Auto-generate ./tags if missing, then look up
bash "<skill-dir>/scripts/lookup.sh" --generate --name "SymbolName"

# Force refresh stale tags (with or without --name)
bash "<skill-dir>/scripts/lookup.sh" --regenerate

# Prefix / case-insensitive / kind / limit
bash "<skill-dir>/scripts/lookup.sh" --name "GetUser" --prefix -i --kind method --limit 20
```

On Windows (CMD):

```cmd
"<skill-dir>\scripts\lookup.cmd" --name "SymbolName"
"<skill-dir>\scripts\lookup.cmd" --generate --name "SymbolName"
"<skill-dir>\scripts\lookup.cmd" --regenerate
```

## Output

JSON array of objects with: `Name`, `Kind`, `File`, `Line`, `Scope`, `Language`. Empty results return `[]`.

## Usage Guidance

- **Use first** for finding where a named symbol (class, method, function, field, struct, etc.) is defined.
- **Refresh with `--regenerate`** if files were edited since `tags` was built.
- **Fall back to `rg`/`grep`** for usages/references, arbitrary text/regex inside code, languages not indexed by `ctags`, or when `ctags` is unavailable and no `tags` file exists.

## Architecture

- `scripts/parse-ctags.jq` — jq filter that parses tab-delimited Universal Ctags lines into JSON objects and applies name/prefix/case/kind/limit filters.
- `scripts/lookup.sh` — Bash entry point (`--help` for all flags).
- `scripts/lookup.cmd` — Windows CMD entry point (matching CLI interface).
