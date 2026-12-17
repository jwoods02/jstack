#!/usr/bin/env bash
set -euo pipefail

JTEAM="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/jteam"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/bin" "$tmp/repo" "$tmp/agy/worktree-setup"
git -C "$tmp/repo" init -q -b main
git -C "$tmp/repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init

cat >"$tmp/bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  *"--state merged"*) echo '[]';;
  *) echo "unexpected gh $*" >&2; exit 1;;
esac
EOF
chmod +x "$tmp/bin/gh"

cat >"$tmp/agy/worktree-setup/repo.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
exec >"$(git rev-parse --git-dir)/worktree-setup.log" 2>&1
echo "worktree setup ok"
EOF
chmod +x "$tmp/agy/worktree-setup/repo.sh"

fail=0
expect() {
  if grep -qF -- "$2" <<<"$3"; then echo "ok   $1"; else echo "FAIL $1: no '$2' in:"; sed 's/^/     /' <<<"$3"; fail=1; fi
}

self_out="$(ANTIGRAVITY_CONVERSATION_ID=conv-123 OPENCODE_SESSION_ID= "$JTEAM" self)"
expect "self prints Antigravity conversation ID" "conv-123" "$self_out"

wt_out="$(PATH="$tmp/bin:$PATH" ANTIGRAVITY_CONVERSATION_ID=conv-123 OPENCODE_SESSION_ID= AGY_CONFIG_DIR="$tmp/agy" "$JTEAM" worktree "$tmp/repo" feat/test-agy)"
wt_dir="$(printf '%s' "$wt_out" | cut -f1)"
expect "worktree created under ../worktrees" "$tmp/worktrees/repo-feat-test-agy" "$wt_dir"
expect "worktree setup ran" "setup ran" "$wt_out"
[ -d "$wt_dir" ] && echo "ok   worktree directory exists" || { echo "FAIL worktree directory missing"; fail=1; }
[ "$(git -C "$wt_dir" branch --show-current)" = "feat/test-agy" ] && echo "ok   worktree on expected branch" || { echo "FAIL wrong branch"; fail=1; }

rm_out="$(ANTIGRAVITY_CONVERSATION_ID=conv-123 OPENCODE_SESSION_ID= "$JTEAM" rm "$wt_dir")"
expect "rm removes worktree and keeps branch" "branch feat/test-agy kept" "$rm_out"
[ ! -d "$wt_dir" ] && echo "ok   worktree directory removed" || { echo "FAIL worktree directory still exists"; fail=1; }

exit "$fail"
