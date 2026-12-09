import 'package:dio/dio.dart';

import '../parsers/bnm_xml_parser.dart';

class BnmRemoteDataSource {
  BnmRemoteDataSource({required this.dio, this.parser = const BnmXmlParser()});

  final Dio dio;
  final BnmXmlParser parser;

  Future<CurrencySnapshot?> fetch(DateTime date) async {
    final formatted =
        '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
    final response = await dio.get<String>(
      'https://www.bnm.md/en/official_exchange_rates',
      queryParameters: {'get_xml': 1, 'date': formatted},
      options: Options(
        responseType: ResponseType.plain,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 12),
        sendTimeout: const Duration(seconds: 12),
      ),
    );
    if (response.statusCode != null &&
        (response.statusCode! < 200 || response.statusCode! >= 300)) {
      throw DioException(
        requestOptions: response.requestOptions,
        message: 'Источник вернул статус ${response.statusCode}',
      );
    }
    return parser.parse(response.data ?? '');
  }
}
