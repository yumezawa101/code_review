#!/usr/bin/env bash
set -euo pipefail

# Codex CLI wrapper for code review.
# Sends git diff and changed file contents to Codex for structured review.
#
# Usage:
#   codex-review.sh [--cwd DIR] [--output FILE] [--diff-source REF] [--files FILE...]
#
# Options:
#   --cwd DIR          Working directory (default: current directory)
#   --output FILE      Write review output to FILE (default: stdout)
#   --diff-source REF  Git ref for diff (default: HEAD, falls back to HEAD~1)
#   --files FILE...    Specific files to include (overrides auto-detection)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMPT_TEMPLATE="$SCRIPT_DIR/../prompts/code-review.md"

CWD="$(pwd)"
OUTPUT_FILE=""
DIFF_SOURCE="HEAD"
SPECIFIC_FILES=()
MAX_FILE_LINES=500

usage() {
  sed -n '3,10p' "$0" | sed 's/^# //' | sed 's/^#//'
  exit 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --cwd)
      CWD="$2"
      shift 2
      ;;
    --output)
      OUTPUT_FILE="$2"
      shift 2
      ;;
    --diff-source)
      DIFF_SOURCE="$2"
      shift 2
      ;;
    --files)
      shift
      while [[ $# -gt 0 && ! "$1" =~ ^-- ]]; do
        SPECIFIC_FILES+=("$1")
        shift
      done
      ;;
    --help|-h)
      usage
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage
      ;;
  esac
done

if [[ ! -f "$PROMPT_TEMPLATE" ]]; then
  echo "Error: prompt template not found at $PROMPT_TEMPLATE" >&2
  exit 1
fi

if ! command -v codex &>/dev/null; then
  echo "Error: codex CLI not found. Install it first." >&2
  exit 1
fi

# Temp files with cleanup
prompt_file="$(mktemp)"
codex_output="$(mktemp)"
trap 'rm -f "$prompt_file" "$codex_output"' EXIT

# Gather diff
diff_content=""
diff_content=$(git -C "$CWD" diff "$DIFF_SOURCE" 2>/dev/null || true)

if [[ -z "$diff_content" ]]; then
  diff_content=$(git -C "$CWD" diff --staged 2>/dev/null || true)
fi

if [[ -z "$diff_content" ]]; then
  diff_content=$(git -C "$CWD" diff HEAD~1 2>/dev/null || true)
fi

if [[ -z "$diff_content" ]]; then
  echo "Error: no changes found to review" >&2
  exit 1
fi

# Determine changed files
if [[ ${#SPECIFIC_FILES[@]} -gt 0 ]]; then
  changed_files=("${SPECIFIC_FILES[@]}")
else
  mapfile -t changed_files < <(git -C "$CWD" diff --name-only "$DIFF_SOURCE" 2>/dev/null || git -C "$CWD" diff --name-only --staged 2>/dev/null || git -C "$CWD" diff --name-only HEAD~1 2>/dev/null)
fi

# Assemble prompt
{
  cat "$PROMPT_TEMPLATE"

  printf '\n---\n\n## Changes to Review\n\n'
  printf '```diff\n%s\n```\n' "$diff_content"

  if [[ ${#changed_files[@]} -gt 0 ]]; then
    printf '\n## Changed Files (Full Context)\n\n'
    for f in "${changed_files[@]}"; do
      file_path="$CWD/$f"
      if [[ -f "$file_path" ]]; then
        printf '### %s\n\n' "$f"
        printf '```\n'
        head -n "$MAX_FILE_LINES" "$file_path"
        line_count=$(wc -l < "$file_path")
        if [[ "$line_count" -gt "$MAX_FILE_LINES" ]]; then
          printf '\n... (truncated at %d lines, total %d)\n' "$MAX_FILE_LINES" "$line_count"
        fi
        printf '```\n\n'
      fi
    done
  fi
} > "$prompt_file"

# Invoke Codex in read-only mode
codex exec \
  -p strict \
  -m gpt-5.4 \
  --color never \
  -C "$CWD" \
  -o "$codex_output" \
  - < "$prompt_file"

# Output results
if [[ -n "$OUTPUT_FILE" ]]; then
  cp "$codex_output" "$OUTPUT_FILE"
  echo "Review written to: $OUTPUT_FILE"
else
  cat "$codex_output"
fi
