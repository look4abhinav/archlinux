#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../lib/common.sh"

require_commands git stow mktemp mkdir rm

TEST_HOME=$(mktemp -d)
cleanup() {
	rm -rf -- "$TEST_HOME"
}
trap cleanup EXIT

DOTFILES="$TEST_HOME/dotfiles"
mkdir -p "$DOTFILES/.config/hypr"
git -C "$DOTFILES" init -q
git -C "$DOTFILES" remote add origin https://github.com/look4abhinav/dotfiles.git
printf 'linked\n' >"$DOTFILES/.config/hypr/hyprland.lua"
printf 'secret\n' >"$DOTFILES/.config/hypr/.env"
printf 'example\n' >"$DOTFILES/.config/hypr/.env.example"
printf 'agent\n' >"$DOTFILES/AGENTS.md"
printf 'readme\n' >"$DOTFILES/README.md"
printf '%s\n' '\.env$' '\.env\..*$' 'AGENTS\.md$' 'README\.md$' >"$DOTFILES/.stow-local-ignore"

print_section 'Stow deployment'
if ! output=$(HOME="$TEST_HOME" NO_COLOR=1 bash "$REPO_DIR/tools/stow.sh" 2>&1); then
	printf '%s\n' "$output" >&2
	die 'Stow deployment failed'
fi

[[ -L "$TEST_HOME/.config/hypr/hyprland.lua" ]] || die 'Tracked Hyprland file was not linked'
[[ ! -e "$TEST_HOME/.config/hypr/.env" ]] || die '.env was incorrectly deployed'
[[ ! -e "$TEST_HOME/.config/hypr/.env.example" ]] || die '.env.example was incorrectly deployed'
[[ ! -e "$TEST_HOME/AGENTS.md" ]] || die 'AGENTS.md was incorrectly deployed'
[[ ! -e "$TEST_HOME/README.md" ]] || die 'README.md was incorrectly deployed'

print_success 'Stow deployment test passed.'
