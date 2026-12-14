#!/usr/bin/env bash
# Usage: upload.sh <pr-number> <label>=<file> [<label>=<file> ...]
# Uploads each file to GitHub user-attachments and writes them into the PR body's
# "### Screenshots" block, replacing an existing one. Run from inside the PR's repo.
set -euo pipefail

if [ $# -lt 2 ]; then
  echo "usage: $0 <pr-number> <label>=<file> [<label>=<file> ...]" >&2
  exit 64
fi

pr=$1
shift

mime_for() {
  case "$(echo "${1##*.}" | tr '[:upper:]' '[:lower:]')" in
    png) echo image/png ;;
    jpg | jpeg) echo image/jpeg ;;
    gif) echo image/gif ;;
    mp4) echo video/mp4 ;;
    mov) echo video/quicktime ;;
    *) echo "unsupported file type: $1" >&2; exit 65 ;;
  esac
}

for pair in "$@"; do
  file=${pair#*=}
  [ "$pair" != "$file" ] || { echo "missing label in '$pair' (want label=path)" >&2; exit 64; }
  [ -f "$file" ] || { echo "no such file: $file" >&2; exit 66; }
  mime_for "$file" >/dev/null
done

repo_id=$(gh api 'repos/{owner}/{repo}' --jq .id)

headers="|"
divider="|"
cells="|"
videos=""
for pair in "$@"; do
  label=${pair%%=*}
  file=${pair#*=}
  mime=$(mime_for "$file")
  url=$(gh api --method POST \
    "https://uploads.github.com/user-attachments/assets?name=$(basename "$file")&content_type=${mime//\//%2F}&repository_id=$repo_id" \
    --input "$file" -H "Content-Type: $mime" --jq .url)
  echo "$label: $url" >&2
  case $mime in
    video/*) videos+=$'\n'"**$label**"$'\n\n'"$url"$'\n' ;;
    *)
      headers+=" $label |"
      divider+="---|"
      cells+=" <img alt=\"$label\" src=\"$url\" height=\"500\" /> |"
      ;;
  esac
done

block=$(mktemp)
{
  echo "### Screenshots"
  echo
  echo "<details><summary>Click to reveal</summary>"
  echo
  if [ "$cells" != "|" ]; then
    printf '%s\n%s\n%s\n' "$headers" "$divider" "$cells"
  fi
  [ -z "$videos" ] || printf '%s\n' "$videos"
  echo
  echo "</details>"
} >"$block"

old_body=$(mktemp)
new_body=$(mktemp)
gh pr view "$pr" --json body --jq .body >"$old_body"

# Replace an existing "### Screenshots…" section through its </details>; else insert
# before "### LLM Slop", else append.
awk -v blockfile="$block" '
  function emit() { while ((getline line < blockfile) > 0) print line; done = 1 }
  skipping && /^<\/details>/ { skipping = 0; next }
  skipping && /^### / { skipping = 0; print "" }
  skipping { next }
  /^### Screenshots/ && !done { emit(); skipping = 1; next }
  /^### LLM Slop/ && !done { emit(); print ""; print; next }
  { print }
  END { if (!done) { print ""; emit() } }
' "$old_body" >"$new_body"

gh pr edit "$pr" --body-file "$new_body"
rm -f "$block" "$old_body" "$new_body"
