import 'package:dio/dio.dart';
import '../../../domain/subscription/entities/plan.dart';
import '../../../domain/subscription/repositories/plan_repository.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/network/api_error_mapper.dart';
import '../dtos/response/plan_response_dto.dart';
import '../mappers/plan_mapper.dart';

/// Implementation of PlanRepository using Dio HTTP client
class PlanRepositoryImpl implements PlanRepository {
  final Dio dio;

  PlanRepositoryImpl({required this.dio});

  @override
  Future<List<Plan>> getPlansForGym(String gymId) async {
    try {
      final response = await dio.get(ApiEndpoints.gymPlans(gymId));
      final listDto = PlanListResponseDto.fromJson(response.data);
      return PlanMapper.toDomainList(listDto.plans);
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }

  @override
  Future<Plan> getPlanById(String gymId, String planId) async {
    try {
      final response = await dio.get(ApiEndpoints.gymPlans(gymId));
      final listDto = PlanListResponseDto.fromJson(response.data);

      final planDto = listDto.plans.firstWhere(
        (plan) => plan.id == planId,
        orElse: () => throw Exception('Plan not found'),
      );

      return PlanMapper.toDomain(planDto);
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }
}
