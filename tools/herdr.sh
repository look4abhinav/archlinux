#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../lib/common.sh"

require_non_root
require_commands curl mktemp rm sh sha256sum

export PATH="$HOME/.local/bin:$PATH"

INSTALLER=
cleanup() {
	if [[ -n ${INSTALLER:-} ]]; then
		rm -f -- "$INSTALLER"
	fi
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

print_section 'Herdr'

if command -v herdr >/dev/null 2>&1; then
	print_status 'Herdr is already installed; verifying the existing installation'
else
	INSTALLER=$(mktemp)
	print_status 'Downloading the stable Herdr installer'
	if ! curl -fsSL https://herdr.dev/install.sh --output "$INSTALLER"; then
		die 'Failed to download the Herdr installer.'
	fi
	actual_sha256=$(sha256sum "$INSTALLER") || die 'Unable to checksum the Herdr installer.'
	actual_sha256=${actual_sha256%% *}
	expected_sha256=${HERDR_INSTALLER_SHA256:-}
	if [[ -z $expected_sha256 ]]; then
		die "Refusing to execute unverified remote installer (sha256: $actual_sha256). Inspect it and rerun with HERDR_INSTALLER_SHA256=$actual_sha256."
	fi
	if [[ $actual_sha256 != "$expected_sha256" ]]; then
		die "Herdr installer sha256 mismatch: expected $expected_sha256, got $actual_sha256."
	fi
	if ! sh "$INSTALLER"; then
		die 'Herdr installation failed.'
	fi
	hash -r
fi

verify_command herdr --version
if ! completion=$(herdr completion zsh); then
	die 'Failed to generate Herdr Zsh completions.'
fi
[[ -n $completion ]] || die 'Herdr Zsh completion output is empty.'
print_success 'Herdr Zsh completions verified.'
