import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/utils/product_image_helper.dart';

void main() {
  group('ProductImageHelper classification', () {
    test('mendeteksi path lokal Android, Windows, blob URL, dan URI sementara', () {
      expect(
        ProductImageHelper.isBlobUrl(
          'blob:http://localhost:64839/434cf1e9-864c-44c5-a1ec-1274a319bee2',
        ),
        isTrue,
      );
      expect(
        ProductImageHelper.isRemoteUrl(
          'blob:http://localhost:64839/434cf1e9-864c-44c5-a1ec-1274a319bee2',
        ),
        isFalse,
      );
      expect(
        ProductImageHelper.isNonPersistentImagePath(
          'blob:http://localhost:64839/434cf1e9-864c-44c5-a1ec-1274a319bee2',
        ),
        isTrue,
      );
      expect(
        ProductImageHelper.isStorageObjectKey(
          'blob:http://localhost:64839/434cf1e9-864c-44c5-a1ec-1274a319bee2',
        ),
        isFalse,
      );
      expect(
        ProductImageHelper.isLocalFilePath(
          '/data/user/0/com.example.thriftivy_mobile/cache/scaled_1000407363.jpg',
        ),
        isTrue,
      );
      expect(
        ProductImageHelper.isLocalFilePath(
          r'C:\Users\Idea Flex 5i\Downloads\celana_corduroy_vintage_thrift_1728874094_f1287f31_progressive.jpg',
        ),
        isTrue,
      );
      expect(
        ProductImageHelper.isLocalFilePath('file:///storage/emulated/0/a.jpg'),
        isTrue,
      );
      expect(
        ProductImageHelper.isLocalFilePath('content://media/external/images/1'),
        isTrue,
      );
    });

    test('membedakan object key Storage, URL remote, dan asset', () {
      const key = 'products/prod-123/1734800000_ab12c.jpg';
      expect(ProductImageHelper.isStorageObjectKey(key), isTrue);
      expect(ProductImageHelper.isLocalFilePath(key), isFalse);

      const url = 'https://example.supabase.co/storage/v1/object/public/product-images/products/prod-123/a.jpg';
      expect(ProductImageHelper.isRemoteUrl(url), isTrue);
      expect(ProductImageHelper.isStorageObjectKey(url), isFalse);

      const asset = 'assets/images/logo.png';
      expect(ProductImageHelper.isAssetPath(asset), isTrue);
      expect(ProductImageHelper.isStorageObjectKey(asset), isFalse);
    });
  });

  group('ProductImageHelper normalization & URL resolution', () {
    test('normalizeObjectKey mencegah prefix bucket atau slash ganda', () {
      expect(
        ProductImageHelper.normalizeObjectKey(
          '/product-images/products/p1/a.jpg',
        ),
        'products/p1/a.jpg',
      );
      expect(
        ProductImageHelper.normalizeObjectKey('///products/p1/a.jpg'),
        'products/p1/a.jpg',
      );
    });

    test('resolveProductImageUrl menolak blob URL serta path lokal dan menjaga URL penuh', () {
      expect(
        ProductImageHelper.resolveProductImageUrl(
          'blob:http://localhost:64839/434cf1e9-864c-44c5-a1ec-1274a319bee2',
        ),
        isNull,
      );
      expect(
        ProductImageHelper.resolveProductImageUrl(
          '/data/user/0/com.example.thriftivy_mobile/cache/scaled_1000407363.jpg',
        ),
        isNull,
      );
      expect(
        ProductImageHelper.resolveProductImageUrl(
          r'C:\Users\Idea Flex 5i\Downloads\foto.jpg',
        ),
        isNull,
      );
      expect(ProductImageHelper.resolveProductImageUrl(null), isNull);
      expect(ProductImageHelper.resolveProductImageUrl('   '), isNull);

      const fullUrl = 'https://example.supabase.co/storage/v1/object/public/product-images/products/p1/a.jpg';
      expect(
        ProductImageHelper.resolveProductImageUrl(fullUrl),
        fullUrl,
      );
    });

    test('buildProductImageObjectKey membuat key unik berformat products/{id}/{unique}.ext', () {
      final key1 = ProductImageHelper.buildProductImageObjectKey(
        productId: 'prod-123',
        contentType: 'image/jpeg',
      );
      final key2 = ProductImageHelper.buildProductImageObjectKey(
        productId: 'prod-123',
        contentType: 'image/jpeg',
      );

      expect(key1, startsWith('products/prod-123/'));
      expect(key1, endsWith('.jpg'));
      expect(key2, startsWith('products/prod-123/'));
      expect(key2, endsWith('.jpg'));
      expect(key1, isNot(equals(key2)));
    });

    test('detectContentType mengenali JPG, PNG, dan WebP', () {
      expect(ProductImageHelper.detectContentType('foto.JPG'), 'image/jpeg');
      expect(ProductImageHelper.detectContentType('foto.jpeg'), 'image/jpeg');
      expect(ProductImageHelper.detectContentType('foto.png'), 'image/png');
      expect(ProductImageHelper.detectContentType('foto.webp'), 'image/webp');
      expect(ProductImageHelper.detectContentType('foto.gif'), isNull);
    });
  });
}
