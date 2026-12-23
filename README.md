# Al-Quran

Aplikasi Al-Quran Android (Flutter) yang berjalan offline: teks Arab, latin, terjemahan Indonesia dan Inggris, tafsir Kemenag, jadwal sholat dengan notifikasi adzan, audio murottal yang diunduh per surat, doa harian, dan check-in sedekah harian dengan streak.

## Struktur

```
data/                 JSON hasil scripts/build_data.py (sumber: quran.gading.dev + equran.id)
scripts/
  build_data.py       Unduh dan gabungkan data dari API
  build_assets.py     data/ -> app/assets/data/ (aset ringkas yang dibundel di APK)
  make_icons.py       Ikon launcher, ikon notifikasi, dan logo splash
app/                  Proyek Flutter
  lib/
    main.dart, app.dart
    core/             tema, normalisasi teks, tanggal/Hijriah, widget bersama (navigasi notch, ikon api)
    data/             model, database (impor data sekali), repository
    services/         notifikasi, container service
    features/
      splash/         splash + penyiapan data pertama kali
      shell/          4 tab + navigasi notch + pemutar mini
      home/  reader/  search/  prayer/  doa/  sedekah/  audio/  more/  settings/
  test/               unit test, uji impor data, uji alur aplikasi
```

## Cara kerja data

Data Al-Quran (114 surat, 6.236 ayat, terjemahan, tafsir, 227 doa) dibundel di APK sebagai JSON ringkas (`app/assets/data`). Di database HP, tafsir disimpan terkompresi (deflate) sehingga database hanya ±16 MB. Saat aplikasi pertama kali dibuka setelah install, setelah splash, halaman **Menyiapkan Al-Quran** mengimpor semuanya ke SQLite di HP dengan progres per surat. Pembukaan berikutnya langsung ke beranda tanpa memuat ulang.

Kalau isi data diubah, naikkan `DATA_VERSION` di `scripts/build_assets.py` lalu jalankan ulang. Aplikasi yang sudah terpasang akan mengimpor ulang satu kali. Data pengguna (terakhir dibaca, pengaturan, riwayat sedekah) disimpan terpisah dan tidak ikut terhapus.

Audio tidak dibundel. Pengguna menekan putar, memilih qari, lalu file per ayat diunduh dan disimpan di HP.

## Membangun

Butuh Flutter 3.47+ dan Android SDK (compileSdk 37). Di mesin ini Flutter ada di `D:\tools\flutter` dan Android SDK di `D:\tools\android-sdk`.

```
cd app
flutter pub get
flutter test                     # 36 test: logika, impor data, alur aplikasi
flutter build apk --release --split-per-abi --split-debug-info=build/debug-info
```

Hasilnya satu APK per jenis prosesor di `build/app/outputs/flutter-apk/`:

| File | Untuk | Ukuran |
|---|---|---|
| `app-arm64-v8a-release.apk` | hampir semua HP Android sejak 2017 | ±25 MB |
| `app-armeabi-v7a-release.apk` | HP lama 32-bit | ±22 MB |
| `app-x86_64-release.apk` | emulator dan Chromebook | ±26 MB |

APK gabungan untuk semua prosesor (`flutter build apk --release` tanpa `--split-per-abi`) berukuran ±62 MB. Untuk Play Store pakai `flutter build appbundle --release --split-debug-info=build/debug-info`; Play Store otomatis mengirim bagian yang sesuai HP pengguna. Simpan folder `build/debug-info` untuk membaca stack trace crash dari versi rilis (`flutter symbolize`).

Uji alur di layar HP kecil dengan huruf 1,3x:

```
flutter test test/app_flow_test.dart --dart-define=SMALL=true
```

Membangun ulang data dan aset dari awal:

```
python scripts/build_data.py     # butuh internet, hasil di data/
python scripts/build_assets.py
python scripts/make_icons.py
```

## Catatan sebelum rilis ke Play Store

- APK rilis saat ini ditandatangani dengan kunci debug. Buat keystore sendiri dan atur `signingConfig` di `app/android/app/build.gradle.kts`.
- Notifikasi adzan memakai suara notifikasi bawaan HP. Untuk suara adzan khusus, siapkan file mp3 yang lisensinya aman, taruh di `android/app/src/main/res/raw/`, lalu pasang di kanal `adzan` (`NotificationService`).
- Alarm tepat waktu: Android 12 memakai `SCHEDULE_EXACT_ALARM` (diizinkan bawaan), Android 13+ memakai `USE_EXACT_ALARM` yang langsung aktif tanpa diatur pengguna. Tanpa keduanya Android memberi jendela keterlambatan sampai 1 jam. Play Store membatasi `USE_EXACT_ALARM` untuk aplikasi alarm/kalender dan meminta formulir deklarasi; kalau ditolak, hapus baris itu dari `AndroidManifest.xml`, maka pengguna Android 14+ diminta mengizinkan "Alarm & pengingat" lewat banner di tab Sholat.
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` dipakai untuk menawarkan pengecualian optimasi baterai (sekali saat pertama dibuka, dan di Lainnya > Keandalan notifikasi). Untuk Play Store ini juga perlu alasan di formulir deklarasi (pengingat waktu sholat).
- Di HP Xiaomi, Oppo, Vivo, Realme, Huawei, dan sejenisnya, aplikasi yang ditutup bisa dihentikan paksa sehingga alarm terhapus. Halaman Keandalan notifikasi menampilkan tombol ke pengaturan Autostart khusus merek tersebut, plus notifikasi uji 1 menit.
- Jadwal sholat dihitung di HP (Kemenag: Subuh 20°, Isya 18°, ihtiyat) dan sudah dicocokkan dengan jadwal resmi Kemenag untuk Jakarta, Makassar, Jayapura, dan Medan (selisih maksimal 1 menit).
