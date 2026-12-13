# artix-dotfiles

System and user configuration repository for **Artix Linux (`dinit`, systemd-free)** running the **`labwc`** Wayland compositor, including power/thermal tuning and `~/.local/bin` utility scripts.

## Repository Structure

```text
artix-dotfiles/
├── dotfiles/    # User configs (.bashrc, .bash_profile, ~/.config/*, ~/.local/bin/*)
├── system/      # Mirror of /etc/ (TLP, sysctl.d, zramen, elogind, modprobe.d, udev) and /usr/local/bin/
├── packages/    # Official package list (pkglist-native.txt), AUR list (pkglist-aur.txt), and dinit boot services
├── scripts/     # Repository maintenance scripts (sync-dotfiles.sh)
└── install.sh   # Idempotent terminal installer
```

## Quick Installation

```bash
git clone https://github.com/yusrb2/artix-dotfiles.git ~/artix-dotfiles
cd ~/artix-dotfiles
./install.sh
```

`install.sh` backs up any existing conflicting files to `~/.backup-dotfiles-<timestamp>` before creating symlinks, prompts for confirmation before running `sudo`, validates script syntax, and enables `dinit` services.

### Installer Flags

| Flag | Description |
| :--- | :--- |
| `--all` | Run all stages: packages, dotfiles, system config, and verification (default) |
| `--packages` | Install native packages via `pacman -S --needed` and prompt/instruct for AUR packages |
| `--dotfiles` | Symlink `dotfiles/` into `$HOME` with automatic backup and executable permissions |
| `--system` | Install `system/` files into `/etc/` and `/usr/local/bin/`, reload `sysctl`/`udev`, and enable `dinit` services |
| `--dry-run` | Print planned actions without modifying files or invoking `sudo` |
| `-y`, `--yes` | Skip interactive `sudo` confirmation prompts |
| `-h`, `--help` | Show usage information |

## Routine Synchronization

To pull updated local configs, refresh package and `dinit` service lists, scan for accidental secrets, commit, and push to `main`:

```bash
./scripts/sync-dotfiles.sh
```

Available flags: `--no-commit`, `--no-push`, `--dry-run`.

### Sanitized Scripts & Exclusions

- **Sanitized Environment Variables**: `rdp-winpro`, `net-watch`, `text-expand`, and `work-mode` are sanitized in this repository using environment variables (`OFFICE_SERVER_IP`, `OFFICE_SUBNET_REGEX`, `RDP_HOST`, `RDP_DOMAIN`, `RDP_USER`). Set these locally in `~/.bashrc` or your environment as needed. `sync-dotfiles.sh` explicitly skips overwriting these four files so local values are never pushed.
- **Excluded Data**: SSH/GPG keys, credentials, shell history, `micro/buffers/`, `tui-rdp-hosts.tsv`, browser/IDE profiles, and compiled binaries (`tgpt`, `voice-core`, `voice-wake`) are excluded via allowlists and `.gitignore`.

## Requirements & Hardware Notes

- **OS & Init**: Artix Linux with **`dinit`** and **`elogind`** (no `systemd`). Service management relies strictly on `dinitctl`.
- **Target Hardware (`/etc/` defaults)**: Tuned for an **Intel Tiger Lake** laptop (**ASUS VivoBook X415EA**):
  - `system/etc/tlp.d/01-intel-ultra.conf`: Configures `intel_pstate` (`powersave` governor with EPP `balance_performance` on AC / `balance_power` on battery), `MEM_SLEEP_ON_BAT=deep`, `STOP_CHARGE_THRESH_BAT0=80` (ASUS battery threshold), and USB autosuspend exclusions for audio, Bluetooth, and wireless HID receivers.
  - `packages/dinit-services.txt` & `system/etc/dinit.d/config/zramen.conf`: Enables `thermald`, `tlp`, and `zramen` (`zstd` at 75% RAM).
  - Review or omit `--system` if deploying on non-Intel or non-ASUS hardware.
