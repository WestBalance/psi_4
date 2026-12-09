import 'dart:io';
import 'dart:typed_data';

import 'package:currencyflow_mobile/data/datasources/bnm_remote_data_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _ResponseAdapter implements HttpClientAdapter {
  _ResponseAdapter(this.body, {this.statusCode = 200});

  final String body;
  final int statusCode;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return ResponseBody.fromString(body, statusCode);
  }

  @override
  void close({bool force = false}) {}
}

class _TimeoutAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionTimeout,
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test(
    'requests the specified BNM date and parses XML without network access',
    () async {
      final xml = File('test/fixtures/bnm_response.xml').readAsStringSync();
      final adapter = _ResponseAdapter(xml);
      final dio = Dio()..httpClientAdapter = adapter;
      addTearDown(dio.close);
      final remote = BnmRemoteDataSource(dio: dio);

      final snapshot = await remote.fetch(DateTime(2026, 12, 9));

      expect(adapter.lastRequest?.queryParameters['date'], '09.12.2026');
      expect(snapshot?.rates.map((rate) => rate.code), contains('USD'));
    },
  );

  test('returns null for an invalid XML response', () async {
    final dio = Dio()..httpClientAdapter = _ResponseAdapter('<malformed>');
    addTearDown(dio.close);

    expect(
      await BnmRemoteDataSource(dio: dio).fetch(DateTime(2026, 12, 9)),
      isNull,
    );
  });

  test('rejects a non-success status returned by the BNM endpoint', () async {
    final dio = Dio(BaseOptions(validateStatus: (_) => true))
      ..httpClientAdapter = _ResponseAdapter('', statusCode: 503);
    addTearDown(dio.close);

    await expectLater(
      BnmRemoteDataSource(dio: dio).fetch(DateTime(2026, 12, 9)),
      throwsA(
        isA<DioException>().having(
          (error) => error.message,
          'message',
          contains('503'),
        ),
      ),
    );
  });

  test('propagates a network timeout to repository retry handling', () async {
    final dio = Dio()..httpClientAdapter = _TimeoutAdapter();
    addTearDown(dio.close);

    await expectLater(
      BnmRemoteDataSource(dio: dio).fetch(DateTime(2026, 12, 9)),
      throwsA(
        isA<DioException>().having(
          (error) => error.type,
          'type',
          DioExceptionType.connectionTimeout,
        ),
      ),
    );
  });
}
