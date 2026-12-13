import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../books/kitaplar_controller.dart';
import 'odunc.dart';
import 'odunc_repository.dart';

/// Giriş yapan kullanıcının ödünç kayıtları. Her yazma işleminden sonra liste
/// ve kitap listesi (kitaptaki "ödünçte" bilgisi) sunucudan tazelenir.
class OdunclerController extends AsyncNotifier<List<Odunc>> {
  @override
  Future<List<Odunc>> build() async {
    final kullaniciId = ref.watch(authControllerProvider.select((s) => s.kullanici?.id));
    if (kullaniciId == null) return const [];
    return ref.read(oduncRepositoryProvider).listele();
  }

  Future<void> yenile() async {
    state = await AsyncValue.guard(() => ref.read(oduncRepositoryProvider).listele());
  }

  Future<void> _sonra(int kitapId) async {
    await yenile();
    // Detay ekranı kitabı listeden okur; liste tazelenince kitap da tazelenir.
    await ref.read(kitaplarProvider.notifier).yenile();
    ref.invalidate(kitapProvider(kitapId));
  }

  /// Hata olursa [ApiHata] fırlatır (ör. kitap zaten ödünçte); pencere mesajı gösterir.
  Future<void> ver(OduncGirdisi girdi) async {
    await ref.read(oduncRepositoryProvider).ver(girdi);
    await _sonra(girdi.kitapId);
  }

  Future<void> iadeAl(Odunc odunc) => iadeAlId(odunc.id, odunc.kitapId);

  Future<void> iadeAlId(int oduncId, int kitapId) async {
    await ref.read(oduncRepositoryProvider).iadeAl(oduncId);
    await _sonra(kitapId);
  }

  Future<void> sil(Odunc odunc) async {
    await ref.read(oduncRepositoryProvider).sil(odunc.id);
    await _sonra(odunc.kitapId);
  }
}

final oduncProvider = AsyncNotifierProvider<OdunclerController, List<Odunc>>(OdunclerController.new);
