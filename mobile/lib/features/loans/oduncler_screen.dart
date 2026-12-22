import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/gorunum.dart';
import '../books/secili_kitap.dart';
import 'odunc.dart';
import 'oduncler_controller.dart';

/// İade al: işlemi yapar, sonucu alt bildirimle söyler.
Future<void> iadeAl(BuildContext context, Future<void> Function() islem) async {
  final mesaj = ScaffoldMessenger.of(context);
  try {
    await islem();
    mesaj.showSnackBar(const SnackBar(content: Text('İade alındı')));
  } on ApiHata catch (e) {
    mesaj.showSnackBar(SnackBar(content: Text(e.mesaj)));
  }
}

Future<void> _sil(BuildContext context, WidgetRef ref, Odunc odunc) async {
  final onay = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Kayıt silinsin mi?'),
      content: Text('"${odunc.kitapBasligi}" için ${odunc.alan} kaydı tamamen silinecek. '
          'Kitap geri geldiyse "İade al"ı kullan.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
        FilledButton(key: const Key('odunc_silme_onay'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
      ],
    ),
  );
  if (onay != true || !context.mounted) return;
  final mesaj = ScaffoldMessenger.of(context);
  try {
    await ref.read(oduncProvider.notifier).sil(odunc);
    mesaj.showSnackBar(const SnackBar(content: Text('Kayıt silindi')));
  } on ApiHata catch (e) {
    mesaj.showSnackBar(SnackBar(content: Text(e.mesaj)));
  }
}

/// Ödünç verilen kitaplar: kimde, ne zamana kadar; iade al; geçmiş.
class OdunclerScreen extends ConsumerWidget {
  const OdunclerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final oduncler = ref.watch(oduncProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Ödünç verdiklerim', key: Key('odunc_baslik'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: RefreshIndicator(
            onRefresh: () => ref.read(oduncProvider.notifier).yenile(),
            child: oduncler.when(
              loading: () => ListView(
                children: const [Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))],
              ),
              error: (e, _) => ListView(
                children: [
                  HataDurumu(
                    key: const Key('odunc_liste_hata'),
                    baslik: 'Ödünçler yüklenemedi',
                    hata: e,
                    tekrarDene: () => ref.read(oduncProvider.notifier).yenile(),
                  ),
                ],
              ),
              data: (liste) {
                final surenler = [for (final o in liste) if (o.suruyor) o];
                final gecmis = [for (final o in liste) if (!o.suruyor) o];
                if (liste.isEmpty) {
                  return ListView(
                    children: const [
                      BosDurum(
                        key: Key('odunc_bos'),
                        ikon: Icons.handshake_outlined,
                        baslik: 'Ödünç verdiğin kitap yok',
                        mesaj: 'Bir kitabın ayrıntısından "Ödünç ver"e dokunarak kimde olduğunu kaydedebilirsin.',
                      ),
                    ],
                  );
                }
                final surenBolum = [
                  _Baslik('Ödünçte (${surenler.length})'),
                  if (surenler.isEmpty)
                    const ListTile(title: Text('Şu an ödünçte kitap yok.', key: Key('odunc_suren_yok'))),
                  for (final o in surenler) _OduncSatiri(odunc: o),
                ];
                final gecmisBolum = [
                  if (gecmis.isNotEmpty) ...[
                    _Baslik('Geçmiş (${gecmis.length})'),
                    for (final o in gecmis) _OduncSatiri(odunc: o),
                  ],
                ];
                Widget sutun(List<Widget> ogeler) => ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 24),
                      children: ogeler,
                    );
                // Geniş ekranda süren ödünçler solda, geçmiş sağda.
                return LayoutBuilder(
                  builder: (context, kisit) => kisit.maxWidth >= ikiSutunSiniri && gecmis.isNotEmpty
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: sutun(surenBolum)),
                            const VerticalDivider(width: 1),
                            Expanded(child: sutun(gecmisBolum)),
                          ],
                        )
                      : sutun([...surenBolum, ...gecmisBolum]),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Baslik extends StatelessWidget {
  const _Baslik(this.metin);

  final String metin;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(metin, style: Theme.of(context).textTheme.titleSmall),
      );
}

class _OduncSatiri extends ConsumerWidget {
  const _OduncSatiri({required this.odunc});

  final Odunc odunc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final o = odunc;
    final tarih = o.suruyor
        ? (o.sonTarih == null ? '${tarihMetni(o.verilis)} tarihinden beri' : 'Son gün: ${tarihMetni(o.sonTarih!)}')
        : '${tarihMetni(o.verilis)} – ${tarihMetni(o.iade!)}';
    return ListTile(
      key: Key('odunc_${o.id}'),
      leading: Icon(
        o.suruyor ? Icons.outbox_outlined : Icons.assignment_turned_in_outlined,
        color: o.gecikti ? tema.colorScheme.error : null,
      ),
      // Satıra dokununca Kitaplar sekmesinde kitabın ayrıntısı açılır.
      onTap: () {
        if (genisEkranMi(context)) {
          ref.read(seciliKitapProvider.notifier).sec(o.kitapId);
          context.go('/');
        } else {
          context.go('/kitap/${o.kitapId}');
        }
      },
      title: Text(o.kitapBasligi, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text.rich(
        TextSpan(
          text: '${o.alan} · $tarih',
          children: [
            if (o.gecikti)
              TextSpan(
                text: ' · Gecikti',
                style: TextStyle(color: tema.colorScheme.error, fontWeight: FontWeight.w600),
              ),
          ],
        ),
        key: Key('odunc_${o.id}_bilgi'),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (o.suruyor)
            TextButton(
              key: Key('iade_al_${o.id}'),
              onPressed: () => iadeAl(context, () => ref.read(oduncProvider.notifier).iadeAl(o)),
              child: const Text('İade al'),
            ),
          PopupMenuButton<String>(
            key: Key('odunc_menu_${o.id}'),
            onSelected: (_) => _sil(context, ref, o),
            itemBuilder: (_) => const [PopupMenuItem(value: 'sil', child: Text('Kaydı sil'))],
          ),
        ],
      ),
    );
  }
}
