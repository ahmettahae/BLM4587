import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Barkoddaki değer bir kitap ISBN'iyse onu döner: 978 ya da 979 ile başlayan 13 hane.
/// Market ürünlerinin barkodları böylece yok sayılır.
String? barkoddanIsbn(String? deger) =>
    deger != null && RegExp(r'^97[89]\d{10}$').hasMatch(deger) ? deger : null;

/// Kamerayla ISBN tarar; okunan ISBN'i geri döndürür.
class BarkodEkrani extends StatefulWidget {
  const BarkodEkrani({super.key});

  @override
  State<BarkodEkrani> createState() => _BarkodEkraniState();
}

class _BarkodEkraniState extends State<BarkodEkrani> {
  /// Aynı barkod art arda birçok kez okunur; ekran yalnız bir kez kapansın.
  bool _bulundu = false;

  void _okundu(BarcodeCapture yakalanan) {
    if (_bulundu) return;
    for (final barkod in yakalanan.barcodes) {
      final isbn = barkoddanIsbn(barkod.rawValue);
      if (isbn != null) {
        _bulundu = true;
        Navigator.of(context).pop(isbn);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Barkod tara')),
      body: Column(
        children: [
          Expanded(
            child: MobileScanner(
              onDetect: _okundu,
              errorBuilder: (context, hata) => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Kamera açılamadı. Kamera iznini kontrol et ya da ISBN\'i elle yaz.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          const SafeArea(
            top: false,
            child: Padding(padding: EdgeInsets.all(16), child: Text('Kitabın arkasındaki barkodu kameraya göster.')),
          ),
        ],
      ),
    );
  }
}

/// Tarama ekranını açan işlev. Testlerde kamera yerine sahtesi verilir.
final barkodTarayiciProvider = Provider<Future<String?> Function(BuildContext)>(
  (ref) => (context) => Navigator.of(context, rootNavigator: true)
      .push<String>(MaterialPageRoute(builder: (_) => const BarkodEkrani())),
);
