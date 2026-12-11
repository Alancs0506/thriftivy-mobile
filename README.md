# Thriftivy Mobile

Aplikasi mobile internal berbasis Flutter untuk membantu pengelolaan operasional usaha thrift **Thriftivy** (Proyek UAS Pemrograman Mobile).

> **Catatan Status Saat Ini**: Aplikasi saat ini berada pada **Tahap Fondasi & Dashboard Awal**. Tampilan Dashboard menggunakan **data contoh lokal (placeholder)**, sedangkan backend **REST API** dan database **PostgreSQL** masih berupa **rancangan awal** dan belum diimplementasikan.

---

## Daftar Isi

1. [Project Overview](#1-project-overview)
2. [Latar Belakang](#2-latar-belakang)
3. [Tujuan Aplikasi](#3-tujuan-aplikasi)
4. [Mitra Usaha](#4-mitra-usaha)
5. [Ruang Lingkup dan Fitur Aplikasi](#5-ruang-kup-dan-fitur-aplikasi)
6. [Aktor dan Hak Akses](#6-aktor-dan-hak-akses)
7. [Alur Bisnis Aplikasi](#7-alur-bisnis-aplikasi)
8. [Aturan Pengelolaan Produk dan Stok](#8-aturan-pengelolaan-produk-dan-stok)
9. [Alur Booking dan Pesanan](#9-alur-booking-dan-pesanan)
10. [Rancangan Database PostgreSQL](#10-rancangan-database-postgresql)
11. [Penjelasan 10 Tabel Database](#11-penjelasan-10-tabel-database)
12. [Hubungan dan Relasi Antartabel](#12-hubungan-dan-relasi-antartabel)
13. [Rancangan REST API](#13-rancangan-rest-api)
14. [Teknologi dan Tools](#14-teknologi-dan-tools)
15. [Arsitektur Aplikasi Flutter](#15-arsitektur-aplikasi-flutter)
16. [Struktur Folder Project](#16-struktur-folder-project)
17. [Konsep Desain UI/UX](#17-konsep-desain-uiux)
18. [Instalasi dan Cara Menjalankan Aplikasi](#18-instalasi-dan-cara-menjalankan-aplikasi)
19. [Pengujian Aplikasi](#19-pengujian-aplikasi)
20. [Status Pengembangan](#20-status-pengembangan)
21. [Pengembang dan Informasi Project](#21-pengembang-dan-informasi-project)

---

## 1. Project Overview

**Thriftivy Mobile** adalah aplikasi mobile internal yang dirancang untuk membantu operasional harian usaha fashion thrift **Thriftivy**. Karena barang thrift umumnya bersifat unik (satu item per produk), pengelolaan stok, pencatatan booking saat sesi *live streaming* maupun chat, serta pencatatan pesanan perlu dilakukan secara terstruktur agar tidak terjadi pencatatan ganda (*double booking*) atau selisih stok.

Aplikasi ini hanya digunakan secara internal oleh **Owner** dan **Admin**. Pelanggan tidak perlu membuat akun atau login ke dalam aplikasi.

---

## 2. Latar Belakang

Penjualan produk thrift sering berlangsung cepat melalui sesi **TikTok Live** dan percakapan **WhatsApp**. Ketika banyak pelanggan memesan barang yang hanya tersedia satu unit secara bersamaan, pencatatan manual rentan menimbulkan masalah seperti:

- Barang yang sudah dibooking pelanggan lain tetap tercatat tersedia.
- Riwayat perubahan status barang (tersedia, dibooking, terjual) sulit ditelusuri kembali.
- Rekap penjualan berdasarkan periode, brand, maupun kategori memerlukan waktu lama jika dihitung manual.

Thriftivy Mobile dirancang untuk menjawab kebutuhan tersebut melalui pencatatan stok tunggal yang terpusat dan alur kerja yang sederhana bagi tim internal.

---

## 3. Tujuan Aplikasi

- Membantu **Owner** dan **Admin** memantau kondisi produk dan stok barang thrift secara cepat dari perangkat mobile.
- Menjaga keakuratan status setiap barang unik (`Available`, `Booked`, `Sold`).
- Mempermudah pencatatan booking pelanggan yang masuk melalui **TikTok Live** dan **WhatsApp**.
- Merapikan pencatatan pesanan (*orders*) serta histori perubahan stok (*stock histories*).
- Menyediakan ringkasan laporan penjualan, brand, dan kategori bagi Owner sebagai dasar evaluasi usaha.

---

## 4. Mitra Usaha

- **Nama Mitra**: Mitra Usaha Thriftivy
- **Bidang Usaha**: Penjualan produk fashion thrift (*preloved / curated thrift*)
- **Kanal Penjualan Utama**: TikTok Live dan WhatsApp
- **Pengguna Aplikasi**: Internal toko (Owner dan Admin)

---

## 5. Ruang Lingkup dan Fitur Aplikasi

### Ruang Lingkup Utama (Rancangan Lengkap)
- **Autentikasi & Manajemen Role Internal**: Akses khusus Owner dan Admin (tanpa login pelanggan).
- **Dashboard Ringkasan**: Informasi ringkas jumlah produk, stok tersedia, booking aktif, dan penjualan.
- **Manajemen Produk & Stok Unik**: Pengelolaan katalog barang thrift beserta brand, kategori, harga, dan status stok.
- **Manajemen Pelanggan & Sesi Live**: Pencatatan data kontak pelanggan serta sesi TikTok Live sebagai sumber transaksi.
- **Manajemen Booking & Pesanan**: Pencatatan booking dari TikTok Live/WhatsApp hingga konfirmasi pembayaran menjadi pesanan selesai.
- **Riwayat Stok**: Pencatatan histori perubahan status atau stok setiap produk.
- **Laporan Usaha**: Laporan penjualan, laporan per brand, dan laporan per kategori (khusus Owner sesuai pembagian hak akses).

---

## 6. Aktor dan Hak Akses

Aplikasi hanya memiliki dua aktor internal. Pelanggan berinteraksi melalui TikTok Live atau WhatsApp dan datanya dicatat oleh tim internal tanpa login ke aplikasi.

| Fitur / Hak Akses | Owner | Admin |
| :--- | :---: | :---: |
| Mengelola produk dan stok | Ya | Ya |
| Mencatat dan mengelola booking | Ya | Ya |
| Mencatat dan mengelola pesanan | Ya | Ya |
| Melihat laporan penjualan dan keuntungan | Ya | Tidak |
| Melihat laporan brand dan kategori | Ya | Tidak |
| Mengelola akun Admin | Ya | Tidak |

**Ringkasan Peran:**
- **Owner**: Memiliki akses penuh terhadap pengelolaan produk, stok, booking, pesanan, laporan penjualan dan keuntungan, serta pengelolaan akun Admin.
- **Admin**: Berfokus pada operasional harian seperti mengelola produk/stok dan mencatat booking maupun pesanan, tanpa akses ke laporan keuntungan dan pengelolaan akun Admin.

---

## 7. Alur Bisnis Aplikasi

```text
[Produk Masuk] -> Status: Available
       │
       ├──> Admin mencatat booking (TikTok Live / WhatsApp) -> Status: Booked
       │         │
       │         ├──> Pembayaran dikonfirmasi -> Order Selesai -> Status: Sold
       │         │
       │         └──> Booking dibatalkan / kedaluwarsa -> Status kembali: Available
```

1. Barang thrift didaftarkan ke sistem dengan status awal `Available`.
2. Saat sesi TikTok Live atau melalui chat WhatsApp, Admin atau Owner mencatat data pelanggan dan membuat catatan booking untuk barang yang diminati.
3. Barang yang dibooking otomatis berubah statusnya menjadi `Booked` sehingga tidak ditawarkan ke pelanggan lain.
4. Setelah pelanggan menyelesaikan pembayaran dan dikonfirmasi oleh Admin/Owner, transaksi diproses menjadi pesanan (`orders`) dan status barang berubah menjadi `Sold`.
5. Apabila booking dibatalkan atau melewati masa tunggu, status barang dapat dikembalikan menjadi `Available` dan tercatat pada riwayat stok.

---

## 8. Aturan Pengelolaan Produk dan Stok

- **Stok Unik**: Produk thrift umumnya unik dan hanya memiliki **1 stok per barang** (*single-item inventory*).
- **Status Produk**:
  - `Available`: Barang siap ditawarkan dan dapat dibooking atau dibeli.
  - `Booked`: Barang sedang ditahan sementara untuk pelanggan tertentu dan tidak boleh dibooking ganda.
  - `Sold`: Barang sudah dibayar dan terjual.
- **Audit Perubahan Stok**: Setiap perubahan status/stok produk (misalnya barang masuk, dibooking, batal booking, atau terjual) dirancang untuk dicatat pada tabel `stock_histories` beserta pengguna (`users`) yang melakukan perubahan.

---

## 9. Alur Booking dan Pesanan

1. **Pencatatan Booking**: Admin mencatat minat pembelian pelanggan dari kanal **TikTok Live** (terhubung ke sesi live terkait bila ada) atau **WhatsApp**.
2. **Penguncian Status Barang**: Produk yang masuk daftar booking berubah status menjadi `Booked`.
3. **Konfirmasi Pembayaran**: Ketika pembayaran pelanggan telah dikonfirmasi, data dilanjutkan ke pesanan (`orders` dan `order_details`) dan status produk berubah menjadi `Sold`.
4. **Pembatalan / Kedaluwarsa Booking**: Booking yang dibatalkan atau kedaluwarsa dapat mengembalikan status produk menjadi `Available`.

> **Catatan Aturan Bisnis (Belum Final)**: Usulan batas waktu booking sementara **1x24 jam** masih merupakan rancangan usulan dan **menunggu konfirmasi dari Mitra Usaha Thriftivy**, sehingga belum ditetapkan sebagai aturan final di dalam sistem.

---

## 10. Rancangan Database PostgreSQL

> **Status**: **Rancangan Awal (Belum Diimplementasikan)**. Database PostgreSQL belum dibuat atau dihubungkan ke aplikasi Flutter pada tahap ini.

Database relasional **PostgreSQL** direncanakan untuk menyimpan seluruh data operasional secara konsisten, menjaga integritas stok tunggal melalui relasi *foreign key*, serta mendukung pembuatan laporan penjualan, brand, dan kategori. Atribut yang tercantum di bawah ini merupakan **rancangan awal** dan masih dapat disesuaikan dengan kebutuhan lanjutan bersama Mitra Usaha Thriftivy.

---

## 11. Penjelasan 10 Tabel Database

Seluruh skema di bawah ini merupakan **rancangan awal** yang perlu divalidasi kembali sebelum implementasi backend.

### 1. `users`
Menyimpan akun pengguna internal aplikasi (Owner dan Admin) yang melakukan aktivitas operasional.
- **Primary Key**: `id`
- **Atribut Penting** *(rancangan awal)*: `name`, `username`, `password_hash`, `role` (`owner` / `admin`), `is_active`, `created_at`

### 2. `brands`
Menyimpan daftar merek (*brand*) produk fashion thrift.
- **Primary Key**: `id`
- **Atribut Penting** *(rancangan awal)*: `name`, `created_at`

### 3. `categories`
Menyimpan kategori produk thrift (misalnya atasan, jaket, celana, tas, dll.).
- **Primary Key**: `id`
- **Atribut Penting** *(rancangan awal)*: `name`, `created_at`

### 4. `products`
Menyimpan data barang thrift unik beserta harga dan status ketersediaannya.
- **Primary Key**: `id`
- **Foreign Key**: `brand_id` -> `brands(id)`, `category_id` -> `categories(id)`
- **Atribut Penting** *(rancangan awal)*: `sku_or_code`, `name`, `size`, `condition_note`, `purchase_price` *(rancangan awal untuk perhitungan keuntungan Owner)*, `selling_price`, `stock` (umumnya `1`), `status` (`Available`, `Booked`, `Sold`), `created_at`

### 5. `customers`
Menyimpan data pelanggan yang melakukan booking atau pembelian melalui TikTok Live maupun WhatsApp (tanpa akun login).
- **Primary Key**: `id`
- **Atribut Penting** *(rancangan awal)*: `name`, `whatsapp_number`, `tiktok_username`, `address_note`, `created_at`

### 6. `live_sessions`
Menyimpan catatan sesi *live streaming* TikTok sebagai referensi sumber booking pelanggan.
- **Primary Key**: `id`
- **Foreign Key**: `user_id` -> `users(id)` *(pengelola/pencatat sesi)*
- **Atribut Penting** *(rancangan awal)*: `title`, `platform` (mis. TikTok Live), `session_date`, `notes`, `created_at`

### 7. `bookings`
Menyimpan catatan booking barang thrift oleh pelanggan dari TikTok Live atau WhatsApp.
- **Primary Key**: `id`
- **Foreign Key**: `product_id` -> `products(id)`, `customer_id` -> `customers(id)`, `live_session_id` -> `live_sessions(id)` *(opsional/nullable jika berasal dari WhatsApp)*, `user_id` -> `users(id)` *(Admin/Owner yang mencatat)*
- **Atribut Penting** *(rancangan awal)*: `source_channel` (`TikTok Live` / `WhatsApp`), `booking_status` (`Active`, `Confirmed`, `Cancelled`, `Expired`), `booked_at`, `expires_at` *(rancangan awal; aturan durasi masih menunggu konfirmasi mitra)*, `notes`

### 8. `orders`
Menyimpan transaksi pesanan pelanggan setelah pembayaran dikonfirmasi.
- **Primary Key**: `id`
- **Foreign Key**: `customer_id` -> `customers(id)`, `user_id` -> `users(id)` *(Admin/Owner yang memproses)*
- **Atribut Penting** *(rancangan awal)*: `order_number`, `order_date`, `total_amount`, `payment_status`, `order_status`, `notes`, `created_at`

### 9. `order_details`
Menyimpan rincian item produk yang termasuk dalam satu pesanan (`orders`).
- **Primary Key**: `id`
- **Foreign Key**: `order_id` -> `orders(id)`, `product_id` -> `products(id)`
- **Atribut Penting** *(rancangan awal)*: `quantity` (umumnya `1` untuk item thrift unik), `unit_price`, `subtotal`

### 10. `stock_histories`
Mencatat riwayat perubahan stok atau status produk untuk keperluan pelacakan dan audit internal.
- **Primary Key**: `id`
- **Foreign Key**: `product_id` -> `products(id)`, `user_id` -> `users(id)` *(pengguna yang melakukan perubahan)*
- **Atribut Penting** *(rancangan awal)*: `previous_status`, `new_status`, `quantity_change`, `reference_type` (mis. `initial`, `booking`, `order`, `cancel`), `notes`, `created_at`

---

## 12. Hubungan dan Relasi Antartabel

Ringkasan relasi konseptual antartabel:
- `brands` memiliki banyak `products` (*one-to-many*).
- `categories` memiliki banyak `products` (*one-to-many*).
- `customers` dapat memiliki banyak `bookings` dan `orders` (*one-to-many*).
- `live_sessions` memiliki banyak `bookings` (*one-to-many*).
- `products` memiliki banyak catatan pada `bookings`, `order_details`, dan `stock_histories` (*one-to-many*).
- `orders` memiliki banyak `order_details` (*one-to-many*).
- `users` tercatat sebagai pelaku aktivitas pengelolaan pada `live_sessions`, `bookings`, `orders`, dan `stock_histories`.

```mermaid
erDiagram
    users ||--o{ live_sessions : "mengelola"
    users ||--o{ bookings : "mencatat"
    users ||--o{ orders : "memproses"
    users ||--o{ stock_histories : "mengubah"

    brands ||--o{ products : "memiliki"
    categories ||--o{ products : "mengelompokkan"

    customers ||--o{ bookings : "melakukan"
    customers ||--o{ orders : "memiliki"

    live_sessions ||--o{ bookings : "menghasilkan"

    products ||--o{ bookings : "dibooking pada"
    products ||--o{ order_details : "terjual pada"
    products ||--o{ stock_histories : "memiliki riwayat"

    orders ||--o{ order_details : "berisi"
```

---

## 13. Rancangan REST API

> **Status**: **Rancangan Awal (Belum Tersedia)**. Endpoint REST API di bawah ini merupakan rencana kontrak komunikasi antara aplikasi Flutter dan backend PostgreSQL untuk tahap pengembangan berikutnya.

| Modul | Method | Endpoint (Rancangan) | Deskripsi Rencana |
| :--- | :--- | :--- | :--- |
| **Products** | `GET` | `/api/products` | Mengambil daftar produk beserta filter status/brand/kategori |
| **Products** | `GET` | `/api/products/{id}` | Mengambil detail produk dan status stoknya |
| **Products** | `POST` | `/api/products` | Menambahkan produk thrift baru |
| **Products** | `PUT` | `/api/products/{id}` | Memperbarui data produk atau status stok |
| **Products** | `DELETE` | `/api/products/{id}` | Menghapus data produk (bila belum bertransaksi) |
| **Bookings** | `GET` | `/api/bookings` | Mengambil daftar booking (TikTok Live / WhatsApp) |
| **Bookings** | `POST` | `/api/bookings` | Mencatat booking baru dan mengubah status produk menjadi `Booked` |
| **Bookings** | `PATCH` | `/api/bookings/{id}/confirm` | Mengonfirmasi pembayaran booking menuju pembuatan order (`Sold`) |
| **Bookings** | `PATCH` | `/api/bookings/{id}/cancel` | Membatalkan booking dan mengembalikan produk menjadi `Available` |
| **Orders** | `GET` | `/api/orders` | Mengambil daftar pesanan pelanggan |
| **Orders** | `GET` | `/api/orders/{id}` | Mengambil detail pesanan beserta item di `order_details` |
| **Orders** | `POST` | `/api/orders` | Membuat pesanan baru dari transaksi terkonfirmasi |
| **Sales Reports** | `GET` | `/api/reports/sales` | Rekap laporan penjualan dan keuntungan (khusus Owner) |
| **Brand Reports** | `GET` | `/api/reports/brands` | Rekap performa penjualan per brand (khusus Owner) |
| **Category Reports** | `GET` | `/api/reports/categories` | Rekap performa penjualan per kategori (khusus Owner) |

---

## 14. Teknologi dan Tools

- **Framework Mobile**: Flutter
- **Bahasa Pemrograman**: Dart (Null Safety)
- **Design System**: Material Design 3
- **Database (Direncanakan)**: PostgreSQL
- **Integrasi Backend (Direncanakan)**: REST API (HTTP/JSON)
- **Version Control**: Git & GitHub

---

## 15. Arsitektur Aplikasi Flutter

Aplikasi menggunakan pendekatan **modular sederhana berbasis pemisahan tanggung jawab** (*separation of concerns*) agar mudah dipahami dan dipelihara:

- **`theme/`**: Menyimpan definisi warna (`AppColors`), gaya komponen reusable (`AppStyles`), dan tema aplikasi (`AppTheme`).
- **`utils/`**: Menyimpan konstanta aplikasi (`AppConstants`) serta utilitas pemformatan (`CurrencyFormatter`).
- **`models/`**: Menyimpan class model berorientasi objek dengan *null safety* (saat ini: `DashboardMetric`, `StockStatusItem`, `PlannedModuleItem`, `DashboardOverview`).
- **`services/`**: Menyimpan lapisan penyedia data. Saat ini `DashboardService` menyediakan **data contoh lokal (placeholder)**; pada tahap lanjutan lapisan ini akan dihubungkan ke REST API.
- **`widgets/`**: Menyimpan komponen UI *reusable* seperti kartu metrik, header bagian, status stok, banner info placeholder, dan widget logo.
- **`screens/`**: Menyimpan halaman aplikasi yang menggabungkan widget-widget menjadi antarmuka responsif (`DashboardScreen`).

---

## 16. Struktur Folder Project

```text
thriftivy_mobile/
├── assets/
│   └── images/
│       └── .gitkeep                      # Tempat meletakkan file logo thriftivy_logo.png
├── lib/
│   ├── models/
│   │   └── dashboard_summary.dart        # Model data ringkasan Dashboard awal
│   ├── screens/
│   │   └── dashboard_screen.dart         # Halaman Dashboard awal Thriftivy
│   ├── services/
│   │   └── dashboard_service.dart        # Service data contoh lokal (placeholder)
│   ├── theme/
│   │   ├── app_colors.dart               # Palet warna resmi Thriftivy
│   │   ├── app_styles.dart               # Gaya reusable card, tombol, input, teks
│   │   └── app_theme.dart                # Konfigurasi ThemeData Material 3
│   ├── utils/
│   │   ├── app_constants.dart            # Konstanta nama aplikasi, asset path, spacing
│   │   └── currency_formatter.dart       # Helper pemformatan Rupiah tanpa dependency luar
│   ├── widgets/
│   │   ├── placeholder_notice_banner.dart # Banner penanda data contoh lokal
│   │   ├── planned_module_card.dart      # Kartu preview modul tahap berikutnya
│   │   ├── section_header.dart           # Header section reusable
│   │   ├── stock_status_card.dart        # Visualisasi distribusi Available/Booked/Sold
│   │   ├── summary_stat_card.dart        # Kartu metrik Produk, Stok, Booking, Penjualan
│   │   └── thriftivy_logo.dart           # Loader logo assets/images/thriftivy_logo.png
│   └── main.dart                         # Entry point ThriftivyApp
├── test/
│   └── widget_test.dart                  # Widget test dasar DashboardScreen
├── pubspec.yaml                          # Konfigurasi dependency dan folder assets
└── README.md                             # Dokumentasi project
```

---

## 17. Konsep Desain UI/UX

Antarmuka **Thriftivy Mobile** dirancang agar terasa hangat, rapi, ringan, dan nyaman digunakan pada layar Android:

- **Palet Warna Identitas**:
  - **Off-White** (`#FFFBF7`): Latar belakang utama agar bersih dan nyaman di mata.
  - **Cream** (`#FFF3E8`) & **Peach** (`#FFD8BE` / `#FFE9DA`): Permukaan kartu highlight, badge, dan aksen lembut.
  - **Coral Red** (`#E86A58` / `#C95140`): Aksen utama tombol, ikon, dan penekanan informasi penting.
  - **Dark Brown** (`#3E2723` / `#6D4C41`): Warna teks utama dan teks sekunder untuk kontras yang hangat dan mudah dibaca.
- **Komponen Modern**: Kartu membulat (*rounded cards*), bayangan lembut (*soft shadow*), badge status yang kontras (`Available`, `Booked`, `Sold`), serta penanda jelas untuk data contoh (`Data Contoh` / `Placeholder`).
- **Tata Letak Responsif**: Menggunakan `LayoutBuilder`, `ConstrainedBox`, dan `IntrinsicHeight` agar kartu tersusun rapi (2 kolom di ponsel, 4 kolom di layar lebih lebar) tanpa *overflow* pada berbagai ukuran layar Android.
- **Logo Resmi**: Dikonfigurasi untuk membaca `assets/images/thriftivy_logo.png`; apabila file logo belum dimasukkan, widget menampilkan frame placeholder yang aman tanpa menggantikannya dengan logo palsu.

---

## 18. Instalasi dan Cara Menjalankan Aplikasi

1. Pastikan Flutter SDK sudah terinstal dan berjalan normal (`flutter doctor`).
2. Clone repository atau masuk ke folder project `thriftivy_mobile`.
3. Unduh dependency project:
   ```bash
   flutter pub get
   ```
4. *(Opsional jika file logo resmi sudah tersedia)* Masukkan file logo Thriftivy ke lokasi berikut:
   ```text
   assets/images/thriftivy_logo.png
   ```
5. Jalankan analisis kode statis:
   ```bash
   flutter analyze
   ```
6. Jalankan pengujian widget:
   ```bash
   flutter test
   ```
7. Jalankan aplikasi di emulator Android atau perangkat fisik yang terhubung:
   ```bash
   flutter run
   ```

---

## 19. Pengujian Aplikasi

Pemeriksaan yang sudah dijalankan pada kode saat ini:
- **`flutter analyze`**: Lulus tanpa error maupun peringatan (*No issues found*).
- **`flutter test`**: Lulus (1 widget test pada [test/widget_test.dart](test/widget_test.dart) yang memverifikasi tampilan Dashboard awal dan label `Data Contoh`).

Pemeriksaan yang belum dijalankan:
- **`flutter run` pada emulator/perangkat Android**: Perlu dijalankan secara lokal pada perangkat/emulator target untuk melihat tampilan runtime.
- **Pengujian integrasi backend & database**: Belum dapat dilakukan karena REST API dan PostgreSQL masih dalam tahap rancangan.

---

## 20. Status Pengembangan

### Sudah Diimplementasikan
- Struktur folder Flutter modular (`models`, `services`, `screens`, `widgets`, `theme`, `utils`).
- Konfigurasi tema terpusat (*off-white*, *cream*, *peach*, *coral red*, *dark brown*) dan reusable styles.
- Konfigurasi folder asset `assets/images/` untuk logo Thriftivy dengan penanganan fallback yang aman.
- Halaman **Dashboard Awal** yang responsif dengan kartu ringkasan produk, stok, booking, penjualan, distribusi status barang, dan roadmap modul menggunakan **data contoh lokal (placeholder)**.
- Widget test dasar untuk Dashboard awal.

### Sedang Dikerjakan
- Penyempurnaan dokumentasi rancangan sistem (`README.md`), database PostgreSQL, dan kontrak REST API sebelum masuk ke implementasi fitur berikutnya.
- Menunggu penambahan file logo resmi `assets/images/thriftivy_logo.png` dan konfirmasi final aturan durasi booking dari Mitra Usaha Thriftivy.

### Direncanakan
- Sistem login dan pembatasan hak akses **Owner** & **Admin**.
- Modul CRUD Produk, Brand, Kategori, dan Manajemen Stok Unik (`Available`, `Booked`, `Sold`).
- Modul pencatatan **Booking** (TikTok Live / WhatsApp) dan **Live Sessions**.
- Modul **Orders**, **Order Details**, **Customers**, serta pencatatan **Stock Histories**.
- Modul Laporan Penjualan, Laporan Brand, dan Laporan Kategori (khusus Owner).
- Pengembangan backend REST API dan koneksi database PostgreSQL.

---

## 21. Pengembang dan Informasi Project

- **Nama Project**: Thriftivy Mobile
- **Konteks**: Tugas Akhir / UAS Pemrograman Mobile
- **Platform Target**: Android (Flutter)
- **Mitra**: Mitra Usaha Thriftivy
- **Status Repositori**: Tahap Fondasi Project & Dashboard Awal (Front-end lokal dengan data placeholder)
