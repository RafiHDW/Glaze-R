import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/llm/retrieval_timing.dart';

void main() {
  group('RetrievalTiming', () {
    test('names every part, off parts and timeouts included', () async {
      final timing = RetrievalTiming('s1')..retrievalStarted();
      final memory = timing.part('memory', Future.value(1), active: false);
      final lorebook = timing.part('lorebook', Future.value(2), active: true);
      timing.timedOut('recall');
      final recall = timing.part('recall', Future.value(3), active: true);
      await Future.wait([memory, lorebook, recall]);

      final line = timing.describe();
      expect(line, startsWith('[retrieval] session=s1 preparingMs='));
      expect(line, contains('memory=off'));
      expect(line, matches(RegExp(r'lorebook=\d+ms ')));
      expect(line, matches(RegExp(r'recall=\d+ms\(timeout\)')));
      expect(line, contains('totalMs='));
      expect(line, isNot(contains('aborted')));
    });

    test('a part still running when the turn stops reads unfinished', () {
      final timing = RetrievalTiming('s1')..retrievalStarted();
      timing.part('recall', Completer<void>().future, active: true);

      final line = timing.describe(aborted: true);
      expect(line, contains('recall=unfinished'));
      expect(line, endsWith(' aborted'));
    });
  });
}
