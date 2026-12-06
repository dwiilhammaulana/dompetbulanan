# Dompet Bulanan

Aplikasi pencatat arus keuangan pribadi berbasis Flutter, Supabase, dan login Google native. Data setiap akun disinkronkan melalui cloud dan dilindungi Row Level Security.

## Fitur

- Pemasukan dan pengeluaran dengan kategori serta catatan.
- Edit nominal, jenis, kategori, catatan, dan tanggal transaksi.
- Riwayat transaksi yang dikelompokkan per tanggal.
- Saldo awal dan batas pengeluaran dengan siklus gajian fleksibel.
- Laporan siklus, bulanan, tahunan, dan rentang tanggal khusus.
- Diagram kategori serta grafik perbandingan antarperiode.
- Kategori buatan sendiri dengan pilihan ikon dan warna.
- Login Google native tanpa membuka Chrome.
- **Uang Titipan** untuk mencatat uang milik orang lain secara terpisah:
  - daftar nama pemilik;
  - saldo masing-masing pemilik;
  - histori uang masuk dan keluar;
  - edit atau hapus catatan;
  - tidak pernah masuk ke transaksi, saldo, anggaran, atau laporan pribadi.

## Menyiapkan Supabase

Ikuti [`SUPABASE_SETUP.md`](SUPABASE_SETUP.md). Untuk proyek Supabase baru, jalankan seluruh isi:

```text
supabase/schema.sql
```

Jika skema utama sudah pernah dipasang, aktifkan fitur Uang Titipan dengan menjalankan:

```text
supabase/custody_money.sql
```

## Menjalankan aplikasi

```powershell
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://PROJECT_ID.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_xxx --dart-define=GOOGLE_WEB_CLIENT_ID=CLIENT_ID_WEB.apps.googleusercontent.com
```

## Membuat APK ringan

```powershell
flutter build apk --release --split-per-abi
```

APK akan tersedia di `build/app/outputs/flutter-apk/`. Gunakan varian `arm64-v8a` untuk mayoritas ponsel Android modern.

## Pemisahan data

Keuangan pribadi memakai tabel `wallets`, `categories`, dan `transactions`. Uang titipan memakai tabel `custody_accounts` dan `custody_entries`. Kedua modul memiliki model, repository, controller, dan tampilan terpisah sehingga histori titipan tidak ikut dalam perhitungan keuangan pribadi.
