#!/bin/bash
# =============================================================================
# main_admin.sh — Entry Point Server Administration Suite
# Menu interaktif untuk semua modul administrasi server.
# =============================================================================

# Tentukan direktori base dari lokasi script ini
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Source konfigurasi dan library utama
source "${SCRIPT_DIR}/config.sh"
source "${SCRIPT_DIR}/lib_utils.sh"

# Source semua modul (supaya fungsinya tersedia di sini)
source "${SCRIPT_DIR}/monitor.sh"
source "${SCRIPT_DIR}/backup.sh"
source "${SCRIPT_DIR}/cron_setup.sh"

# =============================================================================
# FUNGSI: tampilkan_info_sistem()
# Menampilkan ringkasan informasi sistem secara cepat.
# =============================================================================
tampilkan_info_sistem() {
    cetak_header "Informasi Sistem"
    log INFO "Menampilkan info sistem..."

    local hostname_val kernel uptime_val cpu_model ram_total disk_root
    hostname_val=$(hostname -f 2>/dev/null || hostname)
    kernel=$(uname -r)
    uptime_val=$(uptime -p 2>/dev/null || uptime | awk -F'up ' '{print $2}' | cut -d',' -f1)
    cpu_model=$(grep "model name" /proc/cpuinfo 2>/dev/null | head -1 | cut -d: -f2 | sed 's/^ //')
    local cpu_cores
    cpu_cores=$(nproc 2>/dev/null || echo "?")
    ram_total=$(free -h | awk '/^Mem:/{print $2}')
    disk_root=$(df -h / 2>/dev/null | awk 'NR==2{print $3"/"$2" ("$5" terpakai)"}')

    local os_name
    os_name=$(. /etc/os-release 2>/dev/null && echo "${PRETTY_NAME}" || uname -o)

    echo -e "  ${C_BOLD}Hostname   :${C_RESET} ${hostname_val}"
    echo -e "  ${C_BOLD}OS         :${C_RESET} ${os_name}"
    echo -e "  ${C_BOLD}Kernel     :${C_RESET} ${kernel}"
    echo -e "  ${C_BOLD}Uptime     :${C_RESET} ${uptime_val}"
    cetak_separator
    echo -e "  ${C_BOLD}CPU        :${C_RESET} ${cpu_model:-N/A} (${cpu_cores} core)"
    echo -e "  ${C_BOLD}RAM Total  :${C_RESET} ${ram_total}"
    echo -e "  ${C_BOLD}Disk /     :${C_RESET} ${disk_root}"
    cetak_separator
    echo -e "  ${C_BOLD}IP Address :${C_RESET}"
    ip -o addr show 2>/dev/null | awk '{printf "    %-12s : %s\n", $2, $4}'
    cetak_separator
    echo -e "  ${C_BOLD}Waktu      :${C_RESET} $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo -e "  ${C_BOLD}User Login :${C_RESET} $(who | awk '{print $1}' | sort -u | tr '\n' ', ' | sed 's/,$//')"
    echo ""
}

# =============================================================================
# FUNGSI: menu_monitor()
# Sub-menu untuk modul monitoring.
# =============================================================================
menu_monitor() {
    while true; do
        cetak_header "Monitor Sistem"
        echo -e "  ${C_BOLD}[1]${C_RESET} Jalankan Semua Monitoring"
        echo -e "  ${C_BOLD}[2]${C_RESET} Monitor Disk Saja"
        echo -e "  ${C_BOLD}[3]${C_RESET} Monitor Memory Saja"
        echo -e "  ${C_BOLD}[4]${C_RESET} Monitor CPU Saja"
        echo -e "  ${C_BOLD}[5]${C_RESET} Monitor Jaringan Saja"
        echo -e "  ${C_BOLD}[6]${C_RESET} Monitor Layanan Saja"
        echo -e "  ${C_BOLD}[0]${C_RESET} Kembali ke Menu Utama"
        echo ""
        echo -en "  Pilihan: "
        read -r pilihan

        case "${pilihan}" in
            1) jalankan_monitoring ;;
            2) _monitor_disk ;;
            3) _monitor_memory ;;
            4) _monitor_cpu ;;
            5) _monitor_network ;;
            6) _monitor_layanan ;;
            0) break ;;
            *) echo -e "  ${C_YELLOW}Pilihan tidak valid.${C_RESET}" ;;
        esac

        if [[ "${pilihan}" != "0" ]]; then
            echo -en "\n  Tekan Enter untuk kembali ke menu monitor..."
            read -r
        fi
    done
}

# =============================================================================
# FUNGSI: menu_backup()
# Sub-menu untuk modul backup.
# =============================================================================
menu_backup() {
    while true; do
        cetak_header "Manajemen Backup"
        echo -e "  ${C_BOLD}[1]${C_RESET} Jalankan Backup Sekarang"
        echo -e "  ${C_BOLD}[2]${C_RESET} Verifikasi Checksum Backup"
        echo -e "  ${C_BOLD}[3]${C_RESET} Laporan Ukuran Backup"
        echo -e "  ${C_BOLD}[4]${C_RESET} Rotasi / Hapus Backup Lama"
        echo -e "  ${C_BOLD}[0]${C_RESET} Kembali ke Menu Utama"
        echo ""
        echo -en "  Pilihan: "
        read -r pilihan

        case "${pilihan}" in
            1) jalankan_backup ;;
            2) verifikasi_backup ;;
            3) laporan_ukuran ;;
            4) rotasi_backup ;;
            0) break ;;
            *) echo -e "  ${C_YELLOW}Pilihan tidak valid.${C_RESET}" ;;
        esac

        if [[ "${pilihan}" != "0" ]]; then
            echo -en "\n  Tekan Enter untuk kembali ke menu backup..."
            read -r
        fi
    done
}

# =============================================================================
# FUNGSI: menu_user()
# Sub-menu untuk manajemen user sistem.
# =============================================================================
menu_user() {
    while true; do
        cetak_header "Kelola User Sistem"
        echo -e "  ${C_BOLD}[1]${C_RESET} Daftar Semua User"
        echo -e "  ${C_BOLD}[2]${C_RESET} Tambah User Baru"
        echo -e "  ${C_BOLD}[3]${C_RESET} Hapus User"
        echo -e "  ${C_BOLD}[4]${C_RESET} Ubah Password User"
        echo -e "  ${C_BOLD}[5]${C_RESET} Tampilkan User yang Sedang Login"
        echo -e "  ${C_BOLD}[6]${C_RESET} Kunci / Buka Kunci Akun User"
        echo -e "  ${C_BOLD}[0]${C_RESET} Kembali ke Menu Utama"
        echo ""
        echo -en "  Pilihan: "
        read -r pilihan

        case "${pilihan}" in
            1)
                cetak_header "Daftar User Sistem"
                echo -e "  ${C_BOLD}User dengan shell login:${C_RESET}"
                awk -F: '$7 ~ /bash|sh|zsh|fish/ {printf "  %-20s UID:%-6s Grup:%s\n", $1, $3, $4}' /etc/passwd
                echo ""
                ;;
            2)
                echo -en "  Nama user baru: "
                read -r nama_user
                if validasi_input "${nama_user}" "^[a-z][a-z0-9_-]{2,31}$" "nama user"; then
                    if id "${nama_user}" &>/dev/null; then
                        log WARN "User '${nama_user}' sudah ada."
                    else
                        if useradd -m -s /bin/bash "${nama_user}" 2>/dev/null; then
                            log OK "User '${nama_user}' berhasil dibuat."
                            echo -en "  Set password untuk ${nama_user}: "
                            passwd "${nama_user}"
                        else
                            log ERROR "Gagal membuat user '${nama_user}'. Pastikan dijalankan sebagai root."
                        fi
                    fi
                fi
                ;;
            3)
                echo -en "  Nama user yang akan dihapus: "
                read -r nama_user
                if validasi_input "${nama_user}" "^[a-z][a-z0-9_-]{2,31}$" "nama user"; then
                    if id "${nama_user}" &>/dev/null; then
                        if konfirmasi "Hapus user '${nama_user}' beserta home direktorinya?"; then
                            if userdel -r "${nama_user}" 2>/dev/null; then
                                log OK "User '${nama_user}' berhasil dihapus."
                            else
                                log ERROR "Gagal menghapus user. Pastikan dijalankan sebagai root."
                            fi
                        fi
                    else
                        log WARN "User '${nama_user}' tidak ditemukan."
                    fi
                fi
                ;;
            4)
                echo -en "  Nama user: "
                read -r nama_user
                if id "${nama_user}" &>/dev/null 2>&1; then
                    passwd "${nama_user}"
                    log OK "Password user '${nama_user}' diubah."
                else
                    log WARN "User '${nama_user}' tidak ditemukan."
                fi
                ;;
            5)
                cetak_header "User yang Sedang Login"
                who -a 2>/dev/null | sed 's/^/  /'
                echo ""
                ;;
            6)
                echo -en "  Nama user: "
                read -r nama_user
                echo -e "  ${C_BOLD}[L]${C_RESET} Kunci  ${C_BOLD}[U]${C_RESET} Buka Kunci"
                echo -en "  Pilihan (L/U): "
                read -r aksi
                case "${aksi^^}" in
                    L)
                        passwd -l "${nama_user}" 2>/dev/null && \
                            log OK "Akun '${nama_user}' dikunci." || \
                            log ERROR "Gagal mengunci akun. Jalankan sebagai root."
                        ;;
                    U)
                        passwd -u "${nama_user}" 2>/dev/null && \
                            log OK "Akun '${nama_user}' dibuka." || \
                            log ERROR "Gagal membuka kunci akun. Jalankan sebagai root."
                        ;;
                    *) echo -e "  ${C_YELLOW}Pilihan tidak valid.${C_RESET}" ;;
                esac
                ;;
            0) break ;;
            *) echo -e "  ${C_YELLOW}Pilihan tidak valid.${C_RESET}" ;;
        esac

        if [[ "${pilihan}" != "0" ]]; then
            echo -en "\n  Tekan Enter untuk kembali ke menu user..."
            read -r
        fi
    done
}

# =============================================================================
# FUNGSI: menu_log()
# Sub-menu untuk melihat file log.
# =============================================================================
menu_log() {
    while true; do
        cetak_header "Lihat Log"
        echo -e "  ${C_BOLD}[1]${C_RESET} Log Utama Admin Suite (50 baris terakhir)"
        echo -e "  ${C_BOLD}[2]${C_RESET} Log Alert"
        echo -e "  ${C_BOLD}[3]${C_RESET} Log Monitor Cron"
        echo -e "  ${C_BOLD}[4]${C_RESET} Log Backup Cron"
        echo -e "  ${C_BOLD}[5]${C_RESET} Daftar Semua File Log"
        echo -e "  ${C_BOLD}[6]${C_RESET} Bersihkan Log Utama"
        echo -e "  ${C_BOLD}[0]${C_RESET} Kembali ke Menu Utama"
        echo ""
        echo -en "  Pilihan: "
        read -r pilihan

        case "${pilihan}" in
            1)
                cetak_header "Log Utama (50 baris terakhir)"
                if [[ -f "${LOG_FILE}" ]]; then
                    tail -50 "${LOG_FILE}" | sed 's/^/  /'
                else
                    echo -e "  ${C_YELLOW}File log belum ada.${C_RESET}"
                fi
                ;;
            2)
                cetak_header "Log Alert"
                local alert_log="${LOG_DIR}/alerts.log"
                if [[ -f "${alert_log}" ]]; then
                    cat "${alert_log}" | sed 's/^/  /'
                else
                    echo -e "  ${C_GREEN}Belum ada alert yang tercatat.${C_RESET}"
                fi
                ;;
            3)
                cetak_header "Log Monitor Cron"
                local mlog="${LOG_DIR}/monitor_cron.log"
                [[ -f "${mlog}" ]] && tail -30 "${mlog}" | sed 's/^/  /' || \
                    echo -e "  ${C_YELLOW}File log belum ada.${C_RESET}"
                ;;
            4)
                cetak_header "Log Backup Cron"
                local blog="${LOG_DIR}/backup_cron.log"
                [[ -f "${blog}" ]] && tail -30 "${blog}" | sed 's/^/  /' || \
                    echo -e "  ${C_YELLOW}File log belum ada.${C_RESET}"
                ;;
            5)
                cetak_header "Daftar File Log"
                echo -e "  ${C_BOLD}Direktori: ${LOG_DIR}${C_RESET}\n"
                if [[ -d "${LOG_DIR}" ]]; then
                    ls -lh "${LOG_DIR}" | sed 's/^/  /'
                else
                    echo -e "  ${C_YELLOW}Direktori log belum ada.${C_RESET}"
                fi
                ;;
            6)
                if konfirmasi "Bersihkan log utama? (file lama tetap tersimpan)"; then
                    _rotasi_log
                    echo "" > "${LOG_FILE}"
                    log INFO "Log utama dibersihkan oleh user."
                    echo -e "  ${C_GREEN}Log utama berhasil dibersihkan.${C_RESET}"
                fi
                ;;
            0) break ;;
            *) echo -e "  ${C_YELLOW}Pilihan tidak valid.${C_RESET}" ;;
        esac

        if [[ "${pilihan}" != "0" ]]; then
            echo -en "\n  Tekan Enter untuk kembali ke menu log..."
            read -r
        fi
    done
}

# =============================================================================
# FUNGSI: cetak_banner()
# Menampilkan banner pembuka aplikasi.
# =============================================================================
cetak_banner() {
    clear
    echo -e "${C_BLUE}${C_BOLD}"
    echo "  ╔══════════════════════════════════════════════════════════════╗"
    echo "  ║                                                              ║"
    echo "  ║         SERVER  ADMINISTRATION  SUITE  v${SUITE_VERSION}             ║"
    echo "  ║                                                              ║"
    echo "  ║      Sistem Pengelolaan Server Terintegrasi Berbasis Bash    ║"
    echo "  ║                                                              ║"
    echo "  ╚══════════════════════════════════════════════════════════════╝"
    echo -e "${C_RESET}"
    echo -e "  ${C_CYAN}Host   :${C_RESET} $(hostname)   ${C_CYAN}|${C_RESET}   ${C_CYAN}User :${C_RESET} $(whoami)"
    echo -e "  ${C_CYAN}Waktu  :${C_RESET} $(date '+%Y-%m-%d %H:%M:%S')"
    echo -e "  ${C_CYAN}Log    :${C_RESET} ${LOG_FILE}"
    echo ""
}

# =============================================================================
# FUNGSI UTAMA: menu_utama()
# Loop menu utama aplikasi.
# =============================================================================
menu_utama() {
    log INFO "=== Server Administration Suite dimulai oleh $(whoami) ==="
    cek_root

    while true; do
        cetak_banner
        echo -e "  ${C_BOLD}MENU UTAMA${C_RESET}"
        cetak_separator
        echo -e "  ${C_WHITE}${C_BOLD}[1]${C_RESET}  Info Sistem"
        echo -e "  ${C_WHITE}${C_BOLD}[2]${C_RESET}  Monitor Sistem"
        echo -e "  ${C_WHITE}${C_BOLD}[3]${C_RESET}  Backup & Restore"
        echo -e "  ${C_WHITE}${C_BOLD}[4]${C_RESET}  Kelola User"
        echo -e "  ${C_WHITE}${C_BOLD}[5]${C_RESET}  Lihat Log"
        echo -e "  ${C_WHITE}${C_BOLD}[6]${C_RESET}  Pengaturan Cron (Otomatisasi)"
        cetak_separator
        echo -e "  ${C_RED}${C_BOLD}[0]${C_RESET}  Keluar"
        echo ""
        echo -en "  Masukkan pilihan [0-6]: "
        read -r pilihan

        case "${pilihan}" in
            1) tampilkan_info_sistem; echo -en "  Tekan Enter..."; read -r ;;
            2) menu_monitor ;;
            3) menu_backup ;;
            4) menu_user ;;
            5) menu_log ;;
            6) _menu_cron ;;
            0)
                log INFO "=== Suite ditutup oleh $(whoami) ==="
                echo -e "\n  ${C_GREEN}Terima kasih telah menggunakan Server Administration Suite.${C_RESET}"
                echo -e "  Sampai jumpa!\n"
                exit 0
                ;;
            *)
                echo -e "  ${C_YELLOW}Pilihan tidak valid. Masukkan angka 0-6.${C_RESET}"
                sleep 1
                ;;
        esac
    done
}

# =============================================================================
# ENTRY POINT
# =============================================================================
menu_utama
