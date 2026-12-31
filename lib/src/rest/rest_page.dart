import 'rest_link_header.dart';
import 'rest_response.dart';

/// A transport-neutral page contract for cursor or count-based REST APIs.
class RestPage<T> {
  const RestPage({
    required this.items,
    this.nextCursor,
    this.previousCursor,
    this.hasMore = false,
    this.totalCount,
    this.firstLink,
    this.previousLink,
    this.nextLink,
    this.lastLink,
  });

  final List<T> items;
  final String? nextCursor;
  final String? previousCursor;
  final bool hasMore;
  final int? totalCount;
  final Uri? firstLink;
  final Uri? previousLink;
  final Uri? nextLink;
  final Uri? lastLink;

  /// Creates a page from already decoded items and RFC 8288 response links.
  factory RestPage.fromResponse(
    RestResponse<Object?> response, {
    required T Function(Object? value) decodeItem,
  }) {
    final Object? rawBody = response.body;
    if (rawBody is! Map<String, dynamic>) {
      throw FormatException('REST page response body must be a JSON object.');
    }
    final RestLinkHeader links = RestLinkHeader.fromHeaders(response.headers);
    final RestPage<T> bodyPage = RestPage<T>.fromJson(rawBody, decodeItem);
    return RestPage<T>(
      items: bodyPage.items,
      nextCursor: bodyPage.nextCursor,
      previousCursor: bodyPage.previousCursor,
      hasMore: links.next != null,
      totalCount: bodyPage.totalCount,
      firstLink: links.first,
      previousLink: links.previous,
      nextLink: links.next,
      lastLink: links.last,
    );
  }

  factory RestPage.fromJson(
    Map<String, dynamic> json,
    T Function(Object? value) decodeItem,
  ) {
    final Object? rawItems = json['items'];
    if (rawItems is! List<Object?>) {
      throw FormatException('RestPage.items must be a JSON array.');
    }
    return RestPage<T>(
      items: rawItems.map(decodeItem).toList(),
      nextCursor: json['nextCursor'] as String?,
      previousCursor: json['previousCursor'] as String?,
      hasMore: json['hasMore'] as bool? ?? false,
      totalCount: (json['totalCount'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson(Object? Function(T value) encodeItem) {
    return <String, dynamic>{
      'items': items.map(encodeItem).toList(),
      'nextCursor': nextCursor,
      'previousCursor': previousCursor,
      'hasMore': hasMore,
      'totalCount': totalCount,
    };
  }
}
