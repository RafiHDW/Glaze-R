import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/features/cloud_sync/cloud_adapter.dart';
import 'package:glaze_flutter/features/cloud_sync/services/gdrive/gdrive_files.dart';
import 'package:glaze_flutter/features/cloud_sync/services/gdrive/gdrive_folders.dart';
import 'package:glaze_flutter/features/cloud_sync/sync_models.dart';

/// Answers Drive requests from [respond]; nothing leaves the process.
class _FakeDrive implements HttpClientAdapter {
  _FakeDrive(this.respond);

  (int, Object) Function(RequestOptions request) respond;
  final requests = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options.method);
    final (status, body) = respond(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// A Drive whose lookups come back empty or fail must not look the same: a
/// push that takes a failed read for an empty cloud writes over it.
void main() {
  final path = cloudPath(usageStatsType, usageStatsType);

  (GDriveFiles, _FakeDrive) drive(
    (int, Object) Function(RequestOptions request) respond,
  ) {
    final fake = _FakeDrive(respond);
    final dio = Dio()..httpClientAdapter = fake;
    Future<String> token() async => 'test-token';
    return (GDriveFiles(GDriveFolders(token, dio: dio), token, dio: dio), fake);
  }

  bool isFolderQuery(RequestOptions r) =>
      '${r.queryParameters['q']}'.contains('mimeType');

  const folder = {
    'files': [
      {'id': 'folder', 'name': cloudRootFolderName},
    ],
  };

  test('a file that is not there is reported as missing', () async {
    final (files, _) = drive(
      (r) => (200, isFolderQuery(r) ? folder : {'files': <Object>[]}),
    );
    await expectLater(
      files.download(path),
      throwsA(isA<CloudFileNotFoundException>()),
    );
  });

  test('a failed file lookup is an error, not a missing file', () async {
    final (files, fake) = drive(
      (r) => isFolderQuery(r) ? (200, folder) : (503, <String, Object>{}),
    );
    await expectLater(files.download(path), throwsA(isA<DioException>()));
    await expectLater(files.upload(path, '{}'), throwsA(isA<DioException>()));
    expect(fake.requests, isNot(contains('POST')), reason: 'no duplicate file');
  });

  test('a failed folder lookup does not start an empty folder', () async {
    final (files, fake) = drive(
      (r) => r.method == 'GET'
          ? (500, <String, Object>{})
          : (200, {'id': 'second-folder'}),
    );
    await expectLater(files.download(path), throwsA(isA<DioException>()));
    expect(fake.requests, isNot(contains('POST')));
  });
}
