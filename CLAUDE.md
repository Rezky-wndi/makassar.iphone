# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

---

## Project Overview

**Makassar iPhone PWA** — aplikasi Progressive Web App (PWA) untuk toko iPhone second-hand "Makassar iPhone" milik Rezky, Makassar. Aplikasi mobile-first dengan mode offline-first, otentikasi PIN, dan dua area utama: publik (katalog) dan internal (dashboard manajemen toko).

---

## Commands

```bash
# Development server (accessible from network/mobile)
npm run dev          # → http://localhost:5173 + exposed to LAN

# Build production
npm run build        # output ke /dist

# Preview production build
npm run preview

# Lint
npm run lint

# Run tests (all)
npm test             # vitest run (one-shot)
npm run test:watch   # vitest watch mode
```

---

## Architecture

### View State Machine (App.jsx)

Aplikasi menggunakan **single-file state machine** di `App.jsx` dengan 4 view states:

```
'public'   → Catalog.jsx        (katalog publik, tanpa auth)
'detail'   → Detail.jsx         (detail unit, tanpa auth)
'login'    → inline di App.jsx  (form PIN 6 digit)
'internal' → Dashboard.jsx      (semua fitur internal)
```

Transisi ke `'login'` hanya bisa via **klik logo 5x berturutan** dalam 2 detik (secret access). Tidak ada URL routing — semua state dikelola `useState`.

Komponen di-lazy-load via `React.lazy()` + `<Suspense>`. App dibungkus `ErrorBoundary` di `main.jsx`.

### Context API

| Context | Provider di | Dikonsumsi oleh | Isi |
|---------|-------------|-----------------|-----|
| `AuthContext` | `App.jsx` | `Dashboard.jsx` | `userRole`, `userName`, `onLogout` |
| `CatalogContext` | `App.jsx` | `Dashboard.jsx`, `Catalog.jsx` | `catalogData`, `setCatalogData` |

Import helper hooks: `useAuth()` dari `src/contexts/AuthContext.jsx`, `useCatalog()` dari `src/contexts/CatalogContext.jsx`.

### Authentication (`src/services/auth.js`)

- PIN di-hash dengan **FNV-1a** (`salt:pin`) — deterministik, bukan kriptografis
- 2 user hardcoded: `owner` (Rezky) dan `admin`
- **PIN per-user bisa diganti** — `setUserPin(userId, pin)` / `hasCustomUserPin(userId)` / `clearUserPin(userId)` / `listAccessUsers()` simpan ke map `miphone_user_pins` (`{ [userId]: hash }`). `authenticatePin` cek hardcoded dulu, lalu PIN kustom map, lalu legacy `miphone_owner_pin`. Dipakai di **m-Admin → User & PIN** (`UserPinPanel`/`AdminPinRow`) dan **Akun → Keamanan** (`setOwnerPin`/`hasCustomOwnerPin` = wrapper user `owner`).
- **Priv TERKUNCI PIN** (gate `miphone_priv_pin`, set saat pertama, wajib tiap buka) supaya tak kelihatan di tampilan umum — tapi **editable penuh setelah dibuka** (CRUD utang). Hash `hashPrivPin` inline di `InternalTemplates.jsx`. `src/utils/privPin.js` dihapus (gate self-contained).
- Session disimpan di `sessionStorage` (bukan localStorage), TTL 8 jam
- Lockout 5 menit setelah 5 percobaan gagal
- **⚠️ PIN hash ada di frontend** — ini diketahui dan perlu dipindah ke backend (lihat roadmap)

### Persistent State (`src/hooks/usePersistentState.js`)

Custom hook `usePersistentState(key, initialValue)` = `useState` + auto-sync ke `localStorage`. Dipakai untuk catalog data (`miphone_catalog`) dan family data.

**Seam penyimpanan:** hook ini (dan `storeProfile`, `BackupPanel`, `KeamananDataPanel`) tidak akses `window.localStorage` langsung — semua lewat `src/services/dataStore.js`. Ini titik tunggal untuk migrasi backend (offline-first; localStorage tetap sumber UI, `syncEngine` dorong ke API saat aktif). Lihat `docs/BACKEND.md`.

### Menu System (`src/data/menuStructure.js`)

Semua 7 modul menu didefinisikan sebagai **tree declaratif** di `rawMenus`, lalu di-hydrate otomatis via `hydrateNode()` yang meng-infer:
- `id` dari label (slugify) jika tidak ada
- `status` dari keyword di label (Finance, Security, CRM, dst)
- `template` dari keyword di label (form, list, invoice, payment, dst)

Export utama: `MENU_DEFINITIONS`, `TAB_DETAILS`, `TAB_ACTIONS`.

### Utilities (`src/utils/`)

| File | Fungsi yang diekspor |
|------|----------------------|
| `currency.js` | `formatCurrency(value)`, `parseCurrency(value)` |
| `dateHelpers.js` | `dateText(value)`, `warrantyEndText(invoice)`, `warrantyRemainingText(invoice)`, `isSamePeriod(value, period)` |
| `unitHelpers.js` | `DEVICE_MODELS`, `inferDeviceType(unit)`, `getUnitIdentity(unit)`, `getUnitSnImei(unit)`, `buildUnitChangeSummary(before, after)` |
| `finance.js` | **SATU sumber kebenaran keuangan**: `getUnitModal`/`getInvoiceModal` (DATA NYATA saja — **0 bila modal belum diinput**, TANPA tebakan margin), `hasUnitModal`/`hasInvoiceModal`, `getUnitSellValue`, `getUnitProfit` (**0 bila modal kosong** — jangan fabrikasi laba), `getUnitSource` (kanonik), `getUnitSourceLabel`, `PROFIT_SHARE_RATIO`. Semua laba/modal/bagi-hasil HARUS lewat sini. `FALLBACK_MARGIN` DIHAPUS (audit: laporan harus 100% data nyata) |

Jangan duplikat fungsi-fungsi ini di file lain. Import dari utils.

### Dashboard (`src/pages/Dashboard.jsx`)

File **~2400 baris** yang mengelola semua 7 modul internal. Navigation menggunakan `navPath` (array of node IDs) untuk breadcrumb/drill-down ke sub-menu. Menerima data dari `AuthContext` dan `CatalogContext` via `useAuth()` dan `useCatalog()`.

### Templates (`src/components/InternalTemplates.jsx` → `src/templates/`)

File **~2700 baris** berisi 16 screen template sebagai named exports. Import via **barrel** `src/templates/index.js`:

```js
import { InvoiceBuilderScreen, SalesHistoryScreen, ... } from '../templates';
```

**Barel aktif** (`src/templates/index.js`) — hanya yang benar-benar dipakai: `InvoiceBuilderScreen`, `SalesHistoryScreen`, `TransactionFunctionScreen`, `MitraWorkspaceScreen`, `DatabaseWorkspaceScreen`, `AdminWorkspaceScreen`, `FamilyWorkspaceScreen`, `WarrantySyncScreen`, `InputUnitScreen`, `ListScreen`. (DetailUnit/InvoicePreview/PaymentModal/PinModal/FormScreen DIHAPUS — dead template.)

| Export | Fungsi |
|--------|--------|
| `InputUnitScreen` | Form input unit baru (juga dipakai inline utk Tambah Unit & Edit di m-Database) |
| `InvoiceBuilderScreen` | Builder nota/invoice — snapshot `modal`+`sumberDana` saat simpan |
| `SalesHistoryScreen` | Riwayat penjualan |
| `ListScreen` | List unit m-Database + fallback list (pakai `IncomingUnitDetailScreen` utk detail unit) |
| `AdminWorkspaceScreen` | Workspace modul Admin — Modal Awal (angka), Profil Toko (`storeProfile`), Sync & Backup (`BackupPanel`) |
| `FamilyWorkspaceScreen` | Workspace modul Family (deeper node; m-Family kini all-in-one di FamilyDashboardScreen) |
| `TransactionFunctionScreen` | Fungsi transaksi (kas, modal sendiri, barang masuk, status bayar) |
| `MitraWorkspaceScreen` | Workspace m-Mitra (Mitra 1/2, Tambah Investor, Rekap Bagi Hasil) — form pakai `PaymentProofFields` (bukti wajib) |
| `DatabaseWorkspaceScreen` | Workspace m-Database submenu (Nota, Customer, Supplier, Utang/Piutang, Dompet, Arsip/Log) + `PrivDebtTracker` (Priv = Tracker Utang & Cicilan pribadi, terkunci) — data nyata |
| `WarrantySyncScreen` | Garansi & sync |

### Data Layer

Semua data tersimpan **lokal di browser** — belum ada backend:

| Storage | Key | Isi |
|---------|-----|-----|
| `localStorage` | `miphone_catalog` | Array unit iPhone (dari `catalogSeed.js`) |
| `localStorage` | `miphone_family_*` | Data kas keluarga (dari `familySeed.js`) |
| `localStorage` | `miphone_priv_debts_v2` | Tracker Utang & Cicilan pribadi Priv — model **per-utang** (sumber, jatuh tempo, tenor, per bulan); seed `privDebtSeed.js`. (Key lama `miphone_priv_debts` model per-cicilan sudah ditinggalkan.) |
| `localStorage` | `miphone_priv_pin` | Hash PIN gate Priv (kunci tampilan Priv) |
| `localStorage` | `miphone_store_profile` | Profil toko (m-Admin → Profil Toko), dipakai header Catalog |
| `sessionStorage` | `miphone_auth_session` | Session aktif (TTL 8 jam) |
| `localStorage` | `miphone_auth_attempts` | Counter percobaan login |
| `localStorage` | `miphone_user_pins` | Map hash PIN login kustom per user (`{ owner, admin }`) — m-Admin → User & PIN |
| `localStorage` | `miphone_owner_pin` | Legacy hash PIN owner (fallback sebelum migrasi ke `miphone_user_pins`) |
| `localStorage` | `miphone_device_id` | UUID perangkat (device approval). Dikirim saat login ke backend |
| `localStorage` | `miphone_device_approved` | Penanda perangkat ini pernah disetujui backend (izinkan fallback login offline) |
| `sessionStorage` | `miphone_auth_session` | Sesi aktif kini menyimpan `token` (session token backend) + role |
| Apps Script `ScriptProperties` | `miphone_devices`/`miphone_sessions`/`miphone_lockout` | (backend) Registry perangkat, session token aktif, lockout login per-device |
| `localStorage` | `miphone_period` | Periode aktif (`YYYY-MM`) — filter data m-Info & Home |
| `localStorage` | `miphone_notif_read` | Set id notifikasi yang sudah dibaca (engine `src/utils/notifications.js`); badge bottom-nav = jumlah unread |
| `localStorage` | `miphone_sync_pending` | Antrean sinkron Sheet yang gagal/offline (retry) |
| `localStorage` | `miphone_sync_conflicts` | Konflik markSold (baris Sheet sudah laku beda angka) — resolusi manual di panel, BUKAN retry blind |
| `localStorage` | `miphone_idb_mirrored_v1` | Flag migrasi sekali ke mirror IndexedDB (`src/services/idbMirror.js`) |
| IndexedDB `miphone_store`/`kv` | (mirror) | Cermin tahan-lama semua key `miphone_*` (foundation storage; localStorage tetap sumber baca UI) |
| IndexedDB `miphone_media`/`photos` | (foto) | Blob foto unit (`src/services/mediaStore.js`) |

Seed data awal: `src/data/catalogSeed.js` (16 unit iPhone sample) dan `src/data/familySeed.js`.

### PWA / Service Worker

- `public/sw.js` — network-first strategy, cache fallback untuk offline
- Cache name: `makassar-iphone-pwa-v9` (increment saat perlu bust cache)
- Strategi: aset build ber-hash (`/assets/*`) **cache-first** (immutable, instan); HTML/navigasi & lainnya **network-first** (fallback cache saat offline)
- Manifest: `public/manifest.webmanifest`, standalone mode, theme navy

---

## Module Structure (7 Modul Internal)

```
m-Info      (i) — Read-only dashboard: stok, penjualan, kas, kontrol
m-Transaksi (T) — Kerja harian: nota, input unit, pembayaran, kas
m-Database  (D) — Pusat data: unit, customer, supplier, priv, arsip
m-Mitra     (M) — Partner/investor: modal, unit titipan, laporan
m-Family    (F) — Kas keluarga: pemasukan, pengeluaran, tabungan
m-Plan      (P) — Konten: jadwal posting, ide, media, hasil
m-Admin     (A) — Pengaturan: profil toko, PIN, sync, keamanan
```

Bottom nav: **Home | Transaksi | Scan (tengah) | Notif | Akun**

---

## Design System

Tema: **Navy-Gold Premium** — dark navy background, gold accent, electric blue glow untuk module cards.

CSS Variables: semua variabel ada di `src/index.css` sebagai satu-satunya sumber kebenaran.

- Canonical names: `--bg-navy`, `--card-navy`, `--gold-primary`, `--gold-dim`, `--status-green`, `--status-blue`, `--text-light`, `--text-muted`
- Legacy names (dipakai styles.css): `--bg`, `--panel`, `--gold`, `--green`, `--red`, `--text`, `--muted`, dll.

Jangan tambahkan `:root` baru di file CSS lain. Max-width container: 520px. Jangan ubah pola warna — identitas visual toko.

Aturan UI:
- Teks besar dan bold — dibaca di iPhone
- Gold untuk highlight, angka penting, icon aktif
- Green hanya untuk status aman/ready/lunas
- Red hanya untuk error/urgent
- Priv area harus netral — tidak mencolok

---

## Role & Access

| Role | Akses |
|------|-------|
| Owner (Rezky) | Full semua modul |
| Admin | Terbatas (tidak ada Family, Priv terbatas) |
| Kasir | Transaksi create saja |
| Ibu/Co-Owner | Info + Family |
| Mitra/Investor | Data milik sendiri saja |

Aksi wajib konfirmasi: hapus/arsip data, koreksi transaksi, restore backup, ubah harga modal, buka Priv, export data sensitif.

---

## Data Model (Planned)

ID format untuk entitas (belum diimplementasi — saat ini pakai integer lokal):
```
UNIT_YYYYMMDD_xxxxxx
INV_YYYYMMDD_xxxxxx
CUST_xxxxxx
PARTNER_xxxxxx
```

Unit status lifecycle: `DRAFT → READY → BOOKING → SOLD → RETURNED → ARCHIVED`

Invoice payment status: `UNPAID → DP → PARTIAL → PAID → REFUNDED`

---

## Known Issues & Roadmap

- **Auth hardcoded di frontend** — perlu backend (Netlify Functions + Google Sheets API). **Scaffolding siap** (lihat `docs/BACKEND.md`); seam di `src/services/`.
- **Dashboard.jsx ~2400 baris** — perlu dipecah per modul (lakukan bertahap dengan `npm run dev` aktif)
- **InternalTemplates.jsx ~2700 baris** — barrel sudah di `src/templates/index.js`; per-component split BELUM selesai — lakukan bertahap
- **Tidak ada TypeScript** — tipe sudah di-install tapi belum dipakai
- **Backend (scaffolded, belum aktif)** — offline-first seam di `src/services/dataStore.js`; aktifkan via `.env` (`VITE_USE_BACKEND=true`) + isi `netlify/functions/`. Panduan lengkap: `docs/BACKEND.md`. Roadmap: Google Sheets sebagai APP_DB, Google Drive untuk media (foto unit/bukti)

---

## Files to Know

| File | Peran |
|------|-------|
| `src/App.jsx` | Entry point, view state machine, context providers, React.lazy |
| `src/main.jsx` | React root + ErrorBoundary + service worker registration |
| `src/pages/Dashboard.jsx` | Semua modul internal (~2400 baris), pakai useAuth + useCatalog |
| `src/components/InternalTemplates.jsx` | Semua screen templates (~2700 baris) — JANGAN import langsung, pakai `src/templates/index.js` |
| `src/templates/index.js` | Barrel re-export semua template screens |
| `src/contexts/AuthContext.jsx` | Auth context + useAuth hook |
| `src/contexts/CatalogContext.jsx` | Catalog context + useCatalog hook |
| `src/utils/currency.js` | formatCurrency, parseCurrency |
| `src/utils/dateHelpers.js` | dateText, warrantyEndText, warrantyRemainingText, isSamePeriod |
| `src/utils/unitHelpers.js` | DEVICE_MODELS, inferDeviceType, getUnitIdentity, getUnitSnImei, buildUnitChangeSummary |
| `src/components/ErrorBoundary.jsx` | Error boundary dengan tombol reload |
| `src/data/menuStructure.js` | Definisi tree menu + hydration logic |
| `src/services/auth.js` | PIN auth, session, lockout |
| `src/hooks/usePersistentState.js` | State + localStorage sync (tipis di atas `dataStore`) |
| `src/services/dataStore.js` | **SATU pintu penyimpanan** — readJSON/writeJSON + quota event + exportAll/importAll/resetAll; seam untuk backend |
| `src/services/syncEngine.js` | Push/pull ke API (no-op sampai `USE_BACKEND=true`) |
| `src/services/api.js` + `config.js` | Klien Netlify Functions + flag backend |
| `netlify/functions/` + `docs/BACKEND.md` | Scaffold serverless + panduan migrasi backend |
| `src/data/catalogSeed.js` | Data awal unit iPhone |
| `styles.css` | Global styles utama (tidak ada :root — variabel ada di src/index.css) |
| `src/index.css` | SATU-SATUNYA sumber CSS variables |
| `public/sw.js` | Service worker (bump CACHE_NAME saat update asset) |

---

## Testing

```bash
npm test            # run all tests
npm run test:watch  # watch mode
```

Test files: co-located dengan source (`*.test.js`). Setup di `src/test/setup.js` (jest-dom matchers).

File yang sudah punya test: `src/utils/currency.test.js`, `src/utils/finance.test.js`, `src/services/auth.test.js`, `src/hooks/usePersistentState.test.js`, `src/data/menuStructure.test.js`. (37 tests)

---

## Update Log

| Tanggal | Perubahan |
|---------|-----------|
| 2026-06-12 | Initial CLAUDE.md dibuat dari audit codebase |
| 2026-06-12 | Fase 1: Hapus dead code (app.js, screen_manifest.json) |
| 2026-06-12 | Fase 2: Centralize utils → src/utils/ (currency, dateHelpers, unitHelpers); hapus duplikat dari InternalTemplates dan Dashboard |
| 2026-06-12 | Fase 3: CSS variables konsolidasi ke src/index.css; hapus :root dari styles.css dan App.css |
| 2026-06-12 | Fase 4: Error Boundary (src/components/ErrorBoundary.jsx) dibungkuskan di main.jsx |
| 2026-06-12 | Fase 5: Context API (AuthContext + CatalogContext); Dashboard dan Catalog pakai useContext |
| 2026-06-12 | Fase 6: Buat src/templates/index.js barrel; Dashboard impor dari ../templates |
| 2026-06-12 | Fase 7: React.lazy + Suspense untuk Catalog, Detail, Dashboard di App.jsx |
| 2026-06-12 | Fase 8: Setup Vitest + testing-library; 16 tests pass (currency, auth, usePersistentState) |
| 2026-06-12 | Audit & Bug Fix: 5 bug diperbaiki — reorder dead code TransactionFunctionScreen (approval-koreksi/cetak-bagikan-ulang sebelum regex gabungan), fix mode riwayat-mutasi-kas → 'history', fix getGenericRows nota count pakai invoices.length, wire WarrantySyncScreen ke database-garansi-komplain, hapus CorrectionScreen dari barrel (orphaned) |
| 2026-06-13 | Requirements gathering lengkap — desain ulang semua modul sesuai kebutuhan bisnis nyata Rezky. menuStructure.js ditulis ulang: hapus m-Plan, tambah Utang & Piutang, Input Konsinyasi, Input Unit Transit, Tambah / Tarik Modal, Modal Awal, Rekap Bagi Hasil, m-Mitra murni investor. TAB_ACTIONS diperbarui tanpa summary field. |
| 2026-06-13 | Implementasi redesign: hapus PlanWorkspaceScreen dari semua file, hapus planRecords state & handler, update routing (database-input-konsinyasi, transaksi-input-unit-transit), update INFO_POPUP_SECTIONS ke 4 section baru (Stok & Unit, Keuangan, Mitra, Tindak Lanjut), rewrite MitraWorkspaceScreen pakai node ID baru (mitra-1, mitra-2, tambah-investor, rekap-bagi-hasil dengan kalkulasi bagi hasil otomatis dari sumberDana), tambah catat-kas ke regex kas mutation. Build OK, 16 tests pass. |
| 2026-06-13 | Fix m-Info: Rusdin→M1, Rhya→M2 di semua tempat (getUnitSource, CAPITAL_SOURCE_OPTIONS, notif, labaMitra regex); pisah buildInfoFinanceReport untuk info-keuangan (omset/laba/kas) dan info-mitra (unit aktif M1/M2, modal jalan, laba share); fix Transit di STATUS tabs (getInfoReportStatus/Title handle 'unit-transit'), hapus Transit dari source filter dropdown (Transit = status bukan sumber dana). INFO_UNIT_FILTERS: Semua/Makassar/M1/M2/Konsinyasi. |
| 2026-06-13 | Fix m-Transaksi Kas & Modal: CashMutationScreen dibagi per mode — catat-kas (mode='entry') render form saja tanpa riwayat di bawah; riwayat-mutasi-kas (mode='history') render history list saja tanpa form; form disederhanakan (satu Dompet untuk masuk/keluar, dua dompet hanya untuk transfer). Tambah ModalSendiriScreen baru untuk transaksi-modal-sendiri: form Tambah/Tarik Modal dengan nominal + catatan. Build OK, 16 tests pass. |
| 2026-06-13 | Mitra profesional: (1) Rekap Bagi Hasil didesain ulang — dari TransactionListCard sempit jadi kartu rincian per-unit (`.rekap-card`/`.rekap-split`) dengan modal/laba/bagian Rezky/M1/M2/modal balik + header omset & laba. (2) Bukti pembayaran wajib — komponen `PaymentProofFields` (Metode Cash/Transfer + No. Referensi/Kwitansi + upload foto bukti) ditambah ke form Mitra 1, Mitra 2, Tambah Investor; submit divalidasi (`formError`) — wajib ada bukti bila nominal>0; metode+bukti tersimpan & tampil di detailRows kartu riwayat. |
| 2026-06-13 | m-Database profesional: (1) Kartu unit diperbaiki — tombol Detail/Edit/Arsip tidak lagi full-width bertumpuk, tapi baris aksi rapi (`.inventory-price` + `.inventory-actions`); tombol "Tambah Unit" toolbar tidak lagi bikin unit "Unit Baru" kosong, kini buka InputUnitScreen inline (`creatingUnit` state, onSaved kembali ke list). (2) DatabaseWorkspaceScreen baru — submenu Nota, Customer, Supplier/Sumber, Utang & Piutang, Dompet & Rekening, Arsip & Log, Priv sekarang pakai data nyata (turunan invoices/catalogData/cashMutations/auditLogs), bukan getGenericRows template. Routing database di TemplateOutlet: data-unit→ListScreen, garansi→WarrantySync (fix regex garansi-dan-komplain), selain itu→DatabaseWorkspaceScreen. Family summary "Tabungan" diturunkan dari savingRows (bukan magic 8.5jt). Build OK, lint clean, 16 tests pass. |
| 2026-06-13 | Konsolidasi perhitungan keuangan (`src/utils/finance.js`) — SATU sumber kebenaran: `getUnitModal`/`getInvoiceModal` (prioritas modal asli, fallback `FALLBACK_MARGIN=0.18`), `getUnitSellValue`, `getUnitProfit`, `getUnitSource` (kanonik M1/M2/Konsinyasi/Transit/Makassar, TANPA round-robin), `PROFIT_SHARE_RATIO=0.5`. Hapus 2 rumus modal yang berbeda (Dashboard `price−850k−id%3` & rekap `×0.82`) → sekarang konsisten lintas layar. Hapus `soldPrice` karangan di enrichInfoUnit. catalogSeed.js: tambah `modal` (angka) + `sumberDana` ke 16 unit. InputUnitScreen tulis `sumberDana` kanonik (+ mode konsinyasi/transit). Hapus baris rupiah palsu di getGenericRows (mitra/family). +15 test finance → 31 tests pass. Build & lint clean. |
| 2026-06-14 | m-Family + audit menu. (1) **Form collapsible** — kartu Pemasukan/Pengeluaran (ikon panah) klik untuk maximize/minimize form (default tertutup), `openForm` state. (2) **Detail pengeluaran** — field "Detail Kebutuhan" tergantung kategori (`FAMILY_EXPENSE_DETAILS` di familySeed.js, mis. Rumah→Listrik/Air/Sewa/WiFi); entry simpan `detail`; ledger pengeluaran per kategori bisa di-expand untuk lihat rincian detail. (3) **m-Info Tindak Lanjut** — dari hardcoded '0 item' jadi angka NYATA (draft/transit/pending/arsip dari catalogData+invoices). (4) Hapus blok mati `isFamilyRoot` di CompactMenuScreen (angka palsu Rp 4.75jt dll). Build/lint/37 test OK. Audit: semua layar TERJANGKAU kini real; sisa template (PaymentModal/InvoicePreview/PinModal/FormScreen + cabang getFormProfile/getGenericRows) DEAD CODE (tak terjangkau via menu). |
| 2026-06-14 | Audit menyeluruh + implementasi temuan (semua sekalian). (1) **Invoice snapshot keuangan** — `makeInvoice` simpan `modal` (getUnitModal) + `sumberDana` kanonik saat jual → laba historis akurat permanen, getSalesReportRows pakai sumber kanonik invoice. (2) **Guard kuota localStorage** — `usePersistentState.writeStoredValue` deteksi `QuotaExceededError` → dispatch `miphone:storage-full`; App.jsx tampil banner peringatan (`.storage-full-banner`) ganti gagal-simpan senyap. (3) **Backup/Restore** — `BackupPanel` di m-Admin (Sync & Backup): export semua key `miphone_*` ke .json + import/restore (confirm + reload). (4) **PWA** — sw.js v9: aset `/assets/*` cache-first, HTML network-first. (5) Hapus sisa rumus `×0.18` di getGenericRows (pakai getUnitProfit/getInvoiceModal). (6) Guard `unit.status.toLowerCase()` crash. (7) ErrorBoundary `componentDidCatch` console.error. (8) +6 test menuStructure → 37 tests pass. Build & lint clean. |
| 2026-06-15 | **Setup kolaborasi multi-agent** — `git init` + initial commit (master, 143 file, node_modules/dist/.env/.claude/settings.local.json di-ignore). `AGENTS.md` (aturan untuk Codex/Gemini/agent lain: finance.js satu sumber, dataStore seam, wajib build/lint/test, jangan akses localStorage langsung, protokol klaim file besar). `HANDOFF.md` (estafet: status, sedang dikerjakan, berikutnya, peta kepemilikan file anti-konflik). `.gitignore` ditambah `.env*`/`.netlify`. Kolaborasi via repo bersama + diff, bukan koneksi langsung antar-agent. |
| 2026-06-15 | **Kolaborasi 3 agent (Claude+Codex+Gemini Pro)** — tambah `GEMINI.md` (file konteks Gemini CLI, adaptor tipis ke aturan kanonik `AGENTS.md`). AGENTS.md diberi peta file-konteks per agent (Claude→CLAUDE.md, Codex→AGENTS.md, Gemini→GEMINI.md; semua tunduk ke AGENTS.md). HANDOFF.md: audit draft diminta dari Codex DAN Gemini Pro (2 review independen = cross-verify), + daftar agent terlibat. Docs-only, source app tak diubah. |
| 2026-06-15 | **Backend scaffolding (offline-first seam)** — localStorage tetap sumber kebenaran UI; backend aditif. Tambah `src/services/`: `config.js` (USE_BACKEND/API_BASE dari .env), `dataStore.js` (SATU pintu storage: readJSON/writeJSON + quota event + exportAll/importAll/resetAll + enqueue ke sync), `syncEngine.js` (push debounced + pull, NO-OP sampai backend aktif), `api.js` (klien Netlify Functions). Refactor `usePersistentState`/`storeProfile`/`BackupPanel`/`KeamananDataPanel` lewat dataStore (perilaku identik). Scaffold `netlify/functions/` (auth, collection, _lib/sheets), `netlify.toml`, `.env.example`, `docs/BACKEND.md`. main.jsx panggil `syncEngine.init()` (no-op). Migrasi backend = ubah dataStore/syncEngine/api + isi functions saja; komponen tak berubah. Build/lint/37 test OK. |
| 2026-06-14 | Review inline (subagent kena limit) — 2 regresi diperbaiki: (1) **Family routing** — setelah submenu m-Family dikosongkan, root family jatuh ke DetailScreen→FamilyWorkspaceScreen (bukan FamilyDashboardScreen); fix kondisi di Dashboard `(children?.length || menuPath.length===1)` agar root modul tetap lewat MenuListScreen. (2) **Reset data re-seed** — "Hapus Semua Data" hapus key `miphone_*` lalu reload, tapi `miphone_catalog`/`miphone_family_entries` kembali ke seed (16 unit contoh); fix set kedua key ke `[]` sebelum reload. Build/lint/37 test OK. |
| 2026-06-14 | m-Admin dirapikan (sisa field). `UserPinPanel` (matriks user/akses Owner/Admin + catatan), `FormatNotaForm` (prefix nota, footer, toggle tampil SOLD di katalog — tersimpan adminSettings), `KeamananDataPanel` (pemakaian storage `miphone_*` real + bar + tombol "Hapus Semua Data" dengan konfirmasi ganda). AdminWorkspaceScreen branch: ModalAwal/ProfilToko/UserPin/FormatNota/KeamananData → panel khusus; Sync&Backup → form + BackupPanel. Tidak ada lagi layar admin "sekedar catatan generik". Build/lint/37 test OK. |
| 2026-06-14 | Priv + Akun + Admin + cleanup. (1) **Priv = brankas catatan rahasia** (bukan ringkasan modal): `PrivVault` di DatabaseWorkspaceScreen — terkunci (Buka/Kunci), CRUD catatan (judul/jenis/isi), simpan di `miphone_priv_notes` via usePersistentState internal; styling netral. (2) **Akun fungsional** — Profil Akun & Keamanan Akun tampil data sesi NYATA (getStoredSession: login sejak, sesi berakhir, role); Keamanan punya tombol "Akhiri Sesi Sekarang" (onLogout); TAB_ACTIONS.Akun diberi summary. (3) **m-Admin real** — `ModalAwalForm` (input angka modal awal, simpan adminSettings.modal) & `ProfilTokoForm` (nama/tagline/WA/IG/alamat → `src/data/storeProfile.js`, dipakai header Catalog publik). (4) **Hapus dead code** — DetailUnit/InvoicePreview/PaymentModal/PinModal/FormScreen + getFormProfile + Field/SelectField; TemplateOutlet tail disederhanakan (hanya `list`→ListScreen + fallback read-only); submenu m-Family dikosongkan (dashboard all-in-one). ⚠️ IncomingUnitDetailScreen+ReadonlyUnitField sempat ikut terhapus, dipulihkan dari transcript. Build & lint clean, 37 tests pass. |
| 2026-06-15 | Tutup kebocoran finance di sisi konsumen (temuan audit Gemini CLI, di-cross-verify). Dashboard.jsx: `* 0.5` (labaM1Share/labaM2Share) → `PROFIT_SHARE_RATIO`; `rupiahToNumber(unit.price/soldPrice)` (enrichInfoUnit soldPrice, getSalesReportRows, nilaiStokReady, activeSalesRows) → `getUnitSellValue(unit)`; hapus helper lokal `rupiahToNumber` (orphan). Perilaku setara (angka tak berubah), tapi Dashboard kini patuh penuh ke finance.js. `labaBersih`/`dashboardProfit` dibiarkan (komposisi laporan, bukan rumus margin terlarang). Build/lint/37 test OK. Catatan: audit Gemini via web = halusinasi (git buktikan 0 perubahan); Gemini via CLI di folder = valid. |
| 2026-06-15 | Codex quick-win audit tanpa menyentuh Dashboard/InternalTemplates: hapus root `sw.js` basi (aktif tetap `public/sw.js`), Detail.jsx ambil WhatsApp dari `storeProfile`, manifest tambah ikon SVG 512 maskable, `dataStore.js` tambah `getMiphoneStorageBytes()`, dan `dataStore.test.js` tambah coverage read/write/quota/storage bytes. Build/lint/41 test OK. Catatan: helper storage belum disambungkan ke UI karena `InternalTemplates.jsx` dilarang disentuh pada task ini. |
| 2026-06-15 | **Stabilkan kekacauan multi-agent.** Gemini (CLI) malah refactor liar tanpa izin: bikin `src/components/dashboard/` (7 file), `reportHelpers/uiHelpers`, ubah Dashboard 328 baris → app CRASH (ErrorBoundary). Solusi: `git stash -u` seluruh refactor liar (reversibel, label `gemini-rogue-refactor-DISCARD`), kembali ke commit bersih `039b9c2`. Re-apply 2 fix saya yang ikut ke-stash: Dashboard finance konsumen (`PROFIT_SHARE_RATIO`/`getUnitSellValue`, hapus rupiahToNumber) + InternalTemplates pakai `getMiphoneStorageBytes` dari dataStore (hapus duplikat). Commit `b095119`. Build/lint/41 test. **Pelajaran: agent kurang andal jangan diberi akses tulis source — cukup test/audit.** |
| 2026-06-15 | **Priv didesain ulang sesuai maksud owner = Tracker Utang & Cicilan Bulanan** (bukan notes vault; owner kirim spreadsheet asli). `PrivDebtTracker` ganti `PrivVault`: dashboard (sisa utang total, bulan-pantau dropdown, tagihan/terbayar/sisa/jumlah item belum lunas), rincian per bulan (collapsible), daftar cicilan + aksi **Lunas / Cicil (parsial) / Reset**. Seed `src/data/privDebtSeed.js` = 77 cicilan nyata (SPinjam/RupiahCepat/Kredit Pintar/Pegadaian/GoPay/SeaBank/BRI), key `miphone_priv_debts`. Terkunci, owner-only. Commit `8fa79fd`. Build/lint/41 test OK. |
| 2026-06-15 | **Revisi UI batch 2** (commit `92f8bbc` + `5734557`) — PIN gate Priv (kunci pakai PIN beneran, bukan tombol); katalog hapus chip "2 foto"; Detail hapus kontrol panah `< >`; Dashboard Home money grid urut Omzet/Laba/Kas/Kas Ready; periode picker hapus huruf `v`; m-Info Tindak Lanjut dihapus; m-Mitra "Tambah Investor"→"Tambah Mitra"; menuStructure "Input Konsinyasi"→"Input Katalog", "Modal Awal"→"Kas Awal Toko"; m-Database filter sumber unit; m-Admin User & PIN dirapikan + Kas Awal Toko (tarik/tambah modal inline). |
| 2026-06-16 | **Stok per PERIODE + laba pakai kolom Laba sheet** (temuan owner: dashboard tampil total semua bulan, harusnya per periode aktif). `getUnitPeriode(unit)` (pakai `unit.periode` dari tab, fallback soldAt/createdAt). Dashboard **Ready/Draft/Sold difilter periode** (`periodUnits`) — konsisten dgn omzet/laba. m-Info terima `periodUnits` (catalog per periode). `buildImportInvoices`: laba pakai **kolom M sheet** (modal = total − labaSheet) supaya laba/periode cocok catatan owner. Panel Import **bangun ulang** nota `fromImport` tiap import (laba ikut data terbaru). +1 test → 71. Catatan: count benar saat reload; **laba perlu re-import** (rebuild nota). Build/lint OK. |
| 2026-06-16 | **Foto unit → IndexedDB (long-term storage)** + cutover fixes. **Storage**: `src/services/mediaStore.js` (IndexedDB native, simpan foto by id) + `usePhotoSrc` hook + `<UnitImage>` (backward-compatible: foto lama inline Base64 tetap jalan). `InputUnitScreen` simpan foto ke IndexedDB saat save (`persistPhotos`), `unit.images` cuma simpan `{id,key,alt}` — localStorage tak penuh oleh foto. Display (Catalog/Detail/inventory card/preview) pakai `<UnitImage>`. Data teks tetap localStorage (kecil). **Cutover Sheet** (temuan Codex): `insertUnit` buat tab bulan baru dari template (bukan fallback diam-diam); `normalizeIds` & pull hanya tab ≥ `START_PERIOD`='2026-06'; clamp soldAt ke bulan tab (cutover); `canonicalSheetSource` (Makassar/M1/M2). SW v11. +clamp/canonical test → 82 test. Build/lint OK. |
| 2026-06-16 | **Audit 6-poin sinkron Sheet (angka app = Sheet).** (1) Incomplete (IMEI/BH kosong) = **READY** + flag `incomplete`, bukan DRAFT. (2) SOLD hanya dari N=LAKU / L terisi — **warna sel tidak lagi** jadi sumber SOLD. (3) Dedup carry-over by **IMEI** (identitas fisik, beda ID_SISTEM antar-tab); `mergeUnitPair` ambil data tab terbaru, LAKU menang, arrival paling awal. (4) Nota import `paymentMethod:'Import'` + dashboard kecualikan `fromImport` dari **Kas** (omzet/laba historis muncul, saldo kas tak meledak). (5) **SATU fungsi periode** `src/utils/periode.js` (inStockDuring carry-over/unitSoldMonth/isSoldInPeriod/isDraftUnit) dipakai Dashboard **dan m-Info** (count/laba per periode serempak). (6) **Antrean sinkron** `miphone_sync_pending` + auto-flush saat online + banner "menunggu sinkron" di panel. Parser tanggal DD/MM/YYYY. +periode test → 79 test. Build/lint OK. **Wajib re-import.** |
| 2026-06-16 | **Sheet sync: deteksi SOLD via warna sel + tag periode + nota historis** (catatan owner: tiap tab = bulan, unit LAKU/berwarna = sudah laku). Code.gs `pullAll` baca `getBackgrounds()` → flag `colored` per baris. Mapper: `isSold` = LAKU **atau** sel berwarna **atau** harga>0; `monthFromSheetName` ("JUNI 2026"→"2026-06") → tiap unit dapat `periode` + `createdAt`/`soldAt` di bulan tab. Panel Import kini juga `buildImportInvoices` (nota per-unit SOLD, createdAt=soldAt) supaya **omzet/laba per periode muncul** di dashboard (idempoten, dedupe id `imp-<syncId>`). +5 test → 68 test. Build/lint OK. |
| 2026-06-16 | **Sinkron Google Sheet (Makassar/M1/M2) + finishing produksi.** Arsitektur jembatan **Apps Script Web App** (`google-apps-script/Code.gs`): doGet pull semua tab (backfill kolom O), doPost markSold (cari baris by O/IMEI → J/L/M/N) + insert. **Prefix ID per-source** (`withPrefix`): MKS-/M1-/M2-, auto-perbaiki prefix salah saat pull (idempoten) + `normalizeIds()` manual. Klien `src/services/sheetSync/`: `config.js` (3 sumber + mapping B..O + setting URL/token lokal), `mapper.js` TERUJI (`rowToUnit` N=LAKU/L>0→SOLD, `buildSyncId` TANPA nomor baris=stabil, `mergeSheetUnits` dedupe by syncId, `unitToSoldPayload`), `client.js` (transport), `auto.js` (auto-sync best-effort: jual→LAKU, barang masuk→push, no-op bila belum diatur). **Panel m-Admin > Sync & Backup**: URL+token, Import, Kirim Data. Auto-sync di `handleSaveInvoice`/`handleSimpanUnit`. +11 test → **62 test**. **Stage-1 UI**: Data Unit filter ala m-Info (tab status `is-five` + filter sumber), Input Katalog konsinyasi **3 kolom Harga Terima/Harga Jual/Pemilik** (hargaTerima ≠ modal), **Hapus Unit** (buang unit+nota), kartu Home Ready/Draft/Sold/Pending diperbaiki (target mati→Data Unit ter-filter via sessionStorage intent). **Audit adversarial 4-agen** → fix: buildSyncId stabil, isSold pakai >0, stale-closure handleSaveInvoice, safeDate di Code.gs, intent filter anti-bocor (tolak false-positive "sparse row"/"Authorization header"). **Finishing**: seed katalog & family **DIKOSONGKAN** (install baru bersih; Priv DIPERTAHANKAN per pilihan owner), SW `v10`. Build/lint OK, 62 test. Commit `73ce6fd`→`cf322f2`+. Sisa aksi owner: deploy Apps Script + isi URL/token. |
| 2026-06-15 | **Backend di-keraskan (siap "flip switch"), TANPA dependency** (pilihan owner: aktifkan backend). Functions Netlify diisi nyata pakai `node:crypto` + global `fetch` (Node 18+) — tak perlu `npm i googleapis`. (1) `_lib/google.mjs`: JWT RS256 Service Account → access token (cache per-scope). (2) `_lib/sheets.mjs`: APP_DB Google Sheets (1 koleksi = 1 tab, JSON di A1, guard >49k char, auto-create tab). (3) `auth.mjs`: verifikasi PIN server (FNV-1a `salt:pin` dari `MIPHONE_USERS_JSON`). (4) **`media.mjs` baru**: upload foto unit ke **Google Drive** (anyone-reader) → balas `{id,url}` — solusi ceiling 5MB. (5) Client: `dataStore.SYNCED_KEYS` (Priv & auth & periode TIDAK ikut sync) + `writeLocal` (tulis tanpa enqueue); `syncEngine.pullAll` (last-write-wins, remote menang saat start); `api.uploadPhoto`. (6) `docs/BACKEND.md` + `.env.example` diperbarui (langkah aktivasi + `MIPHONE_DRIVE_FOLDER_ID`). Sisa aksi OWNER: buat service account + env Netlify + flip `VITE_USE_BACKEND=true`; wire foto→Drive di InputUnitScreen ditunda (perlu backend hidup utk uji). `node --check` semua .mjs OK; build/lint/50 test OK. |
| 2026-06-15 | **Periode real-time + Priv utang/piutang** (tindak lanjut audit Codex/Gemini). (1) **Periode = sumber kebenaran**: hapus fallback ke semua unit SOLD di `activeSalesRows` & `getSalesReportRows`; `cashMutations` difilter periode (`periodCashMutations`). Bulan tanpa transaksi → **omzet/laba/kas NOL** (pilihan owner). Family TIDAK diperiode-kan (baseline bulanan berulang, tak ada tanggal). (2) **Picker periode** dirombak: dari teks overlay tak-terlihat jadi **pil kalender emas** (ikon + label + chevron + "Periode Aktif"). (3) **Priv = Utang & Piutang**: tambah field `jenis` (Utang/Piutang) + badge + filter chips (Semua/Utang/Piutang/Belum/Cicil/Lunas); ringkasan pisah Sisa Utang vs Sisa Piutang; tombol "Terima 1 Bulan" utk piutang. (4) **Reset PIN Priv** (owner-only) di Akun→Keamanan utk pulih kalau lupa PIN (data utang tak terhapus). (5) +5 test `dateHelpers.isSamePeriod` → 50 test. Build/lint OK. Backend (Sheets+Drive) = prep terpisah, butuh aksi owner. |
| 2026-06-15 | **Priv dikunci lagi (gate PIN) tapi tetap editable**. Owner minta "tetap kunci priv, jangan kelihatan secara umum" — gate PIN dikembalikan ke `PrivDebtTracker` (set saat pertama via `miphone_priv_pin`, wajib tiap buka, tombol "Kunci" utk re-lock) DI ATAS CRUD per-utang batch 4. `hashPrivPin` inline (FNV-1a) di InternalTemplates (tanpa file `privPin.js`). Resolusi final: **lock untuk privasi + isi tetap bisa diedit** (dua-duanya, jangan dihapus salah satu). Build/lint/45 test OK. |
| 2026-06-15 | **Revisi UI batch 4 — fungsionalkan User&PIN + Priv editable (unlock)**. (1) **auth.js per-user PIN**: `setUserPin/hasCustomUserPin/clearUserPin/listAccessUsers` + map `miphone_user_pins`; `authenticatePin` cek hardcoded → map → legacy; `setOwnerPin`/`hasCustomOwnerPin` jadi wrapper. (2) **m-Admin User & PIN fungsional**: `UserPinPanel`+`AdminPinRow` — ganti PIN tiap user (owner/admin) + reset ke bawaan. (3) **Priv tidak terkunci lagi** — `PrivDebtTracker` ditulis ulang ke model **per-utang** (`privDebtSeed.js`: sumber, kategori, nominalPerBulan, tenorBulan, tanggal, mulai, terbayar; key baru `miphone_priv_debts_v2`) dengan **CRUD penuh** (Tambah/Edit/Hapus utang + Bayar 1 Bulan/Reset, jatuh tempo berikutnya & progres otomatis). PIN gate + `src/utils/privPin.js` DIHAPUS; SecurityPanel buang "PIN Masuk Priv". (4) **Riwayat Barang Masuk** filter sumber kanonik (Semua/Makassar/M1/M2/Konsinyasi/Transit) via `getUnitSource`, label baris pakai sumber kanonik. (5) **Input Katalog (konsinyasi)**: sembunyikan Harga Modal & Sumber Modal (barang titipan tak dimodali) → `modal=0`, `sumberDana='Konsinyasi'`; hanya Harga Jual + Asal. +4 test auth → 45 test. Build/lint OK. |
| 2026-06-15 | **Revisi UI batch 3 — PIN management + percantik m-Info/m-Family** (commit `fb5196a`). Akun: `SecurityPanel`+`PinChangeForm` di Dashboard — **Ganti PIN Login** (`setOwnerPin`) & **PIN Masuk Priv** (`setPrivPin`) kini fungsional/bisa diklik. `auth.js` dukung PIN owner kustom (`miphone_owner_pin`, fallback ke PIN hardcoded) via `setOwnerPin`/`hasCustomOwnerPin`. **Util baru `src/utils/privPin.js`** (`hashPrivPin`/`setPrivPin`/`hasPrivPin`/`PRIV_PIN_KEY`) = SATU sumber hash PIN Priv — dipakai Akun + `PrivDebtTracker` (hapus `hashPrivPin` duplikat di InternalTemplates). Subtitle submenu Akun dihapus. m-Info Stok&Unit: filter status 1 baris (Ready/Sold/Draft/Transit, grid 4 kolom). m-Info Keuangan dipercantik (kartu aksen gold/blue/warn, hero tanpa trailing " - ", sembunyikan list kosong). m-Family dipercantik (eagle grid 3 kolom, aksen hijau/merah pemasukan/pengeluaran, headline Tabungan lebih besar). **Periode real-time**: m-Info pakai `periodInvoices` (ganti bulan → data m-Info ikut update, konsisten dgn Home). Build/lint/41 test OK. |
| 2026-06-16 | **Scan kamera lintas-browser (iOS Safari) + docs re-deploy.** `BarcodeDetector` native TIDAK ada di Safari iOS → 2 fitur scan (ScanScreen bottom-nav + InputUnitScreen) tak pernah buka kamera. Ganti ke hook `src/hooks/useBarcodeScanner.js` berbasis `@zxing/browser` (`BrowserMultiFormatReader`, kamera belakang, cek HTTPS, ref onDetected stabil). Video selalu ter-render (display toggle) supaya ref ada saat start. Tambah dep `@zxing/browser`. Docs: `docs/DEPLOY.md` (checklist re-deploy: bump SW cache → build → drag `dist/` ke Netlify → buka ulang di iPhone; kapan perlu re-deploy Code.gs / re-add ikon; gotcha Page-not-found/HTTPS/URL `/exec`). Commit `de65a2b`,`2cf8185`. |
| 2026-06-16 | **Audit 9-poin konsolidasi (Codex+Gemini) — workflow read-only adversarial, lalu implement.** Verifikasi: Sheet cutoff/3-file/row-based/atomic-LAKU, parsing angka & DD/MM, finance/status, foto→IDB, no-Base64→Sheet = SUDAH benar. Gap diimplement: **(pt5) Engine notifikasi data-nyata** `src/utils/notifications.js` (Stok unit belum lengkap, Dana nota belum lunas non-import, Mitra M1/M2 laku, Sistem antrean sinkron, Garansi ≤30 hari) — hapus `NOTIFICATION_ITEMS` statis (Kak Hamrun) & badge `18` hardcode; read/unread di `miphone_notif_read`; badge bottom-nav ikut unread via `useUnreadNotifCount`. **(pt8)** `DRAFT_INVOICE_DATE`→`new Date().toISOString()`; m-Mitra owner-only (`SENSITIVE_MODULES=['admin','mitra']`). **(pt7)** nota "Bagikan" pakai `navigator.share` (fallback salin). **(pt6)** hapus angka dummy `getGenericRows` (5 Orang/12 Data/24 Record/Periode Jun 2026 → empty-state). **(pt1) Conflict check Sheet**: `markSold` (Code.gs) optimistic-concurrency — tolak overwrite baris yang sudah laku beda-angka (kecuali `force`), balas `{conflict,current}`; client bawa `err.conflict`; `auto` simpan ke `miphone_sync_conflicts` (BUKAN retry blind) + resolusi panel "Pakai Sheet"/"Kirim Paksa". **(pt2) Storage**: mirror IndexedDB aditif `src/services/idbMirror.js` (write-through + `mirrorExistingToIdb()` sekali, flag) — localStorage TETAP sumber baca (read-flip = stage terpisah; foto sudah di IDB, teks muat ribuan baris). SW `v12`. +11 test → **93 test**. Build/lint OK. **Sisa aksi owner: re-deploy `Code.gs` (conflict check) + re-deploy app.** |
| 2026-06-16 | **Data Unit: aksi kartu+detail + refund Sheet** (commit `a1f447d`, diverifikasi adversarial 3-dimensi PASS). Kartu m-Database Data Unit: 5 ikon fungsi (Detail/Edit/**Tampilkan-Sembunyikan Katalog**/Arsip/Hapus). Detail unit: tombol **Hapus** jelas + toggle Katalog + **status publikasi** (`Tampil Katalog`/`Internal Saja`). **FIX bug threading**: `onDeleteUnit` (dan `onToggleVisible` baru) sebelumnya DI-DROP di `DetailScreen`/`TabScreen`/`TemplateOutlet` → tak pernah sampai `ListScreen`; sekarang di-thread penuh di KEDUA jalur nav. `handleToggleVisible` (Dashboard) toggle `publicVisible` tanpa ubah status. Aturan katalog (sudah benar): publik hanya `READY && publicVisible!==false`; import default `publicVisible:false`. **Foto**: satu tombol "Tambah Foto", `accept="image/*"` TANPA `capture` (HP pilih kamera/galeri), maks 6, di IndexedDB (tak ke Sheet). Keamanan: hapus konfirmasi, **SOLD = peringatan keras**, hanya non-readonly (owner/admin). **Refund Sheet**: `handleDeleteInvoice` → unit READY DAN **batalkan LAKU di Sheet** (kosongkan J/L/M/N) via aksi baru `unmarkSold` (Code.gs) + `autoUnmarkSold` (guard `syncId`/`fromSheet`) + antrean `unmarkSold`. 93 test, lint/build/Code.gs OK. **Sisa aksi owner: re-deploy `Code.gs`.** |
| 2026-06-16 | **Katalog publik "satu link hidup"** (commit `d63a252`). Masalah owner: app offline-first → data cuma di HP owner, link share kosong di perangkat lain. Solusi: app **publish** katalog ke SATU file JSON di **Google Drive** lewat Apps Script; halaman katalog **baca** dari sana → semua orang lihat katalog sama & terbaru. Code.gs: `doGet ?route=catalog` (PUBLIK, tanpa token) + action `publishCatalog` + file Drive (anyone-view, id di ScriptProperties). `src/services/sheetSync/publicCatalog.js`: `buildPublicCatalog` (HANYA READY+`publicVisible`, field AMAN publik — tanpa modal/laba/sumber/IMEI), `publishPublicCatalog` (+ profil toko nama/WA agar pelanggan bisa kontak), `fetchPublicCatalog`, `schedulePublicCatalogPublish` (auto-publish debounce). `Catalog.jsx` fetch saat buka (fallback lokal) + cache profil. m-Admin Sync: tombol "Publish Katalog Publik"; Dashboard `useEffect` auto-publish saat `catalogData` berubah. Config `getPublicCatalogUrl` (env `VITE_PUBLIC_CATALOG_URL`, fallback URL sync owner). `docs/DEPLOY.md` §F. |
| 2026-06-16 | **Katalog publik v2 — FOTO = URL CLOUD + indikator status** (revisi: foto harus URL cloud, bukan base64 lokal). Code.gs: action `uploadPhoto` (base64→file Drive di folder `miphone_catalog_photos` anyone-view→balas URL `drive.google.com/thumbnail?id=...&sz=w1000`). `publicCatalog.js`: `buildPublicCatalog` baca katalog dari **storage** (bukan React state), upload foto via `uploadCatalogPhoto`, **cache URL by photo.id** di `miphone_catalog_photo_urls` (tak upload ulang), katalog publik simpan `{url}` bukan base64. `usePhotoSrc` dukung `photo.url` (prioritas: url→src→key IDB); `UnitImage` fallback placeholder saat `<img>` gagal (`onError`). **Indikator admin** `readPublishStatus` (`miphone_catalog_publish_status`: never/success/failed + waktu + count) → pill "Sudah/Belum/Gagal publish". `schedulePublicCatalogPublish()` tanpa arg (baca storage). SW `v14`. 93 test, lint/build/Code.gs OK. **Sisa aksi owner: re-deploy `Code.gs` (izinkan Drive) + isi `VITE_PUBLIC_CATALOG_URL` di `.env` + build/deploy + tap Publish sekali.** |
| 2026-06-17 | **Cloud-first re-arsitektur — Tahap 1 (Identitas backend) + Tahap 3 (RBAC).** Pilihan owner: backend = **Apps Script** (bukan Netlify Functions — drag-drop deploy tak bisa host Functions). Audit 6-dimensi (read-only adversarial) memetakan kondisi: Sheets/katalog/foto/finance/UI = SUDAH; auth/RBAC/device/cloud-data = baru. **Tahap 1**: Code.gs action `login` (PIN diverif **SHA-256** server-side salt `miphone-auth-2026` → session token + role), lockout 5x/5mnt per device, registry device (Owner pertama auto-approve, lainnya PENDING) di ScriptProperties + **LockService**; actions `session`/`listDevices`/`setDevice` (approve/reject/revoke + hapus sesi saat dicabut). 3 PIN: Owner 282324 / Admin 282828 / Co-Owner 190794 (hash di backend, **bukan** polos di frontend). Client: `src/services/deviceId.js`, `authClient.js`, `auth.js` `authenticatePin` ASYNC (backend-first + fallback lokal FNV-1a hanya utk device yg pernah approved), `validateSession()` (revoke jarak jauh → logout). `App.jsx` login async + layar "menunggu persetujuan". m-Admin User & PIN → `DeviceManagerPanel`. **Tahap 3**: `src/utils/roles.js` matriks akses (FIX bug `/owner/i.test('Co-Owner')===true`); Owner penuh, Co-Owner ops+mitra+family tanpa m-Admin, Admin ops saja tanpa mitra/family/admin/Priv/laba; Dashboard pakai `canAccessModule`/`canSeeFinance`, sembunyikan Laba Bersih dari Admin, Priv dijaga `canSeePriv`. +10 test → **108**. SW `v17`. lint/build/Code.gs OK. **Sisa: Tahap 4 (data non-stok cloud-first + merge aman) & Tahap 5 (audit log). Aksi owner: re-deploy `Code.gs` (izinkan ScriptProperties), build+deploy app, login 282324.** |
| 2026-06-17 | **Audit keamanan & logika (gabungan owner + Codex) — 5 batch.** **Batch1 (auth)**: login 100% backend — HAPUS hash FNV-1a + localAuth + lockout/role di frontend (`auth.js`); `authClient` POST text/plain DULU (PIN di body, bukan URL) → fallback GET; Ganti PIN = action backend `setPin` (Owner-only, SHA-256 override di `miphone_pin_overrides`). **Batch2 (finance)**: hapus tebakan modal 18% (`FALLBACK_MARGIN`) — `getUnitModal`/`getInvoiceModal`=0 bila kosong, `getUnitProfit`=0 bila modal kosong; laba dashboard/labaTotal hitung HANYA nota ber-modal; notif "Modal belum diinput". **Batch3**: katalog publik JUJUR (tak fallback diam-diam ke stok lokal; pesan "gagal dimuat"); `visibleNotifications` saring Mitra/Family/finance dari Admin; Priv = lokal-saja + note UI; verifikasi tak ada IMEI palsu. **Batch4**: hapus unit SOLD wajib ketik "HAPUS" (anti fat-finger); debounce 300ms (`useDebouncedValue`) filter daftar unit; auto-pull Google Sheet saat login (`importSheetToLocal` paralel `syncOnLogin`). Catatan: kas DERIVED dari invoices → hapus nota auto-koreksi kas (tak perlu refund-mutation; itu malah double-subtract). SW `v27`. 113 test, lint/build/Code.gs OK. |
| 2026-06-17 | **Login GET (fix CORS) + Tahap 4 (data cloud-first) + Tahap 5 (audit server).** **Diagnosa produksi**: login/katalog gagal karena deployment Apps Script ke-set minta sign-in Google (bukan "Anyone") → semua request anonim dialihkan. Fix owner: set akses **Anyone**. Selain itu **POST lintas-origin tak andal** di browser → pindahkan auth ke **GET** (`doGet ?auth=1&action=...`). Setelah itu login JALAN di laptop+iPhone. **Tahap 4a**: collections data non-stok di Apps Script (`getCollection` GET / `putCollection` POST, 1 koleksi=1 file Drive privat, versi+optimistic-concurrency+LockService, **RBAC server-side** `collectionAllowed_`). Client `src/services/cloudSync.js` + panel `DataSyncPanel` (Upload/Download/Upload Paksa manual, konfirmasi+backup). **Tahap 4b**: transport **tahan-banting** (POST→fallback GET-bertahap `putChunk` via CacheService); **auto pull-on-login** (`syncOnLogin` di App.jsx, terapkan cloud bila lokal tak berubah, konflik→banner TIDAK menimpa); **auto push-on-write** (`dataStore` pancarkan `miphone:write`→`cloudAutoSync` debounce push; `writeLocal` tak memancarkan→cegah loop); versi lokal hanya naik saat cloud diterapkan. **Tahap 5**: `appendAudit_`/`getAudit` (file Drive, login/device/write), tampil di DeviceManagerPanel. +3 test → **111**. SW `v21`. lint/build/Code.gs OK. **Catatan: owner hemat deploy Netlify → semua di-batch utk 1 deploy. Sisa: audit akhir + revisi.** |
| 2026-06-18 | **Audit akhir + final hardening (gabungan owner+Codex+Gemini, dikerjakan Claude). BATCH KLIEN (1 build Netlify, jalan dgn Code.gs sekarang).** (1) **Auth POST-only** — `authClient.callAuth` HAPUS fallback GET (PIN/token tak pernah di URL/log). (2) **Koleksi cloud POST-only** — `cloudSync.pullCollection`→POST `getCollection`, `pushCollection`→POST saja (hapus `callGet`/`pushViaChunks`/`uuid`/`CHUNK_SIZE`; token keluar dari URL). (3) **Fix "new device trap"** — `cloudAutoSync.syncOnLogin` pakai `hasRealLocalData` (abaikan `fromImport`/`fromSheet`/seed) → perangkat baru auto-ambil cloud, bukan false-conflict; seed/import TIDAK di-push. (4) **`flushDirty`** (login via App.jsx + `online` via main.jsx) → koleksi dirty yg terlewat akhirnya ter-push. (5) **Race `miphone_invoices` hilang** — App.jsx login URUT: `syncOnLogin()` → `importSheetToLocal()` → `flushDirty()` (bukan `Promise.all`). (6) **IMEI palsu DIBUANG** — `Dashboard.handleSimpanUnit` & `InternalTemplates.handleSaveUnit` tak lagi bikin `35${Date.now()}`/`SN${Date.now()}`; IMEI kosong → READY + `incomplete:true`; cek duplikat hanya bila IMEI diisi. (7) **`publicVisible`/images/archived lokal dipertahankan** saat re-import Sheet (`mergeUnitPair`) → toggle katalog tak ke-reset. (8) **Alert Kas Keluarga disembunyikan dari Admin** (`dashboardAlerts` gated `canAccessModule('family')`). (9) **Detail katalog dinamis** — "Garansi Toko 7 Hari" & "Catatan Toko" dari `storeProfile.warranty`/`storeProfile.note` (default ditambah); penghitung foto `x/y` hanya bila >1 foto; fallback garansi "Internasional"→"-". (10) **Katalog publik jujur** — `fetchPublicCatalog` LEMPAR error saat server gagal (bukan diam-diam stok lokal). (11) **CSS `@media print`** — sembunyikan `.bottom-nav`/`.logout-btn`/banner saat cetak nota. 113 test, lint, build OK. **⚠️ Tes login segera setelah deploy (fallback GET dihapus).** **SISA (belum, queue): RBAC finance m-Info/m-Database utk Admin; tombol massal "Tampilkan semua READY"; handler asli Approval Koreksi/Cetak; nota default kosong+`new Date()`; cleanup menuStructure (Tindak Lanjut/summary Akun); BATCH CODE.GS (1 deploy Apps Script): global login throttle + prune `miphone_devices`, strip modal/laba utk role non-finance di `getCollection`, aksi `clearRow` (hapus unit→bersihkan Sheet), Sheet sync pakai session token (pt7), PIN min 6, buang `getBackgrounds` mati; foto multi-device `miphone_unit_media`. JANGAN deploy dulu — tunggu batch lanjut biar 1 build.** |
| 2026-06-18 | **Final hardening LANJUTAN (batch 2-4) — RBAC finance + Code.gs + UI.** **RBAC finance (Admin tak lihat modal/laba)**: thread boolean `canSeeFinance` (=`canSeeFinance(userRole)`) Dashboard→MenuListScreen→InfoPopupMenuScreen→InfoUnitReportScreen DAN Dashboard→DetailScreen/TabScreen→TemplateOutlet(+templateProps)→DatabaseWorkspaceScreen. m-Info: `enrichInfoUnit`/`buildInfoUnitRows` redaksi Harga Modal→"—" & unit-READY tampil harga jual (label "Harga") utk Admin; laporan **info-keuangan & info-mitra disaring** dari menu Admin. m-Database Supplier: kartu+detail "Modal Tertanam" disembunyikan dari Admin. **Approval Koreksi** (Setujui/Tolak) kini `canApprove={canSeeFinance}` (Owner/Co-Owner saja; Admin lihat "Menunggu persetujuan Owner") — thread ke SalesHistoryScreen via TransactionFunctionScreen + 2 site Dashboard. **Code.gs (1 deploy)**: hapus `getBackgrounds()` mati di pullAll; PIN min 4→**6**; **throttle login GLOBAL** (`miphone_login_fails` 30/15mnt lintas-device, cegah brute-force rotasi deviceId) + **prune `miphone_devices`** non-approved (anti-DoS ScriptProperties); **`stripFinanceForRole_`** buang modal/profit/laba dari koleksi nota utk role non-finance (server-side, Admin tak bisa intip via localStorage); aksi **`clearRow`** (hapus unit→kosongkan baris Sheet B..O); **`sheetAuthorized_`** = shared TOKEN ATAU session token → **pt7**: Sheet sync pakai session token. **Client pt7**: `client.callWebApp` URL fallback ke global + session token di BODY (bukan URL); `fetchSheetUnits` POST `pull`; `isSheetSyncConfigured` true bila global URL ada → **perangkat baru auto-pull Sheet tanpa setting lokal**. `clearRowInSheet`+`autoClearRow`+antrean retry; `handleDeleteUnit`→`autoClearRow` (atomic delete Sheet). **UI**: nota default contoh DIHAPUS (buyer/wa/ig/manualUnit/serial kosong, tradeEnabled false, fallback unit tanpa "iPhone 14"/"Blue", Tanggal Print=`new Date()`); tombol massal **"Tampilkan semua READY ke katalog"** di SheetSyncPanel; m-Info detail "Fullset/Internasional"→`unit.package`/`unit.warranty`; hapus "Tindak Lanjut" dari menu m-Info. SW `v28`. 113 test, lint, build, Code.gs syntax OK. **DEFERRED (sengaja, butuh desain stabil — bukan dikerjakan setengah): foto multi-device internal (`miphone_unit_media`, masalah key local-id vs syncId); code-split Dashboard (warning chunk); foto carousel m-Info detail.** **AKSI OWNER: (1) re-deploy `Code.gs` (New version, Anyone). (2) build + deploy Netlify SEKALI. (3) TES LOGIN segera (fallback GET dihapus).** |
| 2026-06-18 | **Auto-refresh "begitu dibuka, data terbaru"** (permintaan owner: realtime/up-to-date online). Sebelumnya data hanya tarik-ulang saat LOGIN; buka-ulang PWA selagi sesi aktif (TTL 8 jam) TIDAK menarik ulang (cache basi). Fix: `App.jsx` `pullLatest()` (useCallback, throttle 25 dtk) = `syncOnLogin` → `importSheetToLocal` → `flushDirty` → segarkan `catalogData`; dipanggil saat **masuk area internal** (effect, di-defer timer agar tak melanggar `react-hooks/set-state-in-effect`) DAN saat **app kembali ke depan** (`visibilitychange`/`focus`). `handleLoginSubmit` kini pakai `pullLatest(true)` (paksa). Hasil: tiap app dibuka/di-foreground (online) → data internal otomatis tersegarkan; katalog publik memang sudah refetch tiap buka. Catatan: ini BUKAN live-push antar-perangkat yang sedang sama-sama terbuka (Apps Script tak cocok websocket) — segar saat dibuka/foreground, bukan streaming. 113 test, lint, build OK. |
| 2026-06-18 | **FIX KRITIS transport — POST gagal di Safari ("Load failed"), KEMBALIKAN fallback GET (publish gagal + cegah login break).** Diagnosa dari owner: tombol Publish Katalog → "Gagal publish - tidak bisa menghubungi apps script (load failed)". Akar: **Safari/iOS sering gagal POST lintas-origin ke Apps Script** (quirk redirect `/exec`); GET andal. App selama ini jalan KARENA ada fallback GET — perubahan "POST-only" (keamanan, batch sebelumnya) MENGHAPUS fallback itu → kalau dideploy, **login pun ikut gagal**, dan publish (yang tak pernah punya fallback) gagal duluan. **Koreksi**: (1) `authClient.callAuth` & `cloudSync` (pull/push) dikembalikan ke **POST-dulu → fallback GET / GET-bertahap** (uuid/CHUNK_SIZE/callGet/pushViaChunks direstore). (2) **Kanal UNIVERSAL `xpost`**: `client.callWebApp` POST dulu; gagal → kirim SELURUH body JSON lewat **GET-bertahap** (potong ~1000 char) → Code.gs `xpost_` rakit di CacheService + `dispatchAction_` jalankan (pull/markSold/clearRow/insert/publishCatalog/uploadPhoto) → **payload besar (foto base64) pun lewat**. Trade-off jujur: saat fallback, PIN/token lewat URL (mitigasi HTTPS + approval) — tak terhindar di Apps Script+Safari; POST tetap dicoba dulu (token di body) bila browser mendukung. SW `v29`. 113 test, lint, build, Code.gs OK. **AKSI OWNER tetap: re-deploy `Code.gs` (ada `xpost_`/`dispatchAction_`) + build/deploy Netlify; lalu tes login & Publish.** |
