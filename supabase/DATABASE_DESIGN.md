# Rancangan Database Final — Thriftivy Mobile (Supabase PostgreSQL)

Dokumen ini adalah sumber kebenaran skema backend yang selaras dengan model Dart di
`lib/models/` dan service di `lib/services/`. Migration ada di `supabase/migrations/`
dan dijalankan berurutan `0001` → `0012`.

> Tidak ada password, API key, `anon key`, atau `service_role` yang disimpan di
> repository. Kredensial diberikan lewat `--dart-define` / environment saat run.

---

## 1. ERD dan Kardinalitas

```mermaid
erDiagram
    AUTH_USERS ||--o| PROFILES : "1:1 (id)"
    PROFILES ||--o{ PRODUCTS : "created_by"
    PROFILES ||--o{ BOOKINGS : "created_by"
    PROFILES ||--o{ ORDERS : "processed_by"
    PROFILES ||--o{ STOCK_HISTORIES : "user_id"
    PRODUCTS ||--|| PRODUCT_COSTS : "1:1 (product_id)"
    PRODUCTS ||--o{ BOOKINGS : "product_id"
    PRODUCTS ||--o{ ORDERS : "product_id"
    CUSTOMERS ||--o{ BOOKINGS : "customer_id"
    CUSTOMERS ||--o{ ORDERS : "customer_id"
    BOOKINGS ||--o| ORDERS : "booking_id UNIQUE"
    ORDERS ||--o| PAYMENTS : "order_id UNIQUE"
    PRODUCTS ||--o{ STOCK_HISTORIES : "product_id"

    AUTH_USERS {
      uuid id PK
      text email
    }
    PROFILES {
      uuid id PK,FK
      text name
      text email
      text role
      boolean is_active
    }
    PRODUCTS {
      uuid id PK
      text product_code
      text product_name
      text brand
      text category
      integer selling_price
      text status
      uuid created_by FK
    }
    PRODUCT_COSTS {
      uuid product_id PK,FK
      integer purchase_price
      uuid updated_by FK
    }
    CUSTOMERS {
      uuid id PK
      text name
      text whatsapp_number
      boolean is_active
    }
    BOOKINGS {
      uuid id PK
      text booking_code
      uuid product_id FK
      uuid customer_id FK
      text customer_name
      text customer_phone
      text source
      text status
      uuid created_by FK
    }
    ORDERS {
      uuid id PK
      text order_code
      uuid booking_id FK
      uuid product_id FK
      uuid customer_id FK
      integer total_amount
      text status
      text payment_status
      text payment_method
      uuid processed_by FK
    }
    PAYMENTS {
      uuid id PK
      uuid order_id FK
      integer amount
      text method
      timestamptz paid_at
    }
    STOCK_HISTORIES {
      uuid id PK
      uuid product_id FK
      uuid user_id FK
      text previous_status
      text new_status
      text reference_type
    }
    STORE_PROFILE {
      smallint id PK
      text store_name
      text logo_path
      uuid updated_by FK
    }
```

### Daftar tabel

| # | Tabel | PK | FK utama | Catatan |
|---|---|---|---|---|
| 1 | `profiles` | `id` | `id` → `auth.users` | 1:1 dengan auth; `role owner/admin`, `is_active`. |
| 2 | `products` | `id` | `created_by` → `profiles` | Tanpa `purchase_price`; status `available/booked/sold`. |
| 3 | `product_costs` | `product_id` | `product_id` → `products`; `updated_by` → `profiles` | Harga modal, 1:1, RLS Owner-only. |
| 4 | `customers` | `id` | `created_by` → `profiles` | `customer_id` nullable di booking/order; snapshot nama/telepon tetap ada. |
| 5 | `bookings` | `id` | `product_id`, `customer_id`, `created_by` | Sumber `tiktok_live/whatsapp`; status `active/expired/cancelled/converted`. |
| 6 | `orders` | `id` | `booking_id` UNIQUE, `product_id`, `customer_id`, `processed_by` | Single-item; `booking_id` UNIQUE (1 booking = maks 1 order). |
| 7 | `payments` | `id` | `order_id` UNIQUE → `orders`; `created_by` | 1:0..1 dengan order; satu pembayaran per order. |
| 8 | `stock_histories` | `id` | `product_id`, `user_id` → `profiles` | Audit perubahan status, diisi trigger. |
| 9 | `store_profile` | `id` (selalu 1) | `updated_by` → `profiles` | Satu baris profil toko; tulis Owner-only. |

`brands`, `categories`, `live_sessions`, dan `order_details` **tidak dibuat** pada tahap ini:
brand/kategori tetap `text`, live session & kedaluwarsa 24 jam ditunda, dan order tetap single-item.

---

## 2. Pemetaan kolom ↔ model Dart

Kolom DB `snake_case` dipetakan ke field `camelCase` pada `fromJson`/mapper service.
Nilai enum dikirim/diterima sebagai lowercase `snake_case`.

| Model Dart | Field Dart | Kolom DB | Catatan nilai |
|---|---|---|---|
| `Product` | `id` | `products.id` | uuid (DB-generated). |
| | `productCode` | `product_code` | unique. |
| | `productName` | `product_name` | |
| | `brand` / `category` | `brand` / `category` | `text`, bukan FK. |
| | `size`,`color`,`condition`,`description` | `size`,`color`,`condition`,`description` | |
| | `sellingPrice` | `selling_price` | integer Rupiah. |
| | `purchasePrice` | `product_costs.purchase_price` | Owner-only; digabung di service untuk Owner. |
| | `imagePath` | `image_path` | object key Storage, bukan path lokal. |
| | `status` | `status` | `available/booked/sold` (`ProductStatus.name`). |
| | `createdAt` | `created_at` | timestamptz. |
| `Booking` | `bookingCode` | `booking_code` | |
| | `productId` | `product_id` | |
| | `customerName` / `customerPhone` | `customer_name` / `customer_phone` | snapshot. |
| | `source` | `source` | `tiktokLive` ↔ `tiktok_live`; `whatsapp` ↔ `whatsapp`. |
| | `bookingDate` | `booking_date` | |
| | `status` | `status` | `active/expired/cancelled/converted`. |
| | `notes` | `notes` | |
| `Order` | `orderCode` | `order_code` | |
| | `bookingId` / `productId` | `booking_id` / `product_id` | |
| | `customerName` / `customerPhone` | `customer_name` / `customer_phone` | snapshot. |
| | `orderDate` | `order_date` | |
| | `totalAmount` | `total_amount` | integer, `> 0`. |
| | `status` | `status` | `pending/completed/cancelled`. |
| | `paymentStatus` | `payment_status` | `unpaid/paid`. |
| | `paymentMethod` | `payment_method` | `cash`; `bankTransfer` ↔ `bank_transfer`; `eWallet` ↔ `e_wallet`. |
| | `notes` | `notes` | |
| `AuthUser` | `id`,`name`,`email`,`role` | `profiles.id`,`name`,`email`,`role` | `role` `owner/admin`. |

`customer_id`, `created_by`, `processed_by`, `updated_by`, `expires_at`, dan
`avatar_initials` adalah kolom backend; model Dart lama tidak memiliki field tersebut
dan `fromJson` mengabaikan key tambahan, sehingga format JSON lama tidak diubah.

---

## 3. Aturan integritas & konsistensi

- `orders.booking_id` **UNIQUE** — satu booking maksimal satu order.
- Index parsial `one_active_booking_per_product` — satu booking `active` per produk.
- Hanya produk `available` yang bisa di-booking; booking aktif mengubah produk ke `booked`.
- Produk `sold` tidak bisa di-booking (dicegah RPC + status produk).
- Pembatalan booking aktif mengembalikan produk ke `available`.
- Konversi: hanya booking `active`; order awal `pending/unpaid`; produk tetap `booked`.
- Pembayaran: satu kali (`payments.order_id` UNIQUE + guard RPC + lock baris);
  order menjadi `paid/completed`, produk `sold`, pembayaran tercatat di `payments`.
- Pembatalan order: hanya `pending/unpaid`; order `cancelled`, booking terkait
  `cancelled`, produk kembali `available`; atomik dalam `cancel_order`.
- FK transaksi memakai `ON DELETE RESTRICT` agar histori tidak rusak; akun/ pelanggan
  dinonaktifkan (`is_active=false`), bukan dihapus. `product_costs` memakai `CASCADE`.
- Trigger `trg_products_stock_history` mengisi `stock_histories` pada perubahan status.

---

## 4. RPC (SECURITY DEFINER, `search_path` di-set, cek `auth.uid()` + profil aktif + role)

1. `create_booking(p_product_id, p_customer_name, p_customer_phone, p_source, p_notes, p_booking_date)`
2. `cancel_booking(p_booking_id)`
3. `create_order_from_booking(p_booking_id, p_payment_method, p_notes, p_order_date)`
4. `confirm_order_payment(p_order_id, p_payment_method)`
5. `cancel_order(p_order_id)`
6. `get_order_financials(p_order_id)` — Owner-only.
7. `report_sales(p_date_from, p_date_to)` — Owner-only.
8. `report_brand_sales(p_date_from, p_date_to)` — Owner-only.
9. `report_category_sales(p_date_from, p_date_to)` — Owner-only.

GRANT EXECUTE hanya untuk `authenticated`; `PUBLIC`/`anon` dicabut. Fungsi laporan &
keuangan menolak Admin dengan `42501`.

---

## 5. RLS singkat

- `profiles`: SELECT diri sendiri atau Owner; UPDATE hanya Owner (kelola role/status).
- `products`: ALL untuk internal aktif (Owner+Admin).
- `product_costs`: ALL hanya Owner; Admin ditolak RLS (bukan sekadar UI).
- `customers`, `bookings`, `orders`, `payments`, `stock_histories`: SELECT internal aktif;
  penulisan transaksi hanya via RPC/trigger (tidak ada kebijakan INSERT/UPDATE/DELETE REST).
- `store_profile`: SELECT internal; tulis hanya Owner.
- `is_owner()` / `is_active_profile()` SECURITY DEFINER STABLE untuk menghindari rekursi RLS.

---

## 6. Langkah manual setelah migration (TIDAK dijalankan otomatis)

1. Buat project di Supabase Dashboard, jalankan `supabase/migrations/0001..0012` via
   SQL Editor atau Supabase CLI (`supabase db push`).
2. Buat akun Owner via **Authentication → Users → Add user**, lalu promosikan manual:
   ```sql
   update public.profiles set role = 'owner'
   where email = 'OWNER_EMAIL_ANDA';
   ```
   Jangan promosikan semua pengguna baru menjadi Owner (trigger default `admin`).
3. Akun Admin dibuat via Dashboard (sesuai ketentuan; Edge Function manajemen Admin ditunda).
   Nonaktifkan dengan `update public.profiles set is_active = false where email = ...;`
4. Jalankan aplikasi dengan konfigurasi (jangan hardcode):
   ```bash
   flutter run \
     --dart-define=SUPABASE_URL=https://PROJECT.supabase.co \
     --dart-define=SUPABASE_ANON_KEY=anon-or-publishable-key
   ```
   `service_role` **tidak pernah** masuk ke Flutter.
5. Bucket `product-images` dan `store-assets` dibuat oleh migration `0012_storage.sql`.

Saat `SUPABASE_URL`/`SUPABASE_ANON_KEY` belum diisi, aplikasi tetap berjalan memakai
`MockAuthService` + `Local*Service` (tidak ada koneksi yang dikarang).
