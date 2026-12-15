import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every added string exists in both languages with the same slots', () {
    Map<String, dynamic> read(String l) =>
        jsonDecode(
              File('test/k8/chat_data/translations/$l.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    final en = read('en'), ru = read('ru');
    expect(ru.keys.toSet(), en.keys.toSet());
    final slot = RegExp(r'\{\w*\}');
    for (final key in en.keys) {
      Set<String> slots(Object? s) => {
        for (final m in slot.allMatches('$s')) m.group(0)!,
      };
      expect(slots(ru[key]), slots(en[key]), reason: key);
    }
  });
}
