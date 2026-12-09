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
- Mode offline setelah login pertama: data dapat dibuka dan perubahan tetap dapat disimpan tanpa internet.
- Sinkronisasi otomatis ke Supabase saat koneksi kembali tersedia.
- **Uang Titipan** untuk mencatat uang milik orang lain secara terpisah:
  - daftar nama pemilik;
  - saldo masing-masing pemilik;
  - histori uang masuk dan keluar;
  - edit atau hapus catatan;
  - tidak pernah masuk ke transaksi, saldo, anggaran, atau laporan pribadi.
- **Tabungan Emas** yang sepenuhnya terpisah dari keuangan utama:
  - pencatatan emas Antam atau perhiasan;
  - berat gram, total harga, harga otomatis per gram, dan tanggal pembelian;
  - ringkasan total modal serta total gram emas;
  - edit atau hapus setiap pembelian fisik.

## Menyiapkan Supabase

Ikuti [`SUPABASE_SETUP.md`](SUPABASE_SETUP.md). Untuk proyek Supabase baru, jalankan seluruh isi:

```text
supabase/schema.sql
```

Jika skema utama sudah pernah dipasang, aktifkan fitur Uang Titipan dengan menjalankan:

```text
supabase/custody_money.sql
```

Aktifkan fitur Tabungan Emas dengan menjalankan:

```text
supabase/gold_savings.sql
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

Keuangan pribadi memakai tabel `wallets`, `categories`, dan `transactions`. Uang titipan memakai tabel `custody_accounts` dan `custody_entries`, sedangkan Tabungan Emas memakai `gold_purchases`. Ketiga modul memiliki model, repository, controller, dan tampilan terpisah sehingga data titipan maupun emas tidak ikut dalam perhitungan keuangan pribadi.

## Cara kerja offline

Supabase tetap menjadi sumber data cloud. Aplikasi juga menyimpan salinan data per akun di SQLite pada ponsel. Setiap perubahan disimpan terlebih dahulu ke SQLite bersama antrean pengiriman, sehingga tombol simpan tidak menunggu jaringan. Antrean dicoba kembali secara otomatis setelah aplikasi dibuka, setiap 15 detik saat masih ada perubahan, dan ketika aplikasi kembali aktif.

Operasi penambahan menggunakan ID yang sama dan `upsert`, sehingga percobaan ulang tidak membuat transaksi atau kategori ganda. Cache dan antrean dipisahkan berdasarkan ID pengguna; data akun lain tidak akan terbuka ketika pengguna berganti akun.
