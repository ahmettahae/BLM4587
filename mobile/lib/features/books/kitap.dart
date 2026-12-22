import '../loans/odunc.dart';

/// Okuma durumları: API'deki değer ve ekranda görünen ad.
enum KitapDurumu {
  okunacak('Okunacak'),
  okunuyor('Okunuyor'),
  okundu('Okundu');

  const KitapDurumu(this.etiket);

  final String etiket;

  static KitapDurumu cozumle(String deger) =>
      KitapDurumu.values.firstWhere((d) => d.name == deger, orElse: () => KitapDurumu.okunacak);
}

class Kitap {
  const Kitap({
    required this.id,
    required this.baslik,
    required this.yazar,
    this.isbn,
    this.yayinevi,
    this.yil,
    this.sayfa,
    this.not,
    this.durum = KitapDurumu.okunacak,
    this.puan,
    this.kategoriId,
    this.rafId,
    this.odunc,
    this.kapakYolu,
  });

  final int id;
  final String baslik;
  final String yazar;
  final String? isbn;
  final String? yayinevi;
  final int? yil;
  final int? sayfa;
  final String? not;
  final KitapDurumu durum;
  final int? puan;
  final int? kategoriId;
  final int? rafId;

  /// Kitap şu an ödünçteyse kimde olduğu; değilse null.
  final AktifOdunc? odunc;

  /// Yüklenmiş kapağın sunucudaki dosya adı; yoksa null.
  final String? kapakYolu;

  factory Kitap.fromJson(Map<String, dynamic> json) => Kitap(
        id: json['id'] as int,
        baslik: json['title'] as String,
        yazar: json['author'] as String,
        isbn: json['isbn'] as String?,
        yayinevi: json['publisher'] as String?,
        yil: json['year'] as int?,
        sayfa: json['pages'] as int?,
        not: json['note'] as String?,
        durum: KitapDurumu.cozumle(json['status'] as String),
        puan: json['rating'] as int?,
        kategoriId: json['category_id'] as int?,
        rafId: json['shelf_id'] as int?,
        kapakYolu: json['cover_path'] as String?,
        odunc: json['active_loan'] == null ? null : AktifOdunc.fromJson(json['active_loan'] as Map<String, dynamic>),
      );
}

/// Ekleme ve düzenleme formunun API'ye gönderdiği veri (id yok). Kategori ve raf formda seçilir.
class KitapGirdisi {
  const KitapGirdisi({
    required this.baslik,
    required this.yazar,
    this.isbn,
    this.yayinevi,
    this.yil,
    this.sayfa,
    this.not,
    this.durum = KitapDurumu.okunacak,
    this.puan,
    this.kategoriId,
    this.rafId,
  });

  final String baslik;
  final String yazar;
  final String? isbn;
  final String? yayinevi;
  final int? yil;
  final int? sayfa;
  final String? not;
  final KitapDurumu durum;
  final int? puan;
  final int? kategoriId;
  final int? rafId;

  /// Var olan kitabın bilgileriyle girdi (silmeyi geri almak ya da yalnız [durum] değiştirmek için).
  factory KitapGirdisi.kitaptan(Kitap k, {KitapDurumu? durum}) => KitapGirdisi(
        baslik: k.baslik,
        yazar: k.yazar,
        isbn: k.isbn,
        yayinevi: k.yayinevi,
        yil: k.yil,
        sayfa: k.sayfa,
        not: k.not,
        durum: durum ?? k.durum,
        puan: k.puan,
        kategoriId: k.kategoriId,
        rafId: k.rafId,
      );

  Map<String, dynamic> toJson() => {
        'title': baslik,
        'author': yazar,
        'isbn': isbn,
        'publisher': yayinevi,
        'year': yil,
        'pages': sayfa,
        'note': not,
        'status': durum.name,
        'rating': puan,
        'category_id': kategoriId,
        'shelf_id': rafId,
      };
}

/// Open Library'den ISBN ile gelen bilgi (GET /books/isbn/{isbn}); kaynakta olmayan alanlar null.
class IsbnBilgisi {
  const IsbnBilgisi({this.baslik, this.yazar, this.yayinevi, this.yil, this.sayfa});

  final String? baslik;
  final String? yazar;
  final String? yayinevi;
  final int? yil;
  final int? sayfa;

  factory IsbnBilgisi.fromJson(Map<String, dynamic> j) => IsbnBilgisi(
        baslik: j['title'] as String?,
        yazar: j['author'] as String?,
        yayinevi: j['publisher'] as String?,
        yil: j['year'] as int?,
        sayfa: j['pages'] as int?,
      );
}
