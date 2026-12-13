import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import 'odunc.dart';

/// /loans uçlarıyla konuşan katman. Hatalar [ApiHata] olarak fırlatılır.
class OduncRepository {
  OduncRepository(this._dio);

  final Dio _dio;

  Future<T> _cagir<T>(Future<T> Function() istek) async {
    try {
      return await istek();
    } on DioException catch (e) {
      throw apiHatasinaCevir(e);
    }
  }

  /// Bütün ödünçler: sürenler önce (iade tarihi yakın olan başta), sonra geçmiş.
  Future<List<Odunc>> listele() => _cagir(() async {
        final yanit = await _dio.get<List<dynamic>>('/loans');
        return yanit.data!.map((j) => Odunc.fromJson(j as Map<String, dynamic>)).toList();
      });

  Future<Odunc> ver(OduncGirdisi girdi) => _cagir(() async {
        final yanit = await _dio.post<Map<String, dynamic>>('/loans', data: girdi.toJson());
        return Odunc.fromJson(yanit.data!);
      });

  Future<Odunc> iadeAl(int id) => _cagir(() async {
        final yanit = await _dio.post<Map<String, dynamic>>('/loans/$id/return');
        return Odunc.fromJson(yanit.data!);
      });

  Future<void> sil(int id) => _cagir(() async {
        await _dio.delete<void>('/loans/$id');
      });
}

final oduncRepositoryProvider = Provider<OduncRepository>((ref) => OduncRepository(ref.watch(dioProvider)));
