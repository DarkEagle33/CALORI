import 'dart:async';

import '../../../core/network/api_exceptions.dart';
import '../../../core/network/calori_api_client.dart';
import '../../../core/network/dto/analytics_dto.dart';
import 'analytics_models.dart';
import 'analytics_repository.dart';

/// Production implementation of [AnalyticsRepository] communicating with the
/// CALORI FastAPI backend via [CaloriApiClient].
///
/// Features supported:
/// - Authoritative energy expenditure estimates (`GET /api/v1/analytics/energy`)
/// - Weight measurement logs and trends (`GET /api/v1/analytics/weight`)
/// - Body weight logging (`POST /api/v1/profile/measurements`)
/// - Calorie recommendations lifecycle (`GET /api/v1/analytics/recommendations`)
/// - Target approval / rejection decisions (`POST /api/v1/analytics/recommendations/{id}/accept|dismiss`)
/// - Confirmed calorie target retrieval (`GET /api/v1/profile/goals`)
///
/// Security & Backend Authority:
/// - Passes bearer authentication automatically via [CaloriApiClient].
/// - The backend is the single authoritative source of truth for energy calculations.
/// - Never silently falls back to local/mock calculations in production.
class RemoteAnalyticsRepository implements AnalyticsRepository {
  RemoteAnalyticsRepository(this._client);

  final CaloriApiClient _client;

  @override
  Future<EnergyEstimateDto?> getEnergyEstimate({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final queryParams = <String, String>{};
    if (startDate != null) {
      queryParams['start_date'] =
          startDate.toIso8601String().split('T').first;
    }
    if (endDate != null) {
      queryParams['end_date'] = endDate.toIso8601String().split('T').first;
    }

    try {
      final response = await _client.get(
        '/api/v1/analytics/energy',
        queryParameters: queryParams.isNotEmpty ? queryParams : null,
      );

      if (response is Map<String, dynamic>) {
        return EnergyEstimateDto.fromJson(response);
      }
      return null;
    } catch (e) {
      if (e is CaloriNotFoundException) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<List<WeightMeasurement>> getWeightMeasurements() async {
    try {
      final response = await _client.get('/api/v1/analytics/weight');
      if (response is Map<String, dynamic> && response['measurements'] is List) {
        final list = response['measurements'] as List;
        return list
            .whereType<Map<String, dynamic>>()
            .map((item) => WeightMeasurementDto.fromJson(item).toDomain())
            .toList(growable: false);
      }
      return const <WeightMeasurement>[];
    } catch (e) {
      if (e is CaloriNotFoundException) {
        return const <WeightMeasurement>[];
      }
      rethrow;
    }
  }

  @override
  Future<WeightMeasurement?> addWeightMeasurement({
    required String dateKey,
    required double weightKg,
    String? notes,
  }) async {
    final payload = <String, dynamic>{
      'weight_kg': weightKg,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    };

    final response = await _client.post(
      '/api/v1/profile/measurements',
      body: payload,
    );

    if (response is Map<String, dynamic>) {
      final id = (response['id'] as String?) ?? 'wm_${DateTime.now().millisecondsSinceEpoch}';
      final measuredAtStr = response['measured_at'] as String?;
      final measuredAt = measuredAtStr != null
          ? DateTime.tryParse(measuredAtStr) ?? DateTime.now()
          : DateTime.now();
      return WeightMeasurement(
        id: id,
        dateKey: dateKey,
        measuredAt: measuredAt,
        weightKg: weightKg,
        notes: notes,
      );
    }
    return null;
  }

  @override
  Future<WeightMeasurement?> updateWeightMeasurement({
    required String id,
    required String dateKey,
    required double weightKg,
    String? notes,
  }) async {
    // Re-record measurement to maintain chronological weight log
    return addWeightMeasurement(
      dateKey: dateKey,
      weightKg: weightKg,
      notes: notes,
    );
  }

  @override
  Future<void> deleteWeightMeasurement(String id) async {
    // Measurements are immutable history or managed via profile
  }

  @override
  Future<Set<String>> getRejectedSignatures() async {
    try {
      final response = await _client.get(
        '/api/v1/analytics/recommendations',
        queryParameters: {'status_filter': 'dismissed'},
      );

      final signatures = <String>{};
      if (response is List) {
        for (final item in response) {
          if (item is Map<String, dynamic>) {
            final sig = item['recommendation_signature'] as String?;
            if (sig != null && sig.isNotEmpty) {
              signatures.add(sig);
            }
          }
        }
      }
      return signatures;
    } catch (e) {
      if (e is CaloriNotFoundException) {
        return const <String>{};
      }
      rethrow;
    }
  }

  @override
  Future<CalorieTargetRecommendation?> getLatestDecidedRecommendation() async {
    final history = await getRecommendationHistory();
    if (history.isEmpty) {
      return null;
    }
    final decided = history
        .where((r) =>
            r.status == RecommendationStatus.approvedByUser ||
            r.status == RecommendationStatus.rejectedByUser)
        .toList(growable: false);
    if (decided.isEmpty) {
      return null;
    }
    return decided.first;
  }

  @override
  Future<List<CalorieTargetRecommendation>> getRecommendationHistory() async {
    try {
      final response = await _client.get('/api/v1/analytics/recommendations');
      if (response is List) {
        return response
            .whereType<Map<String, dynamic>>()
            .map((item) =>
                CalorieTargetRecommendationDto.fromJson(item).toDomain())
            .toList(growable: false);
      }
      return const <CalorieTargetRecommendation>[];
    } catch (e) {
      if (e is CaloriNotFoundException) {
        return const <CalorieTargetRecommendation>[];
      }
      rethrow;
    }
  }

  @override
  Future<double?> getConfirmedCalorieTargetKcal() async {
    try {
      final response = await _client.get('/api/v1/profile/goals');
      if (response is Map<String, dynamic>) {
        final target = response['daily_calorie_target_kcal'];
        if (target is num) {
          return target.toDouble();
        }
      }
    } catch (_) {
      // Return null when goals cannot be fetched or target is unconfirmed
    }
    return null;
  }

  @override
  Future<CalorieTargetRecommendation> approveRecommendation(
    CalorieTargetRecommendation recommendation,
  ) async {
    final response = await _client.post(
      '/api/v1/analytics/recommendations/${recommendation.id}/accept',
    );
    if (response is Map<String, dynamic> &&
        response['recommendation'] is Map<String, dynamic>) {
      return CalorieTargetRecommendationDto.fromJson(
        response['recommendation'] as Map<String, dynamic>,
      ).toDomain();
    }
    return recommendation.copyWith(
      status: RecommendationStatus.approvedByUser,
      decidedAt: DateTime.now(),
    );
  }

  @override
  Future<CalorieTargetRecommendation> rejectRecommendation(
    CalorieTargetRecommendation recommendation,
  ) async {
    final response = await _client.post(
      '/api/v1/analytics/recommendations/${recommendation.id}/dismiss',
    );
    if (response is Map<String, dynamic> &&
        response['recommendation'] is Map<String, dynamic>) {
      return CalorieTargetRecommendationDto.fromJson(
        response['recommendation'] as Map<String, dynamic>,
      ).toDomain();
    }
    return recommendation.copyWith(
      status: RecommendationStatus.rejectedByUser,
      decidedAt: DateTime.now(),
    );
  }

  @override
  Future<bool> toggleDevelopmentDatasetMode() async => false;

  @override
  bool get isSufficientDatasetMode => true;
}
