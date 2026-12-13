# artix-dotfiles

Konfigurasi **Artix Linux (`dinit`, systemd-free)** + **Wayland (`labwc`)** beserta tuning daya, baterai, dan thermal untuk laptop Intel Tiger Lake (ASUS VivoBook X415EA).

## Struktur Repositori

- `dotfiles/` — Konfigurasi user-space (`labwc`, `foot`, `fuzzel`, `mako`, `wob`, `waycorner`, `pipewire`, `wireplumber`, `bottom`, `cava`, `micro`, `.bashrc`, `.bash_profile`, dan 38 skrip `~/.local/bin/`).
- `system/` — Mirror `/etc/` (TLP, `sysctl.d`, `zramen`, `elogind`, `modprobe.d`, `udev`) dan `/usr/local/bin/bt-fast-latency`.
- `packages/` — Daftar paket repo resmi (`pkglist-native.txt`), AUR (`pkglist-aur.txt`), dan service boot `dinit` (`dinit-services.txt`).
- `scripts/sync-dotfiles.sh` — Skrip sinkronisasi rutin dengan proteksi anti-secret dan penjaga file tersanitasi.
- `install.sh` — Installer idempoten berbasis terminal.

## Instalasi Cepat (Artix Linux Baru)

```bash
git clone https://github.com/yusrb2/artix-dotfiles.git ~/artix-dotfiles
cd ~/artix-dotfiles
./install.sh
```

### Opsi `install.sh`

| Flag | Fungsi |
| :--- | :--- |
| `--all` | Jalankan seluruh tahap: paket, dotfiles, sistem, verifikasi *(default)* |
| `--packages` | Instal paket native via `pacman -S --needed` (+ opsi `paru`/`yay` untuk AUR) |
| `--dotfiles` | Buat symlink ke `$HOME` dengan backup otomatis ke `~/.backup-dotfiles-<tgl>` |
| `--system` | Salin file ke `/etc/` & `/usr/local/bin/`, reload `sysctl`/`udev`, aktifkan service `dinit` |
| `--dry-run` | Simulasi seluruh langkah tanpa menulis file atau menjalankan `sudo` |
| `-y`, `--yes` | Lewati prompt konfirmasi interaktif |

## Catatan Keamanan & Kustomisasi

- **Zero Secrets**: Repository ini tidak menyimpan SSH key, token API, riwayat shell, `micro/buffers/`, `tui-rdp-hosts.tsv`, maupun binary besar (`tgpt`, `voice-core`, `voice-wake`).
- **Variabel Lingkungan Skrip Kantor**: `rdp-winpro`, `net-watch`, `text-expand`, dan `work-mode` sudah disanitasi memakai env var (`OFFICE_SERVER_IP`, `OFFICE_SUBNET_REGEX`, `RDP_HOST`, `RDP_DOMAIN`, `RDP_USER`). Anda dapat mengaturnya di `~/.bashrc` atau environment lokal sesuai jaringan Anda.
- **Sinkronisasi Rutin**:
  ```bash
  ./scripts/sync-dotfiles.sh
  ```
  Skrip ini otomatis menyegarkan daftar paket & service `dinit`, melewati 4 file tersanitasi di atas agar tidak tertimpa, memindai kebocoran secret, lalu melakukan commit & push ke `main`.
