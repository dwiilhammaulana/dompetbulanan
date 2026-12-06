# Pengaturan Supabase dan Login Google

## 1. Siapkan proyek Supabase

Gunakan salah satu proyek Supabase yang sudah ada atau buat proyek baru. Dari panel proyek, buka **SQL Editor**, tempel seluruh isi `supabase/schema.sql`, lalu tekan **Run**.

Skrip tersebut membuat tabel `wallets`, `categories`, `transactions`, `custody_accounts`, dan `custody_entries`, mengaktifkan Row Level Security, serta membatasi setiap baris hanya untuk pemilik akun.

Jika tiga tabel keuangan utama sudah pernah dibuat sebelumnya, cukup jalankan isi `supabase/custody_money.sql` satu kali untuk mengaktifkan fitur **Uang Titipan**. Tabel titipan berdiri sendiri dan tidak memengaruhi saldo maupun laporan transaksi pribadi.

## 2. Aktifkan Google OAuth

1. Buka Google Cloud Console > **Google Auth Platform**.
2. Atur **Branding** dan **Audience**. Saat masih tahap pengujian, masukkan akun Google yang akan dipakai sebagai test user.
3. Buat OAuth Client dengan tipe **Web application**.
4. Di Supabase buka **Authentication > Providers > Google**. Salin URL callback yang ditampilkan di sana.
5. Masukkan URL callback Supabase tersebut ke **Authorized redirect URIs** pada OAuth Client Google.
6. Salin **Client ID** dan **Client Secret** Google ke halaman provider Google di Supabase, aktifkan providernya, lalu simpan.

## 3. Daftarkan deep link aplikasi

Di Supabase buka **Authentication > URL Configuration** dan tambahkan Redirect URL berikut secara persis:

```text
com.dompetbulanan.app://login-callback/
```

Konfigurasi Android dan iOS untuk alamat ini sudah tersedia di proyek Flutter.

## 4. Ambil URL dan publishable key

Buka panel **Connect** atau **Project Settings > API** di Supabase, lalu salin:

- Project URL, contoh `https://abcxyz.supabase.co`
- Publishable key, biasanya diawali `sb_publishable_`

Jangan pernah memasukkan `secret` atau `service_role` key ke aplikasi.

## 5. Jalankan aplikasi

```powershell
flutter run --dart-define=SUPABASE_URL=https://PROJECT_ID.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_xxx
```

Untuk membuat APK:

```powershell
flutter build apk --release --dart-define=SUPABASE_URL=https://PROJECT_ID.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_xxx
```

Setelah login pertama, dompet serta kategori bawaan dibuat otomatis khusus untuk pengguna tersebut.

## 6. Login Google native tanpa membuka Chrome

Aplikasi Android/iOS memakai Google Sign-In native. Saat menjalankan aplikasi, sertakan **Web Client ID** dari Google Cloud (bukan Client Secret):

```powershell
flutter run --dart-define=GOOGLE_WEB_CLIENT_ID=CLIENT_ID_WEB_ANDA.apps.googleusercontent.com
```

Di Android, alur ini menampilkan pemilih akun Google native dan menukar ID token langsung ke Supabase. Supabase tetap menggunakan Client Secret hanya di dashboard provider, tidak di aplikasi.
