import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/application/sync_repo_interfaces.dart';
import '../services/theme_folder_state.dart';

/// Device-local slots that hold the theme folder sync history.
///
/// The history is written to two slots in turn ([ThemeFolderJournal.primary],
/// then [ThemeFolderJournal.mirror]), so one damaged slot never loses it.
abstract class ThemeFolderSyncStateStorage {
  Future<String?> read(String slot);
  Future<void> write(String slot, String value);
}

class PrefsThemeFolderSyncStateStorage implements ThemeFolderSyncStateStorage {
  static const key = 'gz_sync_theme_folders_v1';

  const PrefsThemeFolderSyncStateStorage();

  static String keyFor(String slot) =>
      slot == ThemeFolderJournal.primary ? key : '${key}_$slot';

  @override
  Future<String?> read(String slot) async =>
      (await SharedPreferences.getInstance()).getString(keyFor(slot));

  @override
  Future<void> write(String slot, String value) async {
    final ok = await (await SharedPreferences.getInstance()).setString(
      keyFor(slot),
      value,
    );
    if (!ok) {
      throw ThemeFolderSyncStateException(
        'Could not save the theme folder sync history.',
      );
    }
  }
}

/// One saved point of the history.
///
/// [state] is the last state the database is known to match. While a merge is
/// being written, [pending] is the state it writes: if the app stops between
/// the database commit and the next save, the next run compares the database
/// with both to learn which one it holds.
class ThemeFolderJournalEntry {
  final int seq;
  final ThemeFolderState state;
  final ThemeFolderState? pending;

  const ThemeFolderJournalEntry(this.seq, this.state, {this.pending});

  static const empty = ThemeFolderJournalEntry(0, ThemeFolderState.empty);

  Map<String, dynamic> toJson() => {
    'seq': seq,
    'state': state.toJson(),
    if (pending != null) 'pending': pending!.toJson(),
  };
}

/// Reads and writes [ThemeFolderJournalEntry] records with a sequence number,
/// in both slots. Loading takes the newest readable slot. When neither slot
/// can be read, the raw values are kept in [quarantine], the history starts
/// again empty and loading throws once, so the user learns that local theme
/// folder deletions not yet synced may come back.
class ThemeFolderJournal {
  static const primary = 'state';
  static const mirror = 'mirror';
  static const quarantine = 'corrupt';

  final ThemeFolderSyncStateStorage _storage;
  int _seq = 0;

  ThemeFolderJournal(this._storage);

  Future<ThemeFolderJournalEntry> load() async {
    final rawPrimary = await _storage.read(primary);
    final rawMirror = await _storage.read(mirror);
    final a = _decode(rawPrimary);
    final b = _decode(rawMirror);
    final valid = [a, b].whereType<ThemeFolderJournalEntry>().toList();
    if (valid.isNotEmpty) {
      valid.sort((x, y) => y.seq.compareTo(x.seq));
      _seq = valid.first.seq;
      return valid.first;
    }
    final damaged = _isPresent(rawPrimary) || _isPresent(rawMirror);
    if (!damaged) {
      _seq = 0;
      return ThemeFolderJournalEntry.empty;
    }
    await _storage.write(
      quarantine,
      jsonEncode({primary: rawPrimary, mirror: rawMirror}),
    );
    _seq = 0;
    await save(ThemeFolderState.empty);
    throw ThemeFolderSyncStateException(
      'The saved sync history was damaged and has been reset. Theme folders '
      'deleted on this device since the last sync may come back; delete them '
      'again, then sync.',
    );
  }

  /// Writes the next entry to both slots. A failed write throws.
  Future<void> save(ThemeFolderState state, {ThemeFolderState? pending}) async {
    final entry = ThemeFolderJournalEntry(_seq + 1, state, pending: pending);
    final json = jsonEncode(entry.toJson());
    await _storage.write(primary, json);
    _seq = entry.seq;
    await _storage.write(mirror, json);
  }

  static bool _isPresent(String? raw) => raw != null && raw.isNotEmpty;

  /// Null when the slot is empty or is not a well-formed record: invalid
  /// JSON, a missing or mistyped field, or a state that
  /// [ThemeFolderState.tryParse] rejects. Each slot is checked on its own, so
  /// one bad record never hides a good one in the other slot.
  static ThemeFolderJournalEntry? _decode(String? raw) {
    if (!_isPresent(raw)) return null;
    final Object? json;
    try {
      json = jsonDecode(raw!);
    } on FormatException {
      return null;
    }
    if (json is! Map<String, dynamic>) return null;
    final seq = json['seq'] ?? 0; // 887e5bfa records had no sequence.
    if (seq is! int) return null;
    final state = ThemeFolderState.tryParse(json['state']);
    if (state == null) return null;
    final rawPending = json['pending'];
    final pending = rawPending == null
        ? null
        : ThemeFolderState.tryParse(rawPending);
    if (rawPending != null && pending == null) return null;
    return ThemeFolderJournalEntry(seq, state, pending: pending);
  }
}
