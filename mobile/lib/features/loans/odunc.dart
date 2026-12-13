/// Kitap bilgisinin içinde gelen, hâlâ süren ödünç (kitap kimde, ne zamana kadar).
class AktifOdunc {
  const AktifOdunc({
    required this.id,
    required this.alan,
    required this.verilis,
    this.sonTarih,
    this.gecikti = false,
  });

  final int id;

  /// Kitabı alan kişinin adı.
  final String alan;
  final DateTime verilis;

  /// Beklenen iade tarihi (isteğe bağlı).
  final DateTime? sonTarih;

  /// İade tarihi geçti ve kitap dönmedi (sunucu hesaplar).
  final bool gecikti;

  factory AktifOdunc.fromJson(Map<String, dynamic> json) => AktifOdunc(
        id: json['id'] as int,
        alan: json['borrower'] as String,
        verilis: DateTime.parse(json['lent_at'] as String),
        sonTarih: _tarihMi(json['due_at']),
        gecikti: (json['overdue'] as bool?) ?? false,
      );
}

/// Ödünç listesindeki kayıt: hangi kitap, kimde, iade edildi mi.
class Odunc extends AktifOdunc {
  const Odunc({
    required super.id,
    required super.alan,
    required super.verilis,
    super.sonTarih,
    super.gecikti,
    required this.kitapId,
    required this.kitapBasligi,
    this.iade,
  });

  final int kitapId;
  final String kitapBasligi;

  /// İade alındığı gün; null ise kitap hâlâ ödünçte.
  final DateTime? iade;

  bool get suruyor => iade == null;

  factory Odunc.fromJson(Map<String, dynamic> json) {
    final temel = AktifOdunc.fromJson(json);
    return Odunc(
      id: temel.id,
      alan: temel.alan,
      verilis: temel.verilis,
      sonTarih: temel.sonTarih,
      gecikti: temel.gecikti,
      kitapId: json['book_id'] as int,
      kitapBasligi: json['book_title'] as String,
      iade: _tarihMi(json['returned_at']),
    );
  }
}

/// "Ödünç ver" penceresinin API'ye gönderdiği veri.
class OduncGirdisi {
  const OduncGirdisi({required this.kitapId, required this.alan, this.sonTarih});

  final int kitapId;
  final String alan;
  final DateTime? sonTarih;

  Map<String, dynamic> toJson() => {
        'book_id': kitapId,
        'borrower': alan,
        'due_at': sonTarih == null ? null : apiTarihi(sonTarih!),
      };
}

DateTime? _tarihMi(Object? deger) => deger == null ? null : DateTime.parse(deger as String);

String _iki(int n) => n.toString().padLeft(2, '0');

/// API'nin beklediği biçim: 2026-12-15.
String apiTarihi(DateTime t) => '${t.year}-${_iki(t.month)}-${_iki(t.day)}';

/// Ekranda gösterilen biçim: 15.12.2026.
String tarihMetni(DateTime t) => '${_iki(t.day)}.${_iki(t.month)}.${t.year}';
