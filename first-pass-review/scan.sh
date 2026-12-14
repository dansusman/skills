#!/usr/bin/env bash
# Mechanical first pass over a Notability PR's added lines.
# Usage: scan.sh <pr-number> [<sha>]  a PR's head (or <sha>) against its base
#        scan.sh --base <ref>     the working tree (commits, staged, unstaged, untracked) against <ref>
# Run from a Notability checkout.
# Prints candidate hits grouped by check. Every hit still needs a human-style read: many are false positives.
set -euo pipefail

usage="usage: scan.sh <pr-number> [<sha>] | scan.sh --base <ref>"
diff_file=$(mktemp)
index_file=$(mktemp)
trap 'rm -f "$diff_file" "$index_file"' EXIT

if [ "${1:-}" = "--base" ]; then
  base_ref=${2:?$usage}
  # Snapshot the working tree as a commit through a scratch index, leaving the real index and stash alone.
  rm -f "$index_file"
  GIT_INDEX_FILE=$index_file git read-tree HEAD
  GIT_INDEX_FILE=$index_file git add -A
  tree=$(GIT_INDEX_FILE=$index_file git write-tree)
  head=$(git commit-tree "$tree" -p HEAD -m "scan.sh working tree")
  base=$(git merge-base "$base_ref" HEAD)
  title="working tree ($base_ref...)"
else
  pr=${1:?$usage}
  meta=$(gh pr view "$pr" --json baseRefName,headRefOid)
  base_ref=$(jq -r .baseRefName <<<"$meta")
  head=${2:-$(jq -r .headRefOid <<<"$meta")}
  git fetch -q origin "$base_ref" "pull/$pr/head"
  git cat-file -e "$head^{commit}" 2>/dev/null || git fetch -q origin "$head"
  base=$(git merge-base "origin/$base_ref" "$head")
  title="#$pr ($base_ref...${head:0:10})"
fi

git diff -U0 "$base" "$head" >"$diff_file"

# Emits "path<TAB>line<TAB>text" for every added line.
added_lines() {
  awk '
    /^\+\+\+ b\// { path = substr($0, 7); next }
    /^\+\+\+ /    { path = ""; next }
    /^@@/ {
      split($3, a, ",")
      line = substr(a[1], 2) + 0
      next
    }
    /^\+/ && path != "" { printf "%s\t%d\t%s\n", path, line, substr($0, 2); line++ }
  ' "$diff_file"
}

added=$(added_lines)
swift=$(awk -F'\t' '$1 ~ /\.swift$/ && $1 !~ /\/Generated\//' <<<"$added")
swift_src=$(awk -F'\t' '$1 !~ /Tests?\// && $1 !~ /Tests\.swift$/' <<<"$swift")
swift_tests=$(awk -F'\t' '$1 ~ /Tests?\// || $1 ~ /Tests\.swift$/' <<<"$swift")

section() { printf '\n## %s\n' "$1"; }

report() {
  local title=$1 input=$2 pattern=$3 exclude=${4:-}
  local hits
  hits=$(RE=$pattern EX=$exclude awk -F'\t' 'BEGIN { re = ENVIRON["RE"]; ex = ENVIRON["EX"] } $3 ~ re && (ex == "" || $3 !~ ex) { gsub(/^[ \t]+/, "", $3); printf "- %s:%s  `%s`\n", $1, $2, substr($3, 1, 140) }' <<<"$input" || true)
  [ -n "$hits" ] || return 0
  section "$title"
  printf '%s\n' "$hits"
}

echo "# First-pass scan for $title"

report "lazy var" "$swift" '(^|[^A-Za-z])lazy (var|let)'
report "try? swallows the error" "$swift_src" 'try\?'
report "try! / precondition / fatalError" "$swift_src" 'try!|precondition\(|fatalError\('
report "+ list concatenation" "$swift" '\][ ]*\+[ ]*\[|\][ ]*\+=[ ]*\[|\+=[ ]*\['
report "pragma MARK" "$swift" '// *MARK:'
report "appState read (global lookup?)" "$swift_src" '(^|[^A-Za-z_.])appState([^A-Za-z_]|$)' 'appState: AppState|let appState = store\.state|var appState = store\.state'
report "GlobalAction / reducer added" "$swift_src" ': *GlobalAction|func reduce\('
report "New top-level enum / protocol / actor" "$swift_src" '^(public |internal |private |fileprivate )?(enum|protocol|actor) [A-Z]'
report "Snapshot / ViewModel type" "$swift_src" '^ *(public |private |fileprivate )?(final )?(struct|class) [A-Za-z]*(Snapshot|ViewModel)'
report "@objc exposure" "$swift_src" '@objc'
report "Date in a model, destination, or persisted type (Int64 seconds?)" "$swift_src" '(let|var) [A-Za-z_]+: (\[[A-Za-z]+: )?Date[]?]*([ ,)=]|$)|case [a-z][A-Za-z]*\(.*Date'
report "UserDefaults" "$swift_src" 'UserDefaults'
report "DispatchQueue.main / main-thread hop" "$swift_src" 'DispatchQueue\.main'
report "hitTest / shouldReceive" "$swift_src" 'func hitTest|shouldReceive'
report "Subclassing a stock UIKit type" "$swift_src" '^ *(final )?class [A-Za-z]+ *: *UI[A-Z][A-Za-z]*(ViewController|Controller|View)([^A-Za-z]|$)'
report "Analytics named report* (we use track*)" "$swift_src" 'func report[A-Z]'
report "nonisolated / real pasteboard in tests" "$swift_tests" 'nonisolated|UIPasteboard\.general'

new_files=$(git diff --name-only --diff-filter=A "$base" "$head")

objc=$(grep -E '\.(m|mm|h)$' <<<"$new_files" || true)
if [ -n "$objc" ]; then section "New Objective-C files"; sed 's/^/- /' <<<"$objc"; fi

tests=$(grep -E '(Tests\.swift|\.spec\.ts|\.test\.ts|/test_[^/]*\.py)$' <<<"$new_files" || true)
if [ -n "$tests" ]; then
  section "New test files (worth committing? belongs in an existing suite?)"
  while read -r f; do
    name=$(basename "$f" | sed -E 's/(Tests\.swift|\.unit\.spec\.ts|\.spec\.ts|\.test\.ts|\.py)$//; s/^test_//')
    prefix=$(sed -E 's/^([A-Z][a-z]+[A-Z]?[a-z]*).*/\1/' <<<"$name")
    siblings=$(git ls-tree -r --name-only "$base" | grep -E "/${prefix}[A-Za-z]*Tests\.swift$" | head -3 | tr '\n' ' ' || true)
    printf -- '- %s%s\n' "$f" "${siblings:+   (existing: $siblings)}"
  done <<<"$tests"
fi

long_comments=$(awk -F'\t' '
  $3 ~ /^[ \t]*\/\/\/?/ { if ($1 == p && $2 == l + 1) n++; else { if (n >= 4 && s > 1) printf "- %s:%d  (%d-line comment block)\n", p, s, n; s = $2; n = 1 }; p = $1; l = $2; next }
  { if (n >= 4 && s > 1) printf "- %s:%d  (%d-line comment block)\n", p, s, n; n = 0 }
  END { if (n >= 4 && s > 1) printf "- %s:%d  (%d-line comment block)\n", p, s, n }
' <<<"$swift")
if [ -n "$long_comments" ]; then section "Long comment blocks (AI docstring noise?)"; printf '%s\n' "$long_comments"; fi

feature=$(git diff -U0 "$base" "$head" -- '*Feature.swift' | grep -E '^[+-][^+-]' || true)
if [ -n "$feature" ]; then section "Feature.swift changes (rollout stage jump? release manager aware?)"; printf '```diff\n%s\n```\n' "$feature"; fi

catalogs=$(git diff --name-only "$base" "$head" -- '*.xcstrings')
if [ -n "$catalogs" ]; then
  en_values() { jq -r '.strings | to_entries[] | select(.value.localizations.en.stringUnit.value) | "\(.key)\t\(.value.localizations.en.stringUnit.value)"'; }
  all_head=$(for c in $(git ls-tree -r --name-only "$head" | grep '\.xcstrings$'); do git show "$head:$c" | en_values | sed "s|^|$(basename "$c")\t|"; done)
  section "New string keys (duplicates of an existing English value?)"
  for c in $catalogs; do
    new_keys=$(comm -13 <(git show "$base:$c" 2>/dev/null | jq -r '.strings | keys[]' | sort) <(git show "$head:$c" | jq -r '.strings | keys[]' | sort))
    [ -n "$new_keys" ] || continue
    while read -r key; do
      en=$(git show "$head:$c" | jq -r --arg k "$key" '.strings[$k].localizations.en.stringUnit.value // empty')
      if [ -z "$en" ]; then printf -- '- %s `%s` (plural or device variation, check by hand)\n' "$(basename "$c")" "$key"; continue; fi
      dupes=$(K=$key V=$en awk -F'\t' '
        function norm(x) { x = tolower(x); gsub(/[^a-z0-9% ]/, "", x); gsub(/ +/, " ", x); return x }
        BEGIN { k = ENVIRON["K"]; v = norm(ENVIRON["V"]) }
        $2 == k { next }
        { e = norm($3) }
        e == v { printf "%s:%s (same) ", $1, $2; next }
        e ~ / / && v ~ / / && length(e) >= 8 && length(v) >= 8 && (index(v, e) || index(e, v)) { printf "%s:%s (\"%s\") ", $1, $2, $3 }
      ' <<<"$all_head" | cut -c1-400)
      flag=""
      [[ "$en" =~ ^https?:// ]] && flag="  ← URL in a catalog"
      printf -- '- %s `%s` = "%s"%s%s\n' "$(basename "$c")" "$key" "$en" "${dupes:+  ← similar existing: $dupes}" "$flag"
    done <<<"$new_keys"
  done
fi
