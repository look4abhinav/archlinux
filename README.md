# Arch Linux Development Setup

A modular bootstrap for Arch Linux that installs a complete development environment and deploys the single-package dotfiles repository with GNU Stow.

The installer supports two profiles:

- `pc`: Hyprland, SDDM, Wayland desktop, AUR desktop tools, fonts, and the full development stack.
- `server`: Headless development tools, Docker, OpenSSH server, and the same stowed shell and editor configuration.

## Requirements

- A fresh or existing Arch Linux installation.
- An interactive terminal with both stdin and stdout attached to a TTY.
- A non-root user with working `sudo` access.
- Working internet access.
- GitHub authentication while the repositories are private.

Do not run the installer as root.

## Quick Start

The repositories are currently private. Authenticate with GitHub before cloning:

```bash
gh auth login
git clone https://github.com/look4abhinav/archlinux.git ~/archlinux
cd ~/archlinux
./setup.sh
```

A public one-liner will be documented once the repositories are public.

The first setup step asks for confirmation, performs a full system upgrade, and installs `dialog`. It then asks for a profile and confirmation before installing the selected packages.

## Profiles

### PC

The PC profile installs:

- Hyprland, UWSM, SDDM, Plymouth, Quickshell (impasto shell for bar, lockscreen, idle, launcher, notifications, OSD, clipboard, capture, and session menu), and awww.
- NetworkManager, Bluetooth, PipeWire Pulse, WirePlumber, Power Profiles Daemon, UPower, DDC/CI brightness control, and the user SSH agent.
- Ghostty, Nautilus (with nautilus-python), yazi, Zen Browser, imv, mpv, cava, satty, tesseract, and screen recording tools.
- Qt6 multimedia/theming, Papirus, WhiteSur, Breeze, Adwaita fonts, JetBrainsMono Nerd Font, Inter, and the Bibata Modern Ice cursor theme.
- Zsh (fast-syntax-highlighting, zsh-abbr, Atuin, Carapace), Git with delta, Lazygit, mise, GitHub CLI, Neovim (snacks.nvim, yazi.nvim, lualine.nvim, blink.cmp, lua_ls, bashls, marksman, ty), Herdr, Ruff, uv, and all configured formatter and linter tooling.
- Docker, Docker Compose, and the complete CLI utility set.

### Server

The server profile omits GUI packages and installs:

- Zsh, Git, GitHub CLI, OpenSSH, and the complete CLI development stack.
- Atuin, Carapace, delta, Lazygit, mise, yazi, Neovim (snacks.nvim, yazi.nvim, lualine.nvim, blink.cmp, lua_ls, bashls, marksman, ty), Herdr, Ruff, uv, and all configured formatter and linter tooling.
- Docker and Docker Compose with daemon access for the target user.
- The same single-package dotfiles tree through GNU Stow.

## Execution Order

Tool order is dependency-aware:

1. Verify `base-devel`.
2. Build Paru when needed.
3. Clone or fast-forward the dotfiles repository and run Stow.
4. Configure the Zsh login shell.
5. Verify the stowed Git configuration.
6. Smoke-test the stowed Neovim configuration.
7. Install impasto system assets and enable SDDM.
8. Enable profile-specific services and verify fonts.
9. Verify Docker.
10. Install stable Herdr when needed and verify the installation and Zsh completions.
11. Install Carapace from the latest verified GitHub release when needed and verify the remaining CLI tools (Atuin, delta, Lazygit, mise, yazi, and the rest).

A failed tool is reported with its status, the final summary lists every failure, and `setup.sh` exits nonzero if any tool failed.

## Dotfiles Deployment

`tools/stow.sh` keeps the single all-tools package requested for this setup. It:

- Verifies an existing `~/dotfiles` checkout and its expected origin.
- Uses `git pull --ff-only` and never rebases local work.
- Clones into a temporary directory before moving a new checkout into place.
- Refuses to adopt or overwrite conflicting home files automatically.
- Ignores Git metadata, `README.md`, `.env`, Python caches, and editor artifacts through the dotfiles repository's `.stow-local-ignore`; `AGENTS.md` is stowed into `$HOME`.
- Uses `stow --restow --no-folding` so removed files do not leave dangling home-directory symlinks and ignored files stay out of `$HOME`.

The ignore contract belongs to the dotfiles repository's `.stow-local-ignore` file. `tools/stow.sh` passes no ignore flags of its own, so changing what Stow skips requires updating the dotfiles repository, and this setup is coupled to that file's contents.

The tracked `.gitconfig` is deployed by Stow. `tools/git.sh` only verifies it and never creates or overwrites the file.

## Desktop Services

The PC profile enables:

- `NetworkManager.service`
- `bluetooth.service`
- `ssh-agent.socket` for the target user

The server profile enables `sshd.service`.

Stock Arch `sshd` permits password authentication. The services tool prints a warning after enabling it: install an `authorized_keys` file and consider setting `PasswordAuthentication no` before exposing the machine.

The Wayland setup sets Nautilus as the default file manager, links `~/Nextcloud/Wallpapers` to `~/.local/share/wallpapers` when present, and deploys the `impasto` SDDM, Plymouth, uinput, logind, PAM, and polkit files from `~/dotfiles/system/` after Stow has checked out the dotfiles. It sets the Plymouth theme and prints the commands to rebuild the initramfs and bootloader configuration, enables `sddm.service`, and sets `graphical.target` as the default target for the PC profile. It does not start a display manager during setup. Reboot after completing installation.

## Herdr

Both profiles install stable Herdr with the official installer when `herdr` is not already available. The installer is downloaded to a temporary file, executed with `sh`, and removed afterward. Existing installations are verified without changing their channel or forcing an update.

The installer is intentionally unpinned: it always fetches the latest stable version by design. Its byte size and sha256 checksum are printed before execution, so a future incident can be tied to the exact artifact that ran.

The verification uses `$HOME/.local/bin` on `PATH`, checks `herdr --version`, and requires nonempty output from `herdr completion zsh`.

## AUR Packages

Paru builds the following packages when they are missing:

- `paru`
- `zen-browser-bin`
- `bibata-cursor-theme`
- `whitesur-icon-theme`
- `wl-screenrec`
- `mpvpaper`

AUR PKGBUILDs and default-branch clones are mutable by design. Paru may use its own cache and build directory. The installer validates results and propagates failures.

## Docker

The installer enables and starts `docker.service`, then adds the target user to the `docker` group.

Membership in the `docker` group is effectively root-equivalent. Log out and back in, or run `newgrp docker`, before using Docker without `sudo`.

## GitHub Authentication

The stowed Git configuration uses GitHub CLI as its credential helper. Run once after installation:

```bash
gh auth login
```

## Validation

Run the repository checks without changing the system:

```bash
bash tests/validate.sh
```

Validation includes:

- Bash syntax checks for every script.
- ShellCheck when available.
- shfmt formatting checks when available.
- Stow deployment tests.
- Herdr tool tests.
- Pseudo-terminal orchestration tests covering server and PC success, tool failure, cancellation, and the non-TTY guard.

Set `NO_COLOR=1` for plain output.

## Post-Installation

1. Run `gh auth login` if GitHub access is needed.
2. Start a new login session so the Zsh shell and Docker group take effect.
3. Run `exec zsh` when only reloading the current shell.
4. Run `newgrp docker` if Docker access is needed immediately.
5. Reboot the PC profile to start SDDM.

## Repository Structure

```text
.
├── install.sh
├── setup.sh
├── lib
│   └── common.sh
├── tests
│   ├── test-herdr.sh
│   ├── test-setup.sh
│   ├── test-stow.sh
│   └── validate.sh
└── tools
    ├── base-devel.sh
    ├── stow.sh
    ├── zsh.sh
    ├── git.sh
    ├── neovim.sh
    ├── wayland.sh
    ├── services.sh
    ├── fonts.sh
    ├── uv.sh
    ├── docker.sh
    ├── herdr.sh
    └── ...
```

## Customization

- Add or remove pacman packages in `PC_PACKAGES` or `SERVER_PACKAGES` in `setup.sh`.
- Add or reorder tools in `PC_TOOLS` or `SERVER_TOOLS` and register them in `KNOWN_TOOLS`.
- Keep tool names lowercase and restricted to letters, numbers, and hyphens.
- Source `lib/common.sh` in new tool scripts and reuse its output and validation helpers.
- Run `bash tests/validate.sh` before committing.
