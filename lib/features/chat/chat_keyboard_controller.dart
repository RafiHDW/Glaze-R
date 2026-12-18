import 'dart:async';

import 'package:flutter/widgets.dart';

const String kKeyboardHeightPref = 'chat_last_keyboard_height';
const double _kDefaultKeyboardHeight = 320;

/// The composer's focus, and the height the keyboard last settled at.
///
/// The chat reserves that height the moment the keyboard starts to rise, so
/// the message list moves once instead of once per frame.
class ChatKeyboardController extends ChangeNotifier {
  ChatKeyboardController({
    required this._readKeyboardHeight,
    required this._persistKeyboardHeight,
  });

  final FocusNode inputFocus = FocusNode(debugLabel: 'chat composer');
  final Future<double> Function() _readKeyboardHeight;
  final Future<void> Function(double) _persistKeyboardHeight;

  double _lastKeyboardHeight = _kDefaultKeyboardHeight;
  double _tempMaxHeight = 0;
  Timer? _heightTimer;
  bool _disposed = false;

  double get lastKeyboardHeight => _lastKeyboardHeight;

  Future<void> restoreKeyboardHeight() async {
    try {
      final saved = await _readKeyboardHeight();
      if (!_disposed && saved > 200 && _tempMaxHeight <= 200) {
        _lastKeyboardHeight = saved;
        notifyListeners();
      }
    } catch (_) {}
  }

  void handleKeyboardFrame(double keyboardHeight) {
    if (!inputFocus.hasFocus) {
      _tempMaxHeight = 0;
      return;
    }
    if (keyboardHeight <= 200 || keyboardHeight <= _tempMaxHeight) return;
    _tempMaxHeight = keyboardHeight;
    _heightTimer?.cancel();
    _heightTimer = Timer(const Duration(milliseconds: 300), () {
      if (_tempMaxHeight > 200 && _tempMaxHeight != _lastKeyboardHeight) {
        _lastKeyboardHeight = _tempMaxHeight;
        unawaited(_persistKeyboardHeight(_lastKeyboardHeight));
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _heightTimer?.cancel();
    inputFocus.dispose();
    super.dispose();
  }
}
