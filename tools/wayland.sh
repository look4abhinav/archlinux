#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../lib/common.sh"

require_non_root

require_commands paru plymouth-set-default-theme systemctl sudo
require_packages sddm quickshell upower plymouth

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
if ! paru -S --needed --noconfirm bibata-cursor-theme whitesur-icon-theme wl-screenrec mpvpaper; then
	die 'Failed to install the required AUR packages.'
fi

if command -v xdg-mime >/dev/null 2>&1; then
	print_status 'Setting Nautilus as the default file manager'
	xdg-mime default org.gnome.Nautilus.desktop inode/directory
fi

if [[ -d $HOME/Nextcloud/Wallpapers && ! -e $HOME/.local/share/wallpapers ]]; then
	print_status 'Linking ~/Nextcloud/Wallpapers to ~/.local/share/wallpapers'
	mkdir -p "$HOME/.local/share"
	ln -sfn "$HOME/Nextcloud/Wallpapers" "$HOME/.local/share/wallpapers"
fi

DOTFILES_SYSTEM_DIR="$HOME/dotfiles/system"
[[ -d $DOTFILES_SYSTEM_DIR ]] ||
	die "Missing impasto system assets at $DOTFILES_SYSTEM_DIR; run the stow tool first."

print_status 'Installing impasto SDDM, Plymouth, uinput, logind, PAM, and polkit system files'
sudo mkdir -p /usr/share/sddm/themes /etc/sddm.conf.d /var/lib/impasto/faces \
	/usr/share/plymouth/themes /etc/default/grub.d /etc/mkinitcpio.conf.d \
	/etc/modules-load.d /etc/udev/rules.d /etc/systemd/logind.conf.d \
	/etc/pam.d /usr/lib/impasto /usr/share/polkit-1/actions
sudo cp -a "$DOTFILES_SYSTEM_DIR/usr/share/sddm/themes/impasto" /usr/share/sddm/themes/
sudo cp -a "$DOTFILES_SYSTEM_DIR/etc/sddm.conf.d/10-impasto.conf" /etc/sddm.conf.d/10-impasto.conf
sudo cp -a "$DOTFILES_SYSTEM_DIR/usr/share/plymouth/themes/impasto" /usr/share/plymouth/themes/
sudo cp -a "$DOTFILES_SYSTEM_DIR/etc/default/grub.d/impasto.cfg" /etc/default/grub.d/impasto.cfg
sudo cp -a "$DOTFILES_SYSTEM_DIR/etc/mkinitcpio.conf.d/impasto.conf" /etc/mkinitcpio.conf.d/impasto.conf
sudo plymouth-set-default-theme impasto
sudo cp -a "$DOTFILES_SYSTEM_DIR/etc/pam.d/impasto-face" /etc/pam.d/impasto-face
sudo cp -a "$DOTFILES_SYSTEM_DIR/etc/modules-load.d/impasto-uinput.conf" /etc/modules-load.d/
sudo cp -a "$DOTFILES_SYSTEM_DIR/etc/udev/rules.d/70-impasto-uinput.rules" /etc/udev/rules.d/
sudo cp -a "$DOTFILES_SYSTEM_DIR/etc/systemd/logind.conf.d/10-impasto.conf" /etc/systemd/logind.conf.d/
sudo cp -a "$DOTFILES_SYSTEM_DIR/usr/lib/impasto/." /usr/lib/impasto/
sudo cp -a "$DOTFILES_SYSTEM_DIR/usr/share/polkit-1/actions/." /usr/share/polkit-1/actions/
sudo udevadm control --reload-rules
print_warning 'Run "sudo mkinitcpio -P" and regenerate your bootloader configuration to activate the Plymouth boot splash.'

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
