import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/catalog/services/catalog_http.dart';
import 'package:glaze_flutter/features/catalog/services/chub_provider.dart';

/// Answers every catalog request with [status] and [body].
class _Adapter implements HttpClientAdapter {
  _Adapter(this.status, this.body);

  final int status;
  final String body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    body,
    status,
    headers: {
      Headers.contentTypeHeader: ['text/html'],
    },
  );

  @override
  void close({bool force = false}) {}
}

/// chub.ai's region block page, as it answers the character endpoint.
const _blocked =
    '<!DOCTYPE html><html><head><title>Blocked</title></head><body>Blocked. '
    'You may be in a location we do not support.</body></html>';

void main() {
  test('a 403 without a key asks for sign-in', () async {
    setCatalogHttpAdapter(_Adapter(403, _blocked));
    await expectLater(
      chubGetCharacter('someone/card'),
      throwsA(
        isA<ChubAccessRestricted>().having((e) => e.signedIn, 'signedIn', false),
      ),
    );
  });

  test('a 403 with a key asks for age verification', () async {
    setCatalogHttpAdapter(_Adapter(403, _blocked));
    await expectLater(
      chubGetCharacter('someone/card', apiKey: 'key'),
      throwsA(
        isA<ChubAccessRestricted>().having((e) => e.signedIn, 'signedIn', true),
      ),
    );
  });

  for (final status in [401, 404, 429, 500]) {
    test('a $status keeps its HTTP status', () async {
      setCatalogHttpAdapter(_Adapter(status, 'Nope'));
      await expectLater(
        chubGetCharacter('nobody/nothing', apiKey: 'key'),
        throwsA(predicate((e) => catalogErrorStatus(e!) == status)),
      );
    });
  }

  test('a card chub.ai shows is read as before', () async {
    setCatalogHttpAdapter(
      _Adapter(
        200,
        '{"node":{"definition":{"name":"Ilse",'
        '"first_message":"You are late."}}}',
      ),
    );
    final card = await chubGetCharacter('someone/card');
    expect(card.charData.name, 'Ilse');
    expect(card.charData.firstMes, 'You are late.');
  });
}
