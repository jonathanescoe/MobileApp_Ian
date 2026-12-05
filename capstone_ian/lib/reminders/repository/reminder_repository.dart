import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/reminder.dart';

class ReminderRepository {
  ReminderRepository(String userId)
    : _userId = userId,
      _remote = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('reminders');

  static const _table = 'reminders';
  static final Future<Database> _database = _openDatabase();

  final String _userId;
  final CollectionReference<Map<String, dynamic>> _remote;

  static Future<Database> _openDatabase() async {
    return openDatabase(
      path.join(await getDatabasesPath(), 'student_reminder.db'),
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE reminders (
            userId TEXT NOT NULL,
            id TEXT NOT NULL,
            type TEXT NOT NULL,
            title TEXT NOT NULL,
            className TEXT NOT NULL,
            location TEXT NOT NULL,
            scheduledAt INTEGER NOT NULL,
            alerts TEXT NOT NULL,
            pending INTEGER NOT NULL,
            deleted INTEGER NOT NULL,
            revision INTEGER NOT NULL,
            PRIMARY KEY (userId, id)
          )
        ''');
      },
    );
  }

  Future<List<Reminder>> list() async {
    final db = await _database;
    final rows = await db.query(
      _table,
      where: 'userId = ? AND deleted = 0',
      whereArgs: [_userId],
      orderBy: 'scheduledAt ASC, id ASC',
    );

    return [
      for (final row in rows) Reminder.fromData(row['id'] as String, row),
    ];
  }

  Future<void> save(Reminder reminder, {String? existingId}) async {
    final id = existingId ?? _remote.doc().id;
    final db = await _database;

    await db.transaction((txn) async {
      final rows = await txn.query(
        _table,
        columns: ['revision'],
        where: 'userId = ? AND id = ?',
        whereArgs: [_userId, id],
        limit: 1,
      );

      final revision = rows.isEmpty ? 1 : (rows.single['revision'] as int) + 1;

      await txn.insert(_table, {
        ...reminder.toData(),
        'userId': _userId,
        'id': id,
        'revision': revision,
        'pending': 1,
        'deleted': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> delete(String id) async {
    final db = await _database;
    await db.rawUpdate(
      'UPDATE reminders SET deleted = 1, pending = 1, revision = revision + 1 '
      'WHERE userId = ? AND id = ?',
      [_userId, id],
    );
  }

  Future<void> sync({required bool Function() isActive}) async {
    if (!isActive()) return;

    final db = await _database;
    final pending = await db.query(
      _table,
      where: 'userId = ? AND pending = 1',
      whereArgs: [_userId],
    );

    for (final row in pending) {
      if (!isActive()) return;

      final id = row['id'] as String;
      final deleted = row['deleted'] == 1;
      final doc = _remote.doc(id);

      if (deleted) {
        await doc.delete();
      } else {
        await doc.set(Reminder.fromData(id, row).toData());
      }

      // A newer local edit may have arrived while this write was in flight.
      const where = 'userId = ? AND id = ? AND revision = ?';
      final args = [_userId, id, row['revision']];

      if (deleted) {
        await db.delete(_table, where: where, whereArgs: args);
      } else {
        await db.update(_table, {'pending': 0}, where: where, whereArgs: args);
      }
    }

    if (!isActive()) return;
    final snapshot = await _remote.get(const GetOptions(source: Source.server));
    if (!isActive()) return;

    await db.transaction((txn) async {
      // Keep pending local edits and deletes when refreshing from the cloud.
      await txn.delete(
        _table,
        where: 'userId = ? AND pending = 0',
        whereArgs: [_userId],
      );

      for (final doc in snapshot.docs) {
        final reminder = Reminder.fromData(doc.id, doc.data());

        await txn.insert(_table, {
          ...reminder.toData(),
          'userId': _userId,
          'id': doc.id,
          'revision': 0,
          'pending': 0,
          'deleted': 0,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }
}
