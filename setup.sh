#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/common.sh"

TOOLS_DIR="$SCRIPT_DIR/tools"

require_non_root
require_tty
require_command pacman
require_command sudo

SECONDS=0

validate_unique() {
	local label=$1
	shift
	local item
	local -A seen=()

	for item in "$@"; do
		if [[ -n ${seen[$item]:-} ]]; then
			die "$label contains duplicate entry: $item"
		fi
		seen["$item"]=1
	done
}

validate_tools() {
	local label=$1
	shift
	local tool

	for tool in "$@"; do
		[[ $tool =~ ^[a-z0-9][a-z0-9-]*$ ]] ||
			die "$label contains invalid tool name: $tool"
		[[ -n ${KNOWN_TOOL_LOOKUP[$tool]:-} ]] ||
			die "$label contains unknown tool: $tool"
		[[ -f "$TOOLS_DIR/$tool.sh" ]] ||
			die "Tool script not found: $tool"
	done
}

BASE_PACKAGES=(
	atuin
	base-devel
	bash-language-server
	bat
	btop
	curl
	docker
	docker-compose
	eza
	fd
	fzf
	github-cli
	git
	git-delta
	jq
	lazygit
	less
	lua-language-server
	marksman
	mise
	neovim
	openssh
	python
	ripgrep
	ruff
	shfmt
	shellcheck
	stow
	stylua
	taplo-cli
	tree-sitter-cli
	ty
	uv
	yamlfmt
	yazi
	zoxide
	zsh
)

DESKTOP_PACKAGES=(
	awww
	bluez
	bluez-utils
	brightnessctl
	cage
	ddcutil
	ffmpegthumbnailer
	fontconfig
	ghostty
	greetd
	grim
	gvfs
	hyprland
	hyprpicker
	hyprsunset
	imagemagick
	imv
	inter-font
	kanshi
	libnotify
	mpv
	nautilus
	nautilus-python
	networkmanager
	noto-fonts-emoji
	papirus-icon-theme
	pipewire-pulse
	playerctl
	power-profiles-daemon
	qt6ct
	qt6-multimedia
	qt6-multimedia-ffmpeg
	qt6-wayland
	quickshell
	satty
	tesseract
	tesseract-data-eng
	ttf-jetbrains-mono-nerd
	upower
	wl-clipboard
	wireplumber
	wtype
	xdg-desktop-portal-hyprland
	xdg-utils
)

BASE_TOOLS=(
	base-devel
	stow
	zsh
	git
	neovim
	services
	uv
	docker
	herdr
	carapace
)

DESKTOP_TOOLS=(
	base-devel
	paru
	stow
	zsh
	git
	neovim
	wayland
	services
	fonts
	uv
	docker
	herdr
	zen-browser
	carapace
)

KNOWN_TOOLS=(
	base-devel
	paru
	stow
	zsh
	git
	neovim
	wayland
	services
	fonts
	uv
	docker
	herdr
	zen-browser
	carapace
)

VERIFY_CMDS=(
	atuin
	bat
	btop
	delta
	eza
	fd
	fzf
	lazygit
	mise
	rg
	tree-sitter
	ya
	yazi
	zoxide
)

declare -A KNOWN_TOOL_LOOKUP=()
for tool in "${KNOWN_TOOLS[@]}"; do
	KNOWN_TOOL_LOOKUP["$tool"]=1
done

validate_unique 'BASE_PACKAGES' "${BASE_PACKAGES[@]}"
validate_unique 'DESKTOP_PACKAGES' "${DESKTOP_PACKAGES[@]}"
validate_unique 'BASE_TOOLS' "${BASE_TOOLS[@]}"
validate_unique 'DESKTOP_TOOLS' "${DESKTOP_TOOLS[@]}"
validate_unique 'KNOWN_TOOLS' "${KNOWN_TOOLS[@]}"
validate_tools 'BASE_TOOLS' "${BASE_TOOLS[@]}"
validate_tools 'DESKTOP_TOOLS' "${DESKTOP_TOOLS[@]}"

print_section 'System bootstrap'
print_warning 'This installer performs a full system upgrade before the profile prompt.'
confirm_prompt() {
	local prompt=$1
	local answer
	read -r -p "$prompt [y/N] " answer || die 'Setup cancelled by user.'
	[[ ${answer:-} == [yY] || ${answer:-} == [yY][eE][sS] ]] ||
		die 'Setup cancelled by user.'
}
confirm_prompt 'Proceed with the full system upgrade?'
print_status 'Refreshing the system'
sudo pacman -Syu --needed --noconfirm
print_success 'System bootstrap completed'

print_section 'Profile selection'
if [[ -z ${SETUP_PROFILE:-} ]]; then
	printf '  1) pc     - Full desktop (Hyprland, Quickshell, greetd, dev tools)\n'
	printf '  2) server - Headless (terminal and dev tools)\n'
	read -r -p 'Select profile [1/2]: ' choice || die 'Setup cancelled by user.'
	case "${choice:-}" in
		1 | pc) PROFILE='pc' ;;
		2 | server) PROFILE='server' ;;
		*) die 'Setup cancelled by user.' ;;
	esac
else
	PROFILE="$SETUP_PROFILE"
fi

case "$PROFILE" in
	pc)
		SELECTED_PACKAGES=("${BASE_PACKAGES[@]}" "${DESKTOP_PACKAGES[@]}")
		SELECTED_TOOLS=("${DESKTOP_TOOLS[@]}")
		PROFILE_LABEL='PC (full desktop)'
		;;
	server)
		SELECTED_PACKAGES=("${BASE_PACKAGES[@]}")
		SELECTED_TOOLS=("${BASE_TOOLS[@]}")
		PROFILE_LABEL='Server (headless)'
		;;
	*)
		die 'Invalid profile selection.'
		;;
esac

export SETUP_PROFILE="$PROFILE"

print_section 'Confirmation'
print_status "Profile: $PROFILE_LABEL"
confirm_prompt "Install ${#SELECTED_PACKAGES[@]} pacman packages and run ${#SELECTED_TOOLS[@]} tool scripts?"

print_section 'Package installation'
print_status "Installing ${#SELECTED_PACKAGES[@]} packages with pacman"
sudo pacman -S --needed --noconfirm "${SELECTED_PACKAGES[@]}"
print_success 'Selected pacman packages installed'

print_section 'Tool configuration'
FAILED_TOOLS=()
for tool in "${SELECTED_TOOLS[@]}"; do
	print_section "$tool"
	if bash "$TOOLS_DIR/$tool.sh"; then
		print_success "$tool completed"
	else
		tool_status=$?
		print_error "$tool failed with status $tool_status"
		FAILED_TOOLS+=("$tool")
	fi
done

print_section 'CLI verification'
for cmd in "${VERIFY_CMDS[@]}"; do
	if ! verify_command "$cmd" --version; then
		print_error "Verification failed: $cmd"
		FAILED_TOOLS+=("verify:$cmd")
	fi
done

print_section 'Setup summary'
total_tools=${#SELECTED_TOOLS[@]}
failed_count=${#FAILED_TOOLS[@]}
successful_count=$((total_tools - failed_count))
if ((successful_count < 0)); then
	successful_count=0
fi
print_status "Tools completed: $successful_count/$total_tools"
if ((failed_count > 0)); then
	print_error "Setup failed: $failed_count tool script(s) failed."
	print_error "Failed: ${FAILED_TOOLS[*]}"
	exit 1
fi

elapsed=$SECONDS
print_success "Setup completed in $((elapsed / 60))m $((elapsed % 60))s"
