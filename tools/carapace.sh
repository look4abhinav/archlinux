#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../lib/common.sh"

require_non_root
require_commands curl install jq mktemp rm sha256sum tar uname

export PATH="$HOME/.local/bin:$PATH"

WORK_DIR=
cleanup() {
	if [[ -n ${WORK_DIR:-} ]]; then
		rm -rf -- "$WORK_DIR"
	fi
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

print_section 'Carapace'

if command -v carapace >/dev/null 2>&1; then
	print_status 'Carapace is already installed; verifying the existing installation'
else
	case "$(uname -m)" in
		x86_64) arch='amd64' ;;
		aarch64) arch='arm64' ;;
		*) die "Unsupported architecture for carapace: $(uname -m)" ;;
	esac

	WORK_DIR=$(mktemp -d)
	print_status 'Fetching latest carapace-bin release metadata'
	release_json=$(curl -fsSL 'https://api.github.com/repos/carapace-sh/carapace-bin/releases/latest') ||
		die 'Failed to query carapace-bin release metadata.'

	asset_regex="carapace-bin_[^/]+_linux_${arch}\\.tar\\.gz$"
	read -r asset_name asset_url < <(
		jq -r --arg re "$asset_regex" \
			'.assets[] | select(.name | test($re)) | "\(.name) \(.browser_download_url)"' <<<"$release_json" |
			head -n 1
	)
	checksums_url=$(
		jq -r '.assets[] | select(.name | test("checksums\\.txt$")) | .browser_download_url' <<<"$release_json" |
			head -n 1
	)
	[[ -n ${asset_name:-} && -n ${asset_url:-} && -n ${checksums_url:-} ]] ||
		die "Unable to locate carapace-bin release assets for linux_${arch}."

	print_status "Downloading $asset_name"
	curl -fsSL "$asset_url" --output "$WORK_DIR/$asset_name" ||
		die "Failed to download $asset_name."
	curl -fsSL "$checksums_url" --output "$WORK_DIR/checksums.txt" ||
		die 'Failed to download carapace checksums.'

	expected_hash=$(awk -v f="$asset_name" '$2 == f || $2 == "*" f { print $1; exit }' "$WORK_DIR/checksums.txt")
	[[ -n ${expected_hash:-} ]] || die "No checksum found for $asset_name."
	actual_hash=$(sha256sum "$WORK_DIR/$asset_name" | awk '{ print $1 }')
	[[ $actual_hash == "$expected_hash" ]] ||
		die "Checksum mismatch for $asset_name: expected $expected_hash, got $actual_hash"

	tar -xzf "$WORK_DIR/$asset_name" -C "$WORK_DIR" carapace ||
		die 'Failed to extract carapace binary.'
	mkdir -p "$HOME/.local/bin"
	install -m 0755 "$WORK_DIR/carapace" "$HOME/.local/bin/carapace" ||
		die 'Failed to install carapace into ~/.local/bin.'
	hash -r
fi

verify_command carapace --version
