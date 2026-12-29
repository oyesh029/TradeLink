/// Shared pagination request/response types for Firestore, Supabase,
/// SQLite, and REST API endpoints.
class PageRequest {
  const PageRequest({
    this.pageSize = 25,
    this.offset = 0,
    this.cursor,
  })  : assert(pageSize > 0 && pageSize <= 200),
        assert(offset >= 0);

  final int pageSize;
  final int offset;
  final Object? cursor;

  PageRequest next({Object? nextCursor}) => PageRequest(
        pageSize: pageSize,
        offset: offset + pageSize,
        cursor: nextCursor,
      );

  Map<String, String> toQueryParams() => {
        'limit': '$pageSize',
        'offset': '$offset',
        if (cursor != null) 'cursor': '$cursor',
      };
}

class PageResult<T> {
  const PageResult({
    required this.items,
    required this.hasMore,
    this.nextCursor,
    this.totalCount,
    this.offset = 0,
    this.pageSize = 25,
  });

  final List<T> items;
  final bool hasMore;
  final Object? nextCursor;
  final int? totalCount;
  final int offset;
  final int pageSize;

  /// Slices an in-memory list into a [PageResult] using offset pagination.
  factory PageResult.fromList(List<T> all, PageRequest request) {
    if (request.offset >= all.length) {
      return PageResult<T>(
        items: const [],
        hasMore: false,
        totalCount: all.length,
        offset: request.offset,
        pageSize: request.pageSize,
      );
    }
    final end = (request.offset + request.pageSize).clamp(0, all.length);
    final slice = all.sublist(request.offset, end);
    return PageResult<T>(
      items: List.unmodifiable(slice),
      hasMore: end < all.length,
      nextCursor: end < all.length ? '$end' : null,
      totalCount: all.length,
      offset: request.offset,
      pageSize: request.pageSize,
    );
  }
}
