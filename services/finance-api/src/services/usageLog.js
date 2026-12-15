'use strict';

const fs = require('fs');
const path = require('path');

/**
 * Catatan pemakaian ringan: satu baris JSON per kejadian, ditulis ke berkas
 * (bukan tabel DB) supaya tidak perlu perubahan schema. Dipakai untuk menjawab
 * "perintah mana yang benar-benar dipakai" sebelum memangkas/menambah fitur.
 *
 * Sengaja memakai appendFileSync: satu pengguna, satu baris ~120 byte, dan
 * pencatatan statistik tidak boleh menahan atau menggagalkan balasan.
 */

const DIR = path.join(process.env.MEDIA_DIR || path.join(__dirname, '..', '..', 'media'), 'usage');

function logUsage(entry) {
  try {
    fs.mkdirSync(DIR, { recursive: true });
    const at = new Date().toISOString();
    const baris = JSON.stringify({ at, ...entry }) + '\n';
    fs.appendFileSync(path.join(DIR, `usage-${at.slice(0, 7)}.jsonl`), baris);
  } catch (err) {
    console.warn('[usageLog] gagal mencatat pemakaian:', err.message);
  }
}

module.exports = { logUsage, DIR };
