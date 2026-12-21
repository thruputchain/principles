#!/usr/bin/env bash
# Installs the milo-review skill for Codex from this clone, and tells Codex to use it before it
# pushes. Run it again after moving the clone; `git pull` keeps the skill current.
set -euo pipefail

skill=$(cd "$(dirname "$0")/../skills/milo-review" && pwd)
home=${CODEX_HOME:-$HOME/.codex}

mkdir -p "$home/skills"
ln -sfn "$skill" "$home/skills/milo-review"

agents=$home/AGENTS.md
if ! grep -qF '<!-- milo-review -->' "$agents" 2>/dev/null; then
  cat >>"$agents" <<'EOF'

<!-- milo-review -->
Before you push or open a pull request in a repository listed under `repos` in
thruputchain/principles' review.yaml, use the milo-review skill to review your change and fix
what it finds.
EOF
fi

echo "Linked $home/skills/milo-review to $skill and added the reminder to $agents."
