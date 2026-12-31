import '../rest/rest_query_cache.dart';
import 'resource_stream_controller.dart';

/// Projects one reactive REST query-cache entry into the state contract.
class RestQueryResourceController<T> extends ResourceStreamController<T> {
  RestQueryResourceController({
    required RestQueryCache cache,
    required String key,
    required Iterable<String> tags,
    required Future<T> Function() loader,
    Duration? staleTime,
    Duration? cacheTime,
    super.initialValue,
    super.hasInitialValue = false,
    super.diagnostics,
  }) : super(
          source: (_) => cache.watch<T>(
            key: key,
            tags: tags,
            loader: loader,
            staleTime: staleTime,
            cacheTime: cacheTime,
          ),
        );
}
