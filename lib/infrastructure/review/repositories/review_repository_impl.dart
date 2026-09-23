import 'package:dio/dio.dart';
import '../../../domain/review/entities/review.dart';
import '../../../domain/review/repositories/review_repository.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/network/api_error_mapper.dart';
import '../dtos/request/submit_review_request_dto.dart';
import '../dtos/response/review_response_dto.dart';
import '../mappers/review_mapper.dart';

/// Implementation of ReviewRepository using Dio HTTP client
class ReviewRepositoryImpl implements ReviewRepository {
  final Dio dio;

  ReviewRepositoryImpl({required this.dio});

  @override
  Future<ReviewListResult> getGymReviews({
    required String gymId,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await dio.get(
        ApiEndpoints.gymReviews(gymId),
        queryParameters: {'page': page, 'pageSize': pageSize},
      );
      final dto = GymReviewsResponseDto.fromJson(response.data);
      return ReviewMapper.toReviewListResult(dto);
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }

  @override
  Future<Review?> getUserReviewForGym(String gymId) async {
    try {
      final response = await dio.get(ApiEndpoints.myGymReview(gymId));

      // If no review exists, API returns null
      if (response.data == null) {
        return null;
      }

      final dto = ReviewResponseDto.fromJson(response.data);
      return ReviewMapper.toDomain(dto);
    } on DioException catch (e) {
      final failure = ApiErrorMapper.toFailure(e);
      // Only the documented review sentinel represents an absent review.
      if (failure.statusCode == 404 && failure.code == 'REVIEW_NOT_FOUND') {
        return null;
      }
      throw failure;
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }

  @override
  Future<Review> submitReview(SubmitReviewRequest request) async {
    try {
      final requestDto = SubmitReviewRequestDto(
        rating: request.rating,
        comment: request.comment,
      );

      await dio.post(
        ApiEndpoints.gymReviews(request.gymId),
        data: requestDto.toJson(),
      );

      // After submitting, get the user's review
      final reviewResponse = await dio.get(
        ApiEndpoints.myGymReview(request.gymId),
      );
      final dto = ReviewResponseDto.fromJson(reviewResponse.data);
      return ReviewMapper.toDomain(dto);
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }

  @override
  Future<void> deleteReview(String gymId) async {
    try {
      await dio.delete(ApiEndpoints.gymReviews(gymId));
    } on DioException catch (e) {
      throw ApiErrorMapper.toFailure(e);
    } catch (e) {
      throw ApiErrorMapper.toFailure(e);
    }
  }

  @override
  Future<bool> checkEligibility(String gymId) async {
    // Eligibility is determined on the backend
    // This will be checked when user tries to submit a review
    // For now, we'll return true and let the backend handle it
    // In a future enhancement, we could call a dedicated eligibility endpoint
    return true;
  }
}
