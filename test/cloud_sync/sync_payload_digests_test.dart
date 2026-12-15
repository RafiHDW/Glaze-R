import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/cloud_sync/services/sync_payload_digests.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a fingerprint is recalled only for the manifest hash it was '
      'recorded with', () async {
    final prefs = await SharedPreferences.getInstance();
    final d = SyncPayloadDigests.of({'items': <Object>[]});
    await SyncPayloadDigests.update(
      prefs,
      records: {'lorebooks:lorebooks': (hash: 'a' * 64, digest: d)},
    );
    expect(
      SyncPayloadDigests.recall(prefs, 'lorebooks:lorebooks', 'a' * 64),
      d,
    );
    expect(
      SyncPayloadDigests.recall(prefs, 'lorebooks:lorebooks', 'b' * 64),
      isNull,
    );
    expect(SyncPayloadDigests.recall(prefs, 'character:X', 'a' * 64), isNull);
  });

  test('the same payload read back gives the same fingerprint', () {
    final uploaded = {
      '__singleton': true,
      'items': [
        {'id': 'L1', 'n': 1, 'f': 1.5, 'u': 'é\n"'},
      ],
    };
    expect(
      SyncPayloadDigests.of(uploaded),
      SyncPayloadDigests.of({
        '__singleton': true,
        'items': [
          {'id': 'L1', 'n': 1, 'f': 1.5, 'u': 'é\n"'},
        ],
      }),
    );
    expect(
      SyncPayloadDigests.of(uploaded),
      isNot(
        SyncPayloadDigests.of({
          '__singleton': true,
          'items': [
            {'id': 'L2'},
          ],
        }),
      ),
    );
  });

  test('forget and retain drop records', () async {
    final prefs = await SharedPreferences.getInstance();
    await SyncPayloadDigests.update(
      prefs,
      records: {
        'a:a': (hash: 'h1', digest: 'd1'),
        'b:b': (hash: 'h2', digest: 'd2'),
        'c:c': (hash: 'h3', digest: 'd3'),
      },
    );
    await SyncPayloadDigests.update(prefs, forget: ['a:a'], retain: {'b:b'});
    expect(SyncPayloadDigests.recall(prefs, 'a:a', 'h1'), isNull);
    expect(SyncPayloadDigests.recall(prefs, 'b:b', 'h2'), 'd2');
    expect(SyncPayloadDigests.recall(prefs, 'c:c', 'h3'), isNull);
  });

  test('a damaged record store reads as empty', () async {
    SharedPreferences.setMockInitialValues({
      SyncPayloadDigests.prefsKey: '{not json',
    });
    final prefs = await SharedPreferences.getInstance();
    expect(SyncPayloadDigests.recall(prefs, 'a:a', 'h1'), isNull);
    await SyncPayloadDigests.update(
      prefs,
      records: {'a:a': (hash: 'h1', digest: 'd1')},
    );
    expect(SyncPayloadDigests.recall(prefs, 'a:a', 'h1'), 'd1');
  });
}
