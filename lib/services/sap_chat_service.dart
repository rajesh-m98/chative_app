import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../models/models.dart';

class SapApiException implements Exception {
  final String message;
  final int? statusCode;

  const SapApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class SapChatService {
  static final RegExp _exportKeywords = RegExp(
    r'\b(excel|xlsx|sheet|spreadsheet|export|download|report|generate|make|create|file)\b',
    caseSensitive: false,
  );

  static final RegExp _followupFillers = RegExp(
    r'\b(excel|xlsx|sheet|spreadsheet|export|download|report|generate|get|make|create|file|previous)\b',
    caseSensitive: false,
  );

  static bool wantsExcel(String prompt) => _exportKeywords.hasMatch(prompt);

  static bool isFollowupExport(String prompt) {
    if (!wantsExcel(prompt)) return false;
    final stripped = prompt
        .toLowerCase()
        .replaceAll(_followupFillers, '')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    return stripped.isEmpty;
  }

  String _cleanBaseUrl(String baseUrl) =>
      baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  String _extractDetail(http.Response res, String fallback) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {}
    return fallback;
  }

  Future<UserSession> login({
    required ResolvedClient client,
    required String username,
    required String password,
  }) async {
    final base = _cleanBaseUrl(client.url);
    final res = await http
        .post(
          Uri.parse('$base/api/v1/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'username': username.trim(), 'password': password}),
        )
        .timeout(const Duration(seconds: 25));

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final uId = int.tryParse(data['U_ID']?.toString() ?? '') ?? 0;
      return UserSession(
        uId: uId,
        username: data['username']?.toString() ?? username.trim(),
        clientName: client.name,
        shortname: client.shortname,
        clientUrl: base,
      );
    }

    throw SapApiException(
      _extractDetail(res, 'Login failed (${res.statusCode}).'),
      res.statusCode,
    );
  }

  Future<int> fetchNextChatId({
    required String clientUrl,
    required int uId,
    int fallback = 1,
  }) async {
    try {
      final base = _cleanBaseUrl(clientUrl);
      final res = await http
          .get(Uri.parse('$base/api/v1/next_chat_id/$uId'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return int.tryParse(data['chat_id']?.toString() ?? '') ?? fallback;
      }
    } catch (_) {}
    return fallback;
  }

  Future<void> clearConversation(String clientUrl) async {
    try {
      final base = _cleanBaseUrl(clientUrl);
      await http
          .post(
            Uri.parse('$base/api/v1/clear_conversation'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'session_id': 'default'}),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  Stream<Map<String, dynamic>> askStream({
    required String clientUrl,
    required String question,
    required int uId,
    required int chatId,
    required int quesId,
    String? chatTitle,
  }) async* {
    final base = _cleanBaseUrl(clientUrl);
    final httpClient = http.Client();
    try {
      final req = http.Request('POST', Uri.parse('$base/api/v1/ask'));
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode({
        'question': question,
        'u_id': uId,
        'chat_id': chatId,
        'ques_id': quesId,
        'chat_title': ?chatTitle,
      });

      final streamedRes = await httpClient
          .send(req)
          .timeout(const Duration(seconds: 120));

      if (streamedRes.statusCode != 200) {
        final bodyText = await streamedRes.stream.bytesToString();
        throw SapApiException(
          'Server error (${streamedRes.statusCode}): $bodyText',
          streamedRes.statusCode,
        );
      }

      final lines = streamedRes.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      await for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        try {
          final parsed = jsonDecode(trimmed);
          if (parsed is Map<String, dynamic>) {
            yield parsed;
          } else if (parsed is Map) {
            yield Map<String, dynamic>.from(parsed);
          }
        } catch (_) {
          // Ignore malformed partial chunk lines cleanly.
        }
      }
    } finally {
      httpClient.close();
    }
  }

  Future<String> downloadAndOpenExcel({
    required String clientUrl,
    required String sql,
    required String question,
  }) async {
    final base = _cleanBaseUrl(clientUrl);
    final res = await http
        .post(
          Uri.parse('$base/api/v1/export_excel'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'sql': sql, 'question': question}),
        )
        .timeout(const Duration(seconds: 120));

    if (res.statusCode != 200) {
      throw SapApiException(
        _extractDetail(res, 'No data available to export to Excel.'),
        res.statusCode,
      );
    }

    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final filePath =
        '${dir.path}${Platform.pathSeparator}SAP_Report_$stamp.xlsx';
    final file = File(filePath);
    await file.writeAsBytes(res.bodyBytes, flush: true);

    await OpenFilex.open(filePath);
    return filePath;
  }
}
