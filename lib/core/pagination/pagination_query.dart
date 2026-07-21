class PaginationQuery {
  final int page;
  final int limit;
  final String? search;

  const PaginationQuery({required this.page, required this.limit, this.search});

  String get normalizedSearch => (search ?? '').trim();

  Map<String, dynamic> toQueryParameters() {
    final params = <String, dynamic>{'page': page, 'limit': limit};
    if (normalizedSearch.isNotEmpty) {
      params['search'] = normalizedSearch;
    }
    return params;
  }

  PaginationQuery copyWith({int? page, int? limit, String? search}) {
    return PaginationQuery(
      page: page ?? this.page,
      limit: limit ?? this.limit,
      search: search ?? this.search,
    );
  }
}
