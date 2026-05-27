#!/bin/bash
# =============================================================================
# backup.sh — Backup Otomatis dengan Rotasi, Checksum, dan Laporan Ukuran
# Bagian dari Server Administration Suite
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/config.sh"
source "${SCRIPT_DIR}/lib_utils.sh"

# =============================================================================
# FUNGSI: _buat_nama_backup()
# Menghasilkan nama file backup berformat: backup_<sumber>_<timestamp>.tar.gz
# =============================================================================
_buat_nama_backup() {
    local sumber_dir="${1}"
    local nama_bersih
    # Bersihkan path menjadi nama file (ganti / dengan _)
    nama_bersih=$(echo "${sumber_dir}" | sed 's|^/||;s|/|_|g')
    echo "backup_${nama_bersih}_$(date '+%Y%m%d_%H%M%S').tar.gz"
}

# =============================================================================
# FUNGSI: _backup_direktori()
# Melakukan backup satu direktori, verifikasi checksum, dan laporan ukuran.
# =============================================================================
_backup_direktori() {
    local sumber="${1}"
    local tujuan_file="${BACKUP_DIR}/$(_buat_nama_backup "${sumber}")"

    # Periksa apakah direktori sumber ada
    if [[ ! -d "${sumber}" ]]; then
        log WARN "Direktori sumber tidak ditemukan, dilewati: ${sumber}"
        return 1
    fi

    log INFO "Memulai backup: ${sumber} → ${tujuan_file}"
    echo -e "  ${C_CYAN}Backup:${C_RESET} ${sumber}"

    # Hitung ukuran direktori sumber sebelum backup
    local ukuran_sumber_bytes
    ukuran_sumber_bytes=$(du -sb "${sumber}" 2>/dev/null | cut -f1)
    local ukuran_sumber_fmt
    ukuran_sumber_fmt=$(format_ukuran "${ukuran_sumber_bytes}")

    # Lakukan kompresi backup
    local perintah_kompresi
    case "${BACKUP_COMPRESS}" in
        bzip2) perintah_kompresi="j"; tujuan_file="${tujuan_file%.gz}.bz2" ;;
        xz)    perintah_kompresi="J"; tujuan_file="${tujuan_file%.gz}.xz"  ;;
        *)     perintah_kompresi="z" ;;  # default: gzip
    esac

    if tar -c"${perintah_kompresi}"pf "${tujuan_file}" "${sumber}" 2>/dev/null; then
        log OK "Backup berhasil dibuat: $(basename "${tujuan_file}")"
    else
        log ERROR "Gagal membuat backup untuk: ${sumber}"
        kirim_alert "Backup Gagal" "Backup direktori '${sumber}' gagal pada $(date)."
        return 1
    fi

    # Verifikasi checksum (md5sum)
    local checksum_file="${tujuan_file}.md5"
    if md5sum "${tujuan_file}" > "${checksum_file}" 2>/dev/null; then
        local md5_hash
        md5_hash=$(cut -d' ' -f1 "${checksum_file}")
        log OK "Checksum MD5 tersimpan: ${md5_hash}"
        echo -e "    ${C_GREEN}✓ MD5:${C_RESET} ${md5_hash}"
    else
        log WARN "Gagal membuat checksum untuk: $(basename "${tujuan_file}")"
    fi

    # Laporan ukuran hasil backup
    local ukuran_backup_bytes
    ukuran_backup_bytes=$(stat -c%s "${tujuan_file}" 2>/dev/null || echo 0)
    local ukuran_backup_fmt
    ukuran_backup_fmt=$(format_ukuran "${ukuran_backup_bytes}")

    # Hitung rasio kompresi
    local rasio="N/A"
    if (( ukuran_sumber_bytes > 0 )); then
        rasio=$(awk "BEGIN {printf \"%.1f%%\", ${ukuran_backup_bytes}*100/${ukuran_sumber_bytes}}")
    fi

    echo -e "    ${C_BOLD}Sumber  :${C_RESET} ${ukuran_sumber_fmt}"
    echo -e "    ${C_BOLD}Backup  :${C_RESET} ${ukuran_backup_fmt}"
    echo -e "    ${C_BOLD}Rasio   :${C_RESET} ${rasio} dari ukuran asli"
    echo -e "    ${C_BOLD}File    :${C_RESET} $(basename "${tujuan_file}")"
    echo ""

    # Simpan info ke laporan
    LAPORAN_BACKUP+="  [$(date '+%H:%M:%S')] ${sumber}\n"
    LAPORAN_BACKUP+="    Sumber: ${ukuran_sumber_fmt} | Backup: ${ukuran_backup_fmt} | MD5: ${md5_hash:-N/A}\n\n"

    return 0
}

# =============================================================================
# FUNGSI: verifikasi_backup()
# Memverifikasi integritas semua file backup melalui checksum md5.
# =============================================================================
verifikasi_backup() {
    cetak_header "Verifikasi Integritas Backup"
    log INFO "Memulai verifikasi checksum semua backup..."

    local total=0
    local ok=0
    local gagal=0

    shopt -s nullglob
    for md5file in "${BACKUP_DIR}"/*.md5; do
        local backup_file="${md5file%.md5}"
        (( total++ ))

        if [[ ! -f "${backup_file}" ]]; then
            echo -e "  ${C_RED}✗ File tidak ditemukan:${C_RESET} $(basename "${backup_file}")"
            log ERROR "File backup hilang: ${backup_file}"
            (( gagal++ ))
            continue
        fi

        if md5sum --check "${md5file}" &>/dev/null; then
            echo -e "  ${C_GREEN}✓ OK:${C_RESET} $(basename "${backup_file}")"
            log OK "Verifikasi OK: $(basename "${backup_file}")"
            (( ok++ ))
        else
            echo -e "  ${C_RED}✗ RUSAK:${C_RESET} $(basename "${backup_file}")"
            log ERROR "Checksum gagal, backup mungkin korup: $(basename "${backup_file}")"
            kirim_alert "Backup Korup" \
                "File backup '$(basename "${backup_file}")' gagal verifikasi checksum!"
            (( gagal++ ))
        fi
    done

    echo ""
    cetak_separator
    echo -e "  Total   : ${total} file"
    echo -e "  ${C_GREEN}OK      : ${ok} file${C_RESET}"
    [[ "${gagal}" -gt 0 ]] && \
        echo -e "  ${C_RED}Gagal   : ${gagal} file${C_RESET}" || \
        echo -e "  Gagal   : 0 file"
    cetak_separator

    log INFO "Verifikasi selesai: ${ok}/${total} OK, ${gagal} gagal."
}

# =============================================================================
# FUNGSI: rotasi_backup()
# Menghapus file backup yang lebih tua dari BACKUP_RETENTION_DAYS hari.
# =============================================================================
rotasi_backup() {
    cetak_header "Rotasi Backup — Hapus File Lama"
    log INFO "Menghapus backup lebih dari ${BACKUP_RETENTION_DAYS} hari..."

    local dihapus=0

    # Cari dan hapus file backup dan checksum yang kadaluarsa
    while IFS= read -r -d '' file; do
        echo -e "  ${C_YELLOW}Menghapus:${C_RESET} $(basename "${file}")"
        log INFO "Hapus backup kadaluarsa: ${file}"
        rm -f "${file}" "${file}.md5"
        (( dihapus++ ))
    done < <(find "${BACKUP_DIR}" -name "backup_*.tar.*" \
        -mtime +"${BACKUP_RETENTION_DAYS}" -print0 2>/dev/null)

    if (( dihapus == 0 )); then
        log OK "Tidak ada backup kadaluarsa yang perlu dihapus."
        echo -e "  ${C_GREEN}Tidak ada backup kadaluarsa.${C_RESET}"
    else
        log OK "Rotasi selesai: ${dihapus} file backup dihapus."
        echo -e "  ${C_GREEN}${dihapus} file backup kadaluarsa dihapus.${C_RESET}"
    fi
}

# =============================================================================
# FUNGSI: laporan_ukuran()
# Menampilkan laporan ukuran semua file backup yang tersimpan.
# =============================================================================
laporan_ukuran() {
    cetak_header "Laporan Ukuran Backup"
    log INFO "Menghasilkan laporan ukuran backup..."

    local total_bytes=0

    printf "  %-45s  %10s  %s\n" "Nama File" "Ukuran" "Tanggal"
    cetak_separator

    shopt -s nullglob
    for f in "${BACKUP_DIR}"/backup_*.tar.*; do
        [[ "${f}" == *.md5 ]] && continue
        local nama size_b size_fmt tanggal
        nama=$(basename "${f}")
        size_b=$(stat -c%s "${f}" 2>/dev/null || echo 0)
        size_fmt=$(format_ukuran "${size_b}")
        tanggal=$(stat -c%y "${f}" 2>/dev/null | cut -d' ' -f1)
        printf "  %-45s  %10s  %s\n" "${nama:0:45}" "${size_fmt}" "${tanggal}"
        (( total_bytes += size_b ))
    done

    cetak_separator
    printf "  %-45s  %10s\n" "TOTAL" "$(format_ukuran ${total_bytes})"
    echo ""
    log INFO "Total ukuran semua backup: $(format_ukuran ${total_bytes})"
}

# =============================================================================
# FUNGSI UTAMA: jalankan_backup()
# Menjalankan backup semua direktori dalam BACKUP_DIRS.
# =============================================================================
jalankan_backup() {
    cetak_header "Proses Backup Otomatis"
    log INFO "=== Sesi backup dimulai ==="
    cek_root

    LAPORAN_BACKUP="Laporan Backup — $(date '+%Y-%m-%d %H:%M:%S')\n"
    LAPORAN_BACKUP+="Host: $(hostname)\n"
    LAPORAN_BACKUP+="Direktori backup: ${BACKUP_DIR}\n\n"

    local berhasil=0
    local gagal=0

    mkdir -p "${BACKUP_DIR}"

    for dir in "${BACKUP_DIRS[@]}"; do
        if _backup_direktori "${dir}"; then
            (( berhasil++ ))
        else
            (( gagal++ ))
        fi
    done

    # Jalankan rotasi otomatis
    rotasi_backup

    # Tampilkan laporan ukuran
    laporan_ukuran

    # Simpan laporan ke file
    local laporan_file="${SUMMARY_DIR}/backup_report_$(date '+%Y%m%d_%H%M%S').txt"
    mkdir -p "${SUMMARY_DIR}"
    echo -e "${LAPORAN_BACKUP}" > "${laporan_file}"
    echo -e "  Berhasil : ${berhasil}" >> "${laporan_file}"
    echo -e "  Gagal    : ${gagal}"    >> "${laporan_file}"

    echo -e "  ${C_BOLD}Hasil Backup:${C_RESET}"
    echo -e "  ${C_GREEN}Berhasil : ${berhasil}${C_RESET}"
    if [[ "${gagal}" -gt 0 ]]; then
        echo -e "  ${C_RED}Gagal    : ${gagal}${C_RESET}"
    else
        echo -e "  Gagal    : 0"
    fi
    echo -e "  ${C_CYAN}Laporan  : ${laporan_file}${C_RESET}\n"

    log INFO "=== Sesi backup selesai: ${berhasil} berhasil, ${gagal} gagal ==="
}

# Jalankan langsung jika script dipanggil sendiri
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    jalankan_backup
fi
