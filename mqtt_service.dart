import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

class MqttService {
  static Future<void> publishOnce({
    required String topic,
    required String message,
  }) async {
    final client = MqttServerClient(
      'broker.hivemq.com',
      'trolley_publish_${DateTime.now().millisecondsSinceEpoch}',
    );
    client.port = 1883;
    client.logging(on: false);

    final connMessage = MqttConnectMessage()
        .withClientIdentifier(
          'trolley_publish_${DateTime.now().millisecondsSinceEpoch}',
        )
        .startClean();
    client.connectionMessage = connMessage;

    try {
      await client.connect();
      final builder = MqttClientPayloadBuilder();
      builder.addString(message);
      client.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!);
      await Future.delayed(const Duration(milliseconds: 300));
      client.disconnect();
    } catch (e) {
      print('MQTT publishOnce failed: $e');
    }
  }
}
