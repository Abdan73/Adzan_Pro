# AdzanPro

**"Ya Bilal, Arihnaa Bisholat"** *(Wahai Bilal, istirahatkan kami dengan sholat)*

Aplikasi Jadwal Sholat, Kompas Kiblat, dan Al-Qur'an Digital berbasis **Flutter (Material 3)** untuk **Android, iOS, Desktop, dan Web**.

## Unduh & GitHub Pages

- Repository GitHub: [Adzan_Pro](https://github.com/Abdan73/Adzan_Pro)
- Versi Web: https://abdan73.github.io/Adzan_Pro/
- APK Android terbaru: https://github.com/Abdan73/Adzan_Pro/releases/latest/download/Adzan_Pro.apk

Setiap perubahan yang diterima ke branch `main` akan otomatis:

1. Membuat APK Android rilis terbaru.
2. Membuat GitHub Release dengan file `Adzan_Pro.apk`.
3. Memperbarui versi Web di GitHub Pages.

Untuk alarm sholat latar belakang yang andal, gunakan APK Android. Versi Web tidak dapat menjalankan alarm Android saat tab/browser ditutup.

## Fitur Utama

1. **Tab Sholat (API MyQuran v3)**
   - Pencarian kota/kabupaten Indonesia (`https://api.myquran.com/v3/sholat`) dan penyimpanan pilihan lokasi ke `SharedPreferences`.
   - Hero Card dengan *live countdown* per detik menuju waktu sholat berikutnya.
   - Daftar lengkap 8 waktu: **Imsak, Subuh, Terbit, Dhuha, Dzuhur, Ashar, Maghrib, Isya** dengan switch pengingat per waktu sholat.
   - Pemutar audio adzan tunggal dengan tombol **"Hentikan Adzan"** dan *deduplication* agar adzan tidak terpicu berulang pada menit yang sama.
   - Penjadwalan notifikasi latar belakang via `flutter_local_notifications` + `timezone`.
2. **Tab Kiblat**
   - Deteksi koordinat GPS melalui `geolocator` dengan fallback input koordinat manual.
   - Perhitungan sudut bearing kiblat ke Ka'bah (`21.422487° N, 39.826206° E`) menggunakan trigonometri bola.
   - Dial kompas interaktif (`flutter_compass`) dengan getaran/indikator sejajar kiblat, serta simulasi arah hadap dan tampilan derajat sudut pada Desktop/Web.
3. **Tab Al-Qur'an**
   - 114 Surah lengkap beserta ayat, transliterasi Latin, terjemahan Bahasa Indonesia, dan audio murottal dari API eQuran.id v2.
   - Pencarian surah, toggle transliterasi Latin, pemutar murottal per surah/ayat, dan fitur **"Tandai Terakhir Baca"**.

## Catatan Penting: Notifikasi & Audio Latar Belakang (Web vs Native)

- **Android / iOS / Desktop terinstal:** Notifikasi terjadwal menggunakan `zonedSchedule` sehingga tetap muncul di panel notifikasi sistem meskipun aplikasi ditutup atau di latar belakang (Android mendukung audio custom `res/raw/adzan.wav` pada channel notifikasi).
- **Web (`flutter build web`):** Browser modern tidak mengizinkan aplikasi web memutar audio panjang atau menjalankan alarm `zonedSchedule` di latar belakang ketika tab/browser ditutup. Pada mode Web, pengingat berjalan melalui `Timer` selama tab tetap terbuka serta Notification API browser saat tab aktif.

## Cara Pengujian Notifikasi Saat Aplikasi Ditutup (Android)

1. Jalankan di perangkat Android nyata atau emulator:
   ```bash
   flutter run
   ```
2. Pada tab **Sholat**, ketuk tombol **"Aktifkan Notifikasi & Suara Adzan"** lalu setujui izin notifikasi dan alarm terjadwal (*Alarms & Reminders* pada Android 14+).
3. Pastikan minimal satu waktu sholat berikutnya aktif, atau ketuk **"Uji Adzan"** untuk memastikan izin dan suara bekerja.
4. Untuk menguji saat aplikasi ditutup (*killed state*), pastikan waktu sholat berikutnya berada beberapa menit ke depan (atau ubah jam sistem perangkat ke 1 menit sebelum waktu sholat aktif dan buka-tutup aplikasi agar penjadwalan diperbarui), lalu tutup aplikasi sepenuhnya dari *Recent Apps*.
5. Notifikasi sistem akan tetap muncul pada panel notifikasi tepat di waktu sholat.

## Cara Build Produksi

### Build APK Android
```bash
flutter pub get
flutter build apk --release
```
Hasil APK berada di `build/app/outputs/flutter-apk/app-release.apk`.

### Build Web
```bash
flutter pub get
flutter build web --release
```
Hasil build statis berada di `build/web/`.
