#!/usr/bin/env bash
# Pemeriksaan sebelum `docker compose up` di server/VPS.
# Pemakaian:  bash scripts/preflight.sh
# Tidak mengubah apa pun — hanya memeriksa dan mencetak perintah perbaikan.

set -u

MERAH=''; KUNING=''; HIJAU=''; NORMAL=''
if [ -t 1 ]; then MERAH=$(printf '\033[31m'); KUNING=$(printf '\033[33m'); HIJAU=$(printf '\033[32m'); NORMAL=$(printf '\033[0m'); fi
gagal=0
ok() { printf '%s  OK  %s%s\n' "$HIJAU" "$NORMAL" "$1"; }
warn() { printf '%s WARN %s%s\n' "$KUNING" "$NORMAL" "$1"; }
err() { printf '%s GAGAL%s %s\n' "$MERAH" "$NORMAL" "$1"; gagal=$((gagal + 1)); }

cd "$(dirname "$0")/.." || exit 1
# Nama proyek compose: sama dengan aturan docker (huruf kecil, hanya a-z0-9_-),
# kecuali di-set lewat COMPOSE_PROJECT_NAME.
proyek=${COMPOSE_PROJECT_NAME:-$(basename "$(pwd)" | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9_-')}
echo "== Pemeriksaan deploy CatetDuit (folder: $proyek) =="

# 1. Docker & Compose
if ! command -v docker >/dev/null 2>&1; then
  err "docker tidak ada di PATH. Install Docker Engine dulu."
else
  ok "docker: $(docker --version 2>/dev/null | cut -d, -f1)"
  if docker info >/dev/null 2>&1; then
    ok "daemon docker berjalan"
  else
    err "tidak bisa menghubungi daemon docker (jalankan sebagai root atau tambahkan user ke grup docker)"
  fi
  if docker compose version >/dev/null 2>&1; then
    ok "docker compose: $(docker compose version --short 2>/dev/null)"
  else
    err "plugin 'docker compose' tidak ada (yang lama 'docker-compose' tidak dipakai skrip ini)"
  fi
fi

# 2. .env
if [ -f .env ]; then
  ok ".env ada"
  if grep -q "$(printf '\r')" .env 2>/dev/null; then
    err ".env memakai akhir baris CRLF (diedit di Windows). Nilai akan terbaca dengan karakter \\r, mis. login DB gagal. Perbaiki dengan: sed -i 's/\\r\$//' .env"
  fi
else
  err ".env belum ada. Jalankan: cp .env.example .env lalu isi ALLOWED_NUMBERS dan GEMINI_API_KEY"
fi

ambil_env() {
  [ -f .env ] || return 0
  grep -E "^$1=" .env 2>/dev/null | head -1 | cut -d= -f2- | tr -d '\r"' | xargs 2>/dev/null
}

if [ -f .env ]; then
  for kunci in ALLOWED_NUMBERS PRIMARY_USER_NUMBER; do
    nilai=$(ambil_env "$kunci")
    if [ -n "$nilai" ]; then ok "$kunci terisi"; else err "$kunci masih kosong di .env"; fi
  done
  if [ -n "$(ambil_env GEMINI_API_KEY)" ]; then
    ok "GEMINI_API_KEY terisi (OCR & AI aktif)"
  else
    warn "GEMINI_API_KEY kosong: OCR struk dan asisten AI tidak akan jalan (bot tetap bisa mencatat manual)"
  fi
fi

# 2b. Penanda konflik merge yang tertinggal (kompose jadi tidak bisa dibaca)
for berkas in docker-compose.yml .env.example; do
  if [ -f "$berkas" ] && grep -nE '^(<<<<<<<|=======|>>>>>>>)' "$berkas" >/dev/null 2>&1; then
    err "$berkas masih berisi penanda konflik merge (<<<<<<< / ======= / >>>>>>>). Rapikan dulu."
  fi
done

# 3. Port bentrok (dengan kontainer proyek ini sendiri atau proses lain di server)
for port in 3000 3001 8000; do
  pemilik=$(docker ps --filter "publish=$port" --format '{{.Names}}' 2>/dev/null | head -1)
  bentrok=''
  if command -v ss >/dev/null 2>&1; then
    bentrok=$(ss -ltn 2>/dev/null | awk -v p=":$port$" '$4 ~ p {print $4; exit}')
  elif command -v netstat >/dev/null 2>&1; then
    bentrok=$(netstat -ltn 2>/dev/null | awk -v p=":$port$" '$4 ~ p {print $4; exit}')
  fi
  if [ -n "$pemilik" ]; then
    warn "port $port dipakai kontainer '$pemilik' (normal kalau stack ini sudah berjalan)"
  elif [ -n "$bentrok" ]; then
    err "port $port dipakai program lain di server ini. Hentikan program itu atau ubah port/BIND_HOST"
  else
    ok "port $port bebas"
  fi
done

# 4. Kontainer sisa dari folder/proyek lain (penyebab umum error 'container name is already in use')
sisa=''
for nama in catatduit_postgres catatduit_whatsapp_gateway catatduit_finance_api catatduit_ocr_service; do
  if docker inspect "$nama" >/dev/null 2>&1; then
    proyek_kontainer=$(docker inspect "$nama" --format '{{index .Config.Labels "com.docker.compose.project"}}' 2>/dev/null)
    if [ "$proyek_kontainer" != "$proyek" ]; then
      sisa="$sisa $nama"
    fi
  fi
done
if [ -n "$sisa" ]; then
  warn "masih ada kontainer lama bernama tetap:$sisa"
  echo "     (dari versi sebelum container_name dilepas). Hapus sekali saja:  docker rm -f$sisa"
else
  ok "tidak ada kontainer bentrok nama"
fi

# 5. Volume postgres lama: password di .env harus sama
if docker volume inspect "${proyek}_postgres_data" >/dev/null 2>&1; then
  warn "volume ${proyek}_postgres_data sudah ada. DB_PASSWORD di .env HARUS sama dengan saat volume dibuat,"
  echo "     kalau tidak, postgres menolak start (error 'password authentication failed')."
fi

# 6. RAM & disk untuk build
if [ -r /proc/meminfo ]; then
  total_mb=$(awk '/MemTotal/ {printf "%d", $2/1024}' /proc/meminfo)
  if [ "$total_mb" -lt 1800 ] 2>/dev/null; then
    warn "RAM ${total_mb}MB. Build 4 image bisa kehabisan memori (proses terbunuh / exit 137)."
    echo "     Tambahkan swap dulu, mis:  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile"
  else
    ok "RAM ${total_mb}MB"
  fi
fi
sisa_disk=$(df -Pm . 2>/dev/null | awk 'NR==2 {print $4}')
if [ -n "${sisa_disk:-}" ] && [ "$sisa_disk" -lt 5000 ] 2>/dev/null; then
  warn "ruang disk tersisa ${sisa_disk}MB. Image butuh ~3GB + volume data."
else
  [ -n "${sisa_disk:-}" ] && ok "ruang disk ${sisa_disk}MB"
fi

echo
if [ "$gagal" -gt 0 ]; then
  echo "Ada $gagal masalah yang harus dibereskan dulu (lihat baris GAGAL)."
  exit 1
fi
echo "Siap. Lanjutkan dengan:"
echo "  docker compose up -d --build"
echo "  docker compose ps"
echo "  docker compose logs -f whatsapp-gateway   # ambil QR / cek koneksi"
