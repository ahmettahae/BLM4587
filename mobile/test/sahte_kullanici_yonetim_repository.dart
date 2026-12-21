import 'package:kitapligim/core/api_client.dart';
import 'package:kitapligim/features/users/kullanici_yonetim_repository.dart';
import 'package:kitapligim/features/users/yonetim_kullanicisi.dart';

/// Ağa çıkmayan, bellekte çalışan kullanıcı yönetimi katmanı.
class SahteKullaniciYonetimRepository implements KullaniciYonetimRepository {
  SahteKullaniciYonetimRepository(List<YonetimKullanicisi> baslangic) : _liste = [...baslangic];

  final List<YonetimKullanicisi> _liste;

  /// Gönderilen rol değiştirme istekleri.
  final List<(int, String)> istekler = [];

  ApiHata? sonrakiHata;

  @override
  Future<List<YonetimKullanicisi>> listele() async => List.of(_liste);

  @override
  Future<void> rolDegistir(int id, String rol) async {
    final hata = sonrakiHata;
    if (hata != null) {
      sonrakiHata = null;
      throw hata;
    }
    istekler.add((id, rol));
    final i = _liste.indexWhere((k) => k.id == id);
    final k = _liste[i];
    _liste[i] = YonetimKullanicisi(
      id: k.id,
      email: k.email,
      ad: k.ad,
      rol: rol,
      kayitTarihi: k.kayitTarihi,
      kitapSayisi: k.kitapSayisi,
    );
  }
}
