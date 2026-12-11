import 'package:flutter/material.dart';
import '../models/dashboard_summary.dart';
import '../theme/app_colors.dart';
import '../utils/currency_formatter.dart';

/// Service lokal sementara untuk menyediakan data contoh Dashboard.
/// Catatan: Belum terhubung ke backend/API; seluruh angka bersifat placeholder.
class DashboardService {
  DashboardOverview getInitialOverview() {
    const availableCount = 16;
    const bookedCount = 5;
    const soldCount = 3;
    const totalProducts = availableCount + bookedCount + soldCount;
    const sampleSalesAmount = 1850000;

    return DashboardOverview(
      greetingTitle: 'Halo, Tim Thriftivy!',
      greetingSubtitle:
          'Pantau ringkasan produk thrift unik, stok, booking live/chat, dan penjualan dalam satu tempat.',
      isUsingPlaceholderData: true,
      metrics: [
        const DashboardMetric(
          id: 'products',
          title: 'Total Produk',
          value: '$totalProducts item',
          subtitle: 'Katalog thrift (1 stok/barang)',
          badgeLabel: 'Data Contoh',
          icon: Icons.checkroom_rounded,
          accentColor: AppColors.coralRed,
          iconBgColor: AppColors.peachLight,
          isPlaceholder: true,
        ),
        const DashboardMetric(
          id: 'stock',
          title: 'Stok Available',
          value: '$availableCount pcs',
          subtitle: 'Siap dijual atau di-booking',
          badgeLabel: 'Data Contoh',
          icon: Icons.inventory_2_rounded,
          accentColor: AppColors.statusAvailable,
          iconBgColor: AppColors.statusAvailableBg,
          isPlaceholder: true,
        ),
        const DashboardMetric(
          id: 'booking',
          title: 'Booking Aktif',
          value: '$bookedCount item',
          subtitle: 'Dari TikTok Live & WhatsApp',
          badgeLabel: 'Placeholder',
          icon: Icons.bookmark_added_rounded,
          accentColor: AppColors.statusBooked,
          iconBgColor: AppColors.statusBookedBg,
          isPlaceholder: true,
        ),
        DashboardMetric(
          id: 'sales',
          title: 'Penjualan',
          value: CurrencyFormatter.formatRupiah(sampleSalesAmount),
          subtitle: 'Estimasi ringkasan sementara',
          badgeLabel: 'Data Contoh',
          icon: Icons.payments_rounded,
          accentColor: AppColors.darkBrown,
          iconBgColor: AppColors.cream,
          isPlaceholder: true,
        ),
      ],
      stockStatuses: const [
        StockStatusItem(
          label: 'Available',
          count: availableCount,
          color: AppColors.statusAvailable,
          backgroundColor: AppColors.statusAvailableBg,
        ),
        StockStatusItem(
          label: 'Booked',
          count: bookedCount,
          color: AppColors.statusBooked,
          backgroundColor: AppColors.statusBookedBg,
        ),
        StockStatusItem(
          label: 'Sold',
          count: soldCount,
          color: AppColors.statusSold,
          backgroundColor: AppColors.statusSoldBg,
        ),
      ],
      plannedModules: const [
        PlannedModuleItem(
          title: 'Katalog & Stok Produk',
          description:
              'Kelola barang thrift unik (Available, Booked, Sold) beserta detail ukuran dan kondisi.',
          stageLabel: 'Tahap Berikutnya',
          icon: Icons.storefront_rounded,
        ),
        PlannedModuleItem(
          title: 'Booking Live & WhatsApp',
          description:
              'Catat antrean booking pelanggan saat TikTok Live atau WhatsApp agar stok tidak ganda.',
          stageLabel: 'Tahap Berikutnya',
          icon: Icons.live_tv_rounded,
        ),
        PlannedModuleItem(
          title: 'Pesanan & Pelanggan',
          description:
              'Kelola data pesanan pelanggan internal oleh Owner dan Admin tanpa login pelanggan.',
          stageLabel: 'Direncanakan',
          icon: Icons.receipt_long_rounded,
        ),
        PlannedModuleItem(
          title: 'Laporan Penjualan',
          description:
              'Rekap transaksi selesai dan ringkasan omzet usaha secara terstruktur.',
          stageLabel: 'Direncanakan',
          icon: Icons.bar_chart_rounded,
        ),
      ],
    );
  }
}
