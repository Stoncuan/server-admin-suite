#!/bin/bash
# =============================================================================
# lib_utils.sh — Library Fungsi Bersama Server Administration Suite
# Di-source oleh semua script lain. JANGAN dieksekusi langsung.
# =============================================================================

# Pastikan config sudah di-source
if [[ -z "${LOG_DIR}" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    source "${SCRIPT_DIR}/config.sh"
fi

# =============================================================================
# FUNGSI: log()
# Deskripsi: Mencatat pesan ke file log dengan timestamp dan level.
# Penggunaan: log LEVEL "pesan"
#   Level: INFO | WARN | ERROR | OK
# =============================================================================
log() {
    local level="${1:-INFO}"
    local message="${2:-}"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
    local caller="${BASH_SOURCE[1]##*/}:${BASH_LINENO[0]}"

    # Pastikan direktori log ada
    mkdir -p "${LOG_DIR}"

    # Format baris log
    local log_line="[${timestamp}] [${level}] [${caller}] ${message}"

    # Tulis ke file log
    echo "${log_line}" >> "${LOG_FILE}"

    # Tampilkan ke terminal dengan warna sesuai level
    case "${level}" in
        INFO)  echo -e "${C_CYAN}[INFO]${C_RESET}  ${message}" ;;
        OK)    echo -e "${C_GREEN}[ OK ]${C_RESET}  ${message}" ;;
        WARN)  echo -e "${C_YELLOW}[WARN]${C_RESET}  ${message}" ;;
        ERROR) echo -e "${C_RED}[ERR]${C_RESET}   ${message}" ;;
        *)     echo -e "${message}" ;;
    esac

    # Rotasi log jika ukuran melebihi batas
    _rotasi_log
}

# =============================================================================
# FUNGSI INTERNAL: _rotasi_log()
# Merotasi LOG_FILE jika ukurannya melebihi LOG_MAX_SIZE_MB.
# =============================================================================
_rotasi_log() {
    if [[ ! -f "${LOG_FILE}" ]]; then return; fi

    local size_kb
    size_kb=$(du -k "${LOG_FILE}" 2>/dev/null | cut -f1)
    local max_kb=$(( LOG_MAX_SIZE_MB * 1024 ))

    if (( size_kb > max_kb )); then
        # Geser file log lama
        for (( i=LOG_ROTATE_KEEP-1; i>=1; i-- )); do
            [[ -f "${LOG_FILE}.${i}" ]] && mv "${LOG_FILE}.${i}" "${LOG_FILE}.$((i+1))"
        done
        mv "${LOG_FILE}" "${LOG_FILE}.1"
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO] Log dirotasi." > "${LOG_FILE}"
    fi
}

# =============================================================================
# FUNGSI: validasi_input()
# Deskripsi: Memvalidasi input pengguna terhadap pola regex.
# Penggunaan: validasi_input "nilai" "pola_regex" "nama_field"
# Return: 0 = valid, 1 = tidak valid
# =============================================================================
validasi_input() {
    local nilai="${1}"
    local pola="${2}"
    local nama_field="${3:-input}"

    if [[ -z "${nilai}" ]]; then
        log WARN "Field '${nama_field}' tidak boleh kosong."
        return 1
    fi

    if [[ ! "${nilai}" =~ ${pola} ]]; then
        log WARN "Field '${nama_field}' dengan nilai '${nilai}' tidak sesuai format yang diharapkan."
        return 1
    fi

    return 0
}

# =============================================================================
# FUNGSI: kirim_alert()
# Deskripsi: Mengirim alert ke ADMIN_EMAIL (simulasi — tulis ke log & layar).
# Penggunaan: kirim_alert "subjek" "isi pesan"
# =============================================================================
kirim_alert() {
    local subjek="${1:-Alert dari Server Administration Suite}"
    local pesan="${2:-Tidak ada detail pesan.}"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"

    # Catat alert ke log
    log WARN "ALERT DIKIRIM ke ${ADMIN_EMAIL} — Subjek: ${subjek}"

    # Simpan salinan alert ke file terpisah
    local alert_file="${LOG_DIR}/alerts.log"
    cat >> "${alert_file}" <<EOF
================================================================================
Waktu   : ${timestamp}
Kepada  : ${ADMIN_EMAIL}
Subjek  : ${subjek}
Pesan   :
${pesan}
================================================================================
EOF

    # Tampilkan ringkasan di terminal
    echo -e "${C_RED}${C_BOLD}"
    echo "  ╔══════════════════════════════════════╗"
    echo "  ║           ⚠  ALERT TERKIRIM  ⚠      ║"
    echo "  ╠══════════════════════════════════════╣"
    printf "  ║  Kepada : %-28s║\n" "${ADMIN_EMAIL}"
    printf "  ║  Subjek : %-28s║\n" "${subjek:0:28}"
    echo "  ╚══════════════════════════════════════╝"
    echo -e "${C_RESET}"
}

# =============================================================================
# FUNGSI: format_ukuran()
# Deskripsi: Mengonversi ukuran dalam bytes ke format human-readable.
# Penggunaan: format_ukuran <bytes>
# Output: string seperti "1.23 GB", "456 MB", "789 KB"
# =============================================================================
format_ukuran() {
    local bytes="${1:-0}"

    # Validasi input adalah angka
    if ! [[ "${bytes}" =~ ^[0-9]+$ ]]; then
        echo "0 B"
        return
    fi

    if (( bytes >= 1073741824 )); then
        # GB
        local gb
        gb=$(awk "BEGIN {printf \"%.2f\", ${bytes}/1073741824}")
        echo "${gb} GB"
    elif (( bytes >= 1048576 )); then
        # MB
        local mb
        mb=$(awk "BEGIN {printf \"%.2f\", ${bytes}/1048576}")
        echo "${mb} MB"
    elif (( bytes >= 1024 )); then
        # KB
        local kb
        kb=$(awk "BEGIN {printf \"%.2f\", ${bytes}/1024}")
        echo "${kb} KB"
    else
        echo "${bytes} B"
    fi
}

# =============================================================================
# FUNGSI: cetak_header()
# Deskripsi: Mencetak header modul dengan nama dan garis pembatas.
# Penggunaan: cetak_header "Judul Modul"
# =============================================================================
cetak_header() {
    local judul="${1:-Server Administration Suite}"
    local lebar=60
    local garis
    garis=$(printf '%*s' "${lebar}" '' | tr ' ' '═')

    echo -e "\n${C_BLUE}${C_BOLD}"
    echo "  ╔${garis}╗"
    printf "  ║  %-57s║\n" "${judul}"
    echo "  ╚${garis}╝"
    echo -e "${C_RESET}"
}

# =============================================================================
# FUNGSI: cetak_separator()
# Deskripsi: Mencetak garis pemisah tipis.
# =============================================================================
cetak_separator() {
    echo -e "${C_BLUE}  $(printf '%*s' 60 '' | tr ' ' '─')${C_RESET}"
}

# =============================================================================
# FUNGSI: konfirmasi()
# Deskripsi: Meminta konfirmasi ya/tidak dari pengguna.
# Penggunaan: konfirmasi "pertanyaan"
# Return: 0 = ya, 1 = tidak
# =============================================================================
konfirmasi() {
    local pertanyaan="${1:-Lanjutkan?}"
    local jawaban

    echo -en "${C_YELLOW}  ${pertanyaan} [y/N]: ${C_RESET}"
    read -r jawaban
    case "${jawaban,,}" in
        y|ya|yes) return 0 ;;
        *)         return 1 ;;
    esac
}

# =============================================================================
# FUNGSI: cek_root()
# Deskripsi: Memastikan script dijalankan sebagai root (jika diperlukan).
# Penggunaan: cek_root (keluar jika bukan root)
# =============================================================================
cek_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        log WARN "Beberapa fitur memerlukan hak akses root. Jalankan dengan sudo jika ada error."
    fi
}

# Tandai library sudah di-load
LIB_UTILS_LOADED=1
