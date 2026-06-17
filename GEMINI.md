# GEMINI.md - Konteks untuk Gemini (CLI / Pro)

Proyek: Makassar iPhone - PWA React 19 + Vite, mobile-first, offline-first, data di localStorage
(backend scaffolded, belum aktif - docs/BACKEND.md). Toko iPhone second milik Rezky.
Catatan: file ini sengaja ASCII saja supaya aman di semua editor/tool.

## Sumber aturan
Aturan kerja lengkap & protokol kolaborasi ada di AGENTS.md (kanonik untuk semua agent).
Patuhi AGENTS.md. File ini hanya adaptor + rangkuman wajib.

## Wajib (jangan dilanggar)
1. Sebelum dianggap selesai: `npm run build`, `npm run lint`, `npm test` harus HIJAU (37 tests).
2. Modal/laba/bagi-hasil hanya lewat src/utils/finance.js (jangan hitung x0.82 / x0.18 / price-850k manual).
3. Storage: komponen jangan akses window.localStorage langsung. Data toko WAJIB lewat
   src/services/dataStore.js. PENGECUALIAN: src/services/auth.js memang akses storage sendiri untuk
   session/lockout sampai auth pindah backend - jangan tiru di tempat lain.
4. CSS variables hanya di src/index.css. Tema navy-gold, max-width 520px - jangan diubah.
5. Update CLAUDE.md (Update Log) + HANDOFF.md setelah selesai bekerja.
6. Jangan hidupkan kembali dead code yang sudah dihapus (DetailUnit/InvoicePreview/PaymentModal/PinModal/FormScreen).
7. Rahasia jangan di-commit (.env sudah di-.gitignore). Jangan push tanpa izin owner.

## Sebelum mulai (protokol kolaborasi)
- Baca HANDOFF.md dulu - hormati klaim agent lain di bagian "Sedang dikerjakan / Jangan disentuh".
- Cek `git diff` / `git log` sebelum edit; jangan overwrite perubahan agent lain. Commit kecil & fokus.
- Klaim/koordinasi dulu file [RAWAN] (Dashboard.jsx, InternalTemplates.jsx, App.jsx, main.jsx, App.css,
  index.css, public/sw.js, netlify.toml) dan [KONTRAK] (src/services/* = dataStore/syncEngine/api/auth).
- Relatif aman paralel: src/utils/*, src/data/*, netlify/functions/*, file *.test.js.

Detail lengkap & peta kepemilikan file: AGENTS.md + HANDOFF.md.
