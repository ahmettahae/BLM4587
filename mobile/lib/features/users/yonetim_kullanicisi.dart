import '../auth/kullanici.dart';

/// Yönetici listesindeki kullanıcı: hesap bilgisi, kayıt tarihi ve kitap sayısı.
class YonetimKullanicisi extends Kullanici {
  const YonetimKullanicisi({
    required super.id,
    required super.email,
    required super.ad,
    required super.rol,
    required this.kayitTarihi,
    this.kitapSayisi = 0,
  });

  final DateTime kayitTarihi;
  final int kitapSayisi;

  factory YonetimKullanicisi.fromJson(Map<String, dynamic> json) => YonetimKullanicisi(
        id: json['id'] as int,
        email: json['email'] as String,
        ad: json['display_name'] as String,
        rol: json['role'] as String,
        kayitTarihi: DateTime.parse(json['created_at'] as String),
        kitapSayisi: json['book_count'] as int,
      );
}
