import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// SQLite structure:
/// txn(type: income|expense|emi), loan, investment, category(kind: income|expense)
class DB {
  static Database? _d;
  static Future<Database> get db async => _d ??= await openDatabase(
        join(await getDatabasesPath(), 'money.db'),
        version: 1,
        onCreate: (d, v) async {
          await d.execute('CREATE TABLE txn(id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT, date TEXT, category TEXT, description TEXT, amount REAL, ref_id INTEGER)');
          await d.execute('CREATE TABLE loan(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, lender TEXT, principal REAL, rate REAL, start TEXT, months INTEGER, emi REAL, total REAL)');
          await d.execute('CREATE TABLE investment(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT, type TEXT, invested REAL, expected REAL, actual REAL, notes TEXT)');
          await d.execute('CREATE TABLE category(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, kind TEXT)');
          for (final n in ['Salary', 'Bonus', 'Agriculture', 'Business', 'Rental Income', 'Other']) {
            await d.insert('category', {'name': n, 'kind': 'income'});
          }
          for (final n in ['Personal Expense', 'Family Expense', 'Agriculture Expense', 'Education', 'Medical', 'Travel', 'Vehicle', 'House Maintenance', 'Other Expense']) {
            await d.insert('category', {'name': n, 'kind': 'expense'});
          }
        },
      );

  static Future<void> save(String table, Map<String, dynamic> m) async {
    final d = await db;
    if (m['id'] != null) {
      await d.update(table, m, where: 'id=?', whereArgs: [m['id']]);
    } else {
      await d.insert(table, m);
    }
  }

  static Future<void> delete(String table, int id) async =>
      (await db).delete(table, where: 'id=?', whereArgs: [id]);

  static Future<String> backup() async {
    final dir = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    final dst = join(dir.path, 'money_backup.db');
    await File(join(await getDatabasesPath(), 'money.db')).copy(dst);
    return dst;
  }

  static Future<bool> restore() async {
    final dir = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    final src = File(join(dir.path, 'money_backup.db'));
    if (!await src.exists()) return false;
    await _d?.close();
    _d = null;
    await src.copy(join(await getDatabasesPath(), 'money.db'));
    return true;
  }
}
