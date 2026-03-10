import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/print_job.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});
  @override
  String toString() => message;
}

class UnauthorizedException extends ApiException {
  const UnauthorizedException() : super('Unauthorized', statusCode: 401);
}

class HeartbeatResult {
  final String stationId;
  final String branchName;
  final String lastSeenAt;

  const HeartbeatResult({
    required this.stationId,
    required this.branchName,
    required this.lastSeenAt,
  });
}

class ApiService {
  final String baseUrl;
  final String token;

  ApiService({required this.baseUrl, required this.token});

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Future<T> _withTimeout<T>(Future<T> future) =>
      future.timeout(const Duration(seconds: 10));

  Future<List<PrintJob>> fetchPendingJobs() async {
    try {
      final response = await _withTimeout(
        http.get(_uri('/print-station/jobs?status=PENDING'), headers: _headers),
      );
      _checkStatus(response);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'] as List<dynamic>;
      return data
          .map((e) => PrintJob.fromJson(e as Map<String, dynamic>))
          .where((job) => !job.isStale)
          .toList();
    } on UnauthorizedException {
      rethrow;
    } on ApiException {
      rethrow;
    } on SocketException {
      throw const ApiException('Server unreachable');
    } catch (e) {
      throw ApiException('Network error: $e');
    }
  }

  Future<void> updateJobStatus(
    String jobId,
    String status, {
    String? printedAt,
    String? failureReason,
  }) async {
    final body = <String, dynamic>{'status': status};
    if (printedAt != null) body['printedAt'] = printedAt;
    if (failureReason != null) body['failureReason'] = failureReason;

    try {
      final response = await _withTimeout(
        http.patch(
          _uri('/print-station/jobs/$jobId'),
          headers: _headers,
          body: jsonEncode(body),
        ),
      );
      _checkStatus(response);
    } on UnauthorizedException {
      rethrow;
    } on ApiException {
      rethrow;
    } on SocketException {
      throw const ApiException('Server unreachable');
    } catch (e) {
      throw ApiException('Network error: $e');
    }
  }

  Future<HeartbeatResult> sendHeartbeat() async {
    try {
      final response = await _withTimeout(
        http.post(_uri('/print-station/heartbeat'), headers: _headers),
      );
      _checkStatus(response);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>;
      return HeartbeatResult(
        stationId: data['stationId'] as String,
        branchName: data['branchName'] as String,
        lastSeenAt: data['lastSeenAt'] as String,
      );
    } on UnauthorizedException {
      rethrow;
    } on ApiException {
      rethrow;
    } on SocketException {
      throw const ApiException('Server unreachable');
    } catch (e) {
      throw ApiException('Network error: $e');
    }
  }

  void _checkStatus(http.Response response) {
    if (response.statusCode == 401) throw const UnauthorizedException();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
  }
}
