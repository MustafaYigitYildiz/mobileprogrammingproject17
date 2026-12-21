import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../models/category.dart';

/// Opens the on-device SQLite database. Nothing is stored on a server.
class LocalDatabase {
  LocalDatabase._(this.db);

  final Database db;

  static Future<LocalDatabase> open() async {
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, 'subtrack.db'),
      version: 2,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await db.execute('ALTER TABLE subscriptions ADD COLUMN price_note TEXT');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE categories (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            color INTEGER NOT NULL,
            icon_key TEXT NOT NULL,
            built_in INTEGER NOT NULL DEFAULT 0,
            sort_order INTEGER NOT NULL DEFAULT 100
          )''');
        await db.execute('''
          CREATE TABLE subscriptions (
            id TEXT PRIMARY KEY,
            service_key TEXT NOT NULL,
            name TEXT NOT NULL,
            plan TEXT,
            price REAL,
            currency TEXT NOT NULL,
            cycle TEXT NOT NULL,
            category_id TEXT NOT NULL,
            category_locked INTEGER NOT NULL DEFAULT 0,
            next_renewal INTEGER,
            status TEXT NOT NULL,
            source TEXT NOT NULL,
            sender_email TEXT,
            account_url TEXT,
            tmdb_provider_id INTEGER,
            first_detected INTEGER,
            receipt_count INTEGER NOT NULL DEFAULT 0,
            remind_enabled INTEGER NOT NULL DEFAULT 1,
            remind_days_before INTEGER NOT NULL DEFAULT 1,
            notes TEXT,
            user_edited INTEGER NOT NULL DEFAULT 0,
            price_note TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )''');
        await db.execute('CREATE INDEX idx_sub_service ON subscriptions(service_key)');
        await db.execute('''
          CREATE TABLE receipts (
            message_id TEXT PRIMARY KEY,
            subscription_id TEXT NOT NULL,
            date INTEGER NOT NULL,
            amount REAL,
            currency TEXT,
            subject TEXT NOT NULL
          )''');
        await db.execute('CREATE INDEX idx_receipt_sub ON receipts(subscription_id)');
        await seedCategories(db);
      },
    );
    return LocalDatabase._(db);
  }

  static Future<void> seedCategories(DatabaseExecutor db) async {
    for (final c in Category.defaults) {
      await db.insert('categories', c.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  /// "Delete local data" in Settings.
  Future<void> wipe() async {
    await db.transaction((txn) async {
      await txn.delete('receipts');
      await txn.delete('subscriptions');
      await txn.delete('categories');
      await seedCategories(txn);
    });
  }
}
