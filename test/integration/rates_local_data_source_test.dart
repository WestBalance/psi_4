import 'dart:io';

import 'package:currencyflow_mobile/data/datasources/rates_local_data_source.dart';
import 'package:currencyflow_mobile/domain/entities/currency_rate.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory temporaryDirectory;
  late RatesLocalDataSource local;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'currencyflow_test_',
    );
    local = RatesLocalDataSource(
      databaseName: '${temporaryDirectory.path}\\currencyflow.db',
    );
  });

  tearDown(() async {
    await local.close();
    await temporaryDirectory.delete(recursive: true);
  });

  test(
    'persists rates and history coverage after reopening the database',
    () async {
      final date = DateTime(2026, 12, 9);
      final rates = [
        CurrencyRate(
          code: 'MDL',
          name: 'Moldovan Leu',
          nominal: 1,
          mdlPerUnit: Decimal.one,
          date: date,
        ),
        CurrencyRate(
          code: 'USD',
          name: 'US Dollar',
          nominal: 10,
          mdlPerUnit: Decimal.parse('17.25'),
          date: date,
        ),
      ];
      await local.save(rates);
      await local.saveCoverage(
        requestedDate: date,
        publicationDate: date,
        status: 'published',
      );
      await local.close();
      local = RatesLocalDataSource(
        databaseName: '${temporaryDirectory.path}\\currencyflow.db',
      );

      final restoredRates = await local.getLatest();
      final coverage = await local.getCoverage(date, date);

      expect(restoredRates.map((rate) => rate.code).toList(), ['MDL', 'USD']);
      expect(
        restoredRates.singleWhere((rate) => rate.code == 'USD').mdlPerUnit,
        Decimal.parse('17.25'),
      );
      expect(coverage[date]?.publicationDate, date);
      expect(coverage[date]?.status, 'published');
    },
  );

  test(
    'returns ordered history and groups snapshots by publication date',
    () async {
      final earlier = DateTime(2026, 12, 8);
      final later = DateTime(2026, 12, 9);
      final earlierRates = [
        CurrencyRate(
          code: 'USD',
          name: 'US Dollar',
          nominal: 1,
          mdlPerUnit: Decimal.parse('17'),
          date: earlier,
        ),
      ];
      final laterRates = [
        CurrencyRate(
          code: 'USD',
          name: 'US Dollar',
          nominal: 1,
          mdlPerUnit: Decimal.parse('18'),
          date: later,
        ),
      ];
      await local.save(earlierRates);
      await local.save(laterRates);

      final history = await local.getHistory(2);
      final snapshots = await local.getSnapshots(earlier, later);

      expect(history.map((rate) => rate.date).toList(), [later, earlier]);
      expect(snapshots.keys.toList(), [earlier, later]);
      expect(snapshots[later]?.single.mdlPerUnit, Decimal.parse('18'));
    },
  );

  test('returns empty results when the local database has no rates', () async {
    final date = DateTime(2026, 12, 9);

    await local.save(const []);

    expect(await local.getLatest(), isEmpty);
    expect(await local.getHistory(7), isEmpty);
    expect(await local.getSnapshots(date, date), isEmpty);
    expect(await local.getCoverage(date, date), isEmpty);
  });

  test(
    'upgrades a version-one database with the history coverage table',
    () async {
      final legacy = await databaseFactory.openDatabase(
        '${temporaryDirectory.path}\\currencyflow.db',
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
            CREATE TABLE exchange_rates (
              date TEXT NOT NULL,
              code TEXT NOT NULL,
              name TEXT NOT NULL,
              nominal INTEGER NOT NULL,
              mdl_per_unit TEXT NOT NULL,
              PRIMARY KEY (date, code)
            )
          ''');
            await db.execute(
              'CREATE INDEX idx_exchange_rates_date ON exchange_rates(date)',
            );
          },
        ),
      );
      await legacy.close();

      expect(
        await local.getCoverage(DateTime(2026, 12, 9), DateTime(2026, 12, 9)),
        isEmpty,
      );
    },
  );
}
