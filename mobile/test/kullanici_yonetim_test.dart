import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitapligim/app/app.dart';
import 'package:kitapligim/core/api_client.dart';
import 'package:kitapligim/core/token_store.dart';
import 'package:kitapligim/features/auth/auth_repository.dart';
import 'package:kitapligim/features/books/kitap_repository.dart';
import 'package:kitapligim/features/categories/kategori_repository.dart';
import 'package:kitapligim/features/shelves/raf_repository.dart';
import 'package:kitapligim/features/users/kullanici_yonetim_repository.dart';
import 'package:kitapligim/features/users/yonetim_kullanicisi.dart';

import 'kategori_akisi_test.dart' show RolluAuthRepository;
import 'sahte_kategori_repository.dart';
import 'sahte_kitap_repository.dart';
import 'sahte_kullanici_yonetim_repository.dart';
import 'sahte_raf_repository.dart';

// RolluAuthRepository oturumu id'si 7 olan kullanıcıyla açar.
final _ben = YonetimKullanicisi(id: 7, email: 'kisi@ornek.com', ad: 'Kişi', rol: 'admin', kayitTarihi: DateTime(2026, 11, 1));
final _ayse = YonetimKullanicisi(
    id: 8, email: 'ayse@ornek.com', ad: 'Ayşe', rol: 'user', kayitTarihi: DateTime(2026, 11, 2), kitapSayisi: 3);

Future<SahteKullaniciYonetimRepository> _ac(WidgetTester tester, {SahteKullaniciYonetimRepository? depo}) async {
  final kullanicilar = depo ?? SahteKullaniciYonetimRepository([_ben, _ayse]);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final tokenlar = BellekTokenStore();
  await tokenlar.yaz('sahte-token');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(RolluAuthRepository('admin')),
        tokenStoreProvider.overrideWithValue(tokenlar),
        kitapRepositoryProvider.overrideWithValue(SahteKitapRepository(const [])),
        kategoriRepositoryProvider.overrideWithValue(SahteKategoriRepository()),
        rafRepositoryProvider.overrideWithValue(SahteRafRepository()),
        kullaniciYonetimRepositoryProvider.overrideWithValue(kullanicilar),
      ],
      child: const KitapligimApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('nav_yonetim')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('kullanici_yonetimi_buton')));
  await tester.pumpAndSettle();
  return kullanicilar;
}

void main() {
  testWidgets('liste: rol ve kitap sayısı görünür, kendi satırında rol düğmesi yoktur', (tester) async {
    await _ac(tester);
    expect(find.byKey(const Key('kullanici_yonetim_baslik')), findsOneWidget);
    expect(find.text('Kişi (sen)'), findsOneWidget);
    expect(find.textContaining('Kullanıcı · 3 kitap'), findsOneWidget);
    expect(find.byKey(const Key('rol_degistir_7')), findsNothing);
    expect(find.byKey(const Key('rol_degistir_8')), findsOneWidget);
  });

  testWidgets('rol onayla değişir; vazgeçilince değişmez', (tester) async {
    final depo = await _ac(tester);

    await tester.tap(find.byKey(const Key('rol_degistir_8')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(depo.istekler, isEmpty);

    await tester.tap(find.byKey(const Key('rol_degistir_8')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rol_onay')));
    await tester.pumpAndSettle();
    expect(depo.istekler, [(8, 'admin')]);
    expect(find.text('Rol güncellendi'), findsOneWidget);
    expect(find.textContaining('Yönetici · 3 kitap'), findsOneWidget);
  });

  testWidgets('sunucu hatası mesaj olarak gösterilir', (tester) async {
    final depo = await _ac(tester);
    depo.sonrakiHata = ApiHata('Kullanıcı bulunamadı', durum: 404);
    await tester.tap(find.byKey(const Key('rol_degistir_8')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rol_onay')));
    await tester.pumpAndSettle();
    expect(find.text('Kullanıcı bulunamadı'), findsOneWidget);
  });
}
