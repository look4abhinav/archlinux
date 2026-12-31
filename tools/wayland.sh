#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../lib/common.sh"

require_non_root

require_commands paru systemctl sudo install
require_packages greetd cage quickshell upower

COMPETING_DISPLAY_MANAGERS=(
	gdm.service
	lightdm.service
	sddm.service
	xdm.service
	ly.service
	lxdm.service
	nodm.service
)

for service in "${COMPETING_DISPLAY_MANAGERS[@]}"; do
	if systemctl is-enabled --quiet "$service" 2>/dev/null; then
		die "A competing display manager is already enabled: $service. Disable it with 'sudo systemctl disable --now $service' after logging out of graphical sessions, then rerun this script."
	fi
done

print_section 'Wayland, greetd, and GRUB setup'

print_status 'Installing cursor theme from AUR'
if ! paru -S --needed --noconfirm bibata-cursor-theme; then
	die 'Failed to install bibata-cursor-theme.'
fi

if command -v xdg-mime >/dev/null 2>&1; then
	print_status 'Setting Nautilus as the default file manager'
	xdg-mime default org.gnome.Nautilus.desktop inode/directory
fi

DOTFILES_SYSTEM_DIR="$HOME/dotfiles/system"
[[ -d $DOTFILES_SYSTEM_DIR ]] ||
	die "Missing system assets at $DOTFILES_SYSTEM_DIR; run the stow tool first."

print_status 'Installing gunmetal GRUB theme and greetd greeter'
sudo install -d -o root -g root -m 0755 \
	/etc/default/grub.d \
	/usr/share/grub/themes/gunmetal \
	/etc/greetd/quickshell \
	/etc/polkit-1/rules.d \
	/usr/local/bin

for asset in "$DOTFILES_SYSTEM_DIR/usr/share/grub/themes/gunmetal/"*; do
	sudo install -o root -g root -m 0644 "$asset" /usr/share/grub/themes/gunmetal/
done
sudo install -o root -g root -m 0644 \
	"$DOTFILES_SYSTEM_DIR/etc/default/grub.d/gunmetal.cfg" /etc/default/grub.d/gunmetal.cfg
sudo install -o root -g root -m 0644 \
	"$DOTFILES_SYSTEM_DIR/etc/greetd/config.toml" /etc/greetd/config.toml
sudo install -o root -g root -m 0644 \
	"$DOTFILES_SYSTEM_DIR/etc/greetd/quickshell/shell.qml" /etc/greetd/quickshell/shell.qml
sudo install -o root -g root -m 0644 \
	"$DOTFILES_SYSTEM_DIR/etc/polkit-1/rules.d/50-power-profiles.rules" /etc/polkit-1/rules.d/50-power-profiles.rules
sudo install -o root -g root -m 0755 \
	"$DOTFILES_SYSTEM_DIR/usr/local/bin/launch-greeter" /usr/local/bin/launch-greeter

print_warning 'Run "sudo grub-mkconfig -o /boot/grub/grub.cfg" to activate the gunmetal GRUB theme.'

print_status 'Enabling greetd and setting graphical.target as default'
sudo systemctl enable greetd.service || die 'Failed to enable greetd.service.'
sudo systemctl set-default graphical.target || die 'Failed to set graphical.target as default.'
systemctl is-enabled --quiet greetd.service || die 'greetd.service is not enabled after configuration.'
default_target=$(systemctl get-default) || die 'Failed to read the default systemd target.'
[[ $default_target == graphical.target ]] ||
	die "Expected graphical.target as the default target, found: $default_target"

print_success 'Wayland and greetd setup complete.'
