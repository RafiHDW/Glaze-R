import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/cloud_sync/sync_config.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('an empty cloud configuration leaves both providers disabled', () async {
    final messenger = binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      expect(const StringCodec().decodeMessage(message), '.env');
      return ByteData(0);
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));

    await SyncConfig.load();
    expect(dotenv.isInitialized, isTrue);
    expect(SyncConfig.hasAnySyncProviderConfigured(), isFalse);
  });
}
