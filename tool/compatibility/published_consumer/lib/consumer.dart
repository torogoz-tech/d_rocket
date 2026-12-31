import 'package:d_rocket/d_rocket.dart';

part 'consumer.d_rocket_serializer.g.dart';
part 'consumer.d_rocket_rest_client.g.dart';

@Serializable(copyWith: true, equality: true)
class PublishedConsumerModel {
  const PublishedConsumerModel({required this.name});

  final String name;
}

@RestClient(baseUrl: 'https://example.invalid')
abstract class PublishedConsumerApi {
  @HttpGet('/health')
  Future<PublishedConsumerModel> health();
}
