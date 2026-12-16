import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/cloud_sync/services/sync_push_plan.dart';
import 'package:glaze_flutter/features/cloud_sync/sync_models.dart';

SyncManifestEntry e(String hash, {int at = 100, bool deleted = false}) =>
    SyncManifestEntry(
      type: 'lorebooks',
      id: 'lorebooks',
      path: 'p',
      updatedAt: at,
      hash: hash,
      deleted: deleted,
    );

void main() {
  group('push', () {
    SyncPushAction push(String local, String? cloud, String? base) =>
        SyncPushPlan.push(
          local: e(local),
          cloud: cloud == null ? null : e(cloud),
          base: base == null ? null : e(base),
        );

    test('three-way table', () {
      // local, cloud, base
      expect(push('L', 'B', 'B'), SyncPushAction.upload);
      expect(push('B', 'C', 'B'), SyncPushAction.skipCloudNewer);
      expect(push('L', 'C', 'B'), SyncPushAction.skipDiverged);
      expect(push('X', 'X', 'B'), SyncPushAction.equal);
      expect(push('X', 'X', null), SyncPushAction.equal);
      expect(push('L', 'C', null), SyncPushAction.skipNoBase);
    });

    test('absence permits upload but an unseen tombstone blocks it', () {
      expect(push('L', null, 'B'), SyncPushAction.upload);
      expect(push('L', null, null), SyncPushAction.upload);
      expect(
        SyncPushPlan.push(
          local: e('L'),
          cloud: e('C', deleted: true),
          base: null,
        ),
        SyncPushAction.skipNoBase,
      );
    });

    test('a deleted base counts as none', () {
      expect(
        SyncPushPlan.push(
          local: e('L'),
          cloud: e('C'),
          base: e('C', deleted: true),
        ),
        SyncPushAction.skipNoBase,
      );
    });

    test('timestamps decide nothing', () {
      expect(
        SyncPushPlan.push(
          local: e('B', at: 9e12.toInt()),
          cloud: e('C', at: 0),
          base: e('B'),
        ),
        SyncPushAction.skipCloudNewer,
      );
      expect(
        SyncPushPlan.push(
          local: e('L', at: 0),
          cloud: e('B', at: 9e12.toInt()),
          base: e('B'),
        ),
        SyncPushAction.upload,
      );
    });

    test('needsPull covers exactly the skips', () {
      expect(
        [
          for (final a in SyncPushAction.values)
            if (a.needsPull) a,
        ],
        [
          SyncPushAction.skipCloudNewer,
          SyncPushAction.skipDiverged,
          SyncPushAction.skipNoBase,
        ],
      );
    });
  });

  group('delete', () {
    test('deletes only the cloud version this device synced', () {
      expect(
        SyncPushPlan.delete(cloud: e('B'), base: e('B')),
        SyncDeleteAction.deleteCloud,
      );
      expect(
        SyncPushPlan.delete(cloud: e('C'), base: e('B')),
        SyncDeleteAction.keepCloud,
      );
      // Never synced here: no common base, so nothing to delete it against.
      expect(
        SyncPushPlan.delete(cloud: e('C'), base: null),
        SyncDeleteAction.keepCloud,
      );
      expect(
        SyncPushPlan.delete(cloud: e('C'), base: e('', deleted: true)),
        SyncDeleteAction.keepCloud,
      );
      expect(
        SyncPushPlan.delete(cloud: null, base: e('B')),
        SyncDeleteAction.nothing,
      );
    });
  });

  group('absent locally', () {
    test('drops only the version this device synced', () {
      expect(SyncPushPlan.dropAbsent(cloud: e('B'), base: e('B')), isTrue);
      expect(SyncPushPlan.dropAbsent(cloud: e('C'), base: e('B')), isFalse);
      expect(SyncPushPlan.dropAbsent(cloud: e('C'), base: null), isFalse);
      expect(
        SyncPushPlan.dropAbsent(cloud: e('C', deleted: true), base: null),
        isFalse,
      );
    });
  });

  group('pull', () {
    SyncPullAction pull(
      String? local,
      String cloud,
      String? base, {
      int localAt = 100,
      int cloudAt = 100,
      bool holdsData = true,
    }) => SyncPushPlan.pull(
      local: local == null ? null : e(local, at: localAt),
      cloud: e(cloud, at: cloudAt),
      base: base == null ? null : e(base),
      localHoldsData: holdsData,
    );

    test('three-way table', () {
      expect(pull('X', 'X', 'B'), SyncPullAction.current);
      expect(pull('L', 'B', 'B'), SyncPullAction.keepLocal);
      expect(pull('B', 'C', 'B'), SyncPullAction.pull);
      expect(pull('L', 'C', 'B'), SyncPullAction.conflict);
      expect(pull(null, 'C', 'B'), SyncPullAction.pull);
    });

    test('divergence is a conflict whatever the timestamps', () {
      expect(
        pull('L', 'C', 'B', localAt: 1, cloudAt: 9),
        SyncPullAction.conflict,
      );
      expect(
        pull('L', 'C', 'B', localAt: 9, cloudAt: 9),
        SyncPullAction.conflict,
      );
      expect(
        pull('L', 'C', 'B', localAt: 0, cloudAt: 0),
        SyncPullAction.conflict,
      );
    });

    test('an unchanged local copy recorded newer than the cloud is asked '
        'about (older builds\' bases)', () {
      expect(
        pull('B', 'C', 'B', localAt: 9, cloudAt: 1),
        SyncPullAction.conflict,
      );
      expect(pull('B', 'C', 'B', localAt: 1, cloudAt: 9), SyncPullAction.pull);
      expect(pull('B', 'C', 'B', localAt: 0, cloudAt: 0), SyncPullAction.pull);
    });

    test('without a base: local data is asked about whatever the '
        'timestamps, an empty copy hydrates', () {
      expect(
        pull('L', 'C', null, localAt: 9, cloudAt: 1),
        SyncPullAction.conflict,
      );
      expect(
        pull('L', 'C', null, localAt: 1, cloudAt: 9),
        SyncPullAction.conflict,
      );
      expect(
        pull('L', 'C', null, localAt: 0, cloudAt: 0),
        SyncPullAction.conflict,
      );
      expect(
        pull('E', 'C', null, localAt: 9, cloudAt: 1, holdsData: false),
        SyncPullAction.pull,
      );
      expect(pull(null, 'C', null), SyncPullAction.pull);
      expect(pull('C', 'C', null), SyncPullAction.current);
    });

    test('pull preserves a pending deletion against its base', () {
      expect(
        SyncPushPlan.pull(
          local: e('', deleted: true),
          cloud: e('C'),
          base: e('C'),
          localHoldsData: true,
        ),
        SyncPullAction.keepLocal,
      );
    });

    test('a cloud tombstone over an unchanged copy is applied, over an '
        'edited one asked about', () {
      expect(
        SyncPushPlan.pull(
          local: e('B'),
          cloud: e('', deleted: true),
          base: e('B'),
          localHoldsData: true,
        ),
        SyncPullAction.pull,
      );
      expect(
        SyncPushPlan.pull(
          local: e('L'),
          cloud: e('', deleted: true),
          base: e('B'),
          localHoldsData: true,
        ),
        SyncPullAction.conflict,
      );
    });
  });

  group('scoped', () {
    test('push', () {
      expect(
        SyncPushPlan.pushScoped(local: 's', cloud: 's', base: null),
        SyncPushAction.upload,
      );
      expect(
        SyncPushPlan.pushScoped(local: 'l', cloud: 'c', base: null),
        isNull,
      );
      expect(
        SyncPushPlan.pushScoped(local: 'l', cloud: 'b', base: 'b'),
        SyncPushAction.upload,
      );
      expect(
        SyncPushPlan.pushScoped(local: 'b', cloud: 'c', base: 'b'),
        SyncPushAction.skipCloudNewer,
      );
      expect(
        SyncPushPlan.pushScoped(local: 'l', cloud: 'c', base: 'b'),
        SyncPushAction.skipDiverged,
      );
    });

    test('pull', () {
      expect(
        SyncPushPlan.pullScoped(local: 's', cloud: 's', base: null),
        SyncPullAction.adoptCloudBase,
      );
      expect(
        SyncPushPlan.pullScoped(local: 'l', cloud: 'c', base: null),
        isNull,
      );
      expect(
        SyncPushPlan.pullScoped(local: 'l', cloud: 'b', base: 'b'),
        SyncPullAction.keepLocal,
      );
      expect(
        SyncPushPlan.pullScoped(local: 'b', cloud: 'c', base: 'b'),
        SyncPullAction.pull,
      );
      expect(
        SyncPushPlan.pullScoped(local: 'l', cloud: 'c', base: 'b'),
        SyncPullAction.conflict,
      );
    });
  });
}
