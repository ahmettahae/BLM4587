import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitapligim/core/api_client.dart';
import 'package:kitapligim/features/auth/auth_repository.dart';
import 'package:kitapligim/features/books/kitap.dart';
import 'package:kitapligim/features/books/kitap_filtresi.dart';
import 'package:kitapligim/features/books/kitap_repository.dart';
import 'package:kitapligim/features/categories/kategori.dart';
import 'package:kitapligim/features/categories/kategori_repository.dart';
import 'package:kitapligim/features/loans/odunc.dart';
import 'package:kitapligim/features/loans/odunc_repository.dart';
import 'package:kitapligim/features/shelves/raf.dart';
import 'package:kitapligim/features/shelves/raf_repository.dart';
import 'package:kitapligim/features/users/kullanici_yonetim_repository.dart';

/// Ağa çıkmaz: verilen yanıtı döner, giden isteği saklar.
/// Ekran testleri sahte depo kullanır; burada gerçek depoların adres, gövde ve JSON çevirisi denenir.
class _Sunucu implements HttpClientAdapter {
  Object? govde;
  int durum = 200;
  Map<String, List<String>> basliklar = {};
  late RequestOptions istek;

  String get satir => '${istek.method} ${istek.path}';

  /// Son istek bu adrese bu gövdeyle mi gitti?
  void bekle(String beklenenSatir, Object beklenenGovde) {
    expect(satir, beklenenSatir);
    expect(istek.data, beklenenGovde);
  }

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    istek = options;
    final tur = {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      ...basliklar,
    };
    final g = govde;
    if (g is Uint8List) return ResponseBody.fromBytes(g, durum);
    return ResponseBody.fromString(g == null ? '' : jsonEncode(g), durum, headers: g == null ? basliklar : tur);
  }

  @override
  void close({bool force = false}) {}
}

const _kitapJson = {
  'id': 3,
  'title': 'Tutunamayanlar',
  'author': 'Oğuz Atay',
  'isbn': '9789754700114',
  'publisher': 'İletişim',
  'year': 1972,
  'pages': 724,
  'note': null,
  'status': 'okunuyor',
  'rating': 5,
  'category_id': 1,
  'shelf_id': null,
  'cover_path': 'a.jpg',
  'created_at': '2026-12-01T10:00:00',
  'active_loan': {'id': 9, 'borrower': 'Mehmet', 'lent_at': '2026-11-01', 'due_at': '2026-11-15', 'overdue': true},
};

const _oduncJson = {
  'id': 9,
  'borrower': 'Mehmet',
  'lent_at': '2026-11-01',
  'due_at': null,
  'overdue': false,
  'book_id': 3,
  'book_title': 'Tutunamayanlar',
  'returned_at': '2026-11-10',
};

void main() {
  late _Sunucu sunucu;
  late Dio dio;

  setUp(() {
    sunucu = _Sunucu();
    dio = Dio(BaseOptions(baseUrl: 'http://sunucu'))..httpClientAdapter = sunucu;
  });

  group('kitaplar', () {
    test('sayfa: filtre sorguya çevrilir, toplam başlıktan okunur', () async {
      sunucu
        ..govde = [_kitapJson]
        ..basliklar = {
          'x-total-count': ['41'],
        };
      const filtre = KitapFiltresi(arama: ' atay ', durum: KitapDurumu.okunuyor, rafId: 2, siralama: KitapSiralama.puan);
      final sayfa = await KitapRepository(dio).sayfa(filtre, offset: 20);
      expect(sunucu.satir, 'GET /books');
      expect(sunucu.istek.queryParameters,
          {'search': 'atay', 'status': 'okunuyor', 'shelf': 2, 'sort': 'puan', 'limit': 20, 'offset': 20});
      expect(sayfa.toplam, 41);
      final k = sayfa.kitaplar.single;
      expect((k.id, k.baslik, k.yazar, k.durum, k.puan), (3, 'Tutunamayanlar', 'Oğuz Atay', KitapDurumu.okunuyor, 5));
      expect((k.kategoriId, k.rafId, k.kapakYolu, k.not), (1, null, 'a.jpg', null));
      expect((k.odunc!.alan, k.odunc!.sonTarih, k.odunc!.gecikti), ('Mehmet', DateTime(2026, 11, 15), true));
    });

    test('ekle ve güncelle aynı gövdeyi gönderir', () async {
      sunucu.govde = _kitapJson;
      const girdi = KitapGirdisi(baslik: 'Tutunamayanlar', yazar: 'Oğuz Atay', yil: 1972, rafId: 4);
      const beklenen = {
        'title': 'Tutunamayanlar',
        'author': 'Oğuz Atay',
        'isbn': null,
        'publisher': null,
        'year': 1972,
        'pages': null,
        'note': null,
        'status': 'okunacak',
        'rating': null,
        'category_id': null,
        'shelf_id': 4,
      };
      final depo = KitapRepository(dio);
      await depo.ekle(girdi);
      sunucu.bekle('POST /books', beklenen);
      await depo.guncelle(3, girdi);
      sunucu.bekle('PUT /books/3', beklenen);
    });

    test('getir, özet ve ISBN sorgusu', () async {
      final depo = KitapRepository(dio);
      sunucu.govde = _kitapJson;
      expect((await depo.getir(3)).yayinevi, 'İletişim');
      expect(sunucu.satir, 'GET /books/3');
      sunucu.govde = {'toplam': 6, 'okunacak': 1, 'okunuyor': 2, 'okundu': 3};
      final ozet = await depo.ozet();
      expect(sunucu.satir, 'GET /books/summary');
      expect((ozet.toplam, ozet.okunacak, ozet.okunuyor, ozet.okundu), (6, 1, 2, 3));
      sunucu.govde = {'isbn': '1', 'title': 'Kozmos', 'author': null, 'publisher': null, 'year': 1980, 'pages': null};
      final bilgi = await depo.isbnSorgula('9789754700114');
      expect(sunucu.satir, 'GET /books/isbn/9789754700114');
      expect((bilgi.baslik, bilgi.yazar, bilgi.yil), ('Kozmos', null, 1980));
    });

    test('kapak: "file" alanıyla yüklenir, bayt olarak iner, silinir', () async {
      final depo = KitapRepository(dio);
      final resim = Uint8List.fromList([1, 2, 3]);
      sunucu.govde = _kitapJson;
      await depo.kapakYukle(3, resim, 'kapak.jpg');
      expect(sunucu.satir, 'PUT /books/3/cover');
      final dosya = (sunucu.istek.data as FormData).files.single;
      expect((dosya.key, dosya.value.filename, dosya.value.length), ('file', 'kapak.jpg', 3));
      sunucu.govde = resim;
      expect(await depo.kapakGetir(3), resim);
      sunucu
        ..govde = null
        ..durum = 204;
      await depo.kapakSil(3);
      expect(sunucu.satir, 'DELETE /books/3/cover');
      await depo.sil(3);
      expect(sunucu.satir, 'DELETE /books/3');
    });
  });

  test('ödünç: listele, ver, iade al, sil', () async {
    final depo = OduncRepository(dio);
    sunucu.govde = [_oduncJson];
    final o = (await depo.listele()).single;
    expect(sunucu.satir, 'GET /loans');
    expect((o.kitapId, o.kitapBasligi, o.sonTarih, o.iade, o.suruyor),
        (3, 'Tutunamayanlar', null, DateTime(2026, 11, 10), false));
    sunucu.govde = _oduncJson;
    await depo.ver(OduncGirdisi(kitapId: 3, alan: 'Mehmet', sonTarih: DateTime(2027, 1, 5)));
    expect(sunucu.satir, 'POST /loans');
    expect(sunucu.istek.data, {'book_id': 3, 'borrower': 'Mehmet', 'due_at': '2027-01-05'});
    await depo.iadeAl(9);
    expect(sunucu.satir, 'POST /loans/9/return');
    await depo.sil(9);
    expect(sunucu.satir, 'DELETE /loans/9');
  });

  test('raflar ve kategoriler: listele, ekle, güncelle, sil', () async {
    final raflar = RafRepository(dio);
    sunucu.govde = [
      {'id': 1, 'name': 'Salon', 'book_count': 3},
    ];
    final raf = (await raflar.listele()).single;
    expect((sunucu.satir, raf.id, raf.ad, raf.kitapSayisi), ('GET /shelves', 1, 'Salon', 3));
    sunucu.govde = {'id': 1, 'name': 'Salon', 'book_count': 3};
    await raflar.ekle(const RafGirdisi(ad: 'Salon'));
    sunucu.bekle('POST /shelves', {'name': 'Salon'});
    await raflar.guncelle(1, const RafGirdisi(ad: 'Oda'));
    sunucu.bekle('PUT /shelves/1', {'name': 'Oda'});
    await raflar.sil(1);
    expect(sunucu.satir, 'DELETE /shelves/1');

    final kategoriler = KategoriRepository(dio);
    sunucu.govde = [
      {'id': 2, 'name': 'Roman', 'description': null, 'book_count': 4},
    ];
    final kategori = (await kategoriler.listele()).single;
    expect((sunucu.satir, kategori.ad, kategori.aciklama, kategori.kitapSayisi), ('GET /categories', 'Roman', null, 4));
    sunucu.govde = {'id': 2, 'name': 'Roman', 'description': 'Uzun', 'book_count': 0};
    await kategoriler.ekle(const KategoriGirdisi(ad: 'Roman', aciklama: 'Uzun'));
    sunucu.bekle('POST /categories', {'name': 'Roman', 'description': 'Uzun'});
    await kategoriler.guncelle(2, const KategoriGirdisi(ad: 'Roman'));
    expect(sunucu.satir, 'PUT /categories/2');
    await kategoriler.sil(2);
    expect(sunucu.satir, 'DELETE /categories/2');
  });

  test('yönetici: kullanıcı listesi ve rol değiştirme', () async {
    final depo = KullaniciYonetimRepository(dio);
    const json = {
      'id': 5,
      'email': 'a@b.com',
      'display_name': 'Ayşe',
      'role': 'admin',
      'created_at': '2026-12-01T10:00:00',
      'book_count': 12,
    };
    sunucu.govde = [json];
    final k = (await depo.listele()).single;
    expect((sunucu.satir, k.ad, k.yoneticiMi, k.kitapSayisi), ('GET /admin/users', 'Ayşe', true, 12));
    expect(k.kayitTarihi, DateTime(2026, 12, 1, 10));
    sunucu.govde = json;
    await depo.rolDegistir(5, 'user');
    sunucu.bekle('PUT /admin/users/5/role', {'role': 'user'});
  });

  test('kimlik: giriş form olarak gider; kayıt, ben ve çıkış', () async {
    final depo = AuthRepository(dio);
    const kullanici = {'id': 1, 'email': 'a@b.com', 'display_name': 'Ayşe', 'role': 'user'};
    sunucu.govde = {'access_token': 'e', 'refresh_token': 'y', 'expires_in': 1800, 'user': kullanici};
    final sonuc = await depo.giris(' a@b.com ', 'gizli', beniHatirla: true);
    expect((sunucu.satir, sunucu.istek.contentType), ('POST /auth/login', Headers.formUrlEncodedContentType));
    expect(sunucu.istek.data, {'username': 'a@b.com', 'password': 'gizli', 'remember_me': 'true'});
    expect((sonuc.token, sonuc.yenileme, sonuc.kullanici.ad), ('e', 'y', 'Ayşe'));
    sunucu.govde = kullanici;
    await depo.kayit(' Ayşe ', 'a@b.com', 'gizli-sifre');
    expect(sunucu.istek.data, {'display_name': 'Ayşe', 'email': 'a@b.com', 'password': 'gizli-sifre'});
    expect((await depo.ben()).email, 'a@b.com');
    expect(sunucu.satir, 'GET /me');
    sunucu.durum = 500;
    await depo.cikis('y'); // sunucu hatası çıkışı engellemez
    sunucu.bekle('POST /auth/logout', {'refresh_token': 'y'});
  });

  test('sunucu hatası her depoda ApiHata olur; ödünç alanı Türkçe etiketle görünür', () async {
    sunucu
      ..durum = 422
      ..govde = {
        'detail': 'Girdiğin bilgileri kontrol et',
        'kod': 422,
        'hatalar': [
          {'alan': 'due_at', 'mesaj': 'İade tarihi geçmişte olamaz'},
        ],
      };
    final hata = throwsA(isA<ApiHata>()
        .having((h) => h.durum, 'durum', 422)
        .having((h) => h.mesaj, 'mesaj', contains('İade tarihi – İade tarihi geçmişte olamaz')));
    await expectLater(OduncRepository(dio).ver(const OduncGirdisi(kitapId: 1, alan: 'A')), hata);
    await expectLater(KitapRepository(dio).getir(1), hata);
    await expectLater(RafRepository(dio).listele(), hata);
    await expectLater(KategoriRepository(dio).listele(), hata);
    await expectLater(KullaniciYonetimRepository(dio).listele(), hata);
    await expectLater(AuthRepository(dio).ben(), hata);
  });
}
