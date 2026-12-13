import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_client.dart';
import 'kitap.dart';
import 'kitap_repository.dart';
import 'kitaplar_controller.dart';

/// Kameradan ya da galeriden seçilen resim.
typedef SecilenResim = ({Uint8List veri, String ad});

/// Resim seçen işlev. Telefonda küçültülmüş olarak gelir; testlerde sahtesi verilir.
final resimSeciciProvider = Provider<Future<SecilenResim?> Function(ImageSource)>(
  (ref) => (kaynak) async {
    final dosya = await ImagePicker().pickImage(source: kaynak, maxWidth: 900, maxHeight: 1350, imageQuality: 85);
    if (dosya == null) return null;
    return (veri: await dosya.readAsBytes(), ad: dosya.name);
  },
);

/// Yüklenmiş kapağın baytları. Uç giriş istediği için resim Dio ile indirilir.
/// Anahtarda dosya adı da var: kapak değişince yenisi indirilir.
final kapakProvider = FutureProvider.autoDispose.family<Uint8List, ({int id, String yol})>(
  (ref, k) => ref.read(kitapRepositoryProvider).kapakGetir(k.id),
);

enum _KapakSecimi { kamera, galeri, kaldir }

/// "Kamera / Galeri / Kaldır" menüsünü açar ve seçilen işlemi yapar.
Future<void> kapakDuzenle(BuildContext context, WidgetRef ref, Kitap kitap) async {
  // Önceki bildirim menünün alt seçeneğini örtmesin.
  ScaffoldMessenger.of(context).removeCurrentSnackBar();
  final secim = await showModalBottomSheet<_KapakSecimi>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const Key('kapak_kamera'),
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Fotoğraf çek'),
            onTap: () => Navigator.pop(ctx, _KapakSecimi.kamera),
          ),
          ListTile(
            key: const Key('kapak_galeri'),
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Galeriden seç'),
            onTap: () => Navigator.pop(ctx, _KapakSecimi.galeri),
          ),
          if (kitap.kapakYolu != null)
            ListTile(
              key: const Key('kapak_kaldir'),
              leading: const Icon(Icons.delete_outline),
              title: const Text('Kapağı kaldır'),
              onTap: () => Navigator.pop(ctx, _KapakSecimi.kaldir),
            ),
        ],
      ),
    ),
  );
  if (secim == null || !context.mounted) return;
  final mesaj = ScaffoldMessenger.of(context);
  final denetleyici = ref.read(kitaplarProvider.notifier);
  final sec = ref.read(resimSeciciProvider);
  try {
    if (secim == _KapakSecimi.kaldir) {
      await denetleyici.kapakSil(kitap.id);
      mesaj.showSnackBar(const SnackBar(content: Text('Kapak kaldırıldı')));
    } else {
      final resim = await sec(secim == _KapakSecimi.kamera ? ImageSource.camera : ImageSource.gallery);
      if (resim == null) return;
      await denetleyici.kapakYukle(kitap.id, resim.veri, resim.ad);
      mesaj.showSnackBar(const SnackBar(content: Text('Kapak yüklendi')));
    }
    // Listede olmayan bir kitap açıksa ayrıntı sunucudan yeniden okunsun.
    if (context.mounted) ref.invalidate(kitapProvider(kitap.id));
  } on ApiHata catch (e) {
    mesaj.showSnackBar(SnackBar(content: Text(e.mesaj)));
  } on PlatformException {
    mesaj.showSnackBar(const SnackBar(content: Text('Kamera ya da galeri açılamadı. İzinleri kontrol et.')));
  }
}
