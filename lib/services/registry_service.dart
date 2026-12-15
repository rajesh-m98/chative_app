import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class RegistryException implements Exception {
  final String message;
  final int? statusCode;

  const RegistryException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class RegistryService {
  static const String baseUrl = 'https://aichatbot.techative.in';

  String _extractError(http.Response res, String fallback) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['error'] != null) {
        return decoded['error'].toString();
      }
    } catch (_) {}
    return fallback;
  }

  /// Resolves the client backend URL from the prefix before '_' (e.g. PAI_JOHN -> pai).
  Future<ResolvedClient> resolveClient(String username) async {
    final trimmed = username.trim();
    final idx = trimmed.indexOf('_');
    if (idx <= 0) {
      throw const RegistryException(
        "Username must include client shortname before '_' (e.g. PAI_JOHN).",
        400,
      );
    }

    final uri = Uri.parse('$baseUrl/api/resolve').replace(
      queryParameters: {'username': trimmed},
    );

    final res = await http.get(uri).timeout(const Duration(seconds: 20));
    if (res.statusCode == 200) {
      return ResolvedClient.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }

    throw RegistryException(
      _extractError(res, 'Failed to resolve client URL (${res.statusCode}).'),
      res.statusCode,
    );
  }

  Future<String> adminLogin(String username, String password) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl/api/admin/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'username': username.trim(), 'password': password}),
        )
        .timeout(const Duration(seconds: 20));

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final token = data['token']?.toString() ?? '';
      if (token.isEmpty) {
        throw const RegistryException('Empty token returned by server.');
      }
      return token;
    }

    throw RegistryException(
      _extractError(res, 'Admin login failed (${res.statusCode}).'),
      res.statusCode,
    );
  }

  Future<List<ClientEntry>> listClients(String token) async {
    final res = await http
        .get(
          Uri.parse('$baseUrl/api/admin/clients'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 20));

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final rawList = (data['clients'] as List?) ?? const [];
      return rawList
          .whereType<Map>()
          .map((e) => ClientEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    throw RegistryException(
      _extractError(res, 'Failed to load clients (${res.statusCode}).'),
      res.statusCode,
    );
  }

  Future<ClientEntry> addClient({
    required String token,
    required String name,
    required String shortname,
    required String url,
  }) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl/api/admin/clients'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'name': name.trim(),
            'shortname': shortname.trim().toLowerCase(),
            'url': url.trim().replaceAll(RegExp(r'/+$'), ''),
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (res.statusCode == 201) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return ClientEntry.fromJson(data['client'] as Map<String, dynamic>);
    }

    throw RegistryException(
      _extractError(res, 'Failed to add client (${res.statusCode}).'),
      res.statusCode,
    );
  }

  Future<ClientEntry> updateClient({
    required String token,
    required String id,
    required String name,
    required String shortname,
    required String url,
  }) async {
    final res = await http
        .put(
          Uri.parse('$baseUrl/api/admin/clients'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'id': id,
            'name': name.trim(),
            'shortname': shortname.trim().toLowerCase(),
            'url': url.trim().replaceAll(RegExp(r'/+$'), ''),
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return ClientEntry.fromJson(data['client'] as Map<String, dynamic>);
    }

    throw RegistryException(
      _extractError(res, 'Failed to update client (${res.statusCode}).'),
      res.statusCode,
    );
  }

  Future<void> deleteClient({
    required String token,
    required String id,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/clients').replace(
      queryParameters: {'id': id},
    );
    final res = await http
        .delete(
          uri,
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 20));

    if (res.statusCode == 200) return;

    throw RegistryException(
      _extractError(res, 'Failed to delete client (${res.statusCode}).'),
      res.statusCode,
    );
  }
}
