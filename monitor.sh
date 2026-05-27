#!/bin/bash
# =============================================================================
# monitor.sh — Monitoring Komprehensif: Disk, Memory, CPU, Network, Layanan
# Bagian dari Server Administration Suite
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/config.sh"
source "${SCRIPT_DIR}/lib_utils.sh"

# =============================================================================
# FUNGSI INTERNAL: _monitor_disk()
# Memantau penggunaan semua partisi disk yang di-mount.
# =============================================================================
_monitor_disk() {
    cetak_header "Monitor Disk"
    log INFO "Memulai pemeriksaan disk..."

    local ada_alert=0
    local ringkasan=""

    echo -e "  ${C_BOLD}Filesystem               Ukuran  Terpakai  Tersedia  Pakai%  Mount${C_RESET}"
    cetak_separator

    while IFS= read -r baris; do
        local pct mount fs size used avail
        # Ambil kolom: filesystem size used avail pct mount
        fs=$(echo "${baris}" | awk '{print $1}')
        size=$(echo "${baris}" | awk '{print $2}')
        used=$(echo "${baris}" | awk '{print $3}')
        avail=$(echo "${baris}" | awk '{print $4}')
        pct=$(echo "${baris}" | awk '{print $5}' | tr -d '%')
        mount=$(echo "${baris}" | awk '{print $6}')

        # Tampilkan dengan warna berdasarkan threshold
        if (( pct >= THRESHOLD_DISK )); then
            echo -e "  ${C_RED}${baris}${C_RESET}"
            kirim_alert "Disk Penuh: ${mount}" \
                "Partisi ${mount} (${fs}) telah mencapai ${pct}% (${used}/${size})."
            ada_alert=1
        elif (( pct >= THRESHOLD_DISK - 10 )); then
            echo -e "  ${C_YELLOW}${baris}${C_RESET}"
        else
            echo -e "  ${C_GREEN}${baris}${C_RESET}"
        fi

        ringkasan+="  Disk ${mount}: ${pct}% terpakai (${used}/${size})\n"

    done < <(df -h --output=source,size,used,avail,pcent,target 2>/dev/null | tail -n +2 | grep -v tmpfs | grep -v udev)

    [[ "${ada_alert}" -eq 0 ]] && log OK "Semua partisi disk dalam kondisi normal."
    echo "${ringkasan}"
}

# =============================================================================
# FUNGSI INTERNAL: _monitor_memory()
# Memantau penggunaan RAM dan swap.
# =============================================================================
_monitor_memory() {
    cetak_header "Monitor Memory"
    log INFO "Memulai pemeriksaan memory..."

    local total used free shared buff_cache available pct_used
    read total used free shared buff_cache available < <(free -b | awk '/^Mem:/{print $2,$3,$4,$5,$6,$7}')

    pct_used=$(awk "BEGIN {printf \"%.1f\", ${used}*100/${total}}")
    local pct_int=${pct_used%.*}

    echo -e "  ${C_BOLD}RAM:${C_RESET}"
    echo -e "    Total     : $(format_ukuran ${total})"
    echo -e "    Terpakai  : $(format_ukuran ${used}) (${pct_used}%)"
    echo -e "    Tersedia  : $(format_ukuran ${available})"
    echo -e "    Buffer/Cache : $(format_ukuran ${buff_cache})"
    cetak_separator

    # Swap
    local stotal sused sfree spct
    read stotal sused sfree < <(free -b | awk '/^Swap:/{print $2,$3,$4}')
    if (( stotal > 0 )); then
        spct=$(awk "BEGIN {printf \"%.1f\", ${sused}*100/${stotal}}")
        echo -e "  ${C_BOLD}SWAP:${C_RESET}"
        echo -e "    Total     : $(format_ukuran ${stotal})"
        echo -e "    Terpakai  : $(format_ukuran ${sused}) (${spct}%)"
        echo -e "    Tersedia  : $(format_ukuran ${sfree})"
    fi

    if (( pct_int >= THRESHOLD_MEM )); then
        log WARN "Penggunaan memory tinggi: ${pct_used}%"
        kirim_alert "Memory Tinggi" \
            "Penggunaan RAM mencapai ${pct_used}% (${used}/${total} bytes)."
    else
        log OK "Memory normal: ${pct_used}% terpakai."
    fi
}

# =============================================================================
# FUNGSI INTERNAL: _monitor_cpu()
# Memantau penggunaan CPU dan load average.
# =============================================================================
_monitor_cpu() {
    cetak_header "Monitor CPU"
    log INFO "Memulai pemeriksaan CPU..."

    # Hitung CPU usage dengan membandingkan dua snapshot /proc/stat
    local cpu_usage
    cpu_usage=$(top -bn1 | grep "Cpu(s)" | awk '{print $2 + $4}' | cut -d. -f1)

    # Load average
    local load1 load5 load15
    read load1 load5 load15 _ < /proc/loadavg

    # Jumlah core
    local cores
    cores=$(nproc 2>/dev/null || grep -c ^processor /proc/cpuinfo)

    # Informasi CPU
    local cpu_model
    cpu_model=$(grep "model name" /proc/cpuinfo | head -1 | cut -d: -f2 | sed 's/^ //')

    echo -e "  ${C_BOLD}Prosesor  :${C_RESET} ${cpu_model:-N/A}"
    echo -e "  ${C_BOLD}Jumlah Core :${C_RESET} ${cores}"
    cetak_separator
    echo -e "  ${C_BOLD}CPU Usage   :${C_RESET} ${cpu_usage}%"
    echo -e "  ${C_BOLD}Load Avg    :${C_RESET} ${load1} (1m)  ${load5} (5m)  ${load15} (15m)"

    # Proses top 5 berdasarkan CPU
    echo -e "\n  ${C_BOLD}Top 5 Proses (CPU):${C_RESET}"
    cetak_separator
    ps aux --sort=-%cpu | awk 'NR==1{print "  "$0} NR>1 && NR<=6{print "  "$0}' 2>/dev/null

    # Alert CPU
    if (( cpu_usage >= THRESHOLD_CPU )); then
        log WARN "Penggunaan CPU tinggi: ${cpu_usage}%"
        kirim_alert "CPU Tinggi" "Penggunaan CPU mencapai ${cpu_usage}%."
    else
        log OK "CPU normal: ${cpu_usage}% digunakan."
    fi

    # Alert load average
    local load_check
    load_check=$(awk "BEGIN {print (${load1} >= ${THRESHOLD_LOAD}) ? 1 : 0}")
    if [[ "${load_check}" -eq 1 ]]; then
        log WARN "Load average tinggi: ${load1}"
        kirim_alert "Load Average Tinggi" "Load average 1 menit: ${load1} (threshold: ${THRESHOLD_LOAD})"
    fi
}

# =============================================================================
# FUNGSI INTERNAL: _monitor_network()
# Memantau statistik antarmuka jaringan.
# =============================================================================
_monitor_network() {
    cetak_header "Monitor Jaringan"
    log INFO "Memulai pemeriksaan jaringan..."

    echo -e "  ${C_BOLD}Antarmuka Jaringan Aktif:${C_RESET}"
    cetak_separator

    # Tampilkan semua antarmuka dengan IP
    ip -o addr show 2>/dev/null | awk '{print $2, $4}' | while read -r iface addr; do
        printf "  %-15s : %s\n" "${iface}" "${addr}"
    done

    echo -e "\n  ${C_BOLD}Statistik RX/TX per Antarmuka:${C_RESET}"
    cetak_separator

    local net_file="/proc/net/dev"
    if [[ -f "${net_file}" ]]; then
        printf "  %-12s  %15s  %15s\n" "Antarmuka" "RX (bytes)" "TX (bytes)"
        tail -n +3 "${net_file}" | while IFS=: read -r iface stats; do
            iface="${iface// /}"
            [[ "${iface}" == "lo" ]] && continue
            local rx tx
            rx=$(echo "${stats}" | awk '{print $1}')
            tx=$(echo "${stats}" | awk '{print $9}')
            printf "  %-12s  %15s  %15s\n" \
                "${iface}" "$(format_ukuran ${rx})" "$(format_ukuran ${tx})"
        done
    fi

    # Koneksi aktif
    echo -e "\n  ${C_BOLD}Koneksi TCP Aktif (ringkasan):${C_RESET}"
    cetak_separator
    ss -s 2>/dev/null | head -6 | sed 's/^/  /'

    log OK "Pemeriksaan jaringan selesai."
}

# =============================================================================
# FUNGSI INTERNAL: _monitor_layanan()
# Memeriksa status semua layanan dalam daftar SERVICES.
# =============================================================================
_monitor_layanan() {
    cetak_header "Monitor Layanan (Services)"
    log INFO "Memeriksa status layanan: ${SERVICES[*]}"

    printf "  %-20s  %s\n" "Layanan" "Status"
    cetak_separator

    for service in "${SERVICES[@]}"; do
        if systemctl is-active --quiet "${service}" 2>/dev/null; then
            printf "  %-20s  ${C_GREEN}● AKTIF${C_RESET}\n" "${service}"
            log OK "Layanan ${service}: AKTIF"
        elif systemctl list-units --all --quiet 2>/dev/null | grep -q "${service}"; then
            printf "  %-20s  ${C_RED}✗ MATI${C_RESET}\n" "${service}"
            log WARN "Layanan ${service}: MATI"
            kirim_alert "Layanan Mati: ${service}" \
                "Layanan '${service}' tidak berjalan pada $(hostname) ($(date))."
        else
            printf "  %-20s  ${C_YELLOW}? TIDAK DITEMUKAN${C_RESET}\n" "${service}"
            log WARN "Layanan ${service}: tidak ditemukan di sistem."
        fi
    done
}

# =============================================================================
# FUNGSI: simpan_ringkasan()
# Menyimpan ringkasan hasil monitoring ke file teks.
# =============================================================================
simpan_ringkasan() {
    local ringkasan_file="${SUMMARY_DIR}/monitor_$(date '+%Y%m%d_%H%M%S').txt"
    mkdir -p "${SUMMARY_DIR}"

    {
        echo "========================================================"
        echo "  RINGKASAN MONITORING — $(date '+%Y-%m-%d %H:%M:%S')"
        echo "  Host: $(hostname)"
        echo "========================================================"
        echo ""
        echo "--- DISK ---"
        df -h | grep -v tmpfs | grep -v udev
        echo ""
        echo "--- MEMORY ---"
        free -h
        echo ""
        echo "--- LOAD AVERAGE ---"
        cat /proc/loadavg
        echo ""
        echo "--- LAYANAN ---"
        for svc in "${SERVICES[@]}"; do
            local status
            systemctl is-active --quiet "${svc}" 2>/dev/null && status="AKTIF" || status="MATI"
            echo "  ${svc}: ${status}"
        done
        echo ""
        echo "--- JARINGAN ---"
        ip -o addr show 2>/dev/null | awk '{print $2, $4}'
        echo ""
        echo "========================================================"
    } > "${ringkasan_file}"

    log OK "Ringkasan disimpan: ${ringkasan_file}"
    echo -e "  ${C_GREEN}Ringkasan disimpan ke:${C_RESET} ${ringkasan_file}"
}

# =============================================================================
# FUNGSI UTAMA: jalankan_monitoring()
# Menjalankan semua pemeriksaan secara berurutan.
# =============================================================================
jalankan_monitoring() {
    log INFO "=== Sesi monitoring dimulai ==="
    cek_root

    _monitor_disk
    _monitor_memory
    _monitor_cpu
    _monitor_network
    _monitor_layanan
    simpan_ringkasan

    log INFO "=== Sesi monitoring selesai ==="
    echo -e "\n  ${C_GREEN}${C_BOLD}Monitoring selesai. Semua hasil tersimpan di log.${C_RESET}\n"
}

# Jalankan langsung jika script dipanggil sendiri (bukan di-source)
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    jalankan_monitoring
fi
