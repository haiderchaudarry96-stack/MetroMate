import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/transit.dart';

class JourneyCache {
  Future<Database>? _database;
  Future<Database> get database => _database ??= _open();

  Future<Database> _open() async => openDatabase(
    path.join(await getDatabasesPath(), 'metromate_v2.sqlite'),
    version: 1,
    onCreate: (db, version) => db.execute(
      'CREATE TABLE journeys (owner INTEGER NOT NULL, id TEXT NOT NULL, '
      'retrieved_at TEXT NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(owner,id))',
    ),
  );

  Future<void> put(int owner, Json journey) async {
    await (await database).insert('journeys', {
      'owner': owner,
      'id': journey['id'],
      'retrieved_at': DateTime.now().toUtc().toIso8601String(),
      'payload': jsonEncode(journey),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Json _decode(Map<String, Object?> row) => {
    ...(jsonDecode(row['payload']! as String) as Json),
    'cachedAt': row['retrieved_at'],
  };

  Future<Json?> get(int owner, String id) async {
    final rows = await (await database).query(
      'journeys',
      where: 'owner=? AND id=?',
      whereArgs: [owner, id],
    );
    return rows.isEmpty ? null : _decode(rows.single);
  }

  Future<List<Json>> list(int owner) async {
    final rows = await (await database).query(
      'journeys',
      where: 'owner=?',
      whereArgs: [owner],
      orderBy: 'retrieved_at DESC',
    );
    return rows.map(_decode).toList();
  }

  Future<void> clear(int owner) async {
    await (await database).delete(
      'journeys',
      where: 'owner=?',
      whereArgs: [owner],
    );
  }
}
