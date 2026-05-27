#!/bin/bash
# =============================================================================
# cron_setup.sh — Instalasi & Manajemen Otomatisasi Crontab
# Bagian dari Server Administration Suite
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/config.sh"
source "${SCRIPT_DIR}/lib_utils.sh"

# =============================================================================
# Definisi semua cron job yang akan dipasang.
# Format: "jadwal|perintah|deskripsi"
# =============================================================================
_definisi_cron_jobs() {
    echo "${MONITOR_CRON_SCHEDULE}|${SCRIPT_DIR}/monitor.sh >> ${LOG_DIR}/monitor_cron.log 2>&1|Monitoring sistem otomatis (disk/mem/cpu/net/services)"
    echo "${BACKUP_CRON_SCHEDULE}|${SCRIPT_DIR}/backup.sh >> ${LOG_DIR}/backup_cron.log 2>&1|Backup otomatis harian pukul 02:00"
    echo "${CLEANUP_CRON_SCHEDULE}|find ${LOG_DIR} -name '*.log.*' -mtime +${BACKUP_RETENTION_DAYS} -delete >> ${LOG_DIR}/cleanup_cron.log 2>&1|Pembersihan log lama mingguan"
}

# =============================================================================
# FUNGSI: _buat_marker()
# Menghasilkan marker/komentar pengenal untuk cron job suite ini.
# =============================================================================
_buat_marker() {
    local deskripsi="${1}"
    echo "# [AdminSuite] ${deskripsi}"
}

# =============================================================================
# FUNGSI: cek_cron_terpasang()
# Memeriksa apakah sebuah perintah sudah ada di crontab.
# Return: 0 = sudah ada, 1 = belum ada
# =============================================================================
cek_cron_terpasang() {
    local perintah="${1}"
    crontab -l 2>/dev/null | grep -qF "${perintah}"
}

# =============================================================================
# FUNGSI: pasang_cron()
# Memasang semua cron job yang didefinisikan di _definisi_cron_jobs().
# Menghindari duplikasi; hanya menambah yang belum ada.
# =============================================================================
pasang_cron() {
    cetak_header "Instalasi Crontab — Server Administration Suite"
    log INFO "Memulai pendaftaran cron jobs..."

    # Ambil crontab saat ini
    local crontab_sekarang
    crontab_sekarang=$(crontab -l 2>/dev/null || echo "")

    local ditambah=0
    local dilewati=0

    # Header blok cron (hanya tambah jika belum ada)
    if ! echo "${crontab_sekarang}" | grep -q "\[AdminSuite\]"; then
        crontab_sekarang+=$'\n# === Server Administration Suite (auto-generated) ==='
        crontab_sekarang+=$'\n# Jangan edit bagian ini secara manual; gunakan cron_setup.sh'
    fi

    # Proses setiap definisi cron
    while IFS='|' read -r jadwal perintah deskripsi; do
        local baris_cron="${jadwal} ${perintah}"

        if cek_cron_terpasang "${perintah}"; then
            echo -e "  ${C_YELLOW}[SKIP]${C_RESET} Sudah terpasang: ${deskripsi}"
            log INFO "Cron sudah ada, dilewati: ${deskripsi}"
            (( dilewati++ ))
        else
            local marker
            marker=$(_buat_marker "${deskripsi}")
            crontab_sekarang+=$'\n'"${marker}"
            crontab_sekarang+=$'\n'"${baris_cron}"
            echo -e "  ${C_GREEN}[+ADD]${C_RESET} Menambahkan: ${deskripsi}"
            echo -e "         Jadwal: ${jadwal}"
            log OK "Cron ditambahkan: ${deskripsi} (${jadwal})"
            (( ditambah++ ))
        fi
        echo ""

    done < <(_definisi_cron_jobs)

    # Pasang crontab yang telah diperbarui
    if (( ditambah > 0 )); then
        if echo "${crontab_sekarang}" | crontab - 2>/dev/null; then
            log OK "${ditambah} cron job berhasil didaftarkan."
            echo -e "  ${C_GREEN}${C_BOLD}${ditambah} cron job berhasil didaftarkan.${C_RESET}"
        else
            log ERROR "Gagal memperbarui crontab. Pastikan crontab tersedia di sistem ini."
            echo -e "  ${C_RED}Gagal memperbarui crontab.${C_RESET}"
            return 1
        fi
    else
        echo -e "  ${C_CYAN}Semua cron job sudah terpasang (${dilewati} dilewati).${C_RESET}"
    fi
}

# =============================================================================
# FUNGSI: hapus_cron()
# Menghapus semua cron job milik Admin Suite dari crontab.
# =============================================================================
hapus_cron() {
    cetak_header "Hapus Cron Jobs — Server Administration Suite"

    if ! konfirmasi "Yakin ingin menghapus semua cron job Admin Suite?"; then
        echo -e "  ${C_YELLOW}Dibatalkan.${C_RESET}"
        return
    fi

    log INFO "Menghapus semua cron jobs Admin Suite..."

    # Filter keluar semua baris yang mengandung marker atau script suite
    local crontab_bersih
    crontab_bersih=$(crontab -l 2>/dev/null | grep -v '\[AdminSuite\]' | \
        grep -v "${SCRIPT_DIR}/monitor.sh" | \
        grep -v "${SCRIPT_DIR}/backup.sh" | \
        grep -v "Server Administration Suite" | \
        grep -v "Jangan edit bagian ini")

    echo "${crontab_bersih}" | crontab - 2>/dev/null
    log OK "Semua cron job Admin Suite dihapus."
    echo -e "  ${C_GREEN}Cron jobs Admin Suite berhasil dihapus.${C_RESET}\n"
}

# =============================================================================
# FUNGSI: tampilkan_cron()
# Menampilkan semua cron job yang terpasang saat ini.
# =============================================================================
tampilkan_cron() {
    cetak_header "Status Crontab Saat Ini"
    log INFO "Menampilkan crontab aktif..."

    local crontab_isi
    crontab_isi=$(crontab -l 2>/dev/null)

    if [[ -z "${crontab_isi}" ]]; then
        echo -e "  ${C_YELLOW}Crontab kosong. Belum ada cron job terpasang.${C_RESET}"
    else
        echo -e "  ${C_BOLD}Isi crontab:${C_RESET}\n"
        echo "${crontab_isi}" | while IFS= read -r baris; do
            if [[ "${baris}" =~ ^\# ]]; then
                echo -e "  ${C_CYAN}${baris}${C_RESET}"
            elif [[ -n "${baris}" ]]; then
                echo -e "  ${C_WHITE}${baris}${C_RESET}"
            fi
        done
    fi
    echo ""
}

# =============================================================================
# FUNGSI: verifikasi_cron()
# Memverifikasi bahwa semua cron job yang diharapkan sudah terpasang.
# =============================================================================
verifikasi_cron() {
    cetak_header "Verifikasi Cron Jobs"
    log INFO "Memverifikasi cron jobs yang terpasang..."

    local semua_ok=1

    printf "  %-50s  %s\n" "Deskripsi Cron" "Status"
    cetak_separator

    while IFS='|' read -r jadwal perintah deskripsi; do
        if cek_cron_terpasang "${perintah}"; then
            printf "  %-50s  ${C_GREEN}✓ TERPASANG${C_RESET}\n" "${deskripsi:0:50}"
        else
            printf "  %-50s  ${C_RED}✗ TIDAK ADA${C_RESET}\n" "${deskripsi:0:50}"
            semua_ok=0
        fi
    done < <(_definisi_cron_jobs)

    cetak_separator

    if (( semua_ok )); then
        echo -e "\n  ${C_GREEN}${C_BOLD}Semua cron jobs terpasang dengan benar.${C_RESET}\n"
        log OK "Verifikasi cron: semua OK."
    else
        echo -e "\n  ${C_YELLOW}Beberapa cron job belum terpasang. Jalankan opsi Pasang Cron.${C_RESET}\n"
        log WARN "Verifikasi cron: ada job yang belum terpasang."
    fi
}

# =============================================================================
# MENU: Menu manajemen cron (jika dijalankan langsung)
# =============================================================================
_menu_cron() {
    while true; do
        cetak_header "Manajemen Crontab"
        echo -e "  ${C_BOLD}[1]${C_RESET} Pasang Semua Cron Jobs"
        echo -e "  ${C_BOLD}[2]${C_RESET} Tampilkan Crontab Aktif"
        echo -e "  ${C_BOLD}[3]${C_RESET} Verifikasi Cron Jobs"
        echo -e "  ${C_BOLD}[4]${C_RESET} Hapus Semua Cron Jobs Suite"
        echo -e "  ${C_BOLD}[0]${C_RESET} Kembali"
        echo ""
        echo -en "  Pilihan: "
        read -r pilihan

        case "${pilihan}" in
            1) pasang_cron ;;
            2) tampilkan_cron ;;
            3) verifikasi_cron ;;
            4) hapus_cron ;;
            0) break ;;
            *) echo -e "  ${C_YELLOW}Pilihan tidak valid.${C_RESET}" ;;
        esac

        echo -en "  Tekan Enter untuk lanjut..."
        read -r
    done
}

# Jalankan langsung jika script dipanggil sendiri
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    _menu_cron
fi
