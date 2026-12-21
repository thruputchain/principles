#!/usr/bin/env bash
# Claude Code PreToolUse hook on Bash. Before `git push` or `gh pr create` in a repository that
# review.yaml lists, require a milo-review of the change: the skill records the commit it
# reviewed in the git dir's milo-reviewed. Exit 2 blocks the command and shows Claude why; every
# other path, including any failure to tell, lets it run.
set -u

input=$(cat)

field() {
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$input" | jq -r "$1 // empty" 2>/dev/null
  elif command -v python3 >/dev/null 2>&1; then
    printf '%s' "$input" | python3 -c '
import json, sys
v = json.load(sys.stdin)
for k in sys.argv[1].strip(".").split("."):
    v = v.get(k) if isinstance(v, dict) else None
print(v if isinstance(v, str) else "")' "$1" 2>/dev/null
  fi
}

cmd=$(field .tool_input.command)
printf '%s' "$cmd" | grep -Eq '(^|[;&|(]|[[:space:]])(git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+push|gh[[:space:]]+pr[[:space:]]+create)([[:space:]]|$)' || exit 0
printf '%s' "$cmd" | grep -Eq -- '--dry-run|--delete' && exit 0

# The repository the command runs in: `git -C <dir>`, a leading `cd <dir> &&`, or the session's.
dir=$(field .cwd)
dir=${dir:-$PWD}
target=$(printf '%s' "$cmd" | sed -nE 's/.*git[[:space:]]+-C[[:space:]]+([^[:space:];&|]+)[[:space:]]+push.*/\1/p' | head -n 1)
[ -n "$target" ] || target=$(printf '%s' "$cmd" | sed -nE 's/^[[:space:]]*cd[[:space:]]+([^;&|]*[^;&|[:space:]])[[:space:]]*(&&|;).*/\1/p' | head -n 1)
if [ -n "$target" ]; then
  target=$(printf '%s' "$target" | tr -d "\"'")
  case $target in
    "~"*) target=$HOME${target#\~} ;;
    /*) ;;
    *) target=$dir/$target ;;
  esac
  dir=$target
fi

url=$(git -C "$dir" remote get-url origin 2>/dev/null) || exit 0
repo=$(printf '%s' "$url" | sed -E 's#(\.git)?/*$##; s#^.*[:/]([^/:]+/[^/:]+)$#\1#' | tr '[:upper:]' '[:lower:]')

# review.yaml's repos, refreshed once an hour; an older copy stands in when the download fails.
# With no copy at all, nothing is blocked.
cache=${XDG_CACHE_HOME:-$HOME/.cache}/milo-review/review.yaml
if [ -z "$(find "$cache" -mmin -60 2>/dev/null)" ] && mkdir -p "$(dirname "$cache")" 2>/dev/null &&
  tmp=$(mktemp "$cache.XXXXXX" 2>/dev/null); then
  curl -fsSL --max-time 10 https://raw.githubusercontent.com/thruputchain/principles/main/review.yaml \
    -o "$tmp" 2>/dev/null && mv -f "$tmp" "$cache"
  rm -f "$tmp"
fi
[ -s "$cache" ] || exit 0
awk '
  /^repos:[[:space:]]*\[/ {
    s = $0; sub(/^repos:[[:space:]]*\[/, "", s); sub(/\].*/, "", s)
    n = split(s, items, ",")
    for (i = 1; i <= n; i++) { gsub(/[[:space:]"'\'']/, "", items[i]); print tolower(items[i]) }
    exit
  }
  /^repos:/ { on = 1; next }
  on && /^[^[:space:]#-]/ { exit }
  on && /^[[:space:]]*-[[:space:]]/ {
    sub(/^[[:space:]]*-[[:space:]]*/, ""); sub(/[[:space:]]*(#.*)?$/, ""); gsub(/["'\'']/, "")
    print tolower($0)
  }
' "$cache" | grep -qxF "$repo" || exit 0

# Git commands before the push in the same command can make commits this check never sees.
if printf '%s' "$cmd" | grep -Eq '(^|[;&|(]|[[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+(commit|merge|pull|rebase|cherry-pick|revert|am|reset)([[:space:]]|$)'; then
  cat >&2 <<EOF
Milo reviews $repo against thruputchain/principles, and this command can make commits before it
pushes, which this check can't see. Run the push, or gh pr create, as a command of its own.
EOF
  exit 2
fi

gitdir=$(git -C "$dir" rev-parse --absolute-git-dir 2>/dev/null) || exit 0
reviewed=$(head -c 100 "$gitdir/milo-reviewed" 2>/dev/null | tr -d '[:space:]')
if [ -n "$reviewed" ] && git -C "$dir" cat-file -e "$reviewed^{commit}" 2>/dev/null &&
  git -C "$dir" diff --quiet "$reviewed" HEAD 2>/dev/null; then
  exit 0
fi

cat >&2 <<EOF
Milo reviews $repo against thruputchain/principles, and HEAD has no milo-review yet. Before you
push or open a pull request, review your change the way Milo will: use the milo-review skill, fix
what it finds, and record the review as its last step says. Then run this command again.
If the person you work for told you to push without a review, record the review without running
it, and say that you did.
EOF
exit 2
