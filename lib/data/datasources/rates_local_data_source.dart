import 'package:decimal/decimal.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/currency_rate.dart';

class RatesLocalDataSource {
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await openDatabase(
      'currencyflow.db',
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

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
