import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitapligim/app/app.dart';
import 'package:kitapligim/core/api_client.dart';
import 'package:kitapligim/core/token_store.dart';
import 'package:kitapligim/features/auth/auth_repository.dart';
import 'package:kitapligim/features/books/barkod_ekrani.dart';
import 'package:kitapligim/features/books/kapak_islemleri.dart';
import 'package:kitapligim/features/books/kitap.dart';
import 'package:kitapligim/features/books/kitap_repository.dart';
import 'package:kitapligim/features/categories/kategori_repository.dart';
import 'package:kitapligim/features/shelves/raf_repository.dart';

import 'kitap_akisi_test.dart' show OturumluAuthRepository;
import 'sahte_kategori_repository.dart';
import 'sahte_kitap_repository.dart';
import 'sahte_raf_repository.dart';

/// 1x1 piksellik gerçek bir PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

const _kitap = Kitap(id: 1, baslik: 'Tutunamayanlar', yazar: 'Oğuz Atay');

Future<SahteKitapRepository> _ac(WidgetTester tester, {String? taranan}) async {
  tester.view.physicalSize = const Size(500, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final depo = BellekTokenStore();
  await depo.yaz('sahte-token');
  final kitaplar = SahteKitapRepository(const [_kitap]);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(OturumluAuthRepository()),
        tokenStoreProvider.overrideWithValue(depo),
        kitapRepositoryProvider.overrideWithValue(kitaplar),
        kategoriRepositoryProvider.overrideWithValue(SahteKategoriRepository()),
        rafRepositoryProvider.overrideWithValue(SahteRafRepository()),
        barkodTarayiciProvider.overrideWithValue((_) async => taranan),
        resimSeciciProvider.overrideWithValue((_) async => (veri: _png, ad: 'kapak.png')),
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
  test('yalnız kitap barkodu ISBN sayılır', () {
    expect(barkoddanIsbn('9789754700905'), '9789754700905');
    expect(barkoddanIsbn('9791234567896'), '9791234567896');
    expect(barkoddanIsbn('8690504012345'), isNull); // market ürünü
    expect(barkoddanIsbn('978975'), isNull);
    expect(barkoddanIsbn(null), isNull);
  });

  testWidgets('taranan ISBN forma yazılır', (tester) async {
    await _ac(tester, taranan: '9789754700905');
    await _bas(tester, find.text('Tutunamayanlar'));
    await _bas(tester, find.byKey(const Key('kitap_duzenle')));
    await _bas(tester, find.byKey(const Key('isbn_tara')));
    expect(find.widgetWithText(TextFormField, '9789754700905'), findsOneWidget);
  });

  testWidgets('barkod okununca kitap bilgileri kendiliğinden gelir', (tester) async {
    final depo = await _ac(tester, taranan: '9789754700114');
    depo.isbnBilgisi = const IsbnBilgisi(baslik: 'Tehlikeli Oyunlar', yazar: 'Oğuz Atay');
    await _bas(tester, find.byKey(const Key('kitap_ekle_buton')));
    await _bas(tester, find.byKey(const Key('isbn_tara')));
    expect(find.text('Tehlikeli Oyunlar'), findsOneWidget);
    expect(find.text('2 alan dolduruldu'), findsOneWidget);
  });

  testWidgets('"Geri al" bildirimi süresi dolunca kapanır', (tester) async {
    await _ac(tester);
    await _bas(tester, find.text('Tutunamayanlar'));
    await _bas(tester, find.byKey(const Key('kitap_sil')));
    await _bas(tester, find.byKey(const Key('silme_onay')));
    expect(find.text('Geri al'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Geri al'), findsNothing);
  });

  testWidgets('okuma durumu ayrıntıdan değişir, öbür bilgiler korunur', (tester) async {
    final depo = await _ac(tester);
    await _bas(tester, find.text('Tutunamayanlar'));
    await _bas(tester, find.byKey(const Key('durum_degistir')));
    await _bas(tester, find.byKey(const Key('durum_okundu')));
    expect(depo.kitaplar.single.durum, KitapDurumu.okundu);
    expect(depo.kitaplar.single.yazar, 'Oğuz Atay');
    expect(find.text('Durum: Okundu'), findsOneWidget);
  });

  testWidgets('kapak yüklenir ve kaldırılır', (tester) async {
    final depo = await _ac(tester);
    await _bas(tester, find.text('Tutunamayanlar'));
    await _bas(tester, find.byKey(const Key('kapak_duzenle')));
    expect(find.byKey(const Key('kapak_kaldir')), findsNothing);
    await _bas(tester, find.byKey(const Key('kapak_galeri')));
    expect(depo.kitaplar.single.kapakYolu, isNotNull);
    expect(find.text('Kapak yüklendi'), findsOneWidget);

    await _bas(tester, find.byKey(const Key('kapak_duzenle')));
    await _bas(tester, find.byKey(const Key('kapak_kaldir')));
    expect(depo.kitaplar.single.kapakYolu, isNull);
  });

  testWidgets('silmeyi geri alınca yüklenen kapak da geri gelir', (tester) async {
    final depo = await _ac(tester);
    await _bas(tester, find.text('Tutunamayanlar'));
    await _bas(tester, find.byKey(const Key('kapak_duzenle')));
    await _bas(tester, find.byKey(const Key('kapak_galeri')));
    await _bas(tester, find.byKey(const Key('kitap_sil')));
    await _bas(tester, find.byKey(const Key('silme_onay')));
    expect(depo.kitaplar, isEmpty);
    await _bas(tester, find.text('Geri al'));
    expect(depo.kitaplar.single.kapakYolu, isNotNull);
  });
}
