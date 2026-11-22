<div align="right">

[English](README.md) · **Bahasa Indonesia**

</div>

# Everything Task — Manajer Tugas

![Everything Task](docs/screenshots/cover.jpg)

[![Flutter](https://img.shields.io/badge/Flutter-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![Gemini](https://img.shields.io/badge/Gemini-8E75B2?style=flat-square&logo=googlegemini&logoColor=white)](https://ai.google.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow?style=flat-square)](LICENSE)

**Everything Task** adalah aplikasi manajemen tugas *offline-first* untuk iOS dan Android. Mencakup kebutuhan harian (tugas, subtugas, kategori, prioritas, tugas berulang, dan pengingat), dilengkapi kalender dan analitik, serta dapat menyusun draf tugas dari satu kalimat biasa menggunakan **Google Gemini**.

## Fitur

- **Tugas dan subtugas** dengan prioritas (rendah, sedang, tinggi), waktu mulai/selesai, dan bilah progres dari subtugas.
- **Kategori** yang Anda buat dan kelola sendiri, dengan filter dan pengurutan.
- **Tugas berulang** (harian, mingguan, bulanan): menyelesaikan satu tugas otomatis membuat kemunculan berikutnya.
- **Pengingat** lewat notifikasi lokal.
- **Kalender** untuk melihat semua jadwal.
- **Analitik**: total, penyelesaian, dan grafik per prioritas serta kategori.
- **AI Quick Add**: ketik "Belajar untuk kuis besok jam 2 siang", lalu Gemini menyusun tugas beserta subtugasnya untuk Anda tinjau sebelum disimpan. **Anda memakai API key sendiri**; kunci hanya disimpan di perangkat dan tidak pernah dibundel ke aplikasi.
- **Tema terang, gelap, dan ikut sistem**, serta **cadangan dan pemulihan** dalam format JSON.

## Tangkapan layar

Semua tangkapan layar memakai **data demo fiktif**.

| Tugas | Analitik | Kalender |
|---|---|---|
| ![Tugas](docs/screenshots/tasks-light.jpg) | ![Analitik](docs/screenshots/analytics-light.jpg) | ![Kalender](docs/screenshots/calendar-light.jpg) |

| Tugas baru | Tema gelap | AI Quick Add |
|---|---|---|
| ![Tugas baru](docs/screenshots/new-task-light.jpg) | ![Gelap](docs/screenshots/tasks-dark.jpg) | ![AI](docs/screenshots/ai-quick-add-dark.jpg) |

## Teknologi

| Bagian | Teknologi |
|---|---|
| Aplikasi | Flutter, Dart |
| State management | `flutter_bloc` (BLoC dan Cubit) |
| Penyimpanan | `shared_preferences` (di perangkat, JSON) |
| Notifikasi | `flutter_local_notifications`, `timezone` |
| Grafik dan kalender | `fl_chart`, `table_calendar` |
| AI | REST API Gemini `generateContent` lewat `http` |
| Pengujian | `flutter_test`, `mocktail`, `integration_test` |

## Memulai

```bash
git clone https://github.com/Rizky28eka/everything-task-app.git
cd everything-task-app
flutter pub get
flutter run
```

Membutuhkan Flutter 3.44+ (Dart SDK ^3.8). Target deployment iOS adalah 15.0.

### Mengaktifkan AI Quick Add

1. Buat API key gratis di [Google AI Studio](https://aistudio.google.com/apikey).
2. Di aplikasi buka **Settings, Gemini** lalu tempel kuncinya. Model bawaan adalah `gemini-2.5-flash` dan bisa diganti di sana.

Kunci tersimpan di penyimpanan lokal perangkat. Tanpa kunci, fitur lain tetap berjalan normal.

## Pengujian

```bash
flutter analyze
flutter test        # 54 tes unit dan widget
```

Yang dicakup: model tugas dan pengulangan, repository, klien Gemini (termasuk penanganan error), dan alur AI quick-add.

### Membuat ulang tangkapan layar

Tangkapan layar dihasilkan oleh integration test yang mengisi data fiktif:

```bash
flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/screenshots_test.dart \
  -d <id-simulator>
```

## Struktur proyek

```text
lib/
├── ai/              Klien Gemini, pengaturan, dan sheet quick-add
├── analytics/       Grafik dan total
├── calendar/        Layar kalender
├── notifications/   Penjadwalan notifikasi lokal
├── settings/        Tema, kategori, Gemini, cadangan dan pemulihan
├── tasks/           data (model, penyimpanan, repository) dan presentation (bloc, halaman, widget)
├── theme/           Tema terang dan gelap
└── routes/          Rute bernama
integration_test/    Pipeline tangkapan layar dengan data demo
test/                Tes unit dan widget
```

## Lisensi

Dirilis di bawah [Lisensi MIT](LICENSE).

## Penulis

**Rizky Eka Haryadi**  
[GitHub](https://github.com/Rizky28eka) · [LinkedIn](https://www.linkedin.com/in/rizky28eka/) · [Portofolio](https://heyeka.vercel.app/projects/everything-task)
