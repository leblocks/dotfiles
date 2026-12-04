#!/usr/bin/env bash
# ctags-lookup using rg + jq
# Usage:
#   ./lookup.sh --name "Dispose"
#   ./lookup.sh --name "Dispose" --tags-file /path/to/tags

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Defaults
TAGS_FILE=""
NAME=""
AUTO_GENERATE=0

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --name)
            NAME="$2"; shift 2 ;;
        --tags-file)
            TAGS_FILE="$2"; shift 2 ;;
        --generate)
            AUTO_GENERATE=1; shift ;;
        *)
            echo "Error: Unknown argument: $1" >&2; exit 1 ;;
    esac
done

# Default tags file: current directory tags, or script directory tags if not present
if [[ -z "$TAGS_FILE" ]]; then
    if [[ -f "./tags" ]]; then
        TAGS_FILE="./tags"
    else
        TAGS_FILE="$SCRIPT_DIR/tags"
    fi
fi

# Validation
if [[ -z "$NAME" ]]; then
    echo "Error: --name is required" >&2
    exit 1
fi

if [[ ! -f "$TAGS_FILE" ]]; then
    if [[ "$AUTO_GENERATE" -eq 1 ]]; then
        if command -v ctags &>/dev/null; then
            echo "Tags file '$TAGS_FILE' not found. Generating via ctags..." >&2
            mkdir -p "$(dirname "$TAGS_FILE")"
            ctags -R --fields=+lKn --extras=+f -o "$TAGS_FILE" .
        else
            echo "Error: ctags not found on PATH for auto-generation." >&2
            exit 1
        fi
    else
        echo "Error: tags file not found: $TAGS_FILE (use --generate to auto-generate with ctags)" >&2
        exit 1
    fi
fi

if ! command -v rg &>/dev/null; then
    echo "Error: ripgrep (rg) not found on PATH." >&2
    exit 1
fi

if ! command -v jq &>/dev/null; then
    echo "Error: jq not found on PATH." >&2
    exit 1
fi

# Build rg pattern — escape regex metacharacters in the name
ESCAPED=$(printf '%s' "$NAME" | sed 's/[][\\.^$*+?{}()|]/\\&/g')
RG_PATTERN="^${ESCAPED}\t"

# Run rg and pipe to jq
# rg exits 1 on no matches — that's fine, we'll get empty input to jq which produces []
export CTAGS_EXACT_NAME="${NAME}"

# Temporarily disable pipefail: rg exit 1 (no matches) is expected and jq handles empty input
set +o pipefail
rg --no-filename --no-line-number -e "$RG_PATTERN" "$TAGS_FILE" 2>/dev/null \
    | jq -nMRf "$SCRIPT_DIR/parse-ctags.jq"
set -o pipefail
