import 'package:dio/dio.dart';
import '../../../domain/access/entities/qr_code.dart';
import '../../../domain/access/repositories/access_repository.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/network/api_error_mapper.dart';
import '../dtos/request/generate_qr_request_dto.dart';
import '../dtos/response/qr_code_response_dto.dart';
import '../dtos/response/access_log_response_dto.dart';
import '../mappers/qr_code_mapper.dart';
import '../mappers/access_log_mapper.dart';

/// Implementation of AccessRepository using Dio HTTP client
class AccessRepositoryImpl implements AccessRepository {
  final Dio dio;

  AccessRepositoryImpl({required this.dio});

  @override
  Future<QRCode> generateQRCode(GenerateQRRequest request) async {
    try {
      final requestDto = GenerateQRRequestDto(
        gymId: request.gymId,
        deviceFingerprint: request.deviceFingerprint,
      );

      final response = await dio.post(
        ApiEndpoints.generateQR,
        data: requestDto.toJson(),
      );

      final dto = QRCodeResponseDto.fromJson(response.data);
      return QRCodeMapper.toDomain(dto, subscriptionId: request.subscriptionId);
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }

  @override
  Future<AccessLogsResult> getAccessLogs({
    required String gymId,
    String? subscriptionId,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await dio.get(
        ApiEndpoints.accessLogs,
        queryParameters: {'gymId': gymId, 'page': page, 'limit': limit},
      );

      final dto = AccessLogListResponseDto.fromJson(response.data);
      var result = AccessLogMapper.toAccessLogsResult(dto);

      // Filter by subscriptionId client-side if provided
      if (subscriptionId != null) {
        final filteredLogs = result.logs
            .where((log) => log.subscriptionId == subscriptionId)
            .toList();
        result = AccessLogsResult(
          logs: filteredLogs,
          totalCount: filteredLogs.length,
          page: page,
          limit: limit,
        );
      }

      return result;
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }

  @override
  Future<AccessLogsResult> getAllAccessLogs({
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await dio.get(
        ApiEndpoints.accessLogs,
        queryParameters: {'page': page, 'limit': limit},
      );

      final dto = AccessLogListResponseDto.fromJson(response.data);
      return AccessLogMapper.toAccessLogsResult(dto);
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }
}
