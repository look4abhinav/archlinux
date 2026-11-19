#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../lib/common.sh"

require_non_root
require_commands curl mktemp rm sh stat sha256sum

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
	# The installer is intentionally unpinned (latest by design); logging the
	# size and checksum keeps an audit trail of the exact artifact that ran.
	if ! installer_size=$(stat -c %s "$INSTALLER"); then
		die 'Unable to determine the Herdr installer size.'
	fi
	if ! installer_sha256=$(sha256sum "$INSTALLER"); then
		die 'Unable to checksum the Herdr installer.'
	fi
	print_status "Herdr installer size: $installer_size bytes"
	print_status "Herdr installer sha256: ${installer_sha256%% *}"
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
