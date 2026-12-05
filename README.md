# Astralith — Gesture-First Mobile Money Management (Flutter)

Implementasi lengkap **PRD Astralith v1.0 — Fase 1, Fase 2, & Fase 3** menggunakan **Flutter + Riverpod + SQLCipher + Supabase + Home Screen Widget** dengan dukungan **Multi-bahasa (EN / ID)** dan **Multi-mata uang (USD / IDR)**.

## Fitur Utama (Fase 1 – Fase 3 PRD)

1. **Hybrid Dark-Light Design System (Bagian 3)**
   - Latar Obsidian Dark (`#121212` – `#181818`) dengan Pure White Sheet (`#FFFFFF`, radius `30dp`).
   - Kartu berwarna bercahaya ambient glow: **Solar Yellow** (`#FFE033`), **Mint Emerald** (`#2CE5A7`), **Sky Cyan** (`#2AA8FF`), plus Violet & Coral.
   - Tipografi geometris (`Plus Jakarta Sans`) dengan **Tabular Numerals** (`FontFeature.tabularFigures()`) dan hierarki desimal redup (`.43`).
   - 4 tier Haptic Feedback (Ringan, Menengah, Sukses, Error).

2. **Navigasi Gestur Global, Home & Cards (Bagian 4, 5.1 & 5.2)**
   - Swipe horizontal **Insights ↔ Home ↔ Cards** + `FloatingPillDock` 3 ikon.
   - **Peeking Card Stack** di tepi kanan layar Home sebagai affordance swipe/tap ke Cards.
   - **Transactions Bottom Sheet** draggable layar penuh dengan pencarian, filter, detail, edit, & hapus.
   - **Cards / Wallets**: Ambient glow (`CustomPainter`), tombol **Freeze**, **Details**, **Settings**, serta **Toggle Switch** Total Balance.

3. **Recipients, Kalkulator Inline & Swipe-Right-to-Confirm (Bagian 5.3 – 6)**
   - Frequent Recipients Grid 3×2 + segmented sheet `All` & `My accounts` (transfer internal antar kartu).
   - Kalkulator inline real-time (`143 × 2` → pil `= 286`), proteksi pembagian nol (`/ 0`), validasi saldo tidak cukup & kartu dibekukan.
   - **Swipe-Right-to-Confirm** (threshold 60% → ekspansi radial ke layar sukses `#16DB29`; rilis <60% memantul balik dengan `SpringSimulation`).

4. **Insights, Budget Limits, Export & Keamanan (Bagian 5.6 & 8.2)**
   - Donut Chart (`CustomPainter`) per kategori & bar per kartu (Mingguan / Bulanan / Tahunan).
   - Progress bar **Budget Limits** dengan peringatan otomatis **80%** dan **100%**.
   - **Quick Cash Logging** (Keluar/Masuk tunai) & ekspor laporan **CSV** dan **PDF**.
   - Database lokal **Offline-First terenkripsi SQLCipher** (`sqflite_sqlcipher` + `flutter_secure_storage`) & **PIN 6-Digit + Biometrik** (`local_auth`).

5. **Ekosistem Fase 3 (Cloud Sync, Tagihan Berulang, Home Widget, CI/CD)**
   - **Supabase Cloud Sync & Backup**: Skema PostgreSQL + Row Level Security di `supabase/schema.sql`, auto-sync otomatis saat perangkat kembali online (`connectivity_plus`), dan konfigurasi via `--dart-define` atau layar *Profile & Settings → Cloud Sync*.
   - **Tagihan Berulang (*Recurring Bills*)**: CRUD lengkap, frekuensi (Weekly/Monthly/Yearly), *Auto-Post* otomatis saat jatuh tempo dengan deduplikasi bulanan, serta tombol *Pay Now*.
   - **Home Screen Widget**: Bridge `home_widget` + native **Android AppWidget** (`AstralithHomeWidgetProvider.kt` + XML) & **iOS WidgetKit** (`ios/AstralithWidget/AstralithWidget.swift`) dengan deep-link `astralith://quick-send` & `astralith://quick-cash`.
   - **GitHub Actions CI**: `.github/workflows/flutter_ci.yml` menjalankan `flutter analyze`, `flutter test --coverage`, dan build APK otomatis.

## Cara Menjalankan Proyek

```bash
cd /home/kali/astralith
flutter create --platforms=android,ios --org com.astralith .
flutter pub get
flutter test
flutter run
```

### Mengaktifkan Supabase Cloud Sync (Opsional)
1. Jalankan isi file `supabase/schema.sql` di **Supabase Dashboard → SQL Editor**.
2. Jalankan aplikasi dengan `--dart-define` atau masukkan kredensial langsung melalui **Profile → Cloud Sync & Backup**:
```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

### Setup Home Screen Widget
- **Android:** `AstralithHomeWidgetProvider.kt`, layout XML, dan receiver di `AndroidManifest.xml` sudah siap. Tambahkan widget *Astralith* dari layar utama Android.
- **iOS:** Di Xcode, tambahkan target *Widget Extension* bernama `AstralithWidget`, aktifkan capability **App Groups** (`group.com.astralith.app`) pada target `Runner` & `AstralithWidget`, lalu gunakan `ios/AstralithWidget/AstralithWidget.swift`.
