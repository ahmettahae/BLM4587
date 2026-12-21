import 'dart:typed_data';

import 'package:kitapligim/core/api_client.dart';
import 'package:kitapligim/features/books/kitap.dart';
import 'package:kitapligim/features/books/kitap_filtresi.dart';
import 'package:kitapligim/features/books/kitap_repository.dart';
import 'package:kitapligim/features/loans/odunc.dart';

/// Ağa çıkmayan, bellekte çalışan kitap katmanı. API gibi en yeni kitabı başa koyar.
class SahteKitapRepository implements KitapRepository {
  SahteKitapRepository([List<Kitap>? baslangic]) : _kitaplar = [...?baslangic];

  final List<Kitap> _kitaplar;
  int _sonId = 100;

  /// Doluysa bir sonraki yazma isteği bu mesajla başarısız olur.
  String? sonrakiHata;

  List<Kitap> get kitaplar => List.unmodifiable(_kitaplar);

  void _hataVarsaFirlat() {
    final hata = sonrakiHata;
    if (hata != null) {
      sonrakiHata = null;
      throw ApiHata(hata, durum: 422);
    }
  }

  Kitap _olustur(int id, KitapGirdisi g) => Kitap(
        id: id,
        baslik: g.baslik,
        yazar: g.yazar,
        isbn: g.isbn,
        yayinevi: g.yayinevi,
        yil: g.yil,
        sayfa: g.sayfa,
        not: g.not,
        durum: g.durum,
        puan: g.puan,
        kategoriId: g.kategoriId,
        rafId: g.rafId,
      );

  /// Son liste isteğinin filtresi (testler sunucuya ne gittiğini görsün diye).
  KitapFiltresi? sonFiltre;

  /// Kaç sayfa istendiği (sonsuz kaydırmayı görmek için).
  final List<int> istenenOffsetler = [];

  /// Doluysa bir sonraki liste isteği bu mesajla başarısız olur.
  String? sonrakiListeHatasi;

  /// Doluysa (null yapılana kadar) bütün liste istekleri bu mesajla, bağlantı hatası gibi başarısız olur.
  String? kaliciListeHatasi;

  List<Kitap> _suz(KitapFiltresi filtre) {
    final aranan = filtre.arama.trim().toLowerCase();
    final liste = [
      for (final k in _kitaplar)
        if ((filtre.durum == null || k.durum == filtre.durum) &&
            (filtre.kategoriId == null || k.kategoriId == filtre.kategoriId) &&
            (filtre.rafId == null || k.rafId == filtre.rafId) &&
            (aranan.isEmpty ||
                [k.baslik, k.yazar, k.isbn ?? ''].any((alan) => alan.toLowerCase().contains(aranan))))
          k,
    ];
    switch (filtre.siralama) {
      case KitapSiralama.yeni:
        break;
      case KitapSiralama.eski:
        return liste.reversed.toList();
      case KitapSiralama.baslik:
        liste.sort((a, b) => a.baslik.toLowerCase().compareTo(b.baslik.toLowerCase()));
      case KitapSiralama.yazar:
        liste.sort((a, b) => a.yazar.toLowerCase().compareTo(b.yazar.toLowerCase()));
      case KitapSiralama.puan:
        liste.sort((a, b) => (b.puan ?? 0).compareTo(a.puan ?? 0));
    }
    return liste;
  }

  @override
  Future<KitapSayfasi> sayfa(KitapFiltresi filtre, {int offset = 0, int limit = KitapRepository.sayfaBoyutu}) async {
    sonFiltre = filtre;
    istenenOffsetler.add(offset);
    if (kaliciListeHatasi != null) throw ApiHata(kaliciListeHatasi!);
    final hata = sonrakiListeHatasi;
    if (hata != null) {
      sonrakiListeHatasi = null;
      throw ApiHata(hata);
    }
    final hepsi = _suz(filtre);
    return KitapSayfasi(hepsi.skip(offset).take(limit).toList(), hepsi.length);
  }

  @override
  Future<KitapOzeti> ozet() async => KitapOzeti(
        toplam: _kitaplar.length,
        okunacak: _kitaplar.where((k) => k.durum == KitapDurumu.okunacak).length,
        okunuyor: _kitaplar.where((k) => k.durum == KitapDurumu.okunuyor).length,
        okundu: _kitaplar.where((k) => k.durum == KitapDurumu.okundu).length,
      );

  @override
  Future<Kitap> getir(int id) async =>
      _kitaplar.where((k) => k.id == id).firstOrNull ?? (throw ApiHata('Kitap bulunamadı', durum: 404));

  /// ISBN sorgusunun döneceği bilgi; null ise "bulunamadı".
  IsbnBilgisi? isbnBilgisi;

  @override
  Future<IsbnBilgisi> isbnSorgula(String isbn) async =>
      isbnBilgisi ?? (throw ApiHata("Bu ISBN Open Library'de bulunamadı", durum: 404));

  @override
  Future<Kitap> ekle(KitapGirdisi girdi) async {
    _hataVarsaFirlat();
    final kitap = _olustur(++_sonId, girdi);
    _kitaplar.insert(0, kitap);
    return kitap;
  }

  @override
  Future<Kitap> guncelle(int id, KitapGirdisi girdi) async {
    _hataVarsaFirlat();
    final i = _kitaplar.indexWhere((k) => k.id == id);
    if (i < 0) throw ApiHata('Kitap bulunamadı', durum: 404);
    return _kitaplar[i] = _olustur(id, girdi);
  }

  /// Sunucu gibi kitabın "şu an ödünçte" bilgisini günceller (sahte ödünç deposu çağırır).
  void oduncAyarla(int id, AktifOdunc? odunc) {
    final i = _kitaplar.indexWhere((k) => k.id == id);
    if (i < 0) return;
    final k = _kitaplar[i];
    _kitaplar[i] = Kitap(
      id: k.id,
      baslik: k.baslik,
      yazar: k.yazar,
      isbn: k.isbn,
      yayinevi: k.yayinevi,
      yil: k.yil,
      sayfa: k.sayfa,
      not: k.not,
      durum: k.durum,
      puan: k.puan,
      kategoriId: k.kategoriId,
      rafId: k.rafId,
      kapakYolu: k.kapakYolu,
      odunc: odunc,
    );
  }

  final Map<int, Uint8List> _kapaklar = {};
  int _kapakSayisi = 0;

  void _kapakYoluAyarla(int i, String? yol) {
    final k = _kitaplar[i];
    _kitaplar[i] = Kitap(
      id: k.id,
      baslik: k.baslik,
      yazar: k.yazar,
      isbn: k.isbn,
      yayinevi: k.yayinevi,
      yil: k.yil,
      sayfa: k.sayfa,
      not: k.not,
      durum: k.durum,
      puan: k.puan,
      kategoriId: k.kategoriId,
      rafId: k.rafId,
      odunc: k.odunc,
      kapakYolu: yol,
    );
  }

  @override
  Future<Kitap> kapakYukle(int id, Uint8List veri, String dosyaAdi) async {
    _hataVarsaFirlat();
    final i = _kitaplar.indexWhere((k) => k.id == id);
    _kapaklar[id] = veri;
    _kapakYoluAyarla(i, 'kapak${++_kapakSayisi}.png');
    return _kitaplar[i];
  }

  @override
  Future<Uint8List> kapakGetir(int id) async => _kapaklar[id] ?? (throw ApiHata('Kapak bulunamadı', durum: 404));

  @override
  Future<void> kapakSil(int id) async {
    _kapaklar.remove(id);
    _kapakYoluAyarla(_kitaplar.indexWhere((k) => k.id == id), null);
  }

  @override
  Future<void> sil(int id) async {
    _hataVarsaFirlat();
    _kitaplar.removeWhere((k) => k.id == id);
  }
}
