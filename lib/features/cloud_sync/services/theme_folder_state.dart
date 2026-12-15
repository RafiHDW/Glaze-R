import 'dart:convert';

/// One theme folder as synced: a live folder or a deletion tombstone.
///
/// [version] is the last-writer-wins clock, in seconds. For a live folder it is
/// the row's `updatedAt` (bumped by create and rename); for a tombstone it is
/// the moment this device first saw the folder gone.
class ThemeFolderRecord {
  final String id;
  final String name;
  final String? color;
  final int sortOrder;
  final int createdAt;
  final int version;
  final bool deleted;

  const ThemeFolderRecord({
    required this.id,
    this.name = '',
    this.color,
    this.sortOrder = 0,
    this.createdAt = 0,
    required this.version,
    this.deleted = false,
  });

  const ThemeFolderRecord.tombstone(this.id, this.version)
    : name = '',
      color = null,
      sortOrder = 0,
      createdAt = 0,
      deleted = true;

  bool sameContent(ThemeFolderRecord other) =>
      deleted == other.deleted &&
      (deleted ||
          (name == other.name &&
              color == other.color &&
              sortOrder == other.sortOrder &&
              createdAt == other.createdAt));

  Map<String, dynamic> toJson() => deleted
      ? {'folderId': id, 'version': version, 'deleted': true}
      : {
          'folderId': id,
          'name': name,
          'color': color,
          'sortOrder': sortOrder,
          'createdAt': createdAt,
          'version': version,
        };

  static ThemeFolderRecord? fromJson(Map<String, dynamic> json) {
    final id = json['folderId'];
    if (id is! String || id.isEmpty) return null;
    final version = _int(json['version']);
    if (json['deleted'] == true) {
      return ThemeFolderRecord.tombstone(id, version);
    }
    return ThemeFolderRecord(
      id: id,
      name: _str(json['name']) ?? '',
      color: _str(json['color']),
      sortOrder: _int(json['sortOrder']),
      createdAt: _int(json['createdAt']),
      version: version,
    );
  }
}

/// One folder membership as synced: present or removed.
class ThemeFolderMemberRecord {
  final String folderId;
  final String memberId;
  final int version;
  final bool deleted;

  const ThemeFolderMemberRecord({
    required this.folderId,
    required this.memberId,
    required this.version,
    this.deleted = false,
  });

  String get key => memberKey(folderId, memberId);

  static String memberKey(String folderId, String memberId) =>
      jsonEncode([folderId, memberId]);

  Map<String, dynamic> toJson() => {
    'folderId': folderId,
    'memberId': memberId,
    'version': version,
    if (deleted) 'deleted': true,
  };

  static ThemeFolderMemberRecord? fromJson(Map<String, dynamic> json) {
    final folderId = json['folderId'];
    final memberId = json['memberId'];
    if (folderId is! String || folderId.isEmpty) return null;
    if (memberId is! String || memberId.isEmpty) return null;
    return ThemeFolderMemberRecord(
      folderId: folderId,
      memberId: memberId,
      version: _int(json['version']),
      deleted: json['deleted'] == true,
    );
  }
}

/// Theme folders and memberships with per-item versions and tombstones.
///
/// Merging two states keeps, per folder and per membership, the record with the
/// higher version, so the result does not depend on which device syncs first
/// or on a cloud manifest that an older build rewrote. Ties resolve the same
/// way on every device: a tombstone wins, otherwise the larger encoded record.
class ThemeFolderState {
  final Map<String, ThemeFolderRecord> folders;
  final Map<String, ThemeFolderMemberRecord> members;

  const ThemeFolderState({this.folders = const {}, this.members = const {}});

  static const empty = ThemeFolderState();

  Iterable<ThemeFolderRecord> get liveFolders =>
      folders.values.where((f) => !f.deleted);

  /// Live memberships whose folder is live too.
  Iterable<ThemeFolderMemberRecord> get liveMembers => members.values.where(
    (m) => !m.deleted && folders[m.folderId]?.deleted == false,
  );

  ThemeFolderState merge(ThemeFolderState other) => ThemeFolderState(
    folders: _mergeMaps(folders, other.folders, _pickFolder),
    members: _mergeMaps(members, other.members, _pickMember),
  );

  /// Drops tombstones older than [cutoff] (seconds). A device that stays
  /// offline for longer could bring such an item back.
  ThemeFolderState pruneTombstones(int cutoff) => ThemeFolderState(
    folders: {
      for (final e in folders.entries)
        if (!e.value.deleted || e.value.version >= cutoff) e.key: e.value,
    },
    members: {
      for (final e in members.entries)
        if (!e.value.deleted || e.value.version >= cutoff) e.key: e.value,
    },
  );

  /// Canonical payload: sorted, so equal states hash equally.
  Map<String, dynamic> toJson() {
    final folderList = folders.values.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final memberList = members.values.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return {
      '__themeFolders': 1,
      'folders': [for (final f in folderList) f.toJson()],
      'members': [for (final m in memberList) m.toJson()],
    };
  }

  /// Format marker of the payload ([toJson]).
  static const formatVersion = 1;

  /// Whether [json] is a payload from a newer build: its format marker is an
  /// integer above [formatVersion]. Such a file is not damaged, only
  /// unreadable here, and this build must never replace it, whatever the
  /// manifest says about it.
  static bool isNewerFormat(Object? json) {
    if (json is! Map<String, dynamic>) return false;
    final marker = json['__themeFolders'];
    return marker is int && marker > formatVersion;
  }

  /// The state in [json], or null when [json] is not a well-formed payload of
  /// this format: no format marker or another one ([isNewerFormat] tells a
  /// newer one apart), `folders` or `members` not a list, or any record with
  /// a missing ID or a field of the wrong type. Unlike [fromJson], nothing is
  /// skipped: a damaged history must not be read as one with fewer
  /// deletions. Unknown extra fields are allowed.
  static ThemeFolderState? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    if (json['__themeFolders'] != formatVersion) return null;
    final rawFolders = json['folders'];
    final rawMembers = json['members'];
    if (rawFolders is! List || rawMembers is! List) return null;
    if (!rawFolders.every(_validFolder)) return null;
    if (!rawMembers.every(_validMember)) return null;
    return fromJson(json);
  }

  static bool _validFolder(Object? raw) {
    if (raw is! Map<String, dynamic>) return false;
    final id = raw['folderId'];
    if (id is! String || id.isEmpty) return false;
    if (raw['version'] is! int) return false;
    final deleted = raw['deleted'];
    if (deleted != null && deleted is! bool) return false;
    if (deleted == true) return true;
    return raw['name'] is String &&
        (raw['color'] == null || raw['color'] is String) &&
        raw['sortOrder'] is int &&
        raw['createdAt'] is int;
  }

  static bool _validMember(Object? raw) {
    if (raw is! Map<String, dynamic>) return false;
    final folderId = raw['folderId'];
    final memberId = raw['memberId'];
    final deleted = raw['deleted'];
    return folderId is String &&
        folderId.isNotEmpty &&
        memberId is String &&
        memberId.isNotEmpty &&
        raw['version'] is int &&
        (deleted == null || deleted is bool);
  }

  /// Lenient reader: skips records it cannot use. For trusted input only;
  /// history from storage or the cloud goes through [tryParse].
  static ThemeFolderState fromJson(Map<String, dynamic>? json) {
    if (json == null) return empty;
    final folders = <String, ThemeFolderRecord>{};
    for (final raw in _maps(json['folders'])) {
      final record = ThemeFolderRecord.fromJson(raw);
      if (record == null) continue;
      final existing = folders[record.id];
      folders[record.id] = existing == null
          ? record
          : _pickFolder(existing, record);
    }
    final members = <String, ThemeFolderMemberRecord>{};
    for (final raw in _maps(json['members'])) {
      final record = ThemeFolderMemberRecord.fromJson(raw);
      if (record == null) continue;
      final existing = members[record.key];
      members[record.key] = existing == null
          ? record
          : _pickMember(existing, record);
    }
    return ThemeFolderState(folders: folders, members: members);
  }

  /// Theme rows that a build without this singleton mirrors into the generic
  /// `folders` payload. Absence there never means deletion, so only live
  /// records come out of it.
  static ThemeFolderState fromFoldersMirror(Map<String, dynamic>? payload) {
    if (payload == null) return empty;
    final folders = <String, ThemeFolderRecord>{};
    for (final raw in _maps(payload['genericFolders'])) {
      if (raw['domain'] != 'theme') continue;
      final id = raw['folderId'];
      if (id is! String || id.isEmpty) continue;
      final record = ThemeFolderRecord(
        id: id,
        name: _str(raw['name']) ?? '',
        color: _str(raw['color']),
        sortOrder: _int(raw['sortOrder']),
        createdAt: _int(raw['createdAt']),
        version: _int(raw['updatedAt']),
      );
      final existing = folders[id];
      folders[id] = existing == null ? record : _pickFolder(existing, record);
    }
    final members = <String, ThemeFolderMemberRecord>{};
    for (final raw in _maps(payload['genericMembers'])) {
      final folderId = raw['folderId'];
      final memberId = raw['memberId'];
      if (folderId is! String || !folders.containsKey(folderId)) continue;
      if (memberId is! String || memberId.isEmpty) continue;
      final record = ThemeFolderMemberRecord(
        folderId: folderId,
        memberId: memberId,
        version: _int(raw['addedAt']),
      );
      final existing = members[record.key];
      members[record.key] = existing == null
          ? record
          : _pickMember(existing, record);
    }
    return ThemeFolderState(folders: folders, members: members);
  }

  static Map<String, T> _mergeMaps<T>(
    Map<String, T> a,
    Map<String, T> b,
    T Function(T, T) pick,
  ) {
    final out = Map<String, T>.of(a);
    b.forEach((key, value) {
      final existing = out[key];
      out[key] = existing == null ? value : pick(existing, value);
    });
    return out;
  }

  static ThemeFolderRecord _pickFolder(
    ThemeFolderRecord a,
    ThemeFolderRecord b,
  ) {
    if (a.version != b.version) return a.version > b.version ? a : b;
    if (a.deleted != b.deleted) return a.deleted ? a : b;
    return jsonEncode(a.toJson()).compareTo(jsonEncode(b.toJson())) >= 0
        ? a
        : b;
  }

  static ThemeFolderMemberRecord _pickMember(
    ThemeFolderMemberRecord a,
    ThemeFolderMemberRecord b,
  ) {
    if (a.version != b.version) return a.version > b.version ? a : b;
    return a.deleted ? a : b;
  }
}

int _int(Object? value) =>
    value is int ? value : (value is num ? value.toInt() : 0);

Iterable<Map<String, dynamic>> _maps(Object? value) =>
    value is List ? value.whereType<Map<String, dynamic>>() : const [];

String? _str(Object? value) => value is String ? value : null;
