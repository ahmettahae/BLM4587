import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../books/kitap.dart';
import 'odunc.dart';
import 'oduncler_controller.dart';

/// "Ödünç ver" penceresini açar; kayıt yapılırsa true döner.
Future<bool> oduncVerPenceresi(BuildContext context, Kitap kitap) async {
  final sonuc = await showDialog<bool>(context: context, builder: (_) => _OduncFormu(kitap: kitap));
  return sonuc ?? false;
}

class _OduncFormu extends ConsumerStatefulWidget {
  const _OduncFormu({required this.kitap});

  final Kitap kitap;

  @override
  ConsumerState<_OduncFormu> createState() => _OduncFormuState();
}

class _OduncFormuState extends ConsumerState<_OduncFormu> {
  final _form = GlobalKey<FormState>();
  final _alan = TextEditingController();
  DateTime? _sonTarih;
  bool _bekliyor = false;
  String? _hata;

  @override
  void dispose() {
    _alan.dispose();
    super.dispose();
  }

  Future<void> _tarihSec() async {
    final bugun = DateUtils.dateOnly(DateTime.now());
    final secilen = await showDatePicker(
      context: context,
      initialDate: _sonTarih ?? bugun.add(const Duration(days: 14)),
      firstDate: bugun,
      lastDate: bugun.add(const Duration(days: 365 * 2)),
      helpText: 'İade tarihi',
    );
    if (secilen != null) setState(() => _sonTarih = secilen);
  }

  Future<void> _kaydet() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _bekliyor = true;
      _hata = null;
    });
    try {
      await ref
          .read(oduncProvider.notifier)
          .ver(OduncGirdisi(kitapId: widget.kitap.id, alan: _alan.text.trim(), sonTarih: _sonTarih));
      if (mounted) Navigator.pop(context, true);
    } on ApiHata catch (e) {
      if (mounted) setState(() => _hata = e.mesaj);
    } finally {
      if (mounted) setState(() => _bekliyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return AlertDialog(
      title: const Text('Ödünç ver'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('"${widget.kitap.baslik}"', style: tema.textTheme.bodyMedium),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('odunc_alan_alani'),
                controller: _alan,
                autofocus: true,
                maxLength: 150,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Kime? *', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Kitabı alan kişinin adını yaz' : null,
                onFieldSubmitted: (_) => _bekliyor ? null : _kaydet(),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      key: const Key('odunc_tarih_sec'),
                      onPressed: _bekliyor ? null : _tarihSec,
                      icon: const Icon(Icons.event_outlined),
                      label: Text(
                        _sonTarih == null ? 'İade tarihi seç (isteğe bağlı)' : 'İade: ${tarihMetni(_sonTarih!)}',
                      ),
                    ),
                  ),
                  if (_sonTarih != null)
                    IconButton(
                      key: const Key('odunc_tarih_temizle'),
                      tooltip: 'Tarihi kaldır',
                      onPressed: () => setState(() => _sonTarih = null),
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
              if (_hata != null) ...[
                const SizedBox(height: 8),
                Text(_hata!, key: const Key('odunc_hata'), style: TextStyle(color: tema.colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _bekliyor ? null : () => Navigator.pop(context, false), child: const Text('Vazgeç')),
        FilledButton(key: const Key('odunc_kaydet'), onPressed: _bekliyor ? null : _kaydet, child: const Text('Ödünç ver')),
      ],
    );
  }
}
