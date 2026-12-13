#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DOTFILES_DIR="${REPO_DIR}/dotfiles"
SYSTEM_DIR="${REPO_DIR}/system"
PACKAGES_DIR="${REPO_DIR}/packages"

DO_COMMIT=1
DO_PUSH=1
DRY_RUN=0

# 4 skrip kantor yang disanitasi di repo agar TIDAK pernah tertimpa versi asli ~/.local/bin/
PROTECTED_SANITIZED_BINS=(
  "rdp-winpro"
  "net-watch"
  "text-expand"
  "work-mode"
)

usage() {
  cat <<'EOF'
Sinkronisasi Artix Dotfiles + Daftar Paket + Config Sistem (Aman & Anti-Secret)

Penggunaan:
  ./scripts/sync-dotfiles.sh [OPSI]

Opsi:
  --no-commit   Hanya update file & cek secret, tanpa git commit/push
  --no-push     Update & commit lokal saja, tanpa git push
  --dry-run     Tampilkan ringkasan perubahan tanpa menulis/commit
  -h, --help    Tampilkan bantuan
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-commit) DO_COMMIT=0; DO_PUSH=0; shift ;;
    --no-push)   DO_PUSH=0; shift ;;
    --dry-run)   DRY_RUN=1; shift ;;
    -h|--help)   usage; exit 0 ;;
    *)
      printf 'Opsi tidak dikenal: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

is_protected_bin() {
  local name="$1"
  local p
  for p in "${PROTECTED_SANITIZED_BINS[@]}"; do
    [[ "${name}" == "${p}" ]] && return 0
  done
  return 1
}

copy_file_safe() {
  local src="$1"
  local dst="$2"
  [[ -e "${src}" ]] || return 0
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    printf '[DRY-RUN] cp -a %s -> %s\n' "${src}" "${dst}"
    return 0
  fi
  mkdir -p "$(dirname "${dst}")"
  cp -aL "${src}" "${dst}"
}

copy_dir_clean() {
  local src="$1"
  local dst="$2"
  [[ -d "${src}" ]] || return 0
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    printf '[DRY-RUN] sync dir %s -> %s\n' "${src}" "${dst}"
    return 0
  fi
  rm -rf "${dst}"
  mkdir -p "${dst}"
  tar -C "${src}" --dereference --exclude='_backup*' -cf - . | tar -C "${dst}" -xf -
}

printf '[1/5] Menyegarkan daftar paket & service dinit...\n'
if [[ "${DRY_RUN}" -eq 0 ]]; then
  mkdir -p "${PACKAGES_DIR}"
  pacman -Qqen | sort > "${PACKAGES_DIR}/pkglist-native.txt"
  pacman -Qqem | sort > "${PACKAGES_DIR}/pkglist-aur.txt"
  ls -1 /etc/dinit.d/boot.d/ | grep -v '^\.KEEP$' | sort > "${PACKAGES_DIR}/dinit-services.txt"
else
  printf '[DRY-RUN] Refresh pkglist-native.txt, pkglist-aur.txt, dinit-services.txt\n'
fi

printf '[2/5] Menyalin dotfiles user-space (allowlist)...\n'
copy_file_safe "${HOME}/.bashrc" "${DOTFILES_DIR}/.bashrc"
copy_file_safe "${HOME}/.bash_profile" "${DOTFILES_DIR}/.bash_profile"

for d in labwc foot fuzzel mako wob waycorner pipewire wireplumber bottom cava gtk-3.0; do
  copy_dir_clean "${HOME}/.config/${d}" "${DOTFILES_DIR}/.config/${d}"
done

copy_file_safe "${HOME}/.config/libinput-gestures.conf" "${DOTFILES_DIR}/.config/libinput-gestures.conf"
copy_file_safe "${HOME}/.config/mimeapps.list" "${DOTFILES_DIR}/.config/mimeapps.list"

# micro tanpa buffers/
copy_file_safe "${HOME}/.config/micro/settings.json" "${DOTFILES_DIR}/.config/micro/settings.json"
copy_file_safe "${HOME}/.config/micro/bindings.json" "${DOTFILES_DIR}/.config/micro/bindings.json"
copy_dir_clean "${HOME}/.config/micro/colorschemes" "${DOTFILES_DIR}/.config/micro/colorschemes"

# ~/.local/bin: hanya skrip teks & lewati 4 file kantor yang ter-sanitasi
if [[ -d "${HOME}/.local/bin" ]]; then
  for f in "${HOME}/.local/bin/"*; do
    [[ -f "${f}" ]] || continue
    base="$(basename "${f}")"
    if is_protected_bin "${base}"; then
      printf '[SKIP] Menjaga versi tersanitasi di repo: dotfiles/.local/bin/%s\n' "${base}"
      continue
    fi
    mime="$(file -b --mime-type "${f}")"
    case "${mime}" in
      text/*)
        copy_file_safe "${f}" "${DOTFILES_DIR}/.local/bin/${base}"
        [[ "${DRY_RUN}" -eq 0 ]] && chmod +x "${DOTFILES_DIR}/.local/bin/${base}"
        ;;
    esac
  done
fi

printf '[3/5] Menyalin konfigurasi /etc/ & /usr/local/bin/bt-fast-latency...\n'
SYS_FILES=(
  "/etc/tlp.d/01-intel-ultra.conf"
  "/etc/sysctl.d/99-snappy-battery.conf"
  "/etc/sysctl.d/99-network-tuning.conf"
  "/etc/sysctl.d/99-security.conf"
  "/etc/dinit.d/config/zramen.conf"
  "/etc/elogind/logind.conf.d/20-power.conf"
  "/etc/modprobe.d/alsa-base.conf"
  "/etc/modprobe.d/intel-bt-fix.conf"
  "/etc/udev/rules.d/50-intel-bt-power.rules"
  "/etc/udev/rules.d/99-bt-lowlatency.rules"
  "/usr/local/bin/bt-fast-latency"
)
for sf in "${SYS_FILES[@]}"; do
  copy_file_safe "${sf}" "${SYSTEM_DIR}${sf}"
done
[[ "${DRY_RUN}" -eq 0 && -f "${SYSTEM_DIR}/usr/local/bin/bt-fast-latency" ]] && chmod +x "${SYSTEM_DIR}/usr/local/bin/bt-fast-latency"

printf '[4/5] Menjalankan pre-commit secret & office-leak scanner...\n'
if grep -rnIE --binary-files=without-match --exclude-dir='.git' \
  -e '(192\.168\.40|MJSAD|\bMJS\b|\badmit\b|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]+|sk-[A-Za-z0-9]{16,}|AKIA[0-9A-Z]{16}|BEGIN (RSA|OPENSSH|EC|PGP) PRIVATE KEY)' \
  "${REPO_DIR}/dotfiles" "${REPO_DIR}/system" "${REPO_DIR}/packages" >/dev/null 2>&1; then
  printf '[ERROR] Terdeteksi potensi secret atau data internal kantor! Commit dibatalkan.\n' >&2
  grep -rnIE --binary-files=without-match --exclude-dir='.git' \
    -e '(192\.168\.40|MJSAD|\bMJS\b|\badmit\b|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]+|sk-[A-Za-z0-9]{16,}|AKIA[0-9A-Z]{16}|BEGIN (RSA|OPENSSH|EC|PGP) PRIVATE KEY)' \
    "${REPO_DIR}/dotfiles" "${REPO_DIR}/system" "${REPO_DIR}/packages" | cut -d: -f1-2 >&2
  exit 1
fi
printf '[OK] Tidak ada secret atau kebocoran data kantor.\n'

[[ "${DRY_RUN}" -eq 1 || "${DO_COMMIT}" -eq 0 ]] && exit 0

printf '[5/5] Git commit & push...\n'
cd "${REPO_DIR}"
if [[ -n "$(git status --porcelain)" ]]; then
  git add -A
  git commit -m "sync: $(date +'%Y-%m-%d %H:%M:%S')"
  if [[ "${DO_PUSH}" -eq 1 ]]; then
    git push origin main
  fi
else
  printf '[OK] Tidak ada perubahan baru untuk di-commit.\n'
fi
