part of 'flows_cubit.dart';

sealed class FlowsState {
  const FlowsState();
}

final class FlowsInitial extends FlowsState {
  const FlowsInitial();
}

final class FlowsLoading extends FlowsState {
  const FlowsLoading();
}

final class FlowsLoaded extends FlowsState {
  final List<FlowMetadata> catalogFlows;
  final List<FlowMetadata> visibleFlows;
  final String query;
  final int page;
  final int totalPages;
  final bool hasMore;
  final bool isLoadingMore;
  final String? loadMoreError;
  final int catalogPage;
  final int catalogTotalPages;
  final bool catalogHasMore;
  final Set<String> notificationUpdatingFlowIds;
  final String? notificationPreferenceErrorMessage;
  final int notificationPreferenceErrorVersion;

  const FlowsLoaded({
    required this.catalogFlows,
    required this.visibleFlows,
    required this.query,
    required this.page,
    required this.totalPages,
    required this.hasMore,
    required this.isLoadingMore,
    required this.loadMoreError,
    required this.catalogPage,
    required this.catalogTotalPages,
    required this.catalogHasMore,
    required this.notificationUpdatingFlowIds,
    this.notificationPreferenceErrorMessage,
    this.notificationPreferenceErrorVersion = 0,
  });

  // Backward compatibility with existing consumers.
  List<FlowMetadata> get flows => catalogFlows;
  List<FlowMetadata> get filteredFlows => visibleFlows;

  FlowsLoaded copyWith({
    List<FlowMetadata>? catalogFlows,
    List<FlowMetadata>? visibleFlows,
    String? query,
    int? page,
    int? totalPages,
    bool? hasMore,
    bool? isLoadingMore,
    Object? loadMoreError = _noChange,
    int? catalogPage,
    int? catalogTotalPages,
    bool? catalogHasMore,
    Set<String>? notificationUpdatingFlowIds,
    Object? notificationPreferenceErrorMessage = _noChange,
    int? notificationPreferenceErrorVersion,
  }) {
    return FlowsLoaded(
      catalogFlows: catalogFlows ?? this.catalogFlows,
      visibleFlows: visibleFlows ?? this.visibleFlows,
      query: query ?? this.query,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreError: identical(loadMoreError, _noChange)
          ? this.loadMoreError
          : loadMoreError as String?,
      catalogPage: catalogPage ?? this.catalogPage,
      catalogTotalPages: catalogTotalPages ?? this.catalogTotalPages,
      catalogHasMore: catalogHasMore ?? this.catalogHasMore,
      notificationUpdatingFlowIds:
          notificationUpdatingFlowIds ?? this.notificationUpdatingFlowIds,
      notificationPreferenceErrorMessage:
          identical(notificationPreferenceErrorMessage, _noChange)
          ? this.notificationPreferenceErrorMessage
          : notificationPreferenceErrorMessage as String?,
      notificationPreferenceErrorVersion:
          notificationPreferenceErrorVersion ??
          this.notificationPreferenceErrorVersion,
    );
  }
}

const Object _noChange = Object();

final class FlowsError extends FlowsState {
  final String message;

  const FlowsError(this.message);
}
