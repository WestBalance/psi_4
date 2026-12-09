import 'package:decimal/decimal.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/currency_rate.dart';

class RatesLocalDataSource {
  RatesLocalDataSource({this.databaseName = 'currencyflow.db'});

  final String databaseName;
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await openDatabase(
      databaseName,
      version: 2,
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
        await _createHistoryCoverage(db);
        await db.execute(
          'CREATE INDEX idx_exchange_rates_date ON exchange_rates(date)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createHistoryCoverage(db);
        }
      },
    );
    return _database!;
  }

  Future<void> save(List<CurrencyRate> rates) async {
    final db = await database;
    if (rates.isEmpty) return;
    final date = _dateKey(rates.first.date);
    await db.transaction((transaction) async {
      for (final rate in rates) {
        await transaction.insert('exchange_rates', {
          'date': date,
          'code': rate.code,
          'name': rate.name,
          'nominal': rate.nominal,
          'mdl_per_unit': rate.mdlPerUnit.toString(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<List<CurrencyRate>> getLatest() async {
    final db = await database;
    final latestRows = await db.rawQuery(
      'SELECT MAX(date) AS date FROM exchange_rates',
    );
    final dateText = latestRows.first['date'] as String?;
    if (dateText == null) return const [];
    return _getByDate(db, dateText);
  }

  Future<List<CurrencyRate>> getHistory(int days) async {
    final db = await database;
    final rows = await db.query(
      'exchange_rates',
      orderBy: 'date DESC',
      limit: days * 80,
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<Map<DateTime, List<CurrencyRate>>> getSnapshots(
    DateTime start,
    DateTime end,
  ) async {
    final db = await database;
    final rows = await db.query(
      'exchange_rates',
      where: 'date >= ? AND date <= ?',
      whereArgs: [_dateKey(start), _dateKey(end)],
      orderBy: 'date ASC, code ASC',
    );
    final grouped = <DateTime, List<CurrencyRate>>{};
    for (final row in rows) {
      final rate = _fromRow(row);
      (grouped[rate.date] ??= <CurrencyRate>[]).add(rate);
    }
    return grouped.map(
      (date, rates) => MapEntry(date, List.unmodifiable(rates)),
    );
  }

  Future<Map<DateTime, CachedHistoryCoverage>> getCoverage(
    DateTime start,
    DateTime end,
  ) async {
    final db = await database;
    final rows = await db.query(
      'history_coverage',
      where: 'requested_date >= ? AND requested_date <= ?',
      whereArgs: [_dateKey(start), _dateKey(end)],
    );
    return {
      for (final row in rows)
        _dateFromKey(row['requested_date'] as String): CachedHistoryCoverage(
          publicationDate: _dateFromKey(row['publication_date'] as String),
          status: row['status'] as String,
          checkedAt: DateTime.parse(row['checked_at'] as String),
        ),
    };
  }

  Future<void> saveCoverage({
    required DateTime requestedDate,
    required DateTime publicationDate,
    required String status,
  }) async {
    final db = await database;
    await db.insert('history_coverage', {
      'requested_date': _dateKey(requestedDate),
      'publication_date': _dateKey(publicationDate),
      'status': status,
      'checked_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<CurrencyRate>> _getByDate(Database db, String date) async {
    final rows = await db.query(
      'exchange_rates',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'code ASC',
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  CurrencyRate _fromRow(Map<String, Object?> row) {
    final dateParts = (row['date'] as String).split('-');
    final date = DateTime(
      int.parse(dateParts[0]),
      int.parse(dateParts[1]),
      int.parse(dateParts[2]),
    );
    return CurrencyRate(
      code: row['code'] as String,
      name: row['name'] as String,
      nominal: row['nominal'] as int,
      mdlPerUnit: _decimalFrom(row['mdl_per_unit'] as String),
      date: date,
    );
  }

  Decimal _decimalFrom(String value) => Decimal.parse(value);

  String _dateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  DateTime _dateFromKey(String value) {
    final parts = value.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  Future<void> _createHistoryCoverage(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE history_coverage (
        requested_date TEXT PRIMARY KEY NOT NULL,
        publication_date TEXT NOT NULL,
        status TEXT NOT NULL,
        checked_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_history_coverage_publication ON history_coverage(publication_date)',
    );
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}

class CachedHistoryCoverage {
  const CachedHistoryCoverage({
    required this.publicationDate,
    required this.status,
    required this.checkedAt,
  });

  final DateTime publicationDate;
  final String status;
  final DateTime checkedAt;
}
