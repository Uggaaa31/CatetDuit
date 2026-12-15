'use strict';

/**
 * Ringkasan pemakaian dari berkas usage-*.jsonl yang ditulis src/services/usageLog.js.
 *
 * Jalankan di dalam kontainer:
 *   docker exec catatduit_finance_api node scripts/usageReport.js
 *
 * Keluaran: perintah yang paling sering dipakai, perintah yang belum pernah
 * dipakai (kandidat dihapus), jumlah transaksi, dan porsi pesan yang jatuh ke AI.
 */

const fs = require('fs');
const path = require('path');
const { DIR } = require('../src/services/usageLog');

function bacaSemua() {
  if (!fs.existsSync(DIR)) return [];
  const rows = [];
  for (const nama of fs.readdirSync(DIR).filter((f) => f.endsWith('.jsonl')).sort()) {
    for (const baris of fs.readFileSync(path.join(DIR, nama), 'utf8').split('\n')) {
      if (!baris.trim()) continue;
      try {
        rows.push(JSON.parse(baris));
      } catch {
        // satu baris rusak tidak boleh menggagalkan laporan
      }
    }
  }
  return rows;
}

// Daftar aksi yang benar-benar ditangani webhook, dibaca dari kode supaya
// laporan tidak perlu daftar manual yang cepat basi.
function aksiTerdaftar() {
  const src = fs.readFileSync(path.join(__dirname, '..', 'src', 'routes', 'webhook.js'), 'utf8');
  return [...new Set([...src.matchAll(/action === '([a-z_]+)'/g)].map((m) => m[1]))].sort();
}

function hitung(rows, predikat) {
  const map = new Map();
  for (const r of rows.filter(predikat)) {
    const key = r.action || '(tidak dikenali)';
    map.set(key, (map.get(key) || 0) + 1);
  }
  return [...map.entries()].sort((a, b) => b[1] - a[1]);
}

const rows = bacaSemua();
if (rows.length === 0) {
  console.log('Belum ada catatan pemakaian di ' + DIR);
  process.exit(0);
}

const pesan = rows.filter((r) => r.kind === 'message');
const transaksi = rows.filter((r) => r.kind === 'transaction');
const ai = rows.filter((r) => r.kind === 'ai');
const hari = new Set(pesan.map((r) => String(r.at).slice(0, 10)));

console.log(`Periode: ${pesan[0].at.slice(0, 10)} s/d ${pesan[pesan.length - 1].at.slice(0, 10)} (${hari.size} hari aktif)`);
console.log(`Pesan teks dikenali parser: ${pesan.length}`);
console.log(`Transaksi tersimpan: ${transaksi.reduce((n, r) => n + (r.items || 0), 0)} dari ${transaksi.length} aksi simpan`);
console.log(`Panggilan AI: ${ai.length} (berhasil ${ai.filter((r) => r.ok).length})`);

console.log('\nPerintah/aksi terpakai:');
for (const [aksi, n] of hitung(pesan, (r) => r.command)) {
  console.log(`  ${String(n).padStart(4)}x  ${aksi}`);
}

const dipakai = new Set(pesan.map((r) => r.action).filter(Boolean));
const belum = aksiTerdaftar().filter((a) => !dipakai.has(a));
console.log(`\nTerdaftar di kode tapi belum pernah muncul (${belum.length}):`);
console.log('  ' + (belum.join(', ') || '(tidak ada)'));

const takDikenali = pesan.filter((r) => !r.action).length;
console.log(`\nPesan tanpa aksi yang dikenali: ${takDikenali} (${Math.round((takDikenali / pesan.length) * 100)}%)`);
