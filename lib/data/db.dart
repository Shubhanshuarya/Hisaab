import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local SQLite database. Nothing here ever leaves the phone.
class AppDb {
  static Database? _db;

  static Future<Database> open() async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, 'hisaab.db'),
      version: 1,
      onCreate: (db, v) async {
        await db.execute('''
          CREATE TABLE txns(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            source TEXT NOT NULL,
            source_id TEXT,
            ts INTEGER NOT NULL,
            amount REAL NOT NULL,
            direction TEXT NOT NULL,
            method TEXT NOT NULL,
            type TEXT NOT NULL,
            account TEXT,
            payee_key TEXT NOT NULL,
            payee_name TEXT NOT NULL,
            vpa TEXT,
            ref TEXT,
            category TEXT NOT NULL,
            body TEXT,
            UNIQUE(source, source_id)
          )''');
        await db.execute('CREATE INDEX txns_ts ON txns(ts)');
        await db.execute('CREATE INDEX txns_payee ON txns(payee_key)');
        await db.execute('CREATE INDEX txns_ref ON txns(ref)');
        await db.execute('''
          CREATE TABLE payees(
            key TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            is_person INTEGER NOT NULL DEFAULT 0,
            counts_spend INTEGER NOT NULL DEFAULT 1
          )''');
        await db.execute('''
          CREATE TABLE accounts(
            last4 TEXT PRIMARY KEY,
            label TEXT NOT NULL,
            kind TEXT NOT NULL
          )''');
        await db.execute('CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT)');
        await db.execute('''
          CREATE TABLE unread(
            source_id TEXT PRIMARY KEY,
            ts INTEGER NOT NULL,
            sender TEXT,
            body TEXT NOT NULL
          )''');
      },
    );
    return _db!;
  }
}
