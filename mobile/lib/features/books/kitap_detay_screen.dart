import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/gorunum.dart';
import '../categories/kategori.dart';
import '../categories/kategoriler_controller.dart';
import '../loans/odunc.dart';
import '../loans/odunc_ver_penceresi.dart';
import '../loans/oduncler_controller.dart';
import '../loans/oduncler_screen.dart';
import '../shelves/raf.dart';
import '../shelves/raflar_controller.dart';
import 'kapak_islemleri.dart';
import 'kitap.dart';
import 'kitap_kapagi.dart';
import 'kitap_repository.dart';
import 'kitaplar_controller.dart';
import 'puan_secici.dart';
import 'secili_kitap.dart';

/// Silme onayı, silme ve "Geri al"lı bildirim. Başarılıysa true döner.
Future<bool> kitapSil(BuildContext context, WidgetRef ref, Kitap kitap) async {
  final onay = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.delete_outline),
      title: const Text('Kitap silinsin mi?'),
      content: Text(
        '"${kitap.baslik}" kitaplığından kaldırılacak.'
        '${kitap.odunc == null ? '' : ' Kitap şu an ${kitap.odunc!.alan} adlı kişide; ödünç kaydı da silinir ve "Geri al" onu getirmez.'}',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
        FilledButton(key: const Key('silme_onay'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
      ],
    ),
  );
  if (onay != true || !context.mounted) return false;
  final mesaj = ScaffoldMessenger.of(context);
  // Ekran kapansa da "Geri al" çalışsın diye denetleyici şimdiden alınır.
  final denetleyici = ref.read(kitaplarProvider.notifier);
  // Kapak sunucuda kitapla birlikte silinir; "Geri al" için önceden indirilir.
  Uint8List? kapak;
  if (kitap.kapakYolu != null) {
    try {
      kapak = await ref.read(kitapRepositoryProvider).kapakGetir(kitap.id);
    } on ApiHata {
      kapak = null; // indirilemese de silme yapılsın
    }
  }
  try {
    await denetleyici.sil(kitap.id);
  } on ApiHata catch (e) {
    mesaj.showSnackBar(SnackBar(content: Text(e.mesaj)));
    return false;
  }
  mesaj
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text('"${kitap.baslik}" silindi'),
        duration: const Duration(seconds: 5),
        // Düğmeli bildirim varsayılan olarak kapanmaz; süresi dolunca kapansın.
        persist: false,
        action: SnackBarAction(
          key: const Key('silmeyi_geri_al'),
          label: 'Geri al',
          onPressed: () async {
            try {
              await denetleyici.geriAl(kitap, kapak: kapak);
              mesaj.showSnackBar(const SnackBar(content: Text('Kitap geri getirildi')));
            } on ApiHata catch (e) {
              mesaj.showSnackBar(SnackBar(content: Text(e.mesaj)));
            }
          },
        ),
      ),
    );
  return true;
}

/// Telefonda tam ekran kitap ayrıntısı.
class KitapDetayScreen extends ConsumerWidget {
  const KitapDetayScreen({super.key, required this.kitapId});

  final int kitapId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kitap = ref.watch(kitapProvider(kitapId)).value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kitap'),
        actions: [
          if (kitap != null) ...[
            IconButton(
              key: const Key('kitap_duzenle'),
              tooltip: 'Düzenle',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/kitap/${kitap.id}/duzenle'),
            ),
            IconButton(
              key: const Key('kitap_sil'),
              tooltip: 'Sil',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await kitapSil(context, ref, kitap) && context.mounted) context.pop();
              },
            ),
          ],
        ],
      ),
      body: KitapDetayGovdesi(kitapId: kitapId),
    );
  }
}

/// Tablette listenin yanında duran ayrıntı paneli (başlık çubuğu kendi içinde).
class KitapDetayPaneli extends ConsumerWidget {
  const KitapDetayPaneli({super.key, required this.kitapId});

  final int kitapId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kitap = ref.watch(kitapProvider(kitapId)).value;
    return Column(
      key: const Key('detay_paneli'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(child: Text('Ayrıntı', style: Theme.of(context).textTheme.titleMedium)),
              if (kitap != null) ...[
                IconButton(
                  key: const Key('kitap_duzenle'),
                  tooltip: 'Düzenle',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => context.push('/kitap/${kitap.id}/duzenle'),
                ),
                IconButton(
                  key: const Key('kitap_sil'),
                  tooltip: 'Sil',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await kitapSil(context, ref, kitap)) ref.read(seciliKitapProvider.notifier).sec(null);
                  },
                ),
              ],
              IconButton(
                tooltip: 'Kapat',
                icon: const Icon(Icons.close),
                onPressed: () => ref.read(seciliKitapProvider.notifier).sec(null),
              ),
            ],
          ),
        ),
        Expanded(child: KitapDetayGovdesi(kitapId: kitapId, heroEtkin: false)),
      ],
    );
  }
}

class KitapDetayGovdesi extends ConsumerWidget {
  const KitapDetayGovdesi({super.key, required this.kitapId, this.heroEtkin = true});

  final int kitapId;
  final bool heroEtkin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(kitapProvider(kitapId)).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => HataDurumu(
            baslik: 'Kitap açılamadı',
            hata: e,
            tekrarDene: () => ref.invalidate(kitapProvider(kitapId)),
          ),
          data: (k) => _Ayrinti(
            kitap: k,
            heroEtkin: heroEtkin,
            kategori: kategoriAdi(ref.watch(kategorilerProvider).value, k.kategoriId),
            raf: rafAdi(ref.watch(raflarProvider).value, k.rafId),
          ),
        );
  }
}

class _Ayrinti extends StatelessWidget {
  const _Ayrinti({required this.kitap, required this.heroEtkin, this.kategori, this.raf});

  final Kitap kitap;
  final bool heroEtkin;
  final String? kategori;
  final String? raf;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final satirlar = <(IconData, String, String?)>[
      (Icons.qr_code_2, 'ISBN', kitap.isbn),
      (Icons.business_outlined, 'Yayınevi', kitap.yayinevi),
      (Icons.event_outlined, 'Basım yılı', kitap.yil?.toString()),
      (Icons.menu_book_outlined, 'Sayfa', kitap.sayfa?.toString()),
    ];
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    KitapKapagi(kitap: kitap, genislik: 110, heroEtkin: heroEtkin),
                    Consumer(
                      builder: (context, ref, _) => TextButton.icon(
                        key: const Key('kapak_duzenle'),
                        onPressed: () => kapakDuzenle(context, ref, kitap),
                        icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                        label: const Text('Kapak'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kitap.baslik, style: tema.textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(kitap.yazar, style: tema.textTheme.titleMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 12),
                      if (kitap.puan != null) PuanSecici(puan: kitap.puan, boyut: 20),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _DurumSecici(kitap: kitap),
                if (kategori != null)
                  Chip(
                    key: const Key('kitap_kategori_etiketi'),
                    avatar: const Icon(Icons.label_outline, size: 18),
                    label: Text(kategori!),
                  ),
                if (raf != null)
                  Chip(
                    key: const Key('kitap_raf_etiketi'),
                    avatar: const Icon(Icons.shelves, size: 18),
                    label: Text(raf!),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _OduncBolumu(kitap: kitap),
            const Divider(height: 32),
            for (final (ikon, etiket, deger) in satirlar)
              if (deger != null)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(ikon),
                  title: Text(etiket),
                  trailing: Text(deger, style: tema.textTheme.bodyLarge),
                ),
            if (kitap.not != null) ...[
              const SizedBox(height: 8),
              Text('Not', style: tema.textTheme.titleSmall),
              const SizedBox(height: 4),
              Card(child: Padding(padding: const EdgeInsets.all(12), child: Text(kitap.not!))),
            ],
          ],
        ),
      ),
    );
  }
}

/// Okuma durumu etiketi; dokununca menüden değiştirilir, düzenleme ekranına gerek kalmaz.
class _DurumSecici extends ConsumerWidget {
  const _DurumSecici({required this.kitap});

  final Kitap kitap;

  Future<void> _sec(BuildContext context, WidgetRef ref, KitapDurumu durum) async {
    if (durum == kitap.durum) return;
    final mesaj = ScaffoldMessenger.of(context);
    try {
      await ref.read(kitaplarProvider.notifier).guncelle(kitap.id, KitapGirdisi.kitaptan(kitap, durum: durum));
      // Listede olmayan bir kitap açıksa ayrıntı sunucudan yeniden okunsun.
      if (context.mounted) ref.invalidate(kitapProvider(kitap.id));
      mesaj
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('Durum: ${durum.etiket}')));
    } on ApiHata catch (e) {
      mesaj.showSnackBar(SnackBar(content: Text(e.mesaj)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<KitapDurumu>(
      key: const Key('durum_degistir'),
      tooltip: 'Okuma durumunu değiştir',
      initialValue: kitap.durum,
      onSelected: (d) => _sec(context, ref, d),
      itemBuilder: (_) => [
        for (final d in KitapDurumu.values)
          PopupMenuItem(
            key: Key('durum_${d.name}'),
            value: d,
            child: Row(children: [Icon(durumIkonu(d), size: 20), const SizedBox(width: 12), Text(d.etiket)]),
          ),
      ],
      child: Chip(
        avatar: Icon(durumIkonu(kitap.durum), size: 18),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [Text(kitap.durum.etiket), const Icon(Icons.arrow_drop_down, size: 18)],
        ),
      ),
    );
  }
}

/// Kitap ödünçteyse kimde olduğu ve "İade al"; değilse "Ödünç ver" düğmesi.
class _OduncBolumu extends ConsumerWidget {
  const _OduncBolumu({required this.kitap});

  final Kitap kitap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final odunc = kitap.odunc;
    if (odunc == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: const Key('kitap_odunc_ver'),
          onPressed: () async {
            final mesaj = ScaffoldMessenger.of(context);
            if (await oduncVerPenceresi(context, kitap)) {
              mesaj.showSnackBar(const SnackBar(content: Text('Ödünç kaydedildi')));
            }
          },
          icon: const Icon(Icons.outbox_outlined),
          label: const Text('Ödünç ver'),
        ),
      );
    }
    final tema = Theme.of(context);
    final renk = odunc.gecikti ? tema.colorScheme.errorContainer : tema.colorScheme.tertiaryContainer;
    final tarih = odunc.sonTarih == null
        ? '${tarihMetni(odunc.verilis)} tarihinden beri'
        : 'Son gün: ${tarihMetni(odunc.sonTarih!)}${odunc.gecikti ? ' · Gecikti' : ''}';
    return Card(
      key: const Key('kitap_odunc_karti'),
      color: renk,
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(Icons.handshake_outlined),
        title: Text('Ödünçte: ${odunc.alan}'),
        subtitle: Text(tarih),
        trailing: FilledButton.tonal(
          key: const Key('kitap_iade_al'),
          onPressed: () => iadeAl(context, () => ref.read(oduncProvider.notifier).iadeAlId(odunc.id, kitap.id)),
          child: const Text('İade al'),
        ),
      ),
    );
  }
}

IconData durumIkonu(KitapDurumu durum) => switch (durum) {
      KitapDurumu.okunacak => Icons.bookmark_border,
      KitapDurumu.okunuyor => Icons.auto_stories_outlined,
      KitapDurumu.okundu => Icons.check_circle_outline,
    };
