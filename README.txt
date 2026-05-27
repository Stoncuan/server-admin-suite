================================================================================
  SERVER ADMINISTRATION SUITE — README
  Dokumentasi Instalasi, Penggunaan, dan Referensi Teknis
================================================================================

--------------------------------------------------------------------------------
1. DESKRIPSI PROYEK
--------------------------------------------------------------------------------

Server Administration Suite adalah kumpulan script Bash terintegrasi yang
dirancang untuk menyederhanakan administrasi server Linux. Suite ini menyediakan
antarmuka menu interaktif terpusat untuk monitoring sistem, backup otomatis,
manajemen user, pengelolaan log, dan penjadwalan tugas (cron).

Semua modul berkomunikasi melalui:
  - File konfigurasi terpusat (config.sh)
  - Library fungsi bersama (lib_utils.sh)
  - Log terpusat di direktori logs/
  - Penjadwalan otomatis melalui crontab

--------------------------------------------------------------------------------
2. STRUKTUR FILE
--------------------------------------------------------------------------------

server-admin-suite/
│
├── main_admin.sh     [K-1] Script utama — entry point & menu interaktif
├── config.sh         [K-2] Konfigurasi terpusat (variabel, threshold, path)
├── lib_utils.sh      [K-3] Library fungsi: log(), validasi_input(),
│                           kirim_alert(), format_ukuran()
├── monitor.sh        [K-4] Monitoring: disk, memory, CPU, jaringan, layanan
├── backup.sh         [K-5] Backup otomatis, checksum MD5, laporan ukuran
├── cron_setup.sh     [K-6] Instalasi & manajemen crontab secara programatis
├── README.txt        [K-7] Dokumentasi ini
│
├── logs/             (dibuat otomatis)
│   ├── admin_suite.log
│   ├── alerts.log
│   ├── monitor_cron.log
│   └── backup_cron.log
│
├── backups/          (dibuat otomatis — tempat menyimpan file backup)
└── summaries/        (dibuat otomatis — ringkasan monitoring & laporan backup)

--------------------------------------------------------------------------------
3. PRASYARAT / DEPENDENSI
--------------------------------------------------------------------------------

  Paket sistem yang harus tersedia:
    - bash (>= 4.0)
    - coreutils (df, du, free, stat, date, ls, cp, mv, rm)
    - procps (ps, top, free)
    - tar, gzip (untuk kompresi backup)
    - md5sum (untuk verifikasi checksum)
    - iproute2 (ip, ss) — untuk info jaringan
    - systemctl (systemd) — untuk cek status layanan
    - cron / crontab — untuk penjadwalan otomatis

  Opsional (fitur user management):
    - useradd, userdel, passwd (biasanya sudah ada di shadow-utils)
    - sudo atau akses root (untuk beberapa operasi)

  Cek dependensi secara manual:
    $ which bash tar md5sum df free ip ss crontab systemctl

--------------------------------------------------------------------------------
4. CARA INSTALASI
--------------------------------------------------------------------------------

  Langkah 1 — Download / salin semua file ke server target:
    $ git clone <repo-url> server-admin-suite
    # atau salin folder secara manual ke lokasi yang diinginkan

  Langkah 2 — Masuk ke direktori proyek:
    $ cd server-admin-suite

  Langkah 3 — Beri izin eksekusi ke semua script:
    $ chmod +x main_admin.sh monitor.sh backup.sh cron_setup.sh lib_utils.sh

  Langkah 4 — (Opsional) Sesuaikan konfigurasi di config.sh:
    $ nano config.sh
    # Ubah BACKUP_DIRS, SERVICES, threshold, dsb. sesuai kebutuhan

  Langkah 5 — Jalankan suite:
    $ ./main_admin.sh
    # Atau dengan sudo jika perlu akses root:
    $ sudo ./main_admin.sh

--------------------------------------------------------------------------------
5. CARA PENGGUNAAN
--------------------------------------------------------------------------------

  Menjalankan menu utama:
    $ ./main_admin.sh

  Menu tersedia:
    [1] Info Sistem    — Tampilkan hostname, OS, CPU, RAM, IP, uptime
    [2] Monitor Sistem — Pantau disk, memory, CPU, jaringan, layanan
    [3] Backup         — Jalankan backup, verifikasi, laporan ukuran, rotasi
    [4] Kelola User    — Tambah, hapus, ubah password, kunci/buka akun
    [5] Lihat Log      — Tampilkan log utama, alert, cron
    [6] Pengaturan Cron— Pasang, verifikasi, hapus cron jobs otomatis
    [0] Keluar

  Menjalankan modul secara terpisah (tanpa menu):
    $ ./monitor.sh          # Jalankan semua monitoring sekaligus
    $ ./backup.sh           # Jalankan semua backup sekaligus
    $ ./cron_setup.sh       # Buka menu manajemen cron

  Memasang cron otomatis secara non-interaktif:
    $ ./cron_setup.sh
    # Pilih opsi [1] Pasang Semua Cron Jobs

--------------------------------------------------------------------------------
6. KONFIGURASI (config.sh)
--------------------------------------------------------------------------------

  Variabel penting yang dapat disesuaikan:

    LOG_DIR            = Direktori tempat semua log disimpan
    BACKUP_DIR         = Direktori tempat file backup disimpan
    THRESHOLD_DISK     = Persentase penggunaan disk untuk trigger alert (default: 80)
    THRESHOLD_MEM      = Persentase penggunaan RAM untuk trigger alert (default: 85)
    THRESHOLD_CPU      = Persentase penggunaan CPU untuk trigger alert (default: 90)
    THRESHOLD_LOAD     = Load average maksimum (default: 4.0)
    SERVICES           = Array nama layanan yang dipantau
    ADMIN_EMAIL        = Email tujuan alert (dummy/simulasi)
    BACKUP_DIRS        = Array direktori yang akan di-backup
    BACKUP_RETENTION_DAYS = Lama menyimpan backup sebelum dihapus rotasi
    MONITOR_CRON_SCHEDULE = Jadwal cron monitoring (format: menit jam hari bulan DOW)
    BACKUP_CRON_SCHEDULE  = Jadwal cron backup

--------------------------------------------------------------------------------
7. PENJELASAN TEKNIS FUNGSI LIBRARY (lib_utils.sh)
--------------------------------------------------------------------------------

  log LEVEL "pesan"
    Mencatat pesan ke file log dengan timestamp dan level (INFO/OK/WARN/ERROR).
    Juga menampilkan ke terminal dengan warna berbeda per level.
    Melakukan rotasi otomatis jika ukuran log melebihi LOG_MAX_SIZE_MB.

  validasi_input "nilai" "pola_regex" "nama_field"
    Memvalidasi input terhadap pola regex. Return 0 jika valid, 1 jika tidak.
    Contoh: validasi_input "${user}" "^[a-z][a-z0-9_]{2,31}$" "username"

  kirim_alert "subjek" "pesan"
    Mencatat alert ke logs/alerts.log dan menampilkan kotak notifikasi di terminal.
    Pada produksi, ini dapat dihubungkan ke sendmail/curl/webhook.

  format_ukuran <bytes>
    Mengonversi angka bytes ke string human-readable (B, KB, MB, GB).
    Contoh: format_ukuran 1073741824  → "1.00 GB"

--------------------------------------------------------------------------------
8. ALUR KERJA OTOMATISASI (CRON)
--------------------------------------------------------------------------------

  Setelah menjalankan opsi Pasang Cron di menu [6], tiga cron job otomatis
  terdaftar di crontab pengguna saat ini:

  */15 * * * *   → monitor.sh   (monitoring setiap 15 menit)
  0 2 * * *      → backup.sh    (backup harian pukul 02:00)
  0 3 * * 0      → cleanup log  (bersihkan log lama setiap Minggu pukul 03:00)

  Semua output cron diarahkan ke file log terpisah di logs/.

--------------------------------------------------------------------------------
9. TROUBLESHOOTING
--------------------------------------------------------------------------------

  Problem: "Permission denied" saat menambah user
  Solusi : Jalankan dengan sudo: $ sudo ./main_admin.sh

  Problem: Crontab tidak terpasang
  Solusi : Pastikan crontab tersedia: $ which crontab
           Jalankan cron_setup.sh sebagai user yang memiliki crontab.

  Problem: Layanan tidak terdeteksi (selalu "tidak ditemukan")
  Solusi : Edit SERVICES di config.sh, sesuaikan dengan layanan aktual di server.

  Problem: Backup gagal (direktori tidak ada)
  Solusi : Edit BACKUP_DIRS di config.sh. Hapus direktori yang tidak ada.

  Problem: Log tidak muncul
  Solusi : Pastikan LOG_DIR dapat ditulis: $ ls -ld logs/

--------------------------------------------------------------------------------
10. ANGGOTA KELOMPOK
--------------------------------------------------------------------------------

  1. [Nama Anggota 1]  — NIM: XXXXXXXXX
  2. [Nama Anggota 2]  — NIM: XXXXXXXXX
  3. [Nama Anggota 3]  — NIM: XXXXXXXXX
  4. [Nama Anggota 4]  — NIM: XXXXXXXXX

  Mata Kuliah  : Administrasi Sistem 
  Program Studi: [Nama Program Studi]
  Universitas  : [Nama Universitas]
  Tahun        : 2025

================================================================================
  END OF README
================================================================================
