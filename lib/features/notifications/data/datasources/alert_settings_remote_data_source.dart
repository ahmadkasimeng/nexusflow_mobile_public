import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/notifications/data/models/alert_policy_model.dart';
import 'package:nexusflow_mobile/features/notifications/data/models/alert_rule_model.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule_draft.dart';

abstract interface class AlertSettingsRemoteDataSource {
  Future<List<AlertPolicyModel>> getPolicies({String? moduleId});

  Future<List<AlertPolicyModel>> upsertPolicies({
    required List<AlertPolicy> policies,
  });

  Future<void> deletePolicy({required String policyId});

  Future<List<AlertRuleModel>> getRules({
    required String flowId,
    String? nodeId,
  });

  Future<AlertRuleModel> createRule({
    required String flowId,
    required AlertRuleDraft draft,
  });

  Future<AlertRuleModel> updateRule({
    required String flowId,
    required String ruleId,
    required AlertRuleDraft draft,
  });

  Future<void> deleteRule({required String flowId, required String ruleId});
}

class AlertSettingsRemoteDataSourceImpl
    implements AlertSettingsRemoteDataSource {
  const AlertSettingsRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<AlertPolicyModel>> getPolicies({String? moduleId}) async {
    try {
      final response = await _dio.get(
        '/v1/alert-policies',
        queryParameters: {
          if (moduleId != null && moduleId.trim().isNotEmpty)
            'moduleId': moduleId.trim(),
        },
      );
      return _parseItems(response.data, AlertPolicyModel.fromJson);
    } on DioException catch (error, stackTrace) {
      AppLogger.e(
        'Failed to fetch alert policies; '
        'status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw _serverExceptionFromDio(
        error,
        fallback: 'Failed to fetch alert policies',
      );
    }
  }

  @override
  Future<List<AlertPolicyModel>> upsertPolicies({
    required List<AlertPolicy> policies,
  }) async {
    try {
      final response = await _dio.put(
        '/v1/alert-policies',
        data: {
          'policies': policies
              .map(AlertPolicyModel.requestBodyFromPolicy)
              .toList(growable: false),
        },
      );
      return _parseItems(response.data, AlertPolicyModel.fromJson);
    } on DioException catch (error, stackTrace) {
      AppLogger.e(
        'Failed to upsert alert policies; '
        'status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw _serverExceptionFromDio(
        error,
        fallback: 'Failed to save alert policies',
      );
    }
  }

  @override
  Future<void> deletePolicy({required String policyId}) async {
    try {
      await _dio.delete('/v1/alert-policies/$policyId');
    } on DioException catch (error, stackTrace) {
      AppLogger.e(
        'Failed to delete alert policy; '
        'status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw _serverExceptionFromDio(
        error,
        fallback: 'Failed to delete alert policy',
      );
    }
  }

  @override
  Future<List<AlertRuleModel>> getRules({
    required String flowId,
    String? nodeId,
  }) async {
    try {
      final response = await _dio.get(
        '/v1/flows/$flowId/alert-rules',
        queryParameters: {
          if (nodeId != null && nodeId.trim().isNotEmpty)
            'nodeId': nodeId.trim(),
        },
      );
      return _parseItems(response.data, AlertRuleModel.fromJson);
    } on DioException catch (error, stackTrace) {
      AppLogger.e(
        'Failed to fetch alert rules; '
        'status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw _serverExceptionFromDio(
        error,
        fallback: 'Failed to fetch alert rules',
      );
    }
  }

  @override
  Future<AlertRuleModel> createRule({
    required String flowId,
    required AlertRuleDraft draft,
  }) async {
    try {
      final response = await _dio.post(
        '/v1/flows/$flowId/alert-rules',
        data: AlertRuleModel.requestBodyFromDraft(draft),
      );
      return AlertRuleModel.fromJson(_asStringMap(response.data));
    } on DioException catch (error, stackTrace) {
      AppLogger.e(
        'Failed to create alert rule; '
        'status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw _serverExceptionFromDio(
        error,
        fallback: 'Failed to create alert rule',
      );
    }
  }

  @override
  Future<AlertRuleModel> updateRule({
    required String flowId,
    required String ruleId,
    required AlertRuleDraft draft,
  }) async {
    try {
      final response = await _dio.patch(
        '/v1/flows/$flowId/alert-rules/$ruleId',
        data: AlertRuleModel.requestBodyFromDraft(draft),
      );
      return AlertRuleModel.fromJson(_asStringMap(response.data));
    } on DioException catch (error, stackTrace) {
      AppLogger.e(
        'Failed to update alert rule; '
        'status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw _serverExceptionFromDio(
        error,
        fallback: 'Failed to update alert rule',
      );
    }
  }

  @override
  Future<void> deleteRule({
    required String flowId,
    required String ruleId,
  }) async {
    try {
      await _dio.delete('/v1/flows/$flowId/alert-rules/$ruleId');
    } on DioException catch (error, stackTrace) {
      AppLogger.e(
        'Failed to delete alert rule; '
        'status=${error.response?.statusCode}',
        stackTrace: stackTrace,
      );
      throw _serverExceptionFromDio(
        error,
        fallback: 'Failed to delete alert rule',
      );
    }
  }

  List<T> _parseItems<T>(
    dynamic data,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    final map = _asStringMap(data);
    final rawItems = map['items'] is List ? map['items'] as List : const [];
    return rawItems
        .map(_asStringMap)
        .where((value) => value.isNotEmpty)
        .map(fromJson)
        .toList(growable: false);
  }

  ServerException _serverExceptionFromDio(
    DioException error, {
    required String fallback,
  }) {
    return ServerException(
      _extractMessage(
        error.response?.data,
        fallback: error.message ?? fallback,
      ),
      statusCode: error.response?.statusCode,
    );
  }

  String _extractMessage(dynamic data, {required String fallback}) {
    final map = _asStringMap(data);
    for (final key in const ['message', 'error']) {
      final value = map[key];
      if (value is List && value.isNotEmpty) {
        return value.map((item) => item.toString()).join('\n');
      }
      final text = value?.toString().trim();
      if (text != null && text.isNotEmpty) return text;
    }

    if (data is String && data.trim().isNotEmpty) return data;
    return fallback;
  }

  Map<String, dynamic> _asStringMap(Object? value) {
    if (value is Map<String, dynamic>) return Map<String, dynamic>.from(value);
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }
}
