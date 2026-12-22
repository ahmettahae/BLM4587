import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitapligim/app/app.dart';
import 'package:kitapligim/core/api_client.dart';
import 'package:kitapligim/core/token_store.dart';
import 'package:kitapligim/features/auth/auth_repository.dart';
import 'package:kitapligim/features/auth/kullanici.dart';
import 'package:kitapligim/features/books/kitap.dart';
import 'package:kitapligim/features/books/kitap_repository.dart';
import 'package:kitapligim/features/categories/kategori_repository.dart';
import 'package:kitapligim/features/loans/odunc.dart';
import 'package:kitapligim/features/loans/odunc_repository.dart';
import 'package:kitapligim/features/shelves/raf_repository.dart';

import 'sahte_kategori_repository.dart';
import 'sahte_kitap_repository.dart';
import 'sahte_odunc_repository.dart';
import 'sahte_raf_repository.dart';

class _OturumluAuth implements AuthRepository {
  @override
  Future<GirisSonucu> giris(String email, String sifre, {bool beniHatirla = false}) async => throw UnimplementedError();

  @override
  Future<void> kayit(String ad, String email, String sifre) async {}

  @override
  Future<void> cikis(String yenileme) async {}

  @override
  Future<Kullanici> ben() async => const Kullanici(id: 7, email: 'okur@ornek.com', ad: 'Okur', rol: 'user');
}

final _gecen = DateTime(2026, 11, 1);
final _gecikmisOdunc = Odunc(
  id: 9,
  alan: 'Mehmet',
  verilis: _gecen,
  sonTarih: DateTime(2026, 11, 15),
  gecikti: true,
  kitapId: 2,
  kitapBasligi: 'Tutunamayanlar',
);

Kitap _madonna() => const Kitap(id: 1, baslik: 'Kürk Mantolu Madonna', yazar: 'Sabahattin Ali');
Kitap _tutunamayanlar() => Kitap(
      id: 2,
      baslik: 'Tutunamayanlar',
      yazar: 'Oğuz Atay',
      odunc: AktifOdunc(
        id: 9,
        alan: 'Mehmet',
        verilis: _gecen,
        sonTarih: DateTime(2026, 11, 15),
        gecikti: true,
      ),
    );

class OduncOrtami {
  OduncOrtami(this.kitaplar, this.oduncler);

  final SahteKitapRepository kitaplar;
  final SahteOduncRepository oduncler;
}

Future<OduncOrtami> oduncAc(WidgetTester tester, {List<Kitap>? kitaplar, List<Odunc>? oduncler}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final depo = BellekTokenStore();
  await depo.yaz('sahte-token');
  final kitapDeposu = SahteKitapRepository(kitaplar ?? [_tutunamayanlar(), _madonna()]);
  final ortam = OduncOrtami(kitapDeposu, SahteOduncRepository(kitapDeposu, oduncler ?? [_gecikmisOdunc]));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(_OturumluAuth()),
        tokenStoreProvider.overrideWithValue(depo),
        kitapRepositoryProvider.overrideWithValue(ortam.kitaplar),
        kategoriRepositoryProvider.overrideWithValue(SahteKategoriRepository()),
        rafRepositoryProvider.overrideWithValue(SahteRafRepository()),
        oduncRepositoryProvider.overrideWithValue(ortam.oduncler),
      ],
      child: const KitapligimApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ortam;
}

Future<void> _dokun(WidgetTester tester, String anahtar) async {
  await tester.tap(find.byKey(Key(anahtar)));
  await tester.pumpAndSettle();
}

Future<void> _oduncVer(WidgetTester tester, String alan) async {
  await _dokun(tester, 'kitap_odunc_ver');
  await tester.enterText(find.byKey(const Key('odunc_alan_alani')), alan);
  await _dokun(tester, 'odunc_kaydet');
}

void main() {
  testWidgets('kitap detayından ödünç verilir; detay ve liste "ödünçte" gösterir', (tester) async {
    final ortam = await oduncAc(tester);
    expect(find.byKey(const Key('kitap_1_odunc')), findsNothing);
    await _dokun(tester, 'kitap_1');
    await _oduncVer(tester, '  Ayşe  ');

    expect(find.byKey(const Key('kitap_odunc_karti')), findsOneWidget);
    expect(find.text('Ödünçte: Ayşe'), findsOneWidget);
    expect(find.text('Ödünç kaydedildi'), findsOneWidget);
    expect(ortam.oduncler.sonGirdi!.alan, 'Ayşe');
    expect(ortam.oduncler.sonGirdi!.sonTarih, isNull);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('kitap_1_odunc')), findsOneWidget);
  });

  testWidgets('ödünçteki kitap silinirken kaydın da gideceği söylenir', (tester) async {
    await oduncAc(tester);
    await _dokun(tester, 'kitap_2');
    await _dokun(tester, 'kitap_sil');
    expect(find.textContaining('Mehmet adlı kişide; ödünç kaydı da silinir'), findsOneWidget);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await _dokun(tester, 'kitap_1');
    await _dokun(tester, 'kitap_sil');
    expect(find.textContaining('ödünç kaydı da silinir'), findsNothing);
  });

  testWidgets('ödünçteki kitap silinince kayıt Ödünç sekmesinden de kalkar', (tester) async {
    final ortam = await oduncAc(tester);
    await _dokun(tester, 'nav_odunc');
    expect(find.byKey(const Key('odunc_9')), findsOneWidget);
    await _dokun(tester, 'nav_kitaplar');
    await _dokun(tester, 'kitap_2');
    // Sunucu kitapla birlikte ödünç kaydını da siler.
    await ortam.oduncler.sil(9);
    await _dokun(tester, 'kitap_sil');
    await _dokun(tester, 'silme_onay');
    await _dokun(tester, 'nav_odunc');
    expect(find.byKey(const Key('odunc_9')), findsNothing);
    expect(find.byKey(const Key('odunc_bos')), findsOneWidget);
  });

  testWidgets('ödünç satırına dokununca kitabın ayrıntısı açılır', (tester) async {
    await oduncAc(tester);
    await _dokun(tester, 'nav_odunc');
    await _dokun(tester, 'odunc_9');
    expect(find.byKey(const Key('kitap_odunc_karti')), findsOneWidget);
    expect(find.text('Tutunamayanlar'), findsOneWidget);
  });

  testWidgets('ad boşsa kaydedilmez, doğrulama mesajı görünür', (tester) async {
    final ortam = await oduncAc(tester);
    await _dokun(tester, 'kitap_1');
    await _oduncVer(tester, '   ');
    expect(find.text('Kitabı alan kişinin adını yaz'), findsOneWidget);
    expect(ortam.oduncler.oduncler, hasLength(1));
  });

  testWidgets('iade tarihi seçilip gönderilir', (tester) async {
    final ortam = await oduncAc(tester);
    await _dokun(tester, 'kitap_1');
    await _dokun(tester, 'kitap_odunc_ver');
    await tester.enterText(find.byKey(const Key('odunc_alan_alani')), 'Ayşe');
    await _dokun(tester, 'odunc_tarih_sec');
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    final beklenen = DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 14));
    expect(find.text('İade: ${tarihMetni(beklenen)}'), findsOneWidget);
    await _dokun(tester, 'odunc_kaydet');
    expect(ortam.oduncler.sonGirdi!.sonTarih, beklenen);
    expect(find.text('Son gün: ${tarihMetni(beklenen)}'), findsOneWidget);
  });

  testWidgets('sunucu "zaten ödünçte" derse mesaj pencerede görünür', (tester) async {
    // Kitap bilgisi eski: listede ödünçte görünmüyor ama sunucuda açık ödünç var.
    final eski = Odunc(id: 3, alan: 'Can', verilis: _gecen, kitapId: 1, kitapBasligi: 'Kürk Mantolu Madonna');
    await oduncAc(tester, oduncler: [eski]);
    await _dokun(tester, 'kitap_1');
    await _oduncVer(tester, 'Ayşe');
    expect(find.byKey(const Key('odunc_hata')), findsOneWidget);
    expect(find.text('Bu kitap zaten ödünçte'), findsOneWidget);
  });

  testWidgets('ödünç sekmesi geciken kitabı gösterir; iade alınınca geçmişe geçer', (tester) async {
    final ortam = await oduncAc(tester);
    await _dokun(tester, 'nav_odunc');
    expect(find.byKey(const Key('odunc_baslik')), findsOneWidget);
    expect(find.text('Ödünçte (1)'), findsOneWidget);
    expect(find.textContaining('Gecikti'), findsOneWidget);
    expect(find.textContaining('Son gün: 15.11.2026'), findsOneWidget);

    await _dokun(tester, 'iade_al_9');
    expect(find.text('İade alındı'), findsOneWidget);
    expect(find.byKey(const Key('odunc_suren_yok')), findsOneWidget);
    expect(find.text('Geçmiş (1)'), findsOneWidget);
    expect(find.byKey(const Key('iade_al_9')), findsNothing);
    expect(ortam.kitaplar.kitaplar.firstWhere((k) => k.id == 2).odunc, isNull);
  });

  testWidgets('detaydan iade alınınca "Ödünç ver" düğmesi geri gelir', (tester) async {
    await oduncAc(tester);
    await _dokun(tester, 'kitap_2');
    expect(find.text('Ödünçte: Mehmet'), findsOneWidget);
    expect(find.textContaining('Gecikti'), findsOneWidget);
    await _dokun(tester, 'kitap_iade_al');
    expect(find.byKey(const Key('kitap_odunc_karti')), findsNothing);
    expect(find.byKey(const Key('kitap_odunc_ver')), findsOneWidget);
  });

  testWidgets('ödünç yokken boş durum mesajı gösterilir', (tester) async {
    await oduncAc(tester, kitaplar: [_madonna()], oduncler: const []);
    await _dokun(tester, 'nav_odunc');
    expect(find.byKey(const Key('odunc_bos')), findsOneWidget);
  });

  testWidgets('kayıt onaydan sonra silinir; kitap ödünçte görünmez', (tester) async {
    final ortam = await oduncAc(tester);
    await _dokun(tester, 'nav_odunc');
    await _dokun(tester, 'odunc_menu_9');
    await tester.tap(find.text('Kaydı sil'));
    await tester.pumpAndSettle();
    await _dokun(tester, 'odunc_silme_onay');
    expect(find.byKey(const Key('odunc_9')), findsNothing);
    expect(find.byKey(const Key('odunc_bos')), findsOneWidget);
    expect(ortam.kitaplar.kitaplar.firstWhere((k) => k.id == 2).odunc, isNull);
  });

  test('tarih biçimleri', () {
    expect(tarihMetni(DateTime(2026, 3, 7)), '07.03.2026');
    expect(apiTarihi(DateTime(2026, 3, 7)), '2026-03-07');
    final g = const OduncGirdisi(kitapId: 4, alan: 'Ayşe').toJson();
    expect(g, {'book_id': 4, 'borrower': 'Ayşe', 'due_at': null});
    final k = Kitap.fromJson({
      'id': 1,
      'title': 'A',
      'author': 'B',
      'status': 'okundu',
      'active_loan': {'id': 5, 'borrower': 'Can', 'lent_at': '2026-12-01', 'due_at': null, 'overdue': false},
    });
    expect(k.odunc!.alan, 'Can');
    expect(k.odunc!.verilis, DateTime(2026, 12, 1));
  });
}
