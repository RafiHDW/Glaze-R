import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/cloud_sync/services/sync_publication.dart';
import 'package:glaze_flutter/features/cloud_sync/sync_models.dart';

SyncManifestEntry e(String id, String hash, {bool deleted = false}) =>
    SyncManifestEntry(
      type: 'character',
      id: id,
      path: cloudPath('character', id),
      updatedAt: 1,
      hash: hash,
      deleted: deleted,
    );

SyncManifest listed(Map<String, SyncManifestEntry> entries) =>
    SyncManifest(deviceId: 'cloud', createdAt: 1, entries: entries);

SyncPublication notice(
  String device,
  int at,
  Map<String, SyncPublicationChange> changes,
) => SyncPublication(deviceId: device, createdAt: at, changes: changes);

void main() {
  final x0 = e('X', 'h0');
  final x1 = e('X', 'h1');

  test(
    'an announced upload whose file matches replaces the listed entry',
    () async {
      final view = await SyncPublicationView.reconcile(listed({x0.key: x0}), {
        'n': notice('A', 1, {x1.key: SyncPublicationChange(x1, 'f1')}),
      }, (_) async => 'f1');
      expect(view.manifest!.entries[x0.key]!.hash, 'h1');
      expect(view.promotedBy, {x0.key: 'n'});
    },
  );

  test('a file that does not match keeps the listed entry', () async {
    final view = await SyncPublicationView.reconcile(listed({x0.key: x0}), {
      'n': notice('A', 1, {x1.key: SyncPublicationChange(x1, 'f1')}),
    }, (_) async => 'other');
    expect(view.manifest!.entries[x0.key]!.hash, 'h0');
    expect(view.promotedBy, isEmpty);
  });

  test('an announced deletion applies only once the file is gone', () async {
    final gone = e('X', '', deleted: true);
    final changes = {gone.key: SyncPublicationChange(gone, null)};
    final applied = await SyncPublicationView.reconcile(listed({x0.key: x0}), {
      'n': notice('A', 1, changes),
    }, (_) async => null);
    expect(applied.manifest!.entries[gone.key], gone);
    final notYet = await SyncPublicationView.reconcile(listed({x0.key: x0}), {
      'n': notice('A', 1, changes),
    }, (_) async => 'f0');
    expect(notYet.manifest!.entries[x0.key]!.hash, 'h0');
  });

  test('a new entry absent from the listed manifest, or no manifest at all, '
      'is found', () async {
    final y = e('Y', 'hy');
    final view = await SyncPublicationView.reconcile(null, {
      'n': notice('A', 1, {y.key: SyncPublicationChange(y, 'fy')}),
    }, (_) async => 'fy');
    expect(view.manifest!.entries[y.key]!.hash, 'hy');
  });

  test('the notice whose file matches wins over older ones', () async {
    final x2 = e('X', 'h2');
    final view = await SyncPublicationView.reconcile(listed({x0.key: x0}), {
      'b': notice('B', 2, {x2.key: SyncPublicationChange(x2, 'f2')}),
      'a': notice('A', 1, {x1.key: SyncPublicationChange(x1, 'f1')}),
    }, (_) async => 'f2');
    expect(view.manifest!.entries[x0.key]!.hash, 'h2');
    expect(view.promotedBy, {x0.key: 'b'});
  });

  test('copied IDs have distinct paths even at the same millisecond', () {
    expect(
      SyncPublication.pathFor('A', 1),
      isNot(SyncPublication.pathFor('A', 1)),
    );
  });

  test('notices round-trip; damaged or newer ones read as null', () {
    final n = notice('A', 5, {
      x1.key: SyncPublicationChange(x1.copyWith(hash: 'a' * 64), 'b' * 32),
      'character:Z': SyncPublicationChange(e('Z', '', deleted: true), null),
    });
    final damaged = n.toJson();
    (damaged['changes'] as Map).remove('character:Z');
    expect(SyncPublication.tryParse(damaged), isNull);
    final back = SyncPublication.tryParse(n.toJson())!;
    expect(back.deviceId, 'A');
    expect(back.changes[x1.key]!.fingerprint, 'b' * 32);
    expect(back.changes['character:Z']!.entry.deleted, isTrue);
    expect(SyncPublication.tryParse({...n.toJson(), 'version': 2}), isNull);
    expect(SyncPublication.tryParse('x'), isNull);
    expect(
      SyncPublication.tryParse({
        ...n.toJson(),
        'changes': {
          x1.key: {'entry': x1.toJson()},
        },
      }),
      isNull,
      reason: 'an upload without a fingerprint',
    );
  });

  test('the fingerprint of an uploaded payload equals the decoded file', () {
    final payload = {
      '__singleton': true,
      'items': [
        {'id': 'L1', 'n': 1, 'f': 1.5, 'u': 'é\n"'},
      ],
    };
    expect(
      SyncPublication.fingerprint(payload),
      SyncPublication.fingerprint({
        '__singleton': true,
        'items': [
          {'id': 'L1', 'n': 1, 'f': 1.5, 'u': 'é\n"'},
        ],
      }),
    );
  });
}
