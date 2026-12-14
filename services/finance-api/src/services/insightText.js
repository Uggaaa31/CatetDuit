'use strict';

/**
 * Aturan kapan insight proaktif layak dikirim dan bagaimana kepalanya.
 *
 * Tanpa penjaga ini, AI tetap menulis "pengeluaran Rp 0, disiplin sekali"
 * saat belum ada catatan sama sekali — pesan yang membingungkan penerima.
 */

const RUPIAH_MIN = 1;

function hasWeeklyData(data) {
  return Boolean(data) && Number(data.total_pengeluaran_siklus || 0) >= RUPIAH_MIN;
}

function hasNightlyData(data) {
  return Boolean(data) && Number(data.pengeluaran_hari_ini || 0) > 0;
}

function buildWeeklyHeader(data) {
  const sisa = Number(data && data.sisa_hari_ke_gajian);
  const sisaText = Number.isFinite(sisa) ? ` (sisa ${sisa} hari ke gajian)` : '';
  return `▮ *INSIGHT MINGGUAN*\n⏰ Siklus: ${(data && data.periode_siklus) || '-'}${sisaText}\n\n`;
}

function buildNightlyHeader() {
  return '☾ *REKAP MALAM (22:30)*\n\n';
}

module.exports = { hasWeeklyData, hasNightlyData, buildWeeklyHeader, buildNightlyHeader };
