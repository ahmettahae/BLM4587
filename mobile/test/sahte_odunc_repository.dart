import 'package:flutter/material.dart';
import 'package:kitapligim/core/api_client.dart';
import 'package:kitapligim/features/loans/odunc.dart';
import 'package:kitapligim/features/loans/odunc_repository.dart';

import 'sahte_kitap_repository.dart';

/// Ağa çıkmayan, bellekte çalışan ödünç katmanı. Sunucu gibi ödünçteki kitabı ikinci kez
/// vermez ve kitabın "şu an ödünçte" bilgisini sahte kitap deposunda günceller.
class SahteOduncRepository implements OduncRepository {
  SahteOduncRepository(this._kitaplar, [List<Odunc>? baslangic]) : _oduncler = [...?baslangic];

  final SahteKitapRepository _kitaplar;
  final List<Odunc> _oduncler;
  int _sonId = 500;

  List<Odunc> get oduncler => List.unmodifiable(_oduncler);

  /// Son "ödünç ver" isteğinde gönderilen veri.
  OduncGirdisi? sonGirdi;

  DateTime get _bugun => DateUtils.dateOnly(DateTime.now());

  Odunc _kopya(Odunc o, {DateTime? iade}) => Odunc(
        id: o.id,
        alan: o.alan,
        verilis: o.verilis,
        sonTarih: o.sonTarih,
        gecikti: iade == null && o.gecikti,
        kitapId: o.kitapId,
        kitapBasligi: o.kitapBasligi,
        iade: iade ?? o.iade,
      );

  @override
  Future<List<Odunc>> listele() async {
    final liste = List.of(_oduncler)
      ..sort((a, b) {
        if (a.suruyor != b.suruyor) return a.suruyor ? -1 : 1;
        return b.id.compareTo(a.id);
      });
    return liste;
  }

  @override
  Future<Odunc> ver(OduncGirdisi girdi) async {
    sonGirdi = girdi;
    if (_oduncler.any((o) => o.kitapId == girdi.kitapId && o.suruyor)) {
      throw ApiHata('Bu kitap zaten ödünçte', durum: 409);
    }
    final kitap = await _kitaplar.getir(girdi.kitapId);
    final odunc = Odunc(
      id: ++_sonId,
      alan: girdi.alan,
      verilis: _bugun,
      sonTarih: girdi.sonTarih,
      kitapId: kitap.id,
      kitapBasligi: kitap.baslik,
    );
    _oduncler.add(odunc);
    _kitaplar.oduncAyarla(kitap.id, odunc);
    return odunc;
  }

  @override
  Future<Odunc> iadeAl(int id) async {
    final i = _oduncler.indexWhere((o) => o.id == id);
    if (i < 0) throw ApiHata('Ödünç kaydı bulunamadı', durum: 404);
    if (!_oduncler[i].suruyor) throw ApiHata('Bu kitap zaten iade edildi', durum: 409);
    final iade = _oduncler[i] = _kopya(_oduncler[i], iade: _bugun);
    _kitaplar.oduncAyarla(iade.kitapId, null);
    return iade;
  }

  @override
  Future<void> sil(int id) async {
    final silinen = _oduncler.where((o) => o.id == id).firstOrNull;
    _oduncler.removeWhere((o) => o.id == id);
    if (silinen != null && silinen.suruyor) _kitaplar.oduncAyarla(silinen.kitapId, null);
  }
}
