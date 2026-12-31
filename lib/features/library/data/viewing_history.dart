import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/local_video.dart';

/// Writes are serialized with reads, so an immediate Back → reopen observes
/// the latest seek even when the last database operation is still running.
final class LocalViewingHistory implements ViewingHistory {
  LocalViewingHistory(this._preferences);
  final SharedPreferences _preferences;
  Database? _database;
  Future<void> _tail = Future.value();

  Future<Database> _open() async => _database ??= await openDatabase(
    'luma-watch.db',
    version: 1,
    onCreate: (db, _) => db.execute('''
      CREATE TABLE watch (
        id TEXT PRIMARY KEY,
        position INTEGER NOT NULL,
        duration INTEGER NOT NULL,
        watched INTEGER NOT NULL,
        completed INTEGER NOT NULL
      )
    '''),
  );

  Future<T> _run<T>(Future<T> Function(Database db) action) {
    final task = _tail.then((_) async => action(await _open()));
    _tail = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }

  @override
  Future<Map<String, WatchPoint>> read() => _run((db) async {
    final rows = await db.query('watch');
    return {
      for (final row in rows)
        row['id'] as String: WatchPoint(
          positionMs: row['position'] as int,
          durationMs: row['duration'] as int,
          watchedMs: row['watched'] as int,
          completed: row['completed'] == 1,
        ),
    };
  });

  @override
  Future<void> save(String id, WatchPoint point) => _run((db) async {
    await db.insert('watch', {
      'id': id,
      'position': point.positionMs,
      'duration': point.durationMs,
      'watched': point.watchedMs,
      'completed': point.completed ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });

  @override
  Future<void> forget(String id) => forgetAll({id});

  @override
  Future<void> forgetAll(Set<String> ids) => _run((db) async {
    final batch = db.batch();
    for (final id in ids) {
      batch.delete('watch', where: 'id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  });

  @override
  LibraryView get view =>
      LibraryView.values.asNameMap()[_preferences.getString('library.view')] ??
      LibraryView.list;
  @override
  LibraryOrder get order =>
      LibraryOrder.values.asNameMap()[_preferences.getString(
        'library.order',
      )] ??
      LibraryOrder.recent;
  @override
  Future<void> setView(LibraryView view) async =>
      _preferences.setString('library.view', view.name);
  @override
  Future<void> setOrder(LibraryOrder order) async =>
      _preferences.setString('library.order', order.name);
  Future<void> close() async {
    await _tail;
    await _database?.close();
  }
}
