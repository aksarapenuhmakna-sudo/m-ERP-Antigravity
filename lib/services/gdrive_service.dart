import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';

class GDriveService {
  static String? get _accessToken =>
      Supabase.instance.client.auth.currentSession?.accessToken;

  /// Upload file ke Google Drive melalui Edge Function gdrive-proxy.
  /// Mengembalikan Google Drive fileId.
  static Future<String> uploadFile({
    required Uint8List bytes,
    required String filename,
    required String moduleCode,
    String action = 'add',
    String? folderId,
  }) async {
    final token = _accessToken;
    if (token == null) {
      throw Exception('Sesi login tidak ditemukan.');
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse(SupabaseConfig.gdriveProxyUrl),
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.headers['apikey'] = SupabaseConfig.supabaseAnonKey;
    request.fields['module_code'] = moduleCode;
    request.fields['action'] = action;
    if (folderId != null && folderId.isNotEmpty) {
      request.fields['folder_id'] = folderId;
    }
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );

    final streamed = await request.send();
    final body = await streamed.stream.bytesToString();
    final jsonBody = jsonDecode(body) as Map<String, dynamic>;

    if (streamed.statusCode != 200) {
      throw Exception(jsonBody['error'] ?? 'Gagal upload ke Google Drive');
    }

    return jsonBody['fileId'] as String;
  }

  /// Mengunduh bytes file dari Google Drive melalui Edge Function gdrive-proxy.
  static Future<Uint8List> downloadFileBytes({
    required String fileId,
    required String moduleCode,
  }) async {
    final token = _accessToken;
    if (token == null) {
      throw Exception('Sesi login tidak ditemukan.');
    }

    final uri = Uri.parse(SupabaseConfig.gdriveProxyUrl).replace(
      queryParameters: {
        'fileId': fileId,
        'module_code': moduleCode,
      },
    );

    final response = await http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'apikey': SupabaseConfig.supabaseAnonKey,
      },
    );

    if (response.statusCode != 200) {
      throw Exception('Gagal mengunduh file (${response.statusCode})');
    }

    return response.bodyBytes;
  }

  /// Menghapus file di Google Drive melalui Edge Function gdrive-proxy.
  static Future<void> deleteFile({
    required String fileId,
    required String moduleCode,
  }) async {
    final token = _accessToken;
    if (token == null) {
      throw Exception('Sesi login tidak ditemukan.');
    }

    final response = await http.delete(
      Uri.parse(SupabaseConfig.gdriveProxyUrl),
      headers: {
        'Authorization': 'Bearer $token',
        'apikey': SupabaseConfig.supabaseAnonKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'fileId': fileId,
        'module_code': moduleCode,
      }),
    );

    if (response.statusCode != 200) {
      final jsonBody = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(jsonBody['error'] ?? 'Gagal menghapus file');
    }
  }
}
