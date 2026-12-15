'use strict';

/**
 * Menentukan kata kunci aturan kategori dari frasa koreksi user.
 *
 * Dipakai saat user mengoreksi kategori sebuah transaksi: koreksinya disimpan
 * sebagai aturan, supaya transaksi berikutnya dengan kata kunci yang sama
 * langsung masuk kantong yang benar (lihat ruleService.applyRules).
 *
 * shortcut: satu kata terpanjang (>=3 huruf), bukan frasa utuh, karena aturan
 * dicocokkan dengan `includes` ke keterangan transaksi. Kalau nanti terlalu
 * luas/terlalu sempit, ganti heuristik di sini - bukan di pemanggil.
 */

// Kata yang tidak berguna sebagai kata kunci: bulan, kata sambung, kata umum.
const ABAIKAN = new Set([
  'januari', 'jan', 'februari', 'feb', 'maret', 'mar', 'april', 'apr', 'mei',
  'juni', 'jun', 'juli', 'jul', 'agustus', 'ags', 'agt', 'september', 'sep', 'sept',
  'oktober', 'okt', 'november', 'nov', 'desember', 'des',
  'transaksi', 'catatan', 'kategori', 'pos', 'pada', 'bulan', 'yang', 'untuk', 'uang',
  'ubah', 'ganti', 'edit', 'jadi', 'menjadi', 'salah', 'tadi', 'barusan', 'semua', 'ini', 'itu',
  'bulanan', 'harian', 'mingguan', 'belanja',
]);

function kataKunciAturan(frasa) {
  const kata = String(frasa || '')
    .toLowerCase()
    .match(/[a-z]{3,}/g) || [];
  const kandidat = kata.filter((k) => !ABAIKAN.has(k));
  if (kandidat.length === 0) return '';
  // Terpanjang menang; bila sama panjang, yang lebih dulu disebut user.
  return kandidat.reduce((pilih, k) => (k.length > pilih.length ? k : pilih), kandidat[0]);
}

module.exports = { kataKunciAturan };
