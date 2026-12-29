# GeoDinas Mobile — Technical Portfolio (CSXHIBIT 2027)

Aplikasi seluler lintas platform berbasis **Flutter** untuk pencatatan perjalanan dinas berbasis lokasi (*GeoTagging*), pelaporan bukti kunjungan/penginapan langsung dari kamera (*in-app camera*), serta pemantauan riwayat perjalanan dinas secara digital.

> **Catatan Kerahasiaan Mitra:**  
> Repositori ini merupakan versi portofolio teknis yang telah disanitasi. Seluruh URL *Private API* intranet, alamat IP internal, kredensial autentikasi, berkas konfigurasi sensitif, serta data operasional mitra telah dihapus dan digantikan dengan peladen mandiri (*Mock API*) berbasis **Node.js + PostgreSQL** menggunakan data fiktif (*dummy*).

---

## Fitur Utama

- **Autentikasi & Sesi Aman:** Login berbasis *Bearer Token* dengan penyimpanan terenkripsi (`flutter_secure_storage`) serta pengiriman metadata perangkat dan zona waktu.
- **Manajemen Jadwal Dinas:** Menampilkan daftar penugasan per pegawai dengan aturan jendela akses (H-1 hingga H+1) dan penguncian jadwal aktif.
- **Geotagging & Kamera Langsung:** Penarikan koordinat GPS presisi (`geolocator`), visualisasi peta OpenStreetMap (`flutter_map`), serta pengambilan foto bukti kunjungan (*Datang* / *Pulang*) dan penginapan secara langsung tanpa manipulasi galeri.
- **Penandaan Rekan Kerja (*Tagging*):** Mendukung penandaan rekan perjalanan dinas sehingga bukti kunjungan tersinkronisasi ke akun rekan terkait.
- **Riwayat & Bukti Perjalanan:** Linimasa kronologis seluruh bukti kunjungan dan penginapan beserta pratinjau foto dari peladen.

---

## Arsitektur Sistem (Lingkungan Demo Mandiri)

```mermaid
flowchart LR
    A[GeoDinas Mobile<br/>Flutter / Dart] -->|HTTPS REST API<br/>Bearer Token + Multipart Foto| B[Mock API Server<br/>Node.js + Express + Multer]
    B -->|SQL Pool pg| C[(PostgreSQL<br/>geodinas_db)]
```

---

## Teknologi yang Digunakan

| Lapisan | Teknologi |
| :--- | :--- |
| **Mobile Frontend** | Flutter, Dart, `http`, `flutter_secure_storage`, `shared_preferences`, `geolocator`, `image_picker`, `flutter_map`, `latlong2`, `device_info_plus`, `network_info_plus`, `flutter_timezone` |
| **Mock Backend** | Node.js, Express.js, `pg` (node-postgres), Multer, CORS, dotenv |
| **Basis Data** | PostgreSQL (`geodinas_db`), pgAdmin 4 |
| **Pengujian & Tunneling** | Postman, Swagger UI, Ngrok (pengujian perangkat fisik di luar jaringan lokal) |

---

## Struktur Repositori

```text
geodinas-mobile-portfolio/
├── mobile/          # Source code aplikasi Flutter
├── backend-mock/    # Peladen tiruan Node.js + Express.js untuk pengujian mandiri
├── docs/
│   ├── schema.sql   # Skema tabel PostgreSQL & data dummy awal
│   └── screenshots/ # Tangkapan layar antarmuka (data dummy)
└── README.md
```

---

## Cara Menjalankan Secara Lokal

### 1. Siapkan Basis Data PostgreSQL
1. Buat basis data baru bernama `geodinas_db` di PostgreSQL / pgAdmin 4.
2. Jalankan skrip SQL pada berkas `docs/schema.sql`.

### 2. Jalankan Backend Mock (`backend-mock/`)
```bash
cd backend-mock
cp .env.example .env
# Sesuaikan PGUSER, PGPASSWORD, dan PGDATABASE di .env
npm install
node server.js
```
Peladen akan aktif di `http://localhost:3000/api/v1` (cek melalui `GET /api/v1/ping`).

### 3. Jalankan Aplikasi Flutter (`mobile/`)
```bash
cd mobile
flutter pub get
# Untuk Android Emulator (default mengarah ke 10.0.2.2:3000)
flutter run

# Atau arahkan ke URL lokal/Ngrok kustom:
flutter run --dart-define=API_BASE_URL=http://localhost:3000/api/v1
```

**Akun Uji Demo:** `demo_pegawai` / `demo1234`

---

## Pengembang
- **Nama:** Glory Hardy Febriando Sianturi (NIM: 105223013)
- **Program Studi:** Ilmu Komputer — Universitas Pertamina