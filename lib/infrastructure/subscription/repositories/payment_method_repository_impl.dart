import 'package:dio/dio.dart';
import '../../../domain/subscription/entities/payment_method.dart';
import '../../../domain/subscription/repositories/payment_method_repository.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/network/api_error_mapper.dart';
import '../dtos/response/payment_method_response_dto.dart';
import '../mappers/payment_method_mapper.dart';

/// Implementation of PaymentMethodRepository using Dio HTTP client
class PaymentMethodRepositoryImpl implements PaymentMethodRepository {
  final Dio dio;

  PaymentMethodRepositoryImpl({required this.dio});

  @override
  Future<List<PaymentMethod>> getPaymentMethods() async {
    try {
      final response = await dio.get(ApiEndpoints.paymentMethods);
      final listDto = PaymentMethodListDto.fromJson(response.data);

      // Extract default payment method ID from customer if available
      // Note: This may need adjustment based on actual API response structure
      String? defaultPaymentMethodId;
      // TODO: Get default payment method ID from user/customer endpoint

      return PaymentMethodMapper.toDomainList(
        listDto.methods,
        defaultPaymentMethodId: defaultPaymentMethodId,
      );
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }

  @override
  Future<String> createSetupIntent() async {
    try {
      final response = await dio.post(ApiEndpoints.setupIntent);
      final dto = SetupIntentDto.fromJson(response.data);
      return dto.clientSecret;
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }

  @override
  Future<void> removePaymentMethod(String paymentMethodId) async {
    try {
      await dio.delete(ApiEndpoints.removePaymentMethod(paymentMethodId));
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }

  @override
  Future<void> setDefaultPaymentMethod(String paymentMethodId) async {
    try {
      await dio.put(ApiEndpoints.setDefaultPaymentMethod(paymentMethodId));
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }
}
