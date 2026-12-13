#!/usr/bin/env bash
# setup-worktree-deps.sh — symlink heavy dependency dirs from the parent clone
# into the current git worktree so the first commit's pre-commit hooks (which
# expect .venv / node_modules) do not fail on a fresh worktree (dotfiles#516 AC 4.2).
#
# WHAT  When run from inside a git worktree, links .venv and node_modules from
#       the main working tree (git common dir's parent) into the worktree, if
#       they exist in the parent and are absent in the worktree; and links each
#       `path = "../<name>"` uv source of the worktree's pyproject.toml beside the
#       worktree to the main clone's own sibling (dotfiles#586 AC 1.7).
# WHY   EnterWorktree creates an isolated checkout with no .venv / node_modules;
#       the pre-commit framework + node syntax checks then fail on commit 1. A
#       worktree sits at <repo>/.claude/worktrees/<name>/ and uv expands no
#       variable in a path source, so `../<name>` names nothing from there.
#       A link the repo's .gitignore does not ignore (`node_modules/` with its
#       trailing slash matches a folder, never a link) is added to the shared
#       info/exclude, so the tree stays clean for ralph-preflight.sh and
#       `git worktree remove` (dotfiles#590 Stage 5).
# USAGE bash scripts/setup-worktree-deps.sh        # run once, right after EnterWorktree
# EXIT  0 always (idempotent; logs each decision — never silently no-ops).
set -uo pipefail

log() { printf '[setup-worktree-deps] %s\n' "$*" >&2; }

git_common_dir="$(git rev-parse --git-common-dir 2>/dev/null)" || {
  log "ERROR not inside a git repository — nothing to do (exit 0)"
  exit 0
}

# The main working tree is the parent of the common .git dir.
main_worktree="$(cd "$(dirname "$git_common_dir")" && pwd)"
worktree_root="$(git rev-parse --show-toplevel 2>/dev/null)"

if [[ "$main_worktree" == "$worktree_root" ]]; then
  log "INFO running in the main working tree (not a worktree) — no linking needed"
  exit 0
fi

log "INFO main clone: $main_worktree"
log "INFO worktree:   $worktree_root"

# A dependency link git would list as untracked goes into info/exclude (shared by
# every worktree of the clone; in the main clone the same name is a real folder its
# .gitignore already covers). Runs for a link made now or by an earlier run.
exclude_file="$(git -C "$worktree_root" rev-parse --path-format=absolute --git-path info/exclude 2>/dev/null)"
exclude_link() {  # <path relative to the worktree root>
  local rel="$1"
  [[ -L "$worktree_root/$rel" ]] || return 0
  git -C "$worktree_root" check-ignore -q -- "$rel" && return 0
  if [[ -z "$exclude_file" ]]; then
    log "WARN $rel is untracked and info/exclude could not be resolved: the tree reads dirty"
    return 0
  fi
  mkdir -p "$(dirname "$exclude_file")"
  printf '/%s\n' "$rel" >> "$exclude_file"
  log "EXCLUDE /$rel added to $exclude_file (its .gitignore entry does not match a link)"
}

linked=0
for dep in .venv node_modules; do
  src="$main_worktree/$dep"
  dst="$worktree_root/$dep"
  if [[ -e "$dst" || -L "$dst" ]]; then
    log "SKIP $dep already present in worktree"
    exclude_link "$dep"
    continue
  fi
  if [[ ! -d "$src" ]]; then
    log "SKIP $dep absent in main clone — nothing to link"
    continue
  fi
  ln -s "$src" "$dst"
  log "LINK $dep -> $src"
  linked=$((linked + 1))
  exclude_link "$dep"
done

# Nested node_modules (dotfiles#528 AC 5.1): a multi-package repo (e.g. a `frontend/`
# subdir) keeps its node_modules one level down, which the top-level loop misses. Link
# each immediate-subdir node_modules too. Iterate only the depth-1 subdirs (never descend
# INTO the huge top-level node_modules) so this stays fast.
for sub in "$main_worktree"/*/; do
  [[ -d "${sub}node_modules" ]] || continue
  rel="$(basename "$sub")/node_modules"
  nested_dst="$worktree_root/$rel"
  if [[ -e "$nested_dst" || -L "$nested_dst" ]]; then
    log "SKIP $rel already present in worktree"
    exclude_link "$rel"
    continue
  fi
  mkdir -p "$(dirname "$nested_dst")"
  ln -s "${sub}node_modules" "$nested_dst"
  log "LINK $rel -> ${sub}node_modules"
  linked=$((linked + 1))
  exclude_link "$rel"
done

# uv path sources (dotfiles#586 AC 1.7): `path = "../<name>"` in the worktree's
# pyproject.toml resolves beside the worktree (<main clone>/.claude/worktrees/<name>),
# where nothing sits. Link the source's first component there to the main clone's own
# sibling, only when that sibling exists and nothing is beside the worktree under the
# name yet. tomllib reads the file (python3 >= 3.11); a path not of that form resolves
# without a link and is only logged.
SOURCES_PY='
import sys
import tomllib

with open(sys.argv[1], "rb") as f:
    sources = tomllib.load(f).get("tool", {}).get("uv", {}).get("sources", {})
seen = []
for name, spec in sources.items():
    for one in spec if isinstance(spec, list) else [spec]:
        path = one.get("path") if isinstance(one, dict) else None
        if path is None:
            continue
        parts = path.replace("\\", "/").split("/")
        if len(parts) >= 2 and parts[0] == ".." and parts[1] not in ("", ".", ".."):
            if parts[1] not in seen:
                seen.append(parts[1])
                print(f"LINK\t{parts[1]}\t{name}")
        else:
            print(f"SKIP\t{path}\t{name}")
'
pyproject="$worktree_root/pyproject.toml"
if [[ ! -f "$pyproject" ]]; then
  log "SKIP path sources: no pyproject.toml in worktree"
elif ! command -v python3 >/dev/null 2>&1; then
  log "SKIP path sources: python3 not found, pyproject.toml not read"
elif ! sources="$(python3 -c "$SOURCES_PY" "$pyproject" 2>&1)"; then
  log "SKIP path sources: pyproject.toml not read: ${sources##*$'\n'}"
else
  while IFS=$'\t' read -r what first source; do
    [[ -n "$what" ]] || continue
    if [[ "$what" == "SKIP" ]]; then
      log "SKIP path source $source ($first): not a ../<name> path, resolves without a link"
      continue
    fi
    src="$(dirname "$main_worktree")/$first"
    dst="$(dirname "$worktree_root")/$first"
    if [[ -e "$dst" || -L "$dst" ]]; then
      log "SKIP path source $source: ../$first already present beside the worktree"
    elif [[ ! -e "$src" ]]; then
      log "SKIP path source $source: ../$first absent beside the main clone, nothing to link"
    else
      ln -s "$src" "$dst"
      log "LINK path source $source: ../$first -> $src"
      linked=$((linked + 1))
    fi
  done <<< "$sources"
fi

# .env (dotfiles#528 AC 5.1): provision into the worktree as a COPY, NOT a symlink —
# env files legitimately differ per worktree (a symlink would force the worktree to
# share the parent's secrets) — chmod 600. HARD GUARD: copy ONLY if `.env` is gitignored
# in the worktree, so a secrets file can never become committable. `git check-ignore`
# is the authoritative test (honours the worktree's own .gitignore + the global excludes).
env_src="$main_worktree/.env"
env_dst="$worktree_root/.env"
if [[ -e "$env_dst" || -L "$env_dst" ]]; then
  log "SKIP .env already present in worktree"
elif [[ ! -f "$env_src" ]]; then
  log "SKIP .env absent in main clone — nothing to copy"
elif ! git -C "$worktree_root" check-ignore -q .env; then
  log "SKIP .env is NOT gitignored in the worktree — refusing to copy a committable secrets file (add .env to .gitignore first)"
else
  cp "$env_src" "$env_dst"
  chmod 600 "$env_dst"
  log "COPY .env -> $env_dst (mode 600, gitignored — never a symlink)"
  linked=$((linked + 1))
fi

log "DONE linked $linked dependency dir(s)"
exit 0
