/// Barrel de la capa 2 (REST with steroids) de `d_rocket`.
library;

export 'annotations/annotations.dart';
export 'client/http_client.dart';
export 'client/http_package_client.dart';
export 'client/diagnostic_http_client.dart';
export 'client/rest_client.dart';
export 'client/rest_client_config.dart';
export 'clients/cached_http_client.dart';
export 'clients/compressed_http_client.dart';
export 'clients/etag_cache_http_client.dart';
export 'clients/gzip_http_client.dart';
export 'clients/hmac_http_client.dart';
export 'clients/hmac_signed_http_client.dart';
export 'clients/oauth2_http_client.dart';
export 'decoder.dart';
export 'error.dart';
export 'interceptor.dart';
export 'request_codec.dart';
export 'rest_request.dart';
export 'rest_response.dart';
export 'rest_problem_details.dart';
export 'rest_query_cache.dart';
export 'rest_query_cache_options.dart';
export 'rest_page.dart';
export 'rest_transfer_progress.dart';
export 'rest_multipart_body.dart';
export 'rest_multipart_part.dart';
export 'rest_multipart_exception.dart';
export 'rest_multipart_response.dart';
export 'rest_multipart_response_part.dart';
export 'rest_retry_after.dart';
export 'rest_streaming_body.dart';
export 'retry_request_context.dart';
export 'clients/gzip_codec_io.dart'
    if (dart.library.html) 'clients/gzip_codec_stub.dart'
    show gzipEncode, gzipDecode, isAvailable;
