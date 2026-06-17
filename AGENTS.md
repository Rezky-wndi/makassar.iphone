# AGENTS.md - Aturan untuk AI Coding Agent (Codex, Gemini, Claude, dll)

File ini dibaca agent AI yang bekerja di repo ini. Referensi mendalam: CLAUDE.md.
Tujuannya: semua agent main dengan aturan yang sama supaya hasilnya konsisten, bukan "gaya sendiri-sendiri".

File konteks per agent (semua tunduk pada aturan di SINI):
AGENTS.md (ini) = sumber aturan kanonik | Claude baca CLAUDE.md | Gemini baca GEMINI.md |
Codex baca AGENTS.md. CLAUDE.md & GEMINI.md hanya mengacu ke aturan ini - jangan bikin aturan
yang bertentangan. Kalau ada perubahan aturan, ubah AGENTS.md lalu selaraskan yang lain.

Catatan: file ini sengaja ASCII saja (tanpa emoji/karakter khusus) supaya aman di semua editor/tool.

## Proyek singkat
Makassar iPhone - PWA React 19 + Vite, mobile-first, offline-first, data di localStorage
(backend belum aktif, scaffolding siap - lihat docs/BACKEND.md). Toko iPhone second milik Rezky.

## Aturan WAJIB (non-negotiable)

1. Selalu hijau. Sebelum menganggap tugas selesai, jalankan & pastikan lulus semua:
   `npm run build`, `npm run lint`, `npm test` (saat ini 37 tests pass). Jangan commit kalau ada yang merah.
2. Keuangan satu sumber. Semua modal/laba/bagi-hasil lewat src/utils/finance.js
   (getUnitModal, getInvoiceModal, getUnitProfit, getUnitSource).
   JANGAN hitung x0.82 / x0.18 / price-850k manual.
3. Storage: KOMPONEN JANGAN akses window.localStorage langsung.
   - Data toko (catalog, invoices, kas, mitra, family, priv, settings, store profile) WAJIB lewat
     src/services/dataStore.js (readJSON/writeJSON/exportAll/importAll/resetAll). Ini seam migrasi backend.
   - PENGECUALIAN SEMENTARA: src/services/auth.js boleh akses storage sendiri untuk SESSION
     (sessionStorage) dan counter LOCKOUT (localStorage), sampai auth pindah ke backend.
     Jangan tiru pola akses langsung ini di tempat lain.
4. CSS variables hanya di src/index.css. Jangan tambah :root di file lain. Tema navy-gold,
   max-width 520px - identitas visual, jangan diubah.
5. Update CLAUDE.md (tabel Update Log) setiap selesai tugas. Catat apa yang berubah + hasil test.
6. Jangan hidupkan kembali dead code yang sudah dihapus (DetailUnit/InvoicePreview/PaymentModal/PinModal/
   FormScreen). Routing layar lewat TemplateOutlet di Dashboard.jsx.
7. Rahasia jangan di-commit. Kredensial backend hanya di .env (sudah di-.gitignore) / env Netlify.

## Protokol kolaborasi multi-agent

- Sebelum mulai: baca HANDOFF.md bagian "Sedang dikerjakan / Jangan disentuh". Hormati klaim agent lain.
- Commit kecil & fokus, pesan jelas (apa + kenapa) supaya agent lain bisa review diff.
- Cek dulu sebelum edit: jalankan `git diff` / `git log`. JANGAN overwrite perubahan agent lain.
- Setelah selesai: update HANDOFF.md (yang dikerjakan + langkah berikutnya) dan CLAUDE.md Update Log.

### Zona file (peta lengkap + status klaim ada di HANDOFF.md)
- WAJIB KLAIM DULU (rawan konflik / berdampak luas): src/pages/Dashboard.jsx (~2400 baris),
  src/components/InternalTemplates.jsx (~3100 baris), src/App.jsx, src/main.jsx,
  src/App.css, src/index.css, public/sw.js, netlify.toml.
- KONTRAK ARSITEKTUR (bukan zona bebas - koordinasi dulu): src/services/* yaitu dataStore.js,
  syncEngine.js, api.js, auth.js. File ini mendefinisikan interface yang dipakai banyak modul;
  perubahan kecil bisa merembet. Ubah hati-hati + jalankan test penuh.
- Relatif aman paralel: src/utils/* (logika murni), src/data/* (seed & menu),
  netlify/functions/* (server), file *.test.js.

## Perintah
```bash
npm run dev      # dev server (LAN)
npm run build    # produksi -> dist
npm run lint     # eslint
npm test         # vitest (37 tests)
```
