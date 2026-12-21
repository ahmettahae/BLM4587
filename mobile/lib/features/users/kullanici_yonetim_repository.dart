import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import 'yonetim_kullanicisi.dart';

/// /admin/users uçlarıyla konuşan katman. Hatalar [ApiHata] olarak fırlatılır.
class KullaniciYonetimRepository {
  KullaniciYonetimRepository(this._dio);

  final Dio _dio;

  Future<T> _cagir<T>(Future<T> Function() istek) async {
    try {
      return await istek();
    } on DioException catch (e) {
      throw apiHatasinaCevir(e);
    }
  }

  Future<List<YonetimKullanicisi>> listele() => _cagir(() async {
        final yanit = await _dio.get<List<dynamic>>('/admin/users');
        return yanit.data!.map((j) => YonetimKullanicisi.fromJson(j as Map<String, dynamic>)).toList();
      });

  Future<void> rolDegistir(int id, String rol) => _cagir(() async {
        await _dio.put<Map<String, dynamic>>('/admin/users/$id/role', data: {'role': rol});
      });
}

final kullaniciYonetimRepositoryProvider =
    Provider<KullaniciYonetimRepository>((ref) => KullaniciYonetimRepository(ref.watch(dioProvider)));
