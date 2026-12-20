import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/api/api_client.dart';
import '../models/claim.dart';

class ClaimException implements Exception {
  final String message;
  final int statusCode;
  final bool isNetworkError;
  final bool isIntegrationPending;

  const ClaimException(
    this.message, {
    this.statusCode = 500,
    this.isNetworkError = false,
    this.isIntegrationPending = false,
  });

  @override
  String toString() => message;
}

class ClaimsListResult {
  final List<Claim> claims;
  final ClaimConfig? config;
  final bool isIntegrationPending;
  final String? message;

  const ClaimsListResult({
    required this.claims,
    this.config,
    this.isIntegrationPending = false,
    this.message,
  });
}

/// Claims Portal Data Access Repository.
///
/// Consumes `/api/v1/claims/*` without implementing claim approval rules,
/// status transitions, or fabricated claim records.
class ClaimsRepository {
  final ApiClient _apiClient;
  final http.Client Function() _httpClientFactory;

  ClaimsRepository({
    ApiClient? apiClient,
    http.Client Function()? httpClientFactory,
  })  : _apiClient = apiClient ?? ApiClient(),
        _httpClientFactory = httpClientFactory ?? (() => http.Client());

  Future<ClaimsListResult> getClaims({String? currentUserId}) async {
    final res = await _apiClient.get('/claims');

    if (res.isSuccess) {
      return _parseClaimsList(res.data, currentUserId: currentUserId);
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      return const ClaimsListResult(
        claims: [],
        isIntegrationPending: true,
        message:
            'Claims Portal endpoint (/api/v1/claims) is awaiting backend integration.',
      );
    }

    if (res.statusCode == 401 || res.statusCode == 403) {
      throw ClaimException(
        res.errorMessage ??
            'Sign in with an eligible partner or dealer account to access claims.',
        statusCode: res.statusCode,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw ClaimException(
        res.errorMessage ?? 'Network connection failed. Could not load claims.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw ClaimException(
      res.errorMessage ?? 'Failed to load claims (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<Claim?> getClaimDetail(String claimId) async {
    final res = await _apiClient.get('/claims/$claimId');
    if (res.isSuccess && res.data is Map) {
      final map = Map<String, dynamic>.from(res.data as Map);
      final target = map['claim'] is Map
          ? Map<String, dynamic>.from(map['claim'] as Map)
          : map;
      final parsed = Claim.fromJson(target);
      if (parsed.id.isEmpty && parsed.claimReference == 'Claim') {
        return null;
      }
      return parsed;
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      return null;
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw ClaimException(
        res.errorMessage ?? 'Network error while refreshing claim details.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw ClaimException(
      res.errorMessage ?? 'Failed to load claim details (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<Claim> submitClaim({
    String? productId,
    required String productName,
    String? productCode,
    String? serialNumber,
    String? invoiceNumber,
    required String description,
  }) async {
    final body = <String, dynamic>{
      if (productId != null && productId.trim().isNotEmpty)
        'product_id': productId.trim(),
      'product_name': productName.trim(),
      if (productCode != null && productCode.trim().isNotEmpty)
        'product_code': productCode.trim(),
      if (serialNumber != null && serialNumber.trim().isNotEmpty)
        'serial_number': serialNumber.trim(),
      if (invoiceNumber != null && invoiceNumber.trim().isNotEmpty)
        'invoice_number': invoiceNumber.trim(),
      'description': description.trim(),
    };

    final res = await _apiClient.post('/claims', body: body);

    if (res.isSuccess) {
      final map = res.data is Map
          ? Map<String, dynamic>.from(res.data as Map)
          : <String, dynamic>{};
      final claimMap = map['claim'] is Map
          ? Map<String, dynamic>.from(map['claim'] as Map)
          : map;
      return Claim.fromJson({
        ...body,
        ...claimMap,
      });
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      throw const ClaimException(
        'Claim submission endpoint (/api/v1/claims) is awaiting backend integration.',
        statusCode: 501,
        isIntegrationPending: true,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw ClaimException(
        res.errorMessage ?? 'Network connection failed while submitting claim.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw ClaimException(
      res.errorMessage ?? 'Unable to submit claim (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<ClaimAttachment> uploadAttachment({
    required String claimId,
    required PickedClaimAttachment attachment,
    void Function(double progress)? onProgress,
  }) async {
    final client = _httpClientFactory();
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/claims/$claimId/attachments');
      final totalBytes = attachment.bytes.length;
      int sentBytes = 0;

      // Wrap multipart bytes in a monitored stream for upload progress feedback
      final request = http.MultipartRequest('POST', uri);
      if (_apiClient.authToken != null && _apiClient.authToken!.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer ${_apiClient.authToken}';
      }
      request.fields['kind'] = attachment.kind.apiKey;
      request.fields['file_name'] = attachment.fileName;

      const chunkSize = 16384;
      Stream<List<int>> chunkStream() async* {
        for (int offset = 0; offset < totalBytes; offset += chunkSize) {
          final end = (offset + chunkSize > totalBytes)
              ? totalBytes
              : offset + chunkSize;
          final chunk = attachment.bytes.sublist(offset, end);
          sentBytes += chunk.length;
          if (totalBytes > 0) {
            onProgress?.call((sentBytes / totalBytes).clamp(0.0, 1.0));
          }
          yield chunk;
        }
      }

      request.files.add(
        http.MultipartFile(
          'file',
          chunkStream(),
          totalBytes,
          filename: attachment.fileName,
        ),
      );

      final streamedRes = await client
          .send(request)
          .timeout(const Duration(seconds: 30));
      final bodyText = await streamedRes.stream.bytesToString();

      if (streamedRes.statusCode >= 200 && streamedRes.statusCode < 300) {
        onProgress?.call(1.0);
        final decoded = bodyText.isNotEmpty ? jsonDecode(bodyText) : {};
        final data = decoded is Map && decoded['data'] is Map
            ? Map<String, dynamic>.from(decoded['data'] as Map)
            : (decoded is Map
                ? Map<String, dynamic>.from(decoded)
                : <String, dynamic>{});
        return ClaimAttachment.fromJson(
          data,
          fallbackKind: attachment.kind,
        );
      }

      if (streamedRes.statusCode == 404 || streamedRes.statusCode == 501) {
        throw const ClaimException(
          'Attachment upload endpoint (/api/v1/claims/:id/attachments) is awaiting backend integration.',
          statusCode: 501,
          isIntegrationPending: true,
        );
      }

      throw ClaimException(
        'Failed to upload ${attachment.fileName} (${streamedRes.statusCode}).',
        statusCode: streamedRes.statusCode,
      );
    } on TimeoutException {
      throw const ClaimException(
        'Attachment upload timed out. Please try again.',
        statusCode: 408,
        isNetworkError: true,
      );
    } on ClaimException {
      rethrow;
    } catch (e) {
      throw ClaimException(
        'Attachment upload failed: $e',
        statusCode: 0,
        isNetworkError: true,
      );
    } finally {
      client.close();
    }
  }

  Future<List<ClaimMessage>> getMessages(String claimId) async {
    final res = await _apiClient.get('/claims/$claimId/messages');
    if (res.isSuccess) {
      final List<dynamic> list;
      if (res.data is List) {
        list = res.data as List;
      } else if (res.data is Map) {
        final candidate =
            (res.data as Map)['messages'] ?? (res.data as Map)['data'];
        list = candidate is List ? candidate : const [];
      } else {
        list = const [];
      }
      return [
        for (int i = 0; i < list.length; i++)
          if (list[i] is Map)
            ClaimMessage.fromJson(
              Map<String, dynamic>.from(list[i] as Map),
              i,
            ),
      ];
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      throw const ClaimException(
        'Claim messages endpoint is awaiting backend integration.',
        statusCode: 501,
        isIntegrationPending: true,
      );
    }

    throw ClaimException(
      res.errorMessage ?? 'Unable to refresh claim messages (${res.statusCode}).',
      statusCode: res.statusCode,
      isNetworkError: res.statusCode == 0 || res.statusCode == 408,
    );
  }

  Future<ClaimMessage> sendMessage({
    required String claimId,
    required String body,
  }) async {
    final res = await _apiClient.post(
      '/claims/$claimId/messages',
      body: {'body': body.trim()},
    );

    if (res.isSuccess) {
      final map = res.data is Map
          ? Map<String, dynamic>.from(res.data as Map)
          : <String, dynamic>{};
      final msgMap = map['message'] is Map
          ? Map<String, dynamic>.from(map['message'] as Map)
          : map;
      return ClaimMessage.fromJson({
        'is_from_user': true,
        'body': body.trim(),
        ...msgMap,
      }, 0);
    }

    if (res.statusCode == 404 || res.statusCode == 501) {
      throw const ClaimException(
        'Claim messaging endpoint (/api/v1/claims/:id/messages) is awaiting backend integration.',
        statusCode: 501,
        isIntegrationPending: true,
      );
    }

    if (res.statusCode == 0 || res.statusCode == 408) {
      throw ClaimException(
        res.errorMessage ?? 'Network error while sending message.',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw ClaimException(
      res.errorMessage ?? 'Unable to send message (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  Future<String> resolveAttachmentDownloadUrl({
    required String claimId,
    required ClaimAttachment attachment,
  }) async {
    final rawUrl = (attachment.fileUrl ?? '').trim();
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    final res = await _apiClient.get('/claims/$claimId/attachments/${attachment.id}/download');
    if (res.isSuccess && res.data is Map) {
      final map = res.data as Map;
      final signed = (map['download_url'] ?? map['url'])?.toString().trim();
      if (signed != null && signed.isNotEmpty) {
        return ApiClient.resolveUrl(signed);
      }
    }
    throw ClaimException(
      res.errorMessage ?? 'Attachment download URL is currently unavailable.',
      statusCode: res.statusCode,
      isNetworkError: res.statusCode == 0 || res.statusCode == 408,
    );
  }

  ClaimsListResult _parseClaimsList(
    dynamic raw, {
    String? currentUserId,
  }) {
    List<dynamic> list = const [];
    ClaimConfig? config;

    if (raw is List) {
      list = raw;
    } else if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      final candidate = map['claims'] ?? map['items'] ?? map['data'];
      if (candidate is List) {
        list = candidate;
      }
      if (map['config'] is Map) {
        config = ClaimConfig.fromJson(
          Map<String, dynamic>.from(map['config'] as Map),
        );
      }
    }

    final normalizedUid = currentUserId?.trim();
    final claims = list
        .whereType<Map>()
        .map((m) => Claim.fromJson(Map<String, dynamic>.from(m)))
        .where((c) {
          if (normalizedUid != null &&
              normalizedUid.isNotEmpty &&
              c.ownerUserId != null &&
              c.ownerUserId!.trim().isNotEmpty) {
            return c.ownerUserId!.trim() == normalizedUid;
          }
          return true;
        })
        .toList();

    return ClaimsListResult(claims: claims, config: config);
  }
}
