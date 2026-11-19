#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../lib/common.sh"

require_non_root

require_commands paru systemctl sudo
require_packages sddm quickshell upower

COMPETING_DISPLAY_MANAGERS=(
	gdm.service
	lightdm.service
	xdm.service
	ly.service
	greetd.service
	lxdm.service
	nodem.service
)

for service in "${COMPETING_DISPLAY_MANAGERS[@]}"; do
	if systemctl is-enabled --quiet "$service" 2>/dev/null; then
		die "A competing display manager is already enabled: $service. Disable it with 'sudo systemctl disable --now $service' after logging out of graphical sessions, then rerun this script."
	fi
done

print_section 'Wayland and SDDM setup'

print_status 'Installing desktop extras'
if ! paru -S --needed --noconfirm waypaper wlogout bibata-cursor-theme; then
	die 'Failed to install the required AUR packages.'
fi

print_status 'Enabling SDDM and setting the graphical target as default'
if ! sudo systemctl enable sddm.service; then
	die 'Failed to enable sddm.service.'
fi
if ! sudo systemctl set-default graphical.target; then
	die 'Failed to set graphical.target as the default target.'
fi
if ! systemctl is-enabled --quiet sddm.service; then
	die 'sddm.service is not enabled after configuration.'
fi
if ! default_target=$(systemctl get-default); then
	die 'Failed to read the default systemd target.'
fi
if [[ $default_target != graphical.target ]]; then
	die "Expected graphical.target as the default target, found: $default_target"
fi

print_success 'Wayland and SDDM setup complete.'
