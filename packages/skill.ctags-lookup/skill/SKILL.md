---
name: ctags-lookup
description: "PREFER over grep for finding symbol definitions. Fast lookup in Universal Ctags tags files — returns structured JSON with file, line, kind, scope, and language. Use as first choice when locating where a class, method, field, function, or other symbol is defined."
license: MIT
compatibility: requires rg (ripgrep) and jq; Universal Ctags (ctags) required to generate or refresh tags files
metadata:
  author: leblocks
  version: "2.1"
---

# ctags-lookup

**Prefer this skill over `grep`/`ripgrep` when locating where a symbol is defined.** It searches a pre-built index of definitions only — not usages, comments, or strings — and returns structured JSON.

## Prerequisites

- `rg` (ripgrep) on `PATH`
- `jq` on `PATH`
- **Universal Ctags** (`ctags`) on `PATH` to generate or refresh `tags` files
  - Verify with `ctags --version` (output must say `Universal Ctags`, not Exuberant Ctags or macOS BSD `ctags`, which lack `--extras=+f` and `--fields=+lKnZ`).
  - Existing `tags` files must include `--fields=+n` (`line:` metadata) for `Line` to be populated; otherwise `Line` returns `""`.

## Invoking the Skill

Run the script from the **target repository root** (or pass `--root <repo-dir>` / `--tags-file <path>`) using the skill's installed directory path `<skill-dir>`:

- Linux / macOS: `bash "<skill-dir>/scripts/lookup.sh" ...`
- Windows (CMD / PowerShell): `"<skill-dir>\scripts\lookup.cmd" ...`

> Do **not** `cd` into `<skill-dir>` unless you also pass `--root` and `--tags-file`, otherwise `--generate` will index `<skill-dir>` instead of your project.

## Generating & Refreshing `tags`

If `--tags-file` is omitted during lookup, the script searches `tags` in `--root` (default `.`) and walks up parent directories until the `.git` root.

1. **Missing `tags` file — auto-generate:**
   ```bash
   # Build ./tags without searching yet
   bash "<skill-dir>/scripts/lookup.sh" --generate

   # Build ./tags if missing, then look up a symbol
   bash "<skill-dir>/scripts/lookup.sh" --generate --name "MyClass"
   ```
   On Windows:
   ```cmd
   "<skill-dir>\scripts\lookup.cmd" --generate --name "MyClass"
   ```
   `--generate` creates `<root>/tags` (or the `--tags-file` path) using Universal Ctags with standard exclusions (`.git`, `node_modules`, `bin`, `obj`, `dist`, `build`, `target`, `.venv`, `__pycache__`). It is a no-op if the `tags` file already exists.

2. **Stale `tags` file — force refresh after edits:**
   ```bash
   bash "<skill-dir>/scripts/lookup.sh" --regenerate --name "MyClass"
   ```
   Use `--regenerate` whenever symbols were recently added, renamed, or moved so you do not get stale line numbers or false `[]` results.

3. **Manual generation (custom excludes or languages):**
   ```bash
   ctags -R --fields=+lKnZ --extras=+f \
     --exclude=.git --exclude=node_modules --exclude=dist --exclude=build \
     -o tags .
   ```

4. **Git hygiene:** Generating `./tags` creates an untracked file in the working tree. For shared repos where `tags` is not in `.gitignore`, either add `tags` to `.git/info/exclude` or store it inside `.git`:
   ```bash
   bash "<skill-dir>/scripts/lookup.sh" --generate --tags-file .git/tags --name "MyClass"
   ```

## Usage & Options

```bash
# Exact symbol lookup
bash "<skill-dir>/scripts/lookup.sh" --name "Dispose"

# Prefix search, case-insensitive, filtered by kind, capped at 20 results
bash "<skill-dir>/scripts/lookup.sh" --name "GetUser" --prefix -i --kind method --limit 20

# Custom tags file or target directory
bash "<skill-dir>/scripts/lookup.sh" --tags-file "/path/to/tags" --name "MyClass"
bash "<skill-dir>/scripts/lookup.sh" --root "/path/to/repo" --generate --name "MyClass"
```

| Option | Description |
|--------|-------------|
| `--name <symbol>` | Symbol name to look up (required unless `--generate`/`--regenerate`) |
| `--prefix` | Match symbols starting with `--name` (default: exact match) |
| `-i`, `--ignore-case` | Case-insensitive symbol matching |
| `--kind <kind>` | Filter by kind (`class`, `method`, `function`, `field`, `file`, etc.) |
| `--tags-file <path>` | Explicit `tags` file path |
| `--root <dir>` | Directory to index or search from (default: `.`) |
| `--generate` | Generate `tags` if missing (works with or without `--name`) |
| `--regenerate` | Force rebuild of `tags` even if it already exists |
| `--limit <n>` | Cap the number of returned JSON entries |
| `-h`, `--help` | Show CLI help |

## Output Format

```json
[{"Name":"Dispose","Kind":"method","File":"src/MyClass.cs","Line":"42","Scope":"class:MyNamespace.MyClass","Language":"C#"}]
```

Empty results return `[]`.

| Property   | Description                                              |
|------------|----------------------------------------------------------|
| `Name`     | Symbol name                                              |
| `Kind`     | Human-readable kind (`class`, `method`, `function`, ...) |
| `File`     | Source file path                                         |
| `Line`     | Line number (string; `""` if `tags` lacked `--fields=+n`)|
| `Scope`    | Containing scope (`class:...`, `implementation:...`, ...)|
| `Language` | Source language (`""` if `tags` lacked `--fields=+l`)    |

## When to Use vs. When to Fall Back to `rg`/`grep`

**Use `ctags-lookup` first** whenever you need to:
- Find where a named class, method, function, struct, interface, enum, or field is defined
- Disambiguate a symbol's kind, containing scope, or file across a codebase

**Fall back to `rg`/`grep`** when:
- You need usages/call-sites, comments, string literals, or arbitrary regex patterns inside code bodies
- You only know a substring/regex (not an exact name or prefix)
- Universal Ctags is unavailable and no `tags` file exists, or a language isn't indexed cleanly by `ctags`
- You need to verify freshly edited lines and cannot regenerate `tags` right away
