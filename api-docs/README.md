# Dokumentasi API Thriftivy Mobile (Swagger UI)

Dokumentasi ini murni **tambahan dokumen**. Tidak ada perubahan pada database,
migration, RLS, RPC, maupun kode Flutter. Backend tetap Supabase
(PostgREST Data API, Supabase Auth, dan RPC PostgreSQL) — tidak ada FastAPI
atau backend baru.

## Isi folder

```
api-docs/
├── openapi.yaml          # Spesifikasi OpenAPI 3.0 (sumber kebenaran endpoint)
├── docs/
│   └── index.html        # Swagger UI resmi (dimuat dari CDN swagger-ui-dist@5)
└── README.md             # Berkas ini
```

## Menjalankan server dokumentasi lokal

Jalankan dari **root project** (`thriftivy_mobile/`) dengan Python 3:

```bash
python -m http.server 8080 --directory api-docs
```

Jika perintah `python` tidak tersedia, coba `py -m http.server 8080 --directory api-docs`.

Kemudian buka:

- Swagger UI: <http://localhost:8080/docs>  (otomatis diarahkan ke `/docs/`)
- Spesifikasi mentah: <http://localhost:8080/openapi.yaml>

Menghentikan server: tekan **Ctrl + C** di terminal yang sama.

> Catatan: `--directory api-docs` menjadikan folder `api-docs` sebagai root
> server, sehingga `/docs/...` dan `/openapi.yaml` sama-sama terlayani.
> Swagger UI memuat aset (CSS/JS) dari CDN `unpkg.com`; diperlukan akses internet
> saat membuka halaman. Tidak ada berkas kunci/rahasia di folder ini.

## Mengatur target Supabase

Di Swagger UI, bagian **Servers**, ubah variabel `project-ref` menjadi ref
project Supabase Anda (samakan dengan `SUPABASE_URL` yang dipakai aplikasi,
mis. `https://abcdefghijkl.supabase.co`). Swagger akan mengirim permintaan
langsung ke `https://<project-ref>.supabase.co`.

## Otorisasi (Authorize)

Klik tombol **Authorize** di Swagger UI. Ada dua skema yang keduanya diperlukan
untuk Data API:

1. **`apikey`** — isi dengan **publishable/anon key** Supabase
   (Supabase Dashboard → Project Settings → API Keys → `anon`/`public`).
   Ini BUKAN `service_role key`. `service_role` tidak pernah dimasukkan ke
   aplikasi maupun dokumentasi ini.
2. **`bearerAuth`** — isi dengan `access_token` JWT hasil login (tanpa awalan
   `Bearer `; Swagger menambahkannya otomatis).

Cara mendapatkan access token untuk pengujian RLS:

1. Di Swagger UI, grup **Authentication**, buka
   `POST /auth/v1/token?grant_type=password` → **Try it out**.
2. Isi `email` dan `password` akun Owner atau Admin uji, lalu **Execute**.
3. Salin nilai `access_token` dari respons.
4. Klik **Authorize**, tempel pada `bearerAuth`, dan pastikan `apikey` juga
   terisi. Kunci disimpan hanya di penyimpanan lokal peramban
   (`persistAuthorization`), tidak ditulis ke `openapi.yaml`.

### Perbedaan hak akses yang dapat diuji

- **Owner**: dapat membuka Laporan Penjualan dan melihat modal/laba
  (`/rpc/report_sales`, `/rpc/report_brand_sales`, `/rpc/report_category_sales`,
  `/rpc/get_order_financials`, `/product_costs`), serta menulis
  `store_profile` dan mengelola `profiles`.
- **Admin**: menu/route laporan ditutup di aplikasi, dan backend menolak
  langsung: RPC laporan/keuangan mengembalikan `403`/`42501`, `product_costs`
  tidak berisi baris modal (RLS), dan penulisan `store_profile`/`profiles`
  ditolak RLS. Admin tetap dapat membaca `store_profile` (read-only) dan
  mengelola produk/boking/order sesuai kebijakan yang ada.

## Endpoint yang didokumentasikan

Sesuai migration `0001`–`0013` dan service Flutter:

- **Authentication**: `POST /auth/v1/token`, `POST /auth/v1/logout`,
  `GET/PATCH /rest/v1/profiles`.
- **Products**: `GET/POST/PATCH/DELETE /rest/v1/products`,
  `GET/POST /rest/v1/product_costs` (Owner-only), view
  `/rest/v1/v_product_stock_summary` dan `/rest/v1/v_products_with_cost`.
- **Customers**: `GET /rest/v1/customers` (saat ini baca saja; tidak ada
  endpoint tulis/RPC pelanggan di migration).
- **Bookings**: `GET /rest/v1/bookings`, RPC `create_booking`, `cancel_booking`.
- **Orders**: `GET /rest/v1/orders`, RPC `create_order_from_booking`,
  `cancel_order`.
- **Payments**: `GET /rest/v1/payments`, RPC `confirm_order_payment`.
- **Stock Histories**: `GET /rest/v1/stock_histories` (diisi trigger).
- **Store Profile**: `GET/POST/PATCH /rest/v1/store_profile` (baca Owner+Admin,
  tulis Owner). Logo diunggah ke Storage `store-assets` lewat
  `SupabaseStorageService` (object key, bukan Base64); kebijakan tulis Storage
  hanya Owner.
- **Sales Reports**: RPC `get_order_financials`, `report_sales`,
  `report_brand_sales`, `report_category_sales` (Owner-only).

Catatan: PostgREST tidak memakai path `/products/{id}`; filter id memakai query
`?id=eq.<uuid>`. Operasi tulis massal PATCH/DELETE pada PostgREST memerlukan
filter (mis. `id=eq...`).

## Catatan CORS dan batasan

- Endpoint cloud Supabase (Auth, REST, Storage) sudah mengirim header CORS yang
  mengizinkan permintaan peramban dengan header `apikey`, `Authorization`, dan
  `Content-Type`, sehingga **Try it out / Execute** dari
  `http://localhost:8080` umumnya langsung berfungsi.
- Jika memakai Supabase self-hosted atau gateway kustom dan melihat error CORS
  di konsol peramban, penyebabnya adalah konfigurasi origin/gateway, bukan
  spesifikasi ini. Solusi amannya adalah menyesuaikan konfigurasi CORS
  gateway/self-hosted tersebut. Tidak ada proxy backend baru yang dibuat.
- Pengujian tulis (POST/PATCH/DELETE/RPC) mengubah data pada project Supabase
  yang dituju. Untuk uji coba, gunakan data/akun uji dan hindari mengubah data
  produksi; lebih baik uji GET terlebih dahulu, lalu POST dengan data uji yang
  aman (mis. booking/produk uji) dan batalkan lewat RPC yang tersedia.
- Kolom `description` pada `store_profile` ditambahkan oleh migration
  `0013_store_profile_description.sql`. Jika backend belum menjalankan
  migration tersebut, kolom itu belum ada di database (dokumentasi tetap valid
  untuk skema target).
