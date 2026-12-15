#!/usr/bin/env bash
# Pasang/perbarui CatetDuit di server: bersihkan sisa kontainer, cek prasyarat, lalu naikkan stack.
# Pemakaian:  bash scripts/deploy.sh
# Data aman: volume (termasuk *_postgres_data) tidak pernah dihapus di sini.

set -eu

cd "$(dirname "$0")/.." || exit 1
proyek=${COMPOSE_PROJECT_NAME:-$(basename "$(pwd)" | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9_-')}

# 1. Kontainer bernama tetap dari folder/proyek lain -> penyebab error
#    "Conflict. The container name ... is already in use".
for nama in catatduit_postgres catatduit_whatsapp_gateway catatduit_finance_api catatduit_ocr_service; do
  if docker inspect "$nama" >/dev/null 2>&1; then
    proyek_kontainer=$(docker inspect "$nama" --format '{{index .Config.Labels "com.docker.compose.project"}}' 2>/dev/null || true)
    if [ -n "$proyek_kontainer" ] && [ "$proyek_kontainer" != "$proyek" ]; then
      echo "Hapus kontainer lama bernama tetap (versi sebelum container_name dilepas): $nama"
      docker rm -f "$nama" >/dev/null
    fi
  fi
done

# 2. Prasyarat
bash scripts/preflight.sh

# 3. Naikkan stack (tanpa -v: volume/database tidak disentuh)
docker compose up -d --build
docker compose ps
