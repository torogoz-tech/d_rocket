import 'package:d_rocket/d_rocket.dart';

class CancelAwareHttpClient implements HttpClient {
  CancelAwareHttpClient({required this.onExecute});

  final Future<RestResponse<dynamic>> Function(
    RestRequest request,
    CancelToken? cancelToken,
  ) onExecute;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) =>
      onExecute(request, cancelToken);

  @override
  Future<void> close() async {}
}
