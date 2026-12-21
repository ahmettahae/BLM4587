import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import 'kullanici_yonetim_repository.dart';
import 'yonetim_kullanicisi.dart';

/// Kullanıcı listesi (yalnız yönetici). Ekran kapanınca atılır, her açılışta güncel liste gelir.
class KullanicilarController extends AsyncNotifier<List<YonetimKullanicisi>> {
  @override
  Future<List<YonetimKullanicisi>> build() async {
    final kullaniciId = ref.watch(authControllerProvider.select((s) => s.kullanici?.id));
    if (kullaniciId == null) return const [];
    return ref.read(kullaniciYonetimRepositoryProvider).listele();
  }

  Future<void> yenile() async {
    state = await AsyncValue.guard(() => ref.read(kullaniciYonetimRepositoryProvider).listele());
  }

  /// Hata olursa [ApiHata] fırlatır; ekran mesajı gösterir.
  Future<void> rolDegistir(int id, String rol) async {
    await ref.read(kullaniciYonetimRepositoryProvider).rolDegistir(id, rol);
    await yenile();
  }
}

final kullanicilarProvider =
    AsyncNotifierProvider.autoDispose<KullanicilarController, List<YonetimKullanicisi>>(KullanicilarController.new);
