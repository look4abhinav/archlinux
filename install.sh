#!/usr/bin/env bash

set -Eeuo pipefail

print_status() {
	printf '[*] %s\n' "$*"
}

print_success() {
	printf '[+] %s\n' "$*"
}

print_error() {
	printf '[x] %s\n' "$*" >&2
}

die() {
	print_error "$*"
	exit 1
}

REPO_SLUG='look4abhinav/archlinux'

is_local_checkout() {
	local dir=$1
	local origin
	[[ -n $dir ]] || return 1
	[[ -f $dir/install.sh ]] || return 1
	[[ -f $dir/setup.sh ]] || return 1
	[[ -e $dir/.git ]] || return 1
	origin=$(git -C "$dir" remote get-url origin 2>/dev/null) || return 1
	origin=${origin%.git}
	[[ $origin == "https://github.com/$REPO_SLUG" || $origin == "git@github.com:$REPO_SLUG" ]]
}

((EUID != 0)) || die 'Do not run this installer as root.'
[[ -t 1 ]] || die 'An interactive terminal is required. stdout is not a TTY.'
if [[ ! -t 0 ]]; then
	[[ -r /dev/tty ]] || die 'An interactive terminal is required. stdin is not a TTY and /dev/tty is unavailable.'
	exec </dev/tty
fi
command -v pacman >/dev/null 2>&1 || die 'Required command not found: pacman'
command -v mktemp >/dev/null 2>&1 || die 'Required command not found: mktemp'
command -v rm >/dev/null 2>&1 || die 'Required command not found: rm'

print_status 'Bootstrapping Arch Linux setup'

if ! command -v git >/dev/null 2>&1; then
	command -v sudo >/dev/null 2>&1 || die 'Required command not found: sudo'
	print_status 'Installing git with a full system upgrade'
	sudo pacman -Syu --needed --noconfirm git
fi
command -v git >/dev/null 2>&1 || die 'Git installation failed.'

# BASH_SOURCE is unset when the script is piped into bash; only a real script
# file location can identify an existing checkout.
SCRIPT_DIR=
if [[ -n ${BASH_SOURCE[0]:-} ]]; then
	SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
fi

INSTALL_DIR=
cleanup() {
	if [[ -n ${INSTALL_DIR:-} ]]; then
		rm -rf -- "$INSTALL_DIR"
	fi
}
trap cleanup EXIT

if is_local_checkout "$SCRIPT_DIR"; then
	print_status "Using the existing checkout at $SCRIPT_DIR"
	print_status 'Running setup.sh'
	(
		cd -- "$SCRIPT_DIR"
		./setup.sh "$@"
	)
else
	INSTALL_DIR=$(mktemp -d -t arch-setup-XXXXXX)
	print_status "Cloning the setup repository into $INSTALL_DIR"
	git clone --depth 1 "https://github.com/$REPO_SLUG.git" "$INSTALL_DIR"
	print_status 'Running setup.sh'
	(
		cd -- "$INSTALL_DIR"
		bash setup.sh "$@"
	)
fi

print_success 'Setup completed successfully'
