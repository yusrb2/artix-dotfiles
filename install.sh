#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_DIR="${REPO_DIR}/dotfiles"
SYSTEM_DIR="${REPO_DIR}/system"
PACKAGES_DIR="${REPO_DIR}/packages"
BACKUP_DIR="${HOME}/.backup-dotfiles-$(date +%Y%m%d-%H%M%S)"
BACKUP_CREATED=0

DO_PACKAGES=0
DO_DOTFILES=0
DO_SYSTEM=0
DRY_RUN=0
ASSUME_YES=0
EXPLICIT_MODE=0

usage() {
  cat <<'EOF'
Artix Linux (dinit) + labwc Dotfiles Installer

Penggunaan:
  ./install.sh [OPSI]

Opsi:
  --all         Jalankan semua tahap: packages, dotfiles, system, verify (default)
  --packages    Instal paket native (pacman) dan tampilkan/tawarkan paket AUR
  --dotfiles    Deploy symlink dotfiles ke $HOME (dengan backup otomatis)
  --system      Salin konfigurasi /etc/ & /usr/local/bin/ lalu aktifkan service dinit
  --dry-run     Simulasi semua langkah tanpa mengubah file atau menjalankan sudo
  -y, --yes     Lewati prompt konfirmasi interaktif sebelum sudo
  -h, --help    Tampilkan bantuan ini
EOF
}

log_info() { printf '[INFO] %s\n' "$*"; }
log_warn() { printf '[WARN] %s\n' "$*" >&2; }
log_dry()  { printf '[DRY-RUN] %s\n' "$*"; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --all)
      DO_PACKAGES=1
      DO_DOTFILES=1
      DO_SYSTEM=1
      EXPLICIT_MODE=1
      shift
      ;;
    --packages)
      DO_PACKAGES=1
      EXPLICIT_MODE=1
      shift
      ;;
    --dotfiles)
      DO_DOTFILES=1
      EXPLICIT_MODE=1
      shift
      ;;
    --system)
      DO_SYSTEM=1
      EXPLICIT_MODE=1
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -y|--yes)
      ASSUME_YES=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Opsi tidak dikenal: %s\n\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "${EXPLICIT_MODE}" -eq 0 ]]; then
  DO_PACKAGES=1
  DO_DOTFILES=1
  DO_SYSTEM=1
fi

confirm_sudo() {
  local purpose="$1"
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log_dry "Meminta konfirmasi sudo untuk: ${purpose}"
    return 0
  fi
  if [[ "${EUID}" -eq 0 || "${ASSUME_YES}" -eq 1 ]]; then
    return 0
  fi
  printf '\n[KONFIRMASI] Tahap "%s" memerlukan akses sudo.\n' "${purpose}"
  read -r -p "Lanjutkan? [y/N]: " ans
  case "${ans}" in
    [yY]|[yY][eE][sS]) return 0 ;;
    *)
      log_warn "Tahap '${purpose}' dibatalkan oleh pengguna."
      return 1
      ;;
  esac
}

run_cmd() {
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log_dry "$*"
  else
    "$@"
  fi
}

backup_target() {
  local dst="$1"
  local rel="$2"
  local bpath="${BACKUP_DIR}/${rel}"
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log_dry "Backup ${dst} -> ${bpath}"
    return 0
  fi
  if [[ "${BACKUP_CREATED}" -eq 0 ]]; then
    mkdir -p "${BACKUP_DIR}"
    BACKUP_CREATED=1
    log_info "Folder backup dibuat: ${BACKUP_DIR}"
  fi
  mkdir -p "$(dirname "${bpath}")"
  mv "${dst}" "${bpath}"
}

install_packages() {
  log_info "=== Tahap 1: Instalasi Paket ==="
  local native_file="${PACKAGES_DIR}/pkglist-native.txt"
  local aur_file="${PACKAGES_DIR}/pkglist-aur.txt"

  if ! command -v pacman >/dev/null 2>&1; then
    log_warn "pacman tidak ditemukan; melewati instalasi paket."
    return 0
  fi

  if [[ -f "${native_file}" ]]; then
    mapfile -t native_pkgs < <(grep -vE '^\s*(#|$)' "${native_file}")
    if [[ "${#native_pkgs[@]}" -gt 0 ]]; then
      if confirm_sudo "Instal ${#native_pkgs[@]} paket native via pacman"; then
        run_cmd sudo pacman -S --needed --noconfirm "${native_pkgs[@]}"
      fi
    fi
  else
    log_warn "File ${native_file} tidak ditemukan."
  fi

  if [[ -f "${aur_file}" ]]; then
    mapfile -t aur_pkgs < <(grep -vE '^\s*(#|$)' "${aur_file}")
    if [[ "${#aur_pkgs[@]}" -gt 0 ]]; then
      local helper=""
      if command -v paru >/dev/null 2>&1; then
        helper="paru"
      elif command -v yay >/dev/null 2>&1; then
        helper="yay"
      fi

      if [[ -n "${helper}" ]]; then
        if [[ "${DRY_RUN}" -eq 1 ]]; then
          log_dry "${helper} -S --needed ${aur_pkgs[*]}"
        elif [[ "${ASSUME_YES}" -eq 1 ]]; then
          "${helper}" -S --needed --noconfirm "${aur_pkgs[@]}"
        else
          printf '\nDitemukan %d paket AUR dan helper "%s".\n' "${#aur_pkgs[@]}" "${helper}"
          read -r -p "Instal paket AUR sekarang via ${helper}? [y/N]: " ans_aur
          if [[ "${ans_aur}" =~ ^[yY]([eE][sS])?$ ]]; then
            "${helper}" -S --needed "${aur_pkgs[@]}"
          else
            log_info "Dilewati. Jalankan manual nanti: ${helper} -S --needed - < ${aur_file}"
          fi
        fi
      else
        log_info "Helper AUR (paru/yay) belum terpasang. Setelah memasangnya, jalankan:"
        printf '  paru -S --needed - < "%s"\n' "${aur_file}"
      fi
    fi
  fi
}

deploy_dotfiles() {
  log_info "=== Tahap 2: Deploy Dotfiles ke ${HOME} ==="
  if [[ ! -d "${DOTFILES_DIR}" ]]; then
    log_warn "Direktori ${DOTFILES_DIR} tidak ditemukan."
    return 1
  fi

  if [[ "${HOME}" != "/home/yusrTix" ]]; then
    log_warn "HOME saat ini (${HOME}) berbeda dari /home/yusrTix. Periksa referensi /home/yusrTix di labwc/rc.xml & ~/.local/bin/."
  fi

  local linked=0
  local skipped=0
  local backed_up=0

  while IFS= read -r -d '' src; do
    local rel="${src#${DOTFILES_DIR}/}"
    local dst="${HOME}/${rel}"
    local dst_dir
    dst_dir="$(dirname "${dst}")"

    if [[ -L "${dst}" ]] && [[ "$(readlink -f "${dst}")" == "$(readlink -f "${src}")" ]]; then
      skipped=$((skipped + 1))
      continue
    fi

    if [[ -e "${dst}" || -L "${dst}" ]]; then
      backup_target "${dst}" "${rel}"
      backed_up=$((backed_up + 1))
    fi

    run_cmd mkdir -p "${dst_dir}"
    run_cmd ln -sfn "${src}" "${dst}"
    linked=$((linked + 1))
  done < <(find "${DOTFILES_DIR}" -type f -print0 | sort -z)

  # Pastikan izin eksekusi pada skrip ~/.local/bin & labwc autostart/shutdown
  if [[ -d "${DOTFILES_DIR}/.local/bin" ]]; then
    for binf in "${DOTFILES_DIR}/.local/bin/"*; do
      [[ -f "${binf}" ]] && run_cmd chmod +x "${binf}"
    done
  fi
  for lfile in "${DOTFILES_DIR}/.config/labwc/autostart" "${DOTFILES_DIR}/.config/labwc/shutdown"; do
    [[ -f "${lfile}" ]] && run_cmd chmod +x "${lfile}"
  done

  log_info "Dotfiles selesai: ${linked} symlink baru, ${skipped} sudah sesuai, ${backed_up} di-backup."
}

deploy_system() {
  log_info "=== Tahap 3: Konfigurasi Sistem (/etc/ & dinit) ==="
  if [[ ! -d "${SYSTEM_DIR}" ]]; then
    log_warn "Direktori ${SYSTEM_DIR} tidak ditemukan."
    return 1
  fi

  confirm_sudo "Salin konfigurasi sistem ke /etc/ & aktifkan service dinit" || return 0

  if [[ -d "${SYSTEM_DIR}/etc" ]]; then
    while IFS= read -r -d '' src; do
      local rel="${src#${SYSTEM_DIR}/etc/}"
      local dst="/etc/${rel}"
      if [[ "${DRY_RUN}" -eq 0 && -f "${dst}" ]] && ! cmp -s "${src}" "${dst}"; then
        local sys_bak="${BACKUP_DIR}/etc/${rel}"
        mkdir -p "$(dirname "${sys_bak}")"
        cp -a "${dst}" "${sys_bak}"
      fi
      run_cmd sudo install -Dm644 "${src}" "${dst}"
    done < <(find "${SYSTEM_DIR}/etc" -type f -print0 | sort -z)
  fi

  if [[ -d "${SYSTEM_DIR}/usr/local/bin" ]]; then
    while IFS= read -r -d '' src; do
      local rel="${src#${SYSTEM_DIR}/usr/local/bin/}"
      run_cmd sudo install -Dm755 "${src}" "/usr/local/bin/${rel}"
    done < <(find "${SYSTEM_DIR}/usr/local/bin" -type f -print0 | sort -z)
  fi

  # Hapus rule lama yang berpotensi bentrok dengan TLP / sysctl
  for legacy in \
    /etc/udev/rules.d/50-cpu-epp.rules \
    /etc/udev/rules.d/99-asus-battery-limit.rules \
    /etc/sysctl.d/99-swappiness.conf
  do
    if [[ -e "${legacy}" ]]; then
      run_cmd sudo rm -f "${legacy}"
    fi
  done

  run_cmd sudo udevadm control --reload-rules
  run_cmd sudo sysctl --system >/dev/null || run_cmd sudo sysctl --system

  # Aktifkan service dinit (tanpa systemd)
  local svc_file="${PACKAGES_DIR}/dinit-services.txt"
  if [[ -f "${svc_file}" ]] && command -v dinitctl >/dev/null 2>&1; then
    while IFS= read -r svc; do
      [[ -z "${svc}" || "${svc}" == \#* ]] && continue
      if [[ "${svc}" == "logind" || "${svc}" == "modules" ]]; then
        if [[ -e "/etc/dinit.d/${svc}" || -e "/lib/dinit.d/${svc}" ]]; then
          run_cmd sudo dinitctl enable "${svc}" || true
        fi
        continue
      fi
      if [[ -e "/etc/dinit.d/${svc}" || -e "/lib/dinit.d/${svc}" ]]; then
        run_cmd sudo dinitctl enable "${svc}" || true
      else
        log_warn "Service dinit '${svc}' tidak ditemukan di /etc/dinit.d/; dilewati."
      fi
    done < "${svc_file}"

    # Terapkan layanan daya/memori utama
    if [[ -e "/etc/dinit.d/thermald" ]]; then
      run_cmd sudo dinitctl start thermald || true
    fi
    if [[ -e "/etc/dinit.d/zramen" ]]; then
      run_cmd sudo dinitctl reload zramen || true
      run_cmd sudo dinitctl restart zramen || true
    fi
  fi

  if command -v tlp >/dev/null 2>&1; then
    run_cmd sudo tlp start || true
  fi
}

verify_setup() {
  log_info "=== Tahap 4: Verifikasi Akhir ==="
  local syntax_err=0
  local checked=0

  check_script_syntax() {
    local f="$1"
    local shebang
    shebang="$(head -n1 "${f}" 2>/dev/null || true)"
    checked=$((checked + 1))
    if [[ "${shebang}" == *bash* ]]; then
      bash -n "${f}" || syntax_err=$((syntax_err + 1))
    else
      sh -n "${f}" || syntax_err=$((syntax_err + 1))
    fi
  }

  if [[ -d "${DOTFILES_DIR}/.local/bin" ]]; then
    for f in "${DOTFILES_DIR}/.local/bin/"*; do
      [[ -f "${f}" ]] && check_script_syntax "${f}"
    done
  fi
  for f in "${DOTFILES_DIR}/.config/labwc/autostart" "${DOTFILES_DIR}/.config/labwc/shutdown" "${SYSTEM_DIR}/usr/local/bin/bt-fast-latency"; do
    [[ -f "${f}" ]] && check_script_syntax "${f}"
  done

  if [[ "${syntax_err}" -gt 0 ]]; then
    log_warn "Ditemukan ${syntax_err} kesalahan sintaks dari ${checked} skrip yang diperiksa."
    return 1
  fi
  log_info "Cek sintaks lulus untuk ${checked} skrip."

  if [[ "${DO_DOTFILES}" -eq 1 && "${DRY_RUN}" -eq 0 ]]; then
    local broken=0
    local total_links=0
    while IFS= read -r -d '' src; do
      local rel="${src#${DOTFILES_DIR}/}"
      local dst="${HOME}/${rel}"
      total_links=$((total_links + 1))
      if [[ ! -L "${dst}" || ! -e "${dst}" ]]; then
        log_warn "Symlink bermasalah: ${dst}"
        broken=$((broken + 1))
      fi
    done < <(find "${DOTFILES_DIR}" -type f -print0 | sort -z)
    log_info "Verifikasi symlink: ${total_links} file diperiksa, ${broken} bermasalah."
    [[ "${broken}" -eq 0 ]] || return 1
  fi

  log_info "Selesai! Jalankan 'labwc --reconfigure' bila sesi labwc sedang aktif."
}

[[ "${DO_PACKAGES}" -eq 1 ]] && install_packages
[[ "${DO_DOTFILES}" -eq 1 ]] && deploy_dotfiles
[[ "${DO_SYSTEM}" -eq 1 ]] && deploy_system
verify_setup
