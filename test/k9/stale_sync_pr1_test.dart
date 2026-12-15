// K9B stale-sync PR-1: a device that pushes without the latest cloud state
// must not replace newer cloud data, and a pull must not silently replace
// unsynced local edits. Three-way decisions against the last synced base.
//
// Ported from the investigation (`codex/k9b-stale-sync`, f582234a); test
// numbers follow docs/plans/k9/K9B-STALE-SYNC-INVESTIGATION.md. Everything is
// synthetic: in-memory stores per device, one fake cloud, and the production
// SyncManifestBuilder and SyncEngine. Handoff:
// docs/plans/k9/K9B-STALE-SYNC-PR1-HANDOFF.md.
@Tags(['k9-stale-sync'])
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/cloud_sync/services/sync_engine.dart';
import 'package:glaze_flutter/features/cloud_sync/services/sync_serialization.dart';
import 'package:glaze_flutter/features/cloud_sync/sync_models.dart';

import 'stale_sync_harness.dart';

/// Device A with a populated library, synced to an empty cloud.
Future<Device> seededDevice(SharedFakeCloud cloud) async {
  final a = Device('A', cloud);
  a.lorebooks.data
    ..['L1'] = lorebook('L1')
    ..['L2'] = lorebook('L2');
  a.apiConfigs.data['P1'] = api('P1');
  a.presets.data['R1'] = preset('R1');
  a.folders.addFolder('F1', 'Fantasy');
  a.characters.data['X'] = character('X', updatedAt: nowMs());
  await a.push();
  return a;
}

/// A second device that has pulled everything from [cloud].
Future<Device> syncedPeer(String name, SharedFakeCloud cloud) async {
  final d = Device(name, cloud);
  final conflicts = await d.pull();
  expect(conflicts, isEmpty, reason: '$name first pull has no conflicts');
  return d;
}

List<String> keys(List<Object> conflicts) => [
  for (final c in conflicts) (c as dynamic).key as String,
];

void main() {
  group('1 · fresh device against a populated cloud', () {
    test('1a: a push from a fresh device keeps cloud singletons', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);

      final result = await Device('fresh', cloud).push();

      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2']);
      expect(cloud.singletonIds('api_presets'), ['P1']);
      expect(cloud.singletonIds('theme_presets'), ['R1']);
      expect(cloud.read('folders', 'folders')!['genericFolders'], isNotEmpty);
      expect(result.needsPull, greaterThan(0), reason: 'reported to the user');
    });

    test('1b: a fresh push keeps other devices\' entries in the cloud '
        'manifest', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      await Device('fresh', cloud).push();
      expect(
        cloud.manifest!.entries.containsKey(entryKey('character', 'X')),
        isTrue,
      );
    });

    test('1c: a peer that pulls after the fresh push loses nothing', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      await Device('fresh', cloud).push();

      expect(await b.pull(), isEmpty);
      expect(b.lorebookIds, ['L1', 'L2']);
      expect(b.apiIds, ['P1']);
      expect(b.presetIds, ['R1']);
      expect(b.folders.folderIds, ['F1']);
      expect(a.lorebookIds, ['L1', 'L2']);
    });

    test('1d: fullSync on a fresh device receives the cloud library', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      final fresh = Device('fresh', cloud);
      expect(await fresh.fullSync(), isEmpty);
      expect(fresh.lorebookIds, ['L1', 'L2']);
      expect(fresh.characterIds, ['X']);
      expect(fresh.folders.folderIds, ['F1']);
    });

    test('1e (control): a fresh device that pulls first gets everything and '
        'pushes nothing back', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      final fresh = Device('fresh', cloud);
      expect(await fresh.pull(), isEmpty);
      expect(fresh.lorebookIds, ['L1', 'L2']);
      expect(fresh.characterIds, ['X']);
      expect((await fresh.push()).needsPull, 0);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2']);
    });

    test('1f: no device loses the library after a fresh push', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      await Device('fresh', cloud).push();
      await b.pull();
      await a.pull();
      for (final d in [a, b]) {
        expect(d.lorebookIds, ['L1', 'L2']);
        expect(d.apiIds, ['P1']);
        expect(d.presetIds, ['R1']);
      }
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2']);
    });

    test('1g: a fresh push keeps cloud regex scripts', () async {
      final cloud = SharedFakeCloud();
      final a = Device('A', cloud)..prefs['gz_global_regex_scripts'] = '[1]';
      await a.push();
      await Device('fresh', cloud).push();
      expect(
        cloud.read(
          'local_storage',
          'local_storage',
        )!['gz_global_regex_scripts'],
        '[1]',
      );
    });

    test('a fresh push does not end first-sync protection', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      final fresh = Device('fresh', cloud);
      fresh.lorebooks.data['own'] = lorebook('own');
      await fresh.push();
      expect((await fresh.localManifest()).lastSync, isNull);
      await fresh.pull();
      expect((await fresh.localManifest()).lastSync, isNotNull);
    });

    test('a first installation uploads everything to an empty cloud', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2']);
      expect(cloud.read('character', 'X'), isNotNull);
      expect((await a.localManifest()).lastSync, isNotNull);
      expect((await a.push()).needsPull, 0);
    });
  });

  group('2 · a stale device does not overwrite newer cloud data', () {
    test('2a: an unchanged stale singleton is not uploaded', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      b.lorebooks.data['L1'] = lorebook('L1', 'L1 renamed on B');
      await b.push();

      final result = await a.push(); // auto-push after N messages

      expect(cloud.singletonNames('lorebooks')['L1'], 'L1 renamed on B');
      expect(result.needsPull, 1);
      expect(await a.pull(), isEmpty);
      expect(a.lorebooks.data['L1']!.name, 'L1 renamed on B');
    });

    test('2b: an unchanged stale character is not uploaded', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      b.characters.data['X'] = character(
        'X',
        name: 'X edited on B',
        updatedAt: nowMs(),
      );
      await b.push();
      await a.push();
      expect(cloud.read('character', 'X')!['name'], 'X edited on B');
    });

    test('2c: a third device pulling after the stale push gets the newer '
        'data', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      final c = await syncedPeer('C', cloud);
      b.lorebooks.data['L3'] = lorebook('L3');
      await b.push();
      await a.push();
      expect(await c.pull(), isEmpty);
      expect(c.lorebookIds, ['L1', 'L2', 'L3']);
    });
  });

  group('3 · independent offline edits on two devices', () {
    test('3a: edits to different lorebooks are an explicit conflict, never a '
        'silent loss (full sync A, B, A)', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      a.lorebooks.data['LA'] = lorebook('LA');
      b.lorebooks.data['LB'] = lorebook('LB');

      expect(await a.fullSync(), isEmpty);
      final conflicts = await b.fullSync();
      expect(keys(conflicts), [entryKey('lorebooks', 'lorebooks')]);
      expect(await a.fullSync(), isEmpty);

      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA']);
      expect(a.lorebookIds, ['L1', 'L2', 'LA']);
      expect(b.lorebookIds, ['L1', 'L2', 'LB'], reason: 'kept until chosen');
    });

    for (final choice in ['cloud', 'local']) {
      for (final perRow in [false, true]) {
        test('3a: choosing "$choice" (${perRow ? 'per row' : 'all'}) '
            'converges without repeated conflicts', () async {
          final cloud = SharedFakeCloud();
          final a = await seededDevice(cloud);
          final b = await syncedPeer('B', cloud);
          a.lorebooks.data['LA'] = lorebook('LA');
          b.lorebooks.data['LB'] = lorebook('LB');
          await a.fullSync();
          expect(await b.fullSync(), isNotEmpty);

          if (perRow) {
            await b.resolveEach(choice);
          } else {
            await b.resolveAll(choice);
          }
          final kept = choice == 'cloud' ? 'LA' : 'LB';
          expect(b.lorebookIds, ['L1', 'L2', kept]);
          expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', kept]);

          for (var round = 0; round < 2; round++) {
            expect(await a.fullSync(), isEmpty);
            expect(await b.fullSync(), isEmpty);
            expect((await a.push()).needsPull, 0);
            expect((await b.push()).needsPull, 0);
          }
          expect(a.lorebookIds, ['L1', 'L2', kept]);
          expect(b.lorebookIds, ['L1', 'L2', kept]);
        });
      }
    }

    test('3b: pull first, then a whole-collection conflict keeps the local '
        'list', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      a.lorebooks.data['LA'] = lorebook('LA');
      b.lorebooks.data['LB'] = lorebook('LB');

      expect(await a.pull(), isEmpty, reason: 'A\'s edit is local-only');
      await a.push();
      final conflicts = await b.pull();
      expect(keys(conflicts), [entryKey('lorebooks', 'lorebooks')]);
      expect(b.lorebookIds, ['L1', 'L2', 'LB']);
    });

    test('3c (control): an edit made after the other device pushed is a '
        'conflict', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      a.characters.data['X'] = character('X', name: 'A', updatedAt: nowMs());
      await a.push();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      b.characters.data['X'] = character('X', name: 'B', updatedAt: nowMs());

      final conflicts = await b.pull();
      expect(keys(conflicts), contains(entryKey('character', 'X')));
      expect(b.characters.data['X']!.name, 'B');
    });

    test('3d: an edit made before the other device pushed is a conflict, '
        'not replaced', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      b.characters.data['X'] = character('X', name: 'B', updatedAt: nowMs());
      await Future<void>.delayed(const Duration(milliseconds: 5));
      a.characters.data['X'] = character('X', name: 'A', updatedAt: nowMs());
      await a.push();

      final conflicts = await b.pull();
      expect(keys(conflicts), contains(entryKey('character', 'X')));
      expect(b.characters.data['X']!.name, 'B');
    });

    test('equal timestamps on both edits still raise a conflict', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      const at = 1700000000000;
      a.characters.data['X'] = character('X', name: 'A', updatedAt: at);
      b.characters.data['X'] = character('X', name: 'B', updatedAt: at);
      await a.push();
      expect(keys(await b.pull()), [entryKey('character', 'X')]);
      expect(b.characters.data['X']!.name, 'B');
    });

    for (final skew in const [-3600000, 3600000]) {
      test('clock skew ($skew ms on B) neither hides a divergent edit nor '
          'overwrites a remote-only one', () async {
        final cloud = SharedFakeCloud();
        final a = await seededDevice(cloud);
        final b = await syncedPeer('B', cloud);

        // Divergent: both edit, A pushes first.
        a.characters.data['X'] = character('X', name: 'A', updatedAt: nowMs());
        b.characters.data['X'] = character(
          'X',
          name: 'B',
          updatedAt: nowMs() + skew,
        );
        await a.push();
        expect(keys(await b.pull()), [entryKey('character', 'X')]);
        expect(b.characters.data['X']!.name, 'B');
        await b.resolveAll('cloud');
        expect(b.characters.data['X']!.name, 'A');

        // Remote-only: B's stale push leaves A's next edit alone.
        a.characters.data['X'] = character(
          'X',
          name: 'A2',
          updatedAt: nowMs() - skew,
        );
        await a.push();
        await b.push();
        expect(cloud.read('character', 'X')!['name'], 'A2');
        await b.pull();
        expect(b.characters.data['X']!.name, 'A2');
      });
    }
  });

  group('4 · three devices, different orders', () {
    for (final order in const ['B-then-C', 'C-then-B']) {
      test('4 ($order): one stale push loses no edit and raises no false '
          'conflict', () async {
        final cloud = SharedFakeCloud();
        final a = await seededDevice(cloud);
        final b = await syncedPeer('B', cloud);
        final c = await syncedPeer('C', cloud);

        b.lorebooks.data['LB'] = lorebook('LB');
        a.apiConfigs.data['PA'] = api('PA');
        await b.push();
        final result = await a.push(); // new API preset, stale lorebooks
        expect(result.needsPull, 1);

        if (order == 'B-then-C') {
          await b.pull();
          await c.pull();
        } else {
          await c.pull();
          await b.pull();
        }
        await a.pull();
        for (final d in [a, b, c]) {
          expect(d.lorebookIds, ['L1', 'L2', 'LB'], reason: d.name);
          expect(d.conflicts, isEmpty, reason: d.name);
          expect(d.apiIds, ['P1', 'PA'], reason: d.name);
        }
      });
    }
  });

  group('5 · deletions', () {
    test('5a (control): an explicit lorebook deletion reaches a synced '
        'peer', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      a.lorebooks.data.remove('L2');
      await a.push();
      await b.pull();
      expect(b.lorebookIds, ['L1']);
    });

    test('5b (control): deleting every lorebook still propagates', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      a.lorebooks.data.clear();
      await a.push();
      await b.pull();
      expect(b.lorebookIds, isEmpty);
    });

    test('5c: a stale device does not resurrect a deleted lorebook', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      a.lorebooks.data.remove('L2');
      await a.push();
      await b.push();
      expect(cloud.singletonIds('lorebooks'), ['L1']);
      await b.pull();
      expect(b.lorebookIds, ['L1']);
    });

    test(
      'a deletion does not remove a cloud copy edited elsewhere since',
      () async {
        final cloud = SharedFakeCloud();
        final a = await seededDevice(cloud);
        final b = await syncedPeer('B', cloud);
        b.characters.data['X'] = character('X', name: 'B', updatedAt: nowMs());
        await b.push();

        await a.deleteCharacter('X');
        final result = await a.push();
        expect(result.needsPull, 1);
        expect(cloud.read('character', 'X')!['name'], 'B');
        expect(cloud.manifest!.entries, contains(entryKey('character', 'X')));
        await a.pull();
        expect(a.characters.data['X']!.name, 'B', reason: 'the edit wins');
      },
    );

    test('a deletion over an unchanged cloud copy still deletes it', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      await a.deleteCharacter('X');
      await a.push();
      expect(cloud.read('character', 'X'), isNull);
      expect(
        cloud.manifest!.entries,
        isNot(contains(entryKey('character', 'X'))),
      );
    });
  });

  group('6 · controls and interrupted uploads', () {
    test('6a: a new local edit is pushed over an unchanged cloud', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      a.lorebooks.data['L9'] = lorebook('L9');
      expect((await a.push()).needsPull, 0);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'L9']);
    });

    test('6b: an interrupted push is retried by the next push', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      a.lorebooks.data['L9'] = lorebook('L9');
      final path = cloudPath('lorebooks', 'lorebooks');
      cloud.uploadFailures.add(path);
      await expectLater(a.push(), throwsA(anything));
      cloud.uploadFailures.remove(path);
      await a.push();
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'L9']);
    });

    test('a push cut off after some files leaves no device stale', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      a.characters.data['X'] = character('X', name: 'A', updatedAt: nowMs());
      a.lorebooks.data['L9'] = lorebook('L9');
      final path = cloudPath('lorebooks', 'lorebooks');
      cloud.uploadFailures.add(path);
      await expectLater(a.push(), throwsA(anything));
      // X's file went up, but the manifest did not move.
      expect(cloud.read('character', 'X')!['name'], 'A');
      expect(await b.pull(), isEmpty);

      cloud.uploadFailures.remove(path);
      expect((await a.push()).needsPull, 0);
      expect(await b.pull(), isEmpty);
      expect(b.characters.data['X']!.name, 'A');
      expect(b.lorebookIds, ['L1', 'L2', 'L9']);
    });

    test('6c: an edit made after a pull wins over the cloud copy', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      b.lorebooks.data['L1'] = lorebook('L1', 'edited');
      await b.push();
      expect(cloud.singletonNames('lorebooks')['L1'], 'edited');
    });

    test('a local-only edit survives a pull and is pushed after it', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      b.lorebooks.data['LB'] = lorebook('LB');
      a.apiConfigs.data['PA'] = api('PA');
      await a.push();

      expect(await b.pull(), isEmpty);
      expect(b.lorebookIds, ['L1', 'L2', 'LB']);
      expect(b.apiIds, ['P1', 'PA']);
      expect((await b.push()).needsPull, 0);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LB']);
      expect(await a.pull(), isEmpty);
      expect(a.lorebookIds, ['L1', 'L2', 'LB']);
    });

    test('cloud-only entries stay listed through repeated pushes', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      b.characters.data['Y'] = character('Y', updatedAt: nowMs());
      await b.push();
      for (var i = 0; i < 3; i++) {
        a.lorebooks.data['A$i'] = lorebook('A$i');
        await a.push();
      }
      expect(cloud.manifest!.entries, contains(entryKey('character', 'Y')));
      final c = await syncedPeer('C', cloud);
      expect(c.characterIds, ['X', 'Y']);
    });

    test('a skipped entry keeps this device\'s previous base', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      final key = entryKey('lorebooks', 'lorebooks');
      final before = (await a.localManifest()).entries[key]!.hash;
      b.lorebooks.data['LB'] = lorebook('LB');
      await b.push();
      await a.push();
      expect((await a.localManifest()).entries[key]!.hash, before);
      expect(cloud.manifest!.entries[key]!.hash, isNot(before));
    });
  });

  group('7 · per-entity conflict choices', () {
    for (final choice in ['cloud', 'local']) {
      for (final perRow in [false, true]) {
        test('character "$choice" (${perRow ? 'per row' : 'all'}) sticks '
            'through push, pull and full sync', () async {
          final cloud = SharedFakeCloud();
          final a = await seededDevice(cloud);
          final b = await syncedPeer('B', cloud);
          b.characters.data['X'] = character(
            'X',
            name: 'B',
            updatedAt: nowMs(),
          );
          a.characters.data['X'] = character(
            'X',
            name: 'A',
            updatedAt: nowMs(),
          );
          await a.push();
          expect(keys(await b.pull()), [entryKey('character', 'X')]);

          if (perRow) {
            await b.resolveEach(choice);
          } else {
            await b.resolveAll(choice);
          }
          final winner = choice == 'cloud' ? 'A' : 'B';
          expect(b.characters.data['X']!.name, winner);
          expect(cloud.read('character', 'X')!['name'], winner);

          expect((await b.push()).needsPull, 0);
          expect(await b.pull(), isEmpty);
          expect(await a.fullSync(), isEmpty);
          expect(await b.fullSync(), isEmpty);
          for (final d in [a, b]) {
            expect(d.characters.data['X']!.name, winner, reason: d.name);
          }
          expect(cloud.read('character', 'X')!['name'], winner);
        });
      }
    }
  });

  group('8 · API credentials', () {
    test('including keys uploads them when the cloud has not moved', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      a.apiConfigs.data['P1'] = api('P1').copyWith(apiKey: 'sk-test');
      a.prefs[SyncSerialization.includeApiKeysPrefKey] = true;
      await a.push(includeApiKeys: true);
      final items = (cloud.read('api_presets', 'api_presets')!['items'] as List)
          .cast<Map<String, dynamic>>();
      expect(items.single['apiKey'], 'sk-test');
      expect(cloud.manifest!.apiKeysIncluded, isTrue);
    });

    test(
      'including keys never overwrites a newer cloud configuration',
      () async {
        final cloud = SharedFakeCloud();
        final a = await seededDevice(cloud);
        final b = await syncedPeer('B', cloud);
        b.apiConfigs.data['P2'] = api('P2');
        await b.push();

        a.prefs[SyncSerialization.includeApiKeysPrefKey] = true;
        final result = await a.push(includeApiKeys: true);
        expect(result.needsPull, greaterThan(0));
        expect(cloud.singletonIds('api_presets'), ['P1', 'P2']);
        expect(cloud.manifest!.apiKeysIncluded, isFalse);
      },
    );

    test('a stripped cloud copy of local keyed presets is no conflict and '
        'no upload', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      // B holds the same preset with its own key; the cloud copy has none.
      final b = Device('B', cloud);
      b.apiConfigs.data['P1'] = api('P1').copyWith(apiKey: 'sk-local');
      expect(await b.pull(), isEmpty);
      expect(b.apiConfigs.data['P1']!.apiKey, 'sk-local', reason: 'kept');
      expect((await b.push()).needsPull, 0);
      expect(await b.pull(), isEmpty);
      expect((await b.push()).needsPull, 0);
      expect(await a.pull(), isEmpty);
      expect(
        jsonEncode(cloud.read('api_presets', 'api_presets')),
        isNot(contains('sk-local')),
      );
    });
  });

  group('9 · upgrades from K8 and K9 builds', () {
    test('an older build\'s unresolved conflict is asked again, not pulled '
        'over', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      b.characters.data['X'] = character(
        'X',
        name: 'B',
        updatedAt: nowMs() + 60000,
      );
      a.characters.data['X'] = character('X', name: 'A', updatedAt: nowMs());
      await a.push();
      // The older build recorded B's unsynced copy as its base.
      await b.writeLegacyManifest();

      expect((await b.push()).needsPull, 1, reason: 'cloud kept');
      expect(cloud.read('character', 'X')!['name'], 'A');
      expect(keys(await b.pull()), [entryKey('character', 'X')]);
      expect(b.characters.data['X']!.name, 'B');
    });

    test(
      'an upgraded device with a synced base pushes its edit normally',
      () async {
        final cloud = SharedFakeCloud();
        final a = await seededDevice(cloud);
        final b = await syncedPeer('B', cloud);
        a.lorebooks.data['L1'] = lorebook('L1', 'renamed');
        expect((await a.push()).needsPull, 0);
        expect(await b.pull(), isEmpty);
        expect(b.lorebooks.data['L1']!.name, 'renamed');
      },
    );

    test(
      'an entry the upgraded device never synced is pulled, not pushed',
      () async {
        final cloud = SharedFakeCloud();
        final a = await seededDevice(cloud);
        final b = await syncedPeer('B', cloud);
        // Settings written by a newer device; B's manifest has no base.
        a.prefs['gz_global_regex_scripts'] = '[2]';
        await a.push();
        final manifest = await b.localManifest();
        b.prefs['gz_sync_manifest_v2'] = jsonEncode(
          manifest
              .copyWith(
                entries: {...manifest.entries}
                  ..remove(entryKey('local_storage', 'local_storage')),
              )
              .toJson(),
        );
        b.prefs['gz_global_regex_scripts'] = '[0]';

        expect((await b.push()).needsPull, greaterThan(0));
        expect(
          cloud.read(
            'local_storage',
            'local_storage',
          )!['gz_global_regex_scripts'],
          '[2]',
        );
      },
    );
  });

  // Codex review of b9a5c8cf: three blockers, each reproduced by a probe
  // (review_pr1_test.dart, review_older_test.dart) that failed before the
  // fix. Handoff: "Review corrections".
  group('10 · review blocker 1: first sync keeps local data', () {
    /// A device that never synced, holding its own lorebook and its own copy
    /// of X, against a populated cloud.
    Future<Device> unsyncedWithData(
      SharedFakeCloud cloud, {
      required int xUpdatedAt,
    }) async {
      final b = Device('B', cloud);
      b.lorebooks.data['LB'] = lorebook('LB');
      b.characters.data['X'] = character(
        'X',
        name: 'Local unique',
        updatedAt: xUpdatedAt,
      );
      return b;
    }

    for (final mode in ['pull', 'fullSync']) {
      for (final older in [false, true]) {
        final dated = older ? 'dated an hour earlier' : 'dated now';
        test('$mode keeps local-only data and a local copy $dated, as '
            'conflicts', () async {
          final cloud = SharedFakeCloud();
          await seededDevice(cloud);
          final b = await unsyncedWithData(
            cloud,
            xUpdatedAt: nowMs() - (older ? 3600000 : 0),
          );
          final conflicts = mode == 'pull'
              ? await b.pull()
              : await b.fullSync();

          expect(
            keys(conflicts),
            containsAll([
              entryKey('lorebooks', 'lorebooks'),
              entryKey('character', 'X'),
            ]),
          );
          expect(b.lorebookIds, ['LB']);
          expect(b.characters.data['X']!.name, 'Local unique');
          // Nothing was replaced in the cloud either.
          expect(cloud.singletonIds('lorebooks'), ['L1', 'L2']);
          expect(cloud.read('character', 'X')!['name'], 'X');
          // Entries the device did not have still arrive.
          expect(b.apiIds, ['P1']);
          expect(b.presetIds, ['R1']);
        });
      }
    }

    test('choosing the cloud copies converges', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      final b = await unsyncedWithData(cloud, xUpdatedAt: nowMs());
      expect(await b.pull(), isNotEmpty);
      await b.resolveEach('cloud');

      expect(b.lorebookIds, ['L1', 'L2']);
      expect(b.characters.data['X']!.name, 'X');
      expect(await b.pull(), isEmpty);
      expect((await b.push()).needsPull, 0);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2']);
    });

    test('choosing the local copies uploads them and peers follow', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await unsyncedWithData(cloud, xUpdatedAt: nowMs());
      expect(await b.pull(), isNotEmpty);
      await b.resolveEach('local');

      // The whole collection is kept as chosen; merging items is PR-3.
      expect(cloud.singletonIds('lorebooks'), ['LB']);
      expect(cloud.read('character', 'X')!['name'], 'Local unique');
      expect(await a.pull(), isEmpty);
      expect(a.lorebookIds, ['LB']);
      expect(a.characters.data['X']!.name, 'Local unique');
      expect(await b.pull(), isEmpty);
    });

    test('settings of a never-synced device take the cloud\'s, but its own '
        'regex scripts are asked about', () async {
      final cloud = SharedFakeCloud();
      final a = Device('A', cloud)..prefs['gz_global_regex_scripts'] = '[1]';
      a.prefs['enterToSend'] = false;
      await a.push();

      final plain = Device('plain', cloud);
      expect(await plain.pull(), isEmpty);
      expect(plain.prefs['gz_global_regex_scripts'], '[1]');

      final scripted = Device('scripted', cloud)
        ..prefs['gz_global_regex_scripts'] = '[2]';
      expect(keys(await scripted.pull()), [
        entryKey('local_storage', 'local_storage'),
      ]);
      expect(scripted.prefs['gz_global_regex_scripts'], '[2]');
    });

    test('an empty installation still hydrates without a conflict', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      final c = Device('C', cloud);
      expect(await c.fullSync(), isEmpty);
      expect(c.lorebookIds, ['L1', 'L2']);
      expect(c.characterIds, ['X']);
      expect(c.apiIds, ['P1']);
      expect(c.folders.folderIds, contains('F1'));
      expect((await c.push()).needsPull, 0);
    });

    test('a never-synced device with its own unrelated entities gets the '
        'cloud library alongside them', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      final b = Device('B', cloud);
      b.characters.data['Y'] = character('Y', updatedAt: nowMs());
      expect(await b.pull(), isEmpty);
      expect(b.characterIds, ['X', 'Y']);
      expect(b.lorebookIds, ['L1', 'L2']);
      expect((await b.push()).needsPull, 0);
      expect(cloud.manifest!.entries, contains(entryKey('character', 'Y')));
    });
  });

  group('11 · review blocker 2: deletion needs a common base', () {
    test('a device that never synced X cannot delete the cloud copy', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      final b = Device('B', cloud);
      b.characters.data['X'] = character(
        'X',
        name: 'Edited',
        updatedAt: nowMs(),
      );
      await b.deleteCharacter('X');
      final result = await b.push();

      expect(result.needsPull, greaterThan(0));
      expect(cloud.read('character', 'X'), isNotNull);
      expect(cloud.manifest!.entries, contains(entryKey('character', 'X')));
      // The cloud copy comes back here, and other devices keep it.
      expect(await b.pull(), isEmpty);
      expect(b.characters.data['X']!.name, 'X');
      final c = await syncedPeer('C', cloud);
      expect(c.characterIds, ['X']);
    });

    test('a device that synced X still deletes it', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      await b.deleteCharacter('X');
      expect((await b.push()).needsPull, 0);
      expect(cloud.read('character', 'X'), isNull);
      expect(
        cloud.manifest!.entries,
        isNot(contains(entryKey('character', 'X'))),
      );
    });
  });

  group('12 · review blocker 3: interrupted manifest publication', () {
    /// A and B synced; A adds LA, and its push uploads the lorebooks file
    /// but fails to upload the manifest.
    Future<(Device, Device)> interrupted(SharedFakeCloud cloud) async {
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      a.lorebooks.data['LA'] = lorebook('LA');
      final manifestPath = cloudPath('manifest', 'manifest');
      cloud.uploadFailures.add(manifestPath);
      await expectLater(a.push(), throwsA(anything));
      cloud.uploadFailures.remove(manifestPath);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA']);
      expect(
        cloud.manifest!.entries[entryKey('lorebooks', 'lorebooks')]!.hash,
        (await b.localManifest())
            .entries[entryKey('lorebooks', 'lorebooks')]!
            .hash,
        reason: 'the manifest still lists the version B synced',
      );
      return (a, b);
    }

    test('another device does not overwrite the unpublished file', () async {
      final cloud = SharedFakeCloud();
      final (_, b) = await interrupted(cloud);
      b.lorebooks.data['LB'] = lorebook('LB');
      final result = await b.push();

      expect(result.needsPull, greaterThan(0));
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA']);
      expect(b.lorebookIds, ['L1', 'L2', 'LB']);
    });

    test('its pull asks, and choosing the cloud copy converges with the '
        'retry', () async {
      final cloud = SharedFakeCloud();
      final (a, b) = await interrupted(cloud);
      b.lorebooks.data['LB'] = lorebook('LB');
      await b.push();
      expect(keys(await b.pull()), [entryKey('lorebooks', 'lorebooks')]);
      expect(b.lorebookIds, ['L1', 'L2', 'LB'], reason: 'nothing applied yet');
      await b.resolveEach('cloud');
      expect(b.lorebookIds, ['L1', 'L2', 'LA']);

      expect((await a.push()).needsPull, 0, reason: 'the retry publishes');
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA']);
      expect(await b.pull(), isEmpty);
      expect((await b.push()).needsPull, 0);
      final c = await syncedPeer('C', cloud);
      expect(c.lorebookIds, ['L1', 'L2', 'LA']);
    });

    test('choosing the local copy replaces it on purpose, and the retry then '
        'asks instead of overwriting', () async {
      final cloud = SharedFakeCloud();
      final (a, b) = await interrupted(cloud);
      b.lorebooks.data['LB'] = lorebook('LB');
      expect(await b.pull(), isNotEmpty);
      await b.resolveEach('local');
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LB']);

      expect((await a.push()).needsPull, greaterThan(0));
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LB']);
      expect(keys(await a.pull()), [entryKey('lorebooks', 'lorebooks')]);
      expect(a.lorebookIds, ['L1', 'L2', 'LA']);
    });

    test('the retry before anyone else publishes, and the next push from '
        'another device is a normal conflict', () async {
      final cloud = SharedFakeCloud();
      final (a, b) = await interrupted(cloud);
      expect((await a.push()).needsPull, 0);
      expect(
        cloud.manifest!.entries[entryKey('lorebooks', 'lorebooks')]!.hash,
        (await a.localManifest())
            .entries[entryKey('lorebooks', 'lorebooks')]!
            .hash,
      );
      b.lorebooks.data['LB'] = lorebook('LB');
      expect((await b.push()).needsPull, greaterThan(0));
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA']);
      expect(keys(await b.pull()), [entryKey('lorebooks', 'lorebooks')]);
    });

    test('a device with no local edits only pulls, and gets the change once '
        'it is published', () async {
      final cloud = SharedFakeCloud();
      final (a, b) = await interrupted(cloud);
      expect(await b.pull(), isEmpty);
      expect((await b.push()).needsPull, 0);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA']);
      await a.push();
      expect(await b.pull(), isEmpty);
      expect(b.lorebookIds, ['L1', 'L2', 'LA']);
    });

    test(
      'a pull-first device with a local edit asks before its push',
      () async {
        final cloud = SharedFakeCloud();
        final (_, b) = await interrupted(cloud);
        b.characters.data['X'] = character('X', name: 'B', updatedAt: nowMs());
        b.lorebooks.data['LB'] = lorebook('LB');
        final conflicts = await b.fullSync();
        expect(keys(conflicts), [entryKey('lorebooks', 'lorebooks')]);
        // The character file was untouched, so B's edit went up as usual.
        expect(cloud.read('character', 'X')!['name'], 'B');
        expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA']);
      },
    );

    test('published hashes describe the uploaded files', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      a.lorebooks.data['L9'] = lorebook('L9');
      a.characters.data['X'] = character('X', name: 'A', updatedAt: nowMs());
      await a.push();

      // A device that pulls every file gets exactly the listed hashes: it
      // has nothing to upload and nothing differs from the manifest.
      final c = await syncedPeer('C', cloud);
      final listed = cloud.manifest!.entries;
      final held = (await c.localManifest()).entries;
      for (final key in [
        entryKey('lorebooks', 'lorebooks'),
        entryKey('character', 'X'),
        entryKey('api_presets', 'api_presets'),
        entryKey('theme_presets', 'theme_presets'),
      ]) {
        expect(held[key]?.hash, listed[key]!.hash, reason: key);
      }
      final result = await c.push();
      expect(result.uploaded, 0);
      expect(result.needsPull, 0);
    });
  });

  // Codex's second review of a423bc07: five paths changed cloud data on the
  // strength of a manifest that a stopped push had left behind
  // (review_round2_test.dart). Handoff § 11.
  group('13 · review round 2: every change checks what the files hold', () {
    /// A and B synced; A edits X (or creates [id]), adds LA and PA, and its
    /// push uploads every file but fails to upload the manifest.
    Future<(Device, Device)> stopped(
      SharedFakeCloud cloud, {
      String id = 'X',
      bool peerSynced = true,
      bool peerCopiesDeviceId = false,
    }) async {
      final a = await seededDevice(cloud);
      final Device b;
      if (peerCopiesDeviceId) {
        // App data copied from A: same sync device ID from the start.
        b = Device('B', cloud)
          ..prefs['gz_sync_device_id'] = a.prefs['gz_sync_device_id']!;
        expect(await b.pull(), isEmpty);
      } else {
        b = peerSynced ? await syncedPeer('B', cloud) : Device('B', cloud);
      }
      if (!peerSynced) {
        // B reaches "equal" with the cloud by pushing the same lorebooks,
        // without ever downloading or uploading them.
        b.lorebooks.data.addAll(a.lorebooks.data);
        await b.push();
      }
      a.characters.data[id] = character(id, name: 'A edit', updatedAt: nowMs());
      a.lorebooks.data['LA'] = lorebook('LA');
      a.apiConfigs.data['PA'] = api('PA');
      final manifestPath = cloudPath('manifest', 'manifest');
      cloud.uploadFailures.add(manifestPath);
      await expectLater(a.push(), throwsA(anything));
      cloud.uploadFailures.remove(manifestPath);
      expect(cloud.read('character', id)!['name'], 'A edit');
      expect(cloud.singletonIds('api_presets'), contains('PA'));
      expect(cloud.singletonIds('lorebooks'), contains('LA'));
      return (a, b);
    }

    test('a deletion does not remove the unpublished character', () async {
      final cloud = SharedFakeCloud();
      final (_, b) = await stopped(cloud);
      await b.deleteCharacter('X');
      expect((await b.push()).needsPull, greaterThan(0));
      expect(cloud.read('character', 'X')?['name'], 'A edit');
      expect(cloud.manifest!.entries, contains(entryKey('character', 'X')));
    });

    test('a local removal does not unlist the unpublished character', () async {
      final cloud = SharedFakeCloud();
      final (_, b) = await stopped(cloud);
      b.characters.data.remove('X');
      await b.push();
      expect(cloud.read('character', 'X')?['name'], 'A edit');
      expect(cloud.manifest!.entries, contains(entryKey('character', 'X')));
      expect(await b.pull(), isEmpty);
      expect(b.characters.data['X']!.name, 'A edit');
    });

    test('a device that only ever found the cloud equal does not overwrite '
        'the unpublished lorebooks', () async {
      final cloud = SharedFakeCloud();
      final (_, b) = await stopped(cloud, peerSynced: false);
      b.lorebooks.data['LB'] = lorebook('LB');
      expect((await b.push()).needsPull, greaterThan(0));
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA']);
    });

    test('turning on API-key sync does not force an upload over unpublished '
        'API presets', () async {
      final cloud = SharedFakeCloud();
      final (_, b) = await stopped(cloud);
      b.prefs[SyncSerialization.includeApiKeysPrefKey] = true;
      await b.push(includeApiKeys: true);
      expect(cloud.singletonIds('api_presets'), ['P1', 'PA']);
      expect(await b.pull(), isEmpty);
      expect(b.apiIds, ['P1', 'PA']);
    });

    test('a same-ID new character does not overwrite the unpublished one, '
        'and is asked about', () async {
      final cloud = SharedFakeCloud();
      final (_, b) = await stopped(cloud, id: 'Y');
      b.characters.data['Y'] = character(
        'Y',
        name: 'B edit',
        updatedAt: nowMs(),
      );
      expect((await b.push()).needsPull, greaterThan(0));
      expect(cloud.read('character', 'Y')?['name'], 'A edit');
      expect(keys(await b.pull()), contains(entryKey('character', 'Y')));
      expect(b.characters.data['Y']!.name, 'B edit');
    });

    test('another device publishes the stopped push without the first one '
        'coming back', () async {
      final cloud = SharedFakeCloud();
      final (_, b) = await stopped(cloud);
      expect(await b.pull(), isEmpty);
      expect(b.characters.data['X']!.name, 'A edit');
      expect(b.lorebookIds, ['L1', 'L2', 'LA']);
      expect((await b.push()).needsPull, 0);
      // B's manifest now lists A's files; a device that reads only the
      // manifest (an older build) sees them too.
      final listed = cloud.manifest!.entries;
      final c = await syncedPeer('C', cloud);
      expect(
        (await c.localManifest())
            .entries[entryKey('lorebooks', 'lorebooks')]!
            .hash,
        listed[entryKey('lorebooks', 'lorebooks')]!.hash,
      );
      expect(c.characters.data['X']!.name, 'A edit');
    });

    test('the stopped device retries, and its later edits upload without '
        'asking about its own push', () async {
      final cloud = SharedFakeCloud();
      final (a, _) = await stopped(cloud);
      a.lorebooks.data['LA2'] = lorebook('LA2');
      expect((await a.push()).needsPull, 0);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA', 'LA2']);
      expect(await a.pull(), isEmpty);
    });

    test('a device with a copied device ID does not take the stopped push '
        'as its own', () async {
      final cloud = SharedFakeCloud();
      final (_, b) = await stopped(cloud, peerCopiesDeviceId: true);
      final notices = cloud.files.keys
          .where((k) => k.startsWith('$cloudBase/pending/'))
          .toList();
      expect(notices, hasLength(1));
      b.lorebooks.data['LB'] = lorebook('LB');
      b.characters.data['Q'] = character('Q', updatedAt: nowMs());
      expect((await b.push()).needsPull, greaterThan(0));
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA']);
      // B's own push (it uploaded Q) neither replaced nor removed A's notice.
      expect(cloud.read('character', 'Q'), isNotNull);
      expect(cloud.files.keys, containsAll(notices));
      expect(
        keys(await b.pull()),
        contains(entryKey('lorebooks', 'lorebooks')),
      );
    });

    test('notices: removed by a successful push, kept by a failed one, and '
        'another device\'s old notice is cleared', () async {
      final cloud = SharedFakeCloud();
      final (a, b) = await stopped(cloud);
      List<String> notices() => [
        for (final k in cloud.files.keys)
          if (k.startsWith('$cloudBase/pending/')) k,
      ];
      expect(notices(), hasLength(1), reason: 'left by the failed push');

      // Young: B's push keeps A's notice (A may still be uploading).
      await b.push();
      expect(notices(), hasLength(1));

      // Older than an hour: the next push clears it.
      final path = notices().single;
      final notice = jsonDecode(cloud.files[path]!) as Map<String, dynamic>;
      notice['createdAt'] = nowMs() - const Duration(hours: 2).inMilliseconds;
      cloud.files[path] = jsonEncode(notice);
      await b.push();
      expect(notices(), isEmpty);
      expect(await b.pull(), isEmpty);
      expect(b.lorebookIds, ['L1', 'L2', 'LA']);

      // A normal push leaves none behind.
      a.lorebooks.data['L7'] = lorebook('L7');
      await a.fullSync();
      expect(notices(), isEmpty);
    });

    test('a push whose notices cannot be listed changes nothing, and the '
        'next one goes ahead', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      cloud.listFailures.add('$cloudBase/pending');
      expect((await a.push()).uploaded, 0, reason: 'nothing to change: fine');
      a.lorebooks.data['L9'] = lorebook('L9');
      await expectLater(a.push(), throwsA(anything));
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2']);
      cloud.listFailures.clear();
      expect((await a.push()).needsPull, 0);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'L9']);
    });

    test('content changed after it was announced is not uploaded under the '
        'announcement', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final b = await syncedPeer('B', cloud);
      a.lorebooks.data['L9'] = lorebook('L9');
      cloud.afterUpload = (path) {
        if (path.startsWith('$cloudBase/pending/')) {
          a.lorebooks.data['L10'] = lorebook('L10');
        }
      };
      await a.push();
      cloud.afterUpload = null;
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2'], reason: 'held');
      expect(await b.pull(), isEmpty);
      expect((await a.push()).needsPull, 0);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L10', 'L2', 'L9']);
      expect(await b.pull(), isEmpty);
      expect(b.lorebookIds, ['L1', 'L10', 'L2', 'L9']);
    });

    test('a first push to an empty cloud still initialises it', () async {
      final cloud = SharedFakeCloud();
      await seededDevice(cloud);
      expect(cloud.singletonIds('lorebooks'), ['L1', 'L2']);
      expect(
        cloud.files.keys.where((k) => k.startsWith('$cloudBase/pending/')),
        isEmpty,
      );
    });
  });

  group('later PRs (documented, not part of PR-1)', () {
    test(
      'PR-3: edits to different lorebooks merge without a conflict',
      () async {
        final cloud = SharedFakeCloud();
        final a = await seededDevice(cloud);
        final b = await syncedPeer('B', cloud);
        a.lorebooks.data['LA'] = lorebook('LA');
        b.lorebooks.data['LB'] = lorebook('LB');
        await a.fullSync();
        expect(await b.fullSync(), isEmpty);
        expect(cloud.singletonIds('lorebooks'), ['L1', 'L2', 'LA', 'LB']);
      },
      skip: 'PR-3: item-level merge of collection singletons',
    );

    test(
      'PR-2 (5d): a deleted character is removed on a synced peer',
      () async {
        final cloud = SharedFakeCloud();
        final a = await seededDevice(cloud);
        final b = await syncedPeer('B', cloud);
        await a.deleteCharacter('X');
        await a.push();
        await b.pull();
        expect(b.characterIds, isEmpty);
      },
      skip: 'PR-2: durable deletion tombstones',
    );

    test(
      'PR-2 (5e): a peer does not resurrect a deleted character',
      () async {
        final cloud = SharedFakeCloud();
        final a = await seededDevice(cloud);
        final b = await syncedPeer('B', cloud);
        await a.deleteCharacter('X');
        await a.push();
        await b.fullSync();
        await a.pull();
        expect(a.characterIds, isEmpty);
      },
      skip: 'PR-2: durable deletion tombstones',
    );
  });

  group('14 · interrupted publication recovery', () {
    String pending(SharedFakeCloud c) =>
        c.files.keys.singleWhere((k) => k.startsWith('$cloudBase/pending/'));
    void checkApiHash(SharedFakeCloud c) {
      expect(
        c.manifest!.entries[entryKey('api_presets', 'api_presets')]!.hash,
        SyncSerialization.computeSyncHash(
          c.read('api_presets', 'api_presets')!['items'],
        ),
      );
    }

    Future<void> interrupt(
      Device d,
      SharedFakeCloud c, {
      bool apiKeys = false,
    }) async {
      c.uploadFailures.add(cloudPath('manifest', 'manifest'));
      await expectLater(d.push(includeApiKeys: apiKeys), throwsA(anything));
      c.uploadFailures.clear();
    }

    test(
      'first push interrupted before any local manifest accepts later edits',
      () async {
        final c = SharedFakeCloud();
        final a = Device('A', c);
        a.lorebooks.data['LA'] = lorebook('LA');
        await interrupt(a, c);
        a.lorebooks.data['LB'] = lorebook('LB');
        expect((await a.push()).needsPull, 0);
        expect(c.singletonIds('lorebooks'), ['LA', 'LB']);
        expect(await a.pull(), isEmpty);
      },
    );

    test('older notices recover embedding keys without a mode field', () async {
      final c = SharedFakeCloud();
      final a = await seededDevice(c);
      final b = await syncedPeer('B', c);
      a.apiConfigs.data['P2'] = api(
        'P2',
      ).copyWith(embeddingApiKey: 'private-data');
      await interrupt(a, c, apiKeys: true);
      final path = pending(c);
      final notice = jsonDecode(c.files[path]!) as Map;
      expect(c.files[path], isNot(contains('private-data')));
      (notice['changes'][entryKey('api_presets', 'api_presets')] as Map).remove(
        'apiKeysIncluded',
      );
      notice.remove('changesHash');
      notice['changes'][entryKey(
            'api_presets',
            'api_presets',
          )]['entry']['hash'] =
          'a' * 64;
      c.files[path] = jsonEncode(notice);
      await b.push();
      expect(c.manifest!.apiKeysIncluded, isTrue);
      checkApiHash(c);
    });

    test(
      'a local conflict choice cannot replace a later interrupted edit',
      () async {
        final c = SharedFakeCloud();
        final a = await seededDevice(c);
        final b = await syncedPeer('B', c);
        a.lorebooks.data['LA'] = lorebook('LA');
        await a.push();
        b.lorebooks.data['LB'] = lorebook('LB');
        expect(keys(await b.pull()), [entryKey('lorebooks', 'lorebooks')]);
        a.lorebooks.data['LA2'] = lorebook('LA2');
        await interrupt(a, c);
        await b.resolveAll('local');
        expect(c.singletonIds('lorebooks'), contains('LA2'));
        expect(keys(await b.pull()), [entryKey('lorebooks', 'lorebooks')]);
        await b.resolveAll('cloud');
        expect(b.lorebookIds, contains('LA2'));
        expect(await b.fullSync(), isEmpty);
      },
    );

    test('two interrupted pushes from copied IDs', () async {
      final c = SharedFakeCloud();
      final a = await seededDevice(c);
      final b = Device('B', c)
        ..prefs['gz_sync_device_id'] = a.prefs['gz_sync_device_id']!;
      expect(await b.pull(), isEmpty);
      a.lorebooks.data['LA'] = lorebook('LA');
      await interrupt(a, c);
      b.characters.data['Y'] = character('Y', updatedAt: nowMs());
      await interrupt(b, c);
      expect(
        c.files.keys.where((k) => k.startsWith('$cloudBase/pending/')),
        hasLength(2),
      );
      expect(c.singletonIds('lorebooks'), contains('LA'));
      await b.push();
      expect(c.singletonIds('lorebooks'), contains('LA'));
    });
    test('API key flag after recovery', () async {
      final c = SharedFakeCloud();
      final a = await seededDevice(c);
      final b = await syncedPeer('B', c);
      a.prefs[SyncSerialization.includeApiKeysPrefKey] = true;
      a.apiConfigs.data['P2'] = api('P2').copyWith(apiKey: 'test-key');
      await interrupt(a, c, apiKeys: true);
      expect(c.files[pending(c)], isNot(contains('test-key')));
      expect(
        c.read('api_presets', 'api_presets').toString(),
        contains('test-key'),
      );
      await b.push();
      expect(
        c.read('api_presets', 'api_presets').toString(),
        contains('test-key'),
      );
      expect(c.manifest!.apiKeysIncluded, isTrue);
      checkApiHash(c);
    });
    test('broken notice', () async {
      final c = SharedFakeCloud();
      final a = await seededDevice(c);
      final b = await syncedPeer('B', c);
      a.lorebooks.data['LA'] = lorebook('LA');
      await interrupt(a, c);
      final path = c.files.keys.singleWhere(
        (k) => k.startsWith('$cloudBase/pending/'),
      );
      final original = c.files[path]!;
      b.lorebooks.data['LB'] = lorebook('LB');
      for (final invalid in [
        '{',
        jsonEncode({...jsonDecode(original) as Map, 'version': 900}),
        jsonEncode({
          ...jsonDecode(original) as Map,
          'changes': <String, dynamic>{},
        }),
        original.replaceFirst('"fingerprint":"', '"fingerprint":"bad'),
      ]) {
        c.files[path] = invalid;
        final snapshot = Map.of(c.files);
        await expectLater(
          b.push(),
          throwsA(isA<SyncPublicationUnknownException>()),
        );
        await expectLater(
          b.pull(),
          throwsA(isA<SyncPublicationUnknownException>()),
        );
        expect(c.files, snapshot);
        expect(b.lorebookIds, contains('LB'));
      }
      c.files[path] = original;
      expect(keys(await b.pull()), [entryKey('lorebooks', 'lorebooks')]);
      await b.resolveEach('cloud');
      expect(await b.fullSync(), isEmpty);
      expect(c.singletonIds('lorebooks'), contains('LA'));
    });
    test('local disappears after announcement', () async {
      final c = SharedFakeCloud();
      final a = await seededDevice(c);
      a.characters.data['Z'] = character('Z', updatedAt: nowMs());
      c.afterUpload = (p) {
        if (p.startsWith('$cloudBase/pending/')) a.characters.data.remove('Z');
      };
      await a.push();
      expect(c.read('character', 'Z'), isNull);
      expect(
        c.manifest!.entries.containsKey(entryKey('character', 'Z')),
        isFalse,
      );
    });

    test(
      'copied ID pull keeps a conflict while retrying consecutive local failures',
      () async {
        final c = SharedFakeCloud();
        final a = await seededDevice(c);
        final b = Device('B', c)
          ..prefs['gz_sync_device_id'] = a.prefs['gz_sync_device_id']!;
        await b.pull();
        a.lorebooks.data['LA'] = lorebook('LA');
        await interrupt(a, c);
        final foreign = pending(c);
        b.characters.data['Y'] = character('Y');
        await interrupt(b, c);
        b.presets.data['R2'] = preset('R2');
        await interrupt(b, c);
        b.characters.data['Y'] = character('Y', name: 'later');
        b.lorebooks.data['LB'] = lorebook('LB');
        expect(keys(await b.pull()), [entryKey('lorebooks', 'lorebooks')]);
        await b.resolveAll('local');
        expect(c.read('character', 'Y')!['name'], 'later');
        expect(c.singletonIds('lorebooks'), contains('LB'));
        expect(pending(c), foreign);
        expect(await b.fullSync(), isEmpty);
        expect(keys(await a.pull()), [entryKey('lorebooks', 'lorebooks')]);
      },
    );

    test(
      'unreadable notice or payload stops both directions without leaking errors',
      () async {
        final c = SharedFakeCloud();
        final a = await seededDevice(c);
        final b = await syncedPeer('B', c);
        a.lorebooks.data['LA'] = lorebook('LA');
        await interrupt(a, c);
        for (final path in [pending(c), cloudPath('lorebooks', 'lorebooks')]) {
          c.downloadFailures.add(path);
          final safe = throwsA(
            isA<SyncPublicationUnknownException>().having(
              (e) => e.toString(),
              'safe retry instructions',
              allOf(contains('Retry'), isNot(contains('private-data'))),
            ),
          );
          await expectLater(b.pull(), safe);
          await expectLater(b.push(), safe);
          c.downloadFailures.clear();
        }
        expect(await b.fullSync(), isEmpty);
        expect(b.lorebookIds, contains('LA'));
      },
    );

    test(
      'interrupted stripped upload clears the old flag and recovers the actual hash',
      () async {
        final c = SharedFakeCloud();
        final a = await seededDevice(c);
        a.apiConfigs.data['P1'] = api(
          'P1',
        ).copyWith(embeddingApiKey: 'private-data');
        await a.push(includeApiKeys: true);
        checkApiHash(c);
        expect(c.manifest!.apiKeysIncluded, isTrue);
        final b = await syncedPeer('B', c);
        a.apiConfigs.data['P2'] = api('P2');
        await interrupt(a, c);
        await b.push();
        expect(c.manifest!.apiKeysIncluded, isFalse);
        expect(
          c.read('api_presets', 'api_presets').toString(),
          isNot(contains('private-data')),
        );
        checkApiHash(c);
      },
    );

    for (final include in [true, false]) {
      test(
        'skipped API upload preserves previous flag and hash when requested mode is $include',
        () async {
          final c = SharedFakeCloud();
          final a = await seededDevice(c);
          a.apiConfigs.data['P1'] = api('P1').copyWith(apiKey: 'private-data');
          a.prefs[SyncSerialization.includeApiKeysPrefKey] = !include;
          await a.push(includeApiKeys: !include);
          final before = c.files[cloudPath('api_presets', 'api_presets')];
          a.prefs[SyncSerialization.includeApiKeysPrefKey] = include;
          a.apiConfigs.data['P2'] = api('P2');
          c.afterUpload = (path) {
            if (path.startsWith('$cloudBase/pending/')) {
              expect(c.files[path], isNot(contains('private-data')));
              a.apiConfigs.data['P3'] = api('P3');
            }
          };
          await a.push(includeApiKeys: include);
          expect(c.manifest!.apiKeysIncluded, !include);
          expect(c.files[cloudPath('api_presets', 'api_presets')], before);
          checkApiHash(c);
          c.afterUpload = null;
          await a.push(includeApiKeys: include);
          expect(c.manifest!.apiKeysIncluded, include);
          checkApiHash(c);
        },
      );
    }

    for (final before in [true, false]) {
      test(
        'existing character disappears ${before ? "before" : "after"} notice and retains old base',
        () async {
          final c = SharedFakeCloud();
          final a = await seededDevice(c);
          final key = entryKey('character', 'X');
          final original = c.manifest!.entries[key]!.hash;
          a.characters.data['X'] = character('X', name: 'edit');
          if (before) {
            c.beforeList = (path) {
              if (path != '$cloudBase/pending') a.characters.data.remove('X');
            };
          } else {
            c.afterUpload = (path) {
              if (path.startsWith('$cloudBase/pending/')) {
                a.characters.data.remove('X');
              }
            };
          }
          expect((await a.push()).uploaded, 0);
          expect(c.read('character', 'X')!['name'], 'X');
          expect(c.manifest!.entries[key]!.hash, original);
          c.beforeList = null;
          c.afterUpload = null;
          a.characters.data['X'] = character('X', name: 'retry');
          await a.push();
          expect(c.read('character', 'X')!['name'], 'retry');
          expect((await a.push()).uploaded, 0);
        },
      );
    }
    test(
      'change between planning and notice never publishes a stale hash',
      () async {
        final c = SharedFakeCloud();
        final a = await seededDevice(c);
        a.lorebooks.data['LA'] = lorebook('LA');
        c.beforeList = (path) {
          if (path != '$cloudBase/pending') {
            a.lorebooks.data['LB'] = lorebook('LB');
          }
        };
        await a.push();
        expect(c.singletonIds('lorebooks'), ['L1', 'L2']);
        c.beforeList = null;
        await a.push();
        expect(
          c.manifest!.entries[entryKey('lorebooks', 'lorebooks')]!.hash,
          SyncSerialization.computeSyncHash(
            c.read('lorebooks', 'lorebooks')!['items'],
          ),
        );
        expect(c.singletonIds('lorebooks'), containsAll(['LA', 'LB']));
      },
    );
  });
}
