# HANDOFF.md - Estafet antar-agent

File hidup. Tiap agent (Codex/Gemini/Claude) update setelah bekerja. Baca dulu sebelum mulai.
Aturan main ada di AGENTS.md. Riwayat lengkap di CLAUDE.md (Update Log).
Catatan: file ini sengaja ASCII saja supaya aman di semua editor/tool.

## Status terakhir - 2026-06-15
- Build / lint / test: HIJAU (41 tests pass).
- App jalan lokal (offline-first). Backend = scaffolded, belum aktif (docs/BACKEND.md).
- Keuangan terpusat di src/utils/finance.js; storage terpusat di src/services/dataStore.js.
- git: branch master, baseline commit ada. JANGAN push ke remote tanpa izin owner.

## Perubahan belum di-commit (review/merge dulu)
- src/pages/Dashboard.jsx - tutup kebocoran finance (PROFIT_SHARE_RATIO, getUnitSellValue); hapus rupiahToNumber.
- src/components/InternalTemplates.jsx - sambungkan getMiphoneStorageBytes dari dataStore; file [RAWAN], review sebelum commit.
- Catatan: Dashboard.jsx adalah file [RAWAN] dan tidak disentuh Codex pada quick-win berikutnya.

## Hasil audit 3-agent (2026-06-15) - sudah di-cross-verify
- Gemini (web) = HALUSINASI, abaikan. Gemini (CLI di folder) = valid (kebocoran finance Dashboard).
- Codex = akurat. Temuan Codex:
  1. getMiphoneStorageBytes() di InternalTemplates akses window.localStorage langsung -> helper sudah ditambah di dataStore.js; pemanggil UI tampak sudah dipindah di working tree oleh agent lain dan perlu review/commit terpisah karena InternalTemplates.jsx file [RAWAN].
  2. Hapus sw.js root (basi, v8) - SELESAI; yang aktif public/sw.js (v9).
  3. WhatsApp hardcoded di src/pages/Detail.jsx -> SELESAI, ambil dari storeProfile.
  4. ID Date.now()/increment -> crypto.randomUUID() (penting saat sync multi-device).
  5. manifest: tambah ikon 512 + maskable - SELESAI.
- Temuan Claude yang BELUM dikerjakan: Priv PIN gate (skrg kosmetik), clearSession() saat reset data, test logika (dataStore/invoice/kas), pecah monolit.

## Aturan kolaborasi aktif
AGENTS.md adalah aturan kanonik. GEMINI.md dan CLAUDE.md adalah adaptor/konteks per-agent dan tidak boleh bertentangan dengan AGENTS.md.
Audit Codex dan Gemini CLI sudah masuk dan sudah di-cross-verify owner.

## Agent yang terlibat
- Claude (Claude Code) - baca CLAUDE.md. Drafter aturan + implementasi.
- Codex (OpenAI) - baca AGENTS.md.
- Gemini Pro (Gemini CLI) - baca GEMINI.md.
- Semua tunduk pada aturan kanonik di AGENTS.md. Owner (Rezky) = konduktor.

## Sedang dikerjakan / JANGAN disentuh
- (kosong - semua file bebas diklaim)

> Untuk klaim: tambahkan baris "- [nama-agent] sedang di <file> - <tujuan> (mulai <tanggal>)".
> File [RAWAN] dan [KONTRAK] di peta bawah WAJIB diklaim/dikoordinasi dulu.

## Berikutnya (roadmap, belum dikerjakan)
1. Aktifkan backend - butuh kredensial Google + Netlify dari owner (Rezky). Langkah di docs/BACKEND.md 1-7.
2. Pindah foto ke Google Drive (foto unit + bukti Mitra) -> tutup risiko kuota localStorage permanen.
3. Pecah file monolit bertahap via barrel src/templates/index.js:
   InternalTemplates.jsx & Dashboard.jsx -> satu komponen per file. Jaga test tetap hijau tiap langkah.
4. (opsional) Tambah test untuk: routing TemplateOutlet, pembuatan invoice, saldo kas.

## Peta kepemilikan file (anti-konflik)
| Tingkat | File | Catatan |
|---------|------|---------|
| [RAWAN] klaim dulu | src/pages/Dashboard.jsx, src/components/InternalTemplates.jsx | File besar, banyak fitur |
| [RAWAN] klaim dulu | src/App.jsx, src/main.jsx | Root state machine + entry point |
| [RAWAN] klaim dulu | src/App.css, src/index.css | CSS dipakai bersama; append di akhir file -> konflik |
| [RAWAN] klaim dulu | public/sw.js, netlify.toml | Service worker & config deploy |
| [KONTRAK] koordinasi dulu | src/services/* (dataStore, syncEngine, api, auth) | Kontrak arsitektur; perubahan merembet ke banyak modul |
| [AMAN] paralel | src/utils/* (+ *.test.js) | Logika murni, mudah dites |
| [AMAN] paralel | src/data/* | Seed & menu |
| [AMAN] paralel | netlify/functions/* | Backend serverless |

## Konvensi commit
"area: ringkas perubahan" - kecil & fokus. Sertakan hasil test di deskripsi PR/commit kalau memungkinkan.
