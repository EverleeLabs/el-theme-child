#!/usr/bin/env bash
# Checks what's committed on this branch, and only that: files are read from
# HEAD with `git show`, so uncommitted and untracked work in the tree can't
# affect the result.
#
#   1. Syntax-checks every PHP file in HEAD with `php -l`.
#   2. Compares the style.css Version at HEAD with the commit the branch
#      started from.  Only PRs that will be released bump it.
#
# `php -l` uses the local PHP only.
#
# Usage:  check.sh [base-branch]      (default: main)
# Exit:   0 all clear (notes may be printed), 1 problems printed,
#         2 a tool or this script failed.

set -uo pipefail
export LC_ALL=C

base_branch="${1:-main}"
root="$(git rev-parse --show-toplevel)" || exit 2
cd "$root" || exit 2

fail() { echo "check.sh: $1" >&2; exit 2; }

command -v php >/dev/null || fail "php isn't installed"
git fetch -q origin "$base_branch" || fail "git fetch origin $base_branch failed"
# The merge-base, not the tip of main: once main moves on, comparing against
# its tip would blame the branch for what main changed since.
fork="$(git merge-base HEAD "origin/$base_branch")" || fail "no merge-base with origin/$base_branch"

problems=0
echo "Checking HEAD $(git rev-parse --short HEAD) against $(git rev-parse --short "$fork"), where it branched from origin/$base_branch."
echo

files="$(git -c core.quotepath=off ls-tree -r --name-only HEAD | grep -E '\.php$')" || fail "no PHP files in HEAD"
count=0
errors=""
while IFS= read -r f; do
  count=$((count + 1))
  out="$(git show "HEAD:$f" | php -l 2>&1)"
  if [ $? -ne 0 ]; then
    if ! grep -qiE 'error' <<<"$out"; then
      printf '%s\n' "$out" >&2
      fail "php -l failed on $f without reporting an error"
    fi
    errors+="$f: $(grep -iE 'error' <<<"$out" | grep -v '^Errors parsing' | sed -E 's/ in Standard input code//' | head -1)"$'\n'
  fi
done <<<"$files"

if [ -z "$errors" ]; then
  echo "PHP syntax: $count files, no errors ($(php -r 'echo PHP_VERSION;'))."
else
  problems=1
  printf 'PHP syntax errors:\n%s' "$errors"
fi
echo

version() { git show "$1:style.css" 2>/dev/null | sed -nE 's/^[[:space:]*]*Version:[[:space:]]*([^[:space:]]+).*/\1/p' | head -1; }
v_base="$(version "$fork")"
v_head="$(version HEAD)"
[ -n "$v_head" ] || fail "no Version line in style.css at HEAD"

if [ "$v_base" = "$v_head" ]; then
  echo "Version: $v_head, not bumped.  That's right unless this PR is getting the Release label and $v_head is already released."
elif [ "$(printf '%s\n%s\n' "$v_base" "$v_head" | sort -V | tail -1)" != "$v_head" ]; then
  problems=1
  echo "style.css Version went down: $v_base -> $v_head."
else
  echo "Version: $v_base -> $v_head."
fi

exit "$problems"
