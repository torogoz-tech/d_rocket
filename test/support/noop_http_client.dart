import 'package:d_rocket/d_rocket.dart';

class NoopHttpClient implements HttpClient {
  NoopHttpClient({this.onExecute});

  final Future<RestResponse<dynamic>> Function(RestRequest request)? onExecute;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async {
    if (onExecute == null) throw StateError('not used');
    return onExecute!(request);
  }

  @override
  Future<void> close() async {}
}
