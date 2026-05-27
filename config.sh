#!/bin/bash
# =============================================================================
# config.sh — Konfigurasi Terpusat Server Administration Suite
# Di-source oleh semua script lain. JANGAN dieksekusi langsung.
# =============================================================================

# --- Direktori Utama ---
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="${BASE_DIR}/logs"
BACKUP_DIR="${BASE_DIR}/backups"
SUMMARY_DIR="${BASE_DIR}/summaries"

# --- Threshold Monitoring ---
THRESHOLD_DISK=80        # Persen penggunaan disk (alert jika melebihi)
THRESHOLD_MEM=85         # Persen penggunaan memori
THRESHOLD_CPU=90         # Persen penggunaan CPU
THRESHOLD_LOAD=4.0       # Load average (1 menit)

# --- Layanan yang Dipantau ---
SERVICES=("ssh" "cron" "rsyslog" "ufw")

# --- Email Administrator (dummy) ---
ADMIN_EMAIL="admin@kelompok.local"

# --- Pengaturan Backup ---
BACKUP_RETENTION_DAYS=7          # Simpan backup selama N hari
BACKUP_DIRS=("/etc" "/home" "/var/log")   # Direktori yang di-backup
BACKUP_COMPRESS="gzip"           # Metode kompresi: gzip / bzip2 / xz

# --- Pengaturan Log ---
LOG_FILE="${LOG_DIR}/admin_suite.log"
LOG_MAX_SIZE_MB=10               # Rotate log jika melebihi ukuran ini
LOG_ROTATE_KEEP=5                # Jumlah file log lama yang disimpan

# --- Pengaturan Cron ---
MONITOR_CRON_SCHEDULE="*/15 * * * *"     # Setiap 15 menit
BACKUP_CRON_SCHEDULE="0 2 * * *"         # Setiap hari pukul 02:00
CLEANUP_CRON_SCHEDULE="0 3 * * 0"        # Setiap Minggu pukul 03:00

# --- Warna Terminal ---
C_RED='\033[0;31m'
C_GREEN='\033[0;32m'
C_YELLOW='\033[1;33m'
C_BLUE='\033[0;34m'
C_CYAN='\033[0;36m'
C_WHITE='\033[1;37m'
C_RESET='\033[0m'
C_BOLD='\033[1m'

# --- Versi Suite ---
SUITE_VERSION="1.0.0"
SUITE_DATE="2025"

# --- Pastikan direktori penting ada ---
mkdir -p "${LOG_DIR}" "${BACKUP_DIR}" "${SUMMARY_DIR}"
