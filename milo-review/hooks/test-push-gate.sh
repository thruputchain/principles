#!/usr/bin/env bash
# Checks push-gate.sh against throwaway repositories, with a review.yaml cache so it reads no network.
set -euo pipefail

gate=$(cd "$(dirname "$0")" && pwd)/push-gate.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export XDG_CACHE_HOME=$tmp/cache HOME=$tmp/home
mkdir -p "$XDG_CACHE_HOME/milo-review" "$HOME"
cat >"$XDG_CACHE_HOME/milo-review/review.yaml" <<'EOF'
repos:
  - thruputchain/hogd # a comment
  - "thruputchain/Coordinator"
model: opus
EOF

repo() { # $1: directory, $2: origin
  git init -q "$1"
  git -C "$1" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m one
  git -C "$1" remote add origin "$2"
}
repo "$tmp/hogd" https://github.com/thruputchain/hogd.git
repo "$tmp/coordinator" git@github.com:thruputchain/coordinator
repo "$tmp/other" https://github.com/thruputchain/thruput-docs.git

failed=0
expect() { # $1: exit code, $2: cwd, $3: command, $4: what it checks
  local input code=0
  input=$(jq -n --arg c "$3" --arg d "$2" '{tool_name: "Bash", tool_input: {command: $c}, cwd: $d}')
  printf '%s' "$input" | bash "$gate" 2>/dev/null || code=$?
  if [ "$code" = "$1" ]; then echo "ok   $4"; else echo "FAIL $4: exit $code, expected $1"; failed=1; fi
}

expect 2 "$tmp/hogd" 'git push -u origin feature' 'blocks a push in a listed repository'
expect 2 "$tmp/coordinator" 'gh pr create --fill' 'blocks gh pr create, matching case and ssh remotes'
expect 2 "$tmp" "cd $tmp/hogd && git push" 'follows a leading cd'
expect 2 "$tmp" "git -C $tmp/hogd push" 'follows git -C'
expect 0 "$tmp/other" 'git push' 'lets a repository review.yaml does not list push'
expect 0 "$tmp/hogd" 'git status && git pushd' 'ignores commands that are not a push'
expect 0 "$tmp/hogd" 'git push --dry-run' 'lets a dry run through'

git -C "$tmp/hogd" rev-parse HEAD >"$(git -C "$tmp/hogd" rev-parse --absolute-git-dir)/milo-reviewed"
expect 0 "$tmp/hogd" 'git push' 'lets a reviewed HEAD push'
git -C "$tmp/hogd" -c user.name=t -c user.email=t@example.com commit -q --allow-empty --amend -m reworded
expect 0 "$tmp/hogd" 'git push' 'lets a HEAD with the reviewed content push'
expect 2 "$tmp/hogd" 'git add . && git commit -m more && git push' 'blocks a commit and push in one command'
expect 2 "$tmp/hogd" 'git pull --rebase; gh pr create --fill' 'blocks a pull and gh pr create in one command'
echo change >"$tmp/hogd/file"
git -C "$tmp/hogd" add file
git -C "$tmp/hogd" -c user.name=t -c user.email=t@example.com commit -q -m two
expect 2 "$tmp/hogd" 'git push' 'blocks again after a new commit'

# A stale copy still counts when the download fails, here through a proxy that refuses it.
touch -d '2 hours ago' "$XDG_CACHE_HOME/milo-review/review.yaml"
https_proxy=http://127.0.0.1:9 HTTPS_PROXY=http://127.0.0.1:9 \
  expect 2 "$tmp/hogd" 'git push' 'uses a stale copy when the download fails'
[ -z "$(find "$XDG_CACHE_HOME/milo-review" -name 'review.yaml' -mmin -60)" ] ||
  { echo 'FAIL the download was meant to fail'; failed=1; }
[ "$(ls "$XDG_CACHE_HOME/milo-review")" = review.yaml ] || { echo 'FAIL left a temporary file'; failed=1; }
rm "$XDG_CACHE_HOME/milo-review/review.yaml"
printf 'repos: [thruputchain/hogd, "thruputchain/coordinator"]\n' >"$XDG_CACHE_HOME/milo-review/review.yaml"
expect 2 "$tmp/coordinator" 'git push' 'reads a flow-style repos list'

exit $failed
