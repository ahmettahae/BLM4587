import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/gorunum.dart';
import '../auth/auth_controller.dart';
import 'kullanicilar_controller.dart';
import 'yonetim_kullanicisi.dart';

Future<void> _rolDegistir(BuildContext context, WidgetRef ref, YonetimKullanicisi kullanici) async {
  final yapilacak = !kullanici.yoneticiMi;
  final onay = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(yapilacak ? 'Yönetici yapılsın mı?' : 'Yöneticilik alınsın mı?'),
      content: Text(
        yapilacak
            ? '"${kullanici.ad}" kategorileri ve kullanıcıları yönetebilecek.'
            : '"${kullanici.ad}" artık yönetim ekranlarını kullanamayacak.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
        FilledButton(
          key: const Key('rol_onay'),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Onayla'),
        ),
      ],
    ),
  );
  if (onay != true || !context.mounted) return;
  final mesaj = ScaffoldMessenger.of(context);
  try {
    await ref.read(kullanicilarProvider.notifier).rolDegistir(kullanici.id, yapilacak ? 'admin' : 'user');
    mesaj.showSnackBar(const SnackBar(content: Text('Rol güncellendi')));
  } on ApiHata catch (e) {
    mesaj.showSnackBar(SnackBar(content: Text(e.mesaj)));
  }
}

/// Yalnızca yöneticiye açık kullanıcı yönetimi: listele, rol değiştir.
class KullaniciYonetimScreen extends ConsumerWidget {
  const KullaniciYonetimScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kullanicilar = ref.watch(kullanicilarProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Kullanıcılar', key: Key('kullanici_yonetim_baslik'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: RefreshIndicator(
            onRefresh: () => ref.read(kullanicilarProvider.notifier).yenile(),
            child: kullanicilar.when(
              loading: () => ListView(
                children: const [Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))],
              ),
              error: (e, _) => ListView(
                children: [
                  HataDurumu(
                    key: const Key('kullanici_liste_hata'),
                    baslik: 'Kullanıcılar yüklenemedi',
                    hata: e,
                    tekrarDene: () => ref.read(kullanicilarProvider.notifier).yenile(),
                  ),
                ],
              ),
              data: (liste) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [for (final k in liste) _KullaniciKarti(kullanici: k)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KullaniciKarti extends ConsumerWidget {
  const _KullaniciKarti({required this.kullanici});

  final YonetimKullanicisi kullanici;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final benMiyim = ref.watch(authControllerProvider.select((s) => s.kullanici?.id)) == kullanici.id;
    final altSatir = [
      kullanici.yoneticiMi ? 'Yönetici' : 'Kullanıcı',
      '${kullanici.kitapSayisi} kitap',
      'kayıt: ${MaterialLocalizations.of(context).formatShortDate(kullanici.kayitTarihi)}',
    ].join(' · ');
    return Card(
      key: Key('kullanici_${kullanici.id}'),
      child: ListTile(
        leading: Icon(kullanici.yoneticiMi ? Icons.admin_panel_settings_outlined : Icons.person_outline),
        title: Text(benMiyim ? '${kullanici.ad} (sen)' : kullanici.ad),
        subtitle: Text('${kullanici.email}\n$altSatir'),
        isThreeLine: true,
        // Kendi rolünü değiştirmeye sunucu da izin vermez.
        trailing: benMiyim
            ? null
            : IconButton(
                key: Key('rol_degistir_${kullanici.id}'),
                tooltip: kullanici.yoneticiMi ? 'Yöneticiliği al' : 'Yönetici yap',
                icon: Icon(kullanici.yoneticiMi ? Icons.remove_moderator_outlined : Icons.add_moderator_outlined),
                onPressed: () => _rolDegistir(context, ref, kullanici),
              ),
      ),
    );
  }
}
