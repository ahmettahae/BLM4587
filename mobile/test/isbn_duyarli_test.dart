import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitapligim/app/app.dart';
import 'package:kitapligim/core/api_client.dart';
import 'package:kitapligim/core/token_store.dart';
import 'package:kitapligim/features/auth/auth_repository.dart';
import 'package:kitapligim/features/books/kitap.dart';
import 'package:kitapligim/features/books/kitap_repository.dart';
import 'package:kitapligim/features/categories/kategori_repository.dart';
import 'package:kitapligim/features/shelves/raf.dart';
import 'package:kitapligim/features/shelves/raf_repository.dart';

import 'kitap_akisi_test.dart' show OturumluAuthRepository;
import 'sahte_kategori_repository.dart';
import 'sahte_kitap_repository.dart';
import 'sahte_raf_repository.dart';

Future<SahteKitapRepository> _ac(WidgetTester tester, {Size boyut = const Size(500, 1600)}) async {
  tester.view.physicalSize = boyut;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final depo = BellekTokenStore();
  await depo.yaz('sahte-token');
  final kitaplar = SahteKitapRepository(const []);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(OturumluAuthRepository()),
        tokenStoreProvider.overrideWithValue(depo),
        kitapRepositoryProvider.overrideWithValue(kitaplar),
        kategoriRepositoryProvider.overrideWithValue(SahteKategoriRepository()),
        rafRepositoryProvider.overrideWithValue(
          SahteRafRepository(const [Raf(id: 1, ad: 'Salon'), Raf(id: 2, ad: 'Çalışma odası')]),
        ),
      ],
      child: const KitapligimApp(),
    ),
  );
  await tester.pumpAndSettle();
  return kitaplar;
}

Future<void> _bas(WidgetTester tester, Finder hedef) async {
  await tester.tap(hedef);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets("ISBN'den gelen bilgi yalnız boş alanları doldurur", (tester) async {
    final depo = await _ac(tester);
    depo.isbnBilgisi = const IsbnBilgisi(baslik: 'Kaynaktaki başlık', yazar: 'Oğuz Atay', yil: 1972);
    await _bas(tester, find.byKey(const Key('kitap_ekle_buton')));
    await tester.enterText(find.byKey(const Key('kitap_baslik')), 'Benim başlığım');
    await tester.enterText(find.byKey(const Key('kitap_isbn')), '9789754700114');
    await _bas(tester, find.byKey(const Key('isbn_doldur')));
    expect(find.text('Benim başlığım'), findsOneWidget);
    expect(find.text('Kaynaktaki başlık'), findsNothing);
    expect(find.text('Oğuz Atay'), findsOneWidget);
    expect(find.text('1972'), findsOneWidget);
    expect(find.text('2 alan dolduruldu'), findsOneWidget);
  });

  testWidgets('bulunamayan ISBN mesajla bildirilir', (tester) async {
    await _ac(tester);
    await _bas(tester, find.byKey(const Key('kitap_ekle_buton')));
    await tester.enterText(find.byKey(const Key('kitap_isbn')), '9789754700114');
    await _bas(tester, find.byKey(const Key('isbn_doldur')));
    expect(find.text("Bu ISBN Open Library'de bulunamadı"), findsOneWidget);
  });

  testWidgets('tablette raflar iki sütun', (tester) async {
    await _ac(tester, boyut: const Size(1280, 800));
    await _bas(tester, find.byKey(const Key('nav_raflar')));
    final ilk = tester.getTopLeft(find.byKey(const Key('raf_1')));
    final ikinci = tester.getTopLeft(find.byKey(const Key('raf_2')));
    expect(ilk.dy, ikinci.dy);
    expect(ilk.dx, isNot(ikinci.dx));
  });
}
