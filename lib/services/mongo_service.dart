import 'package:mongo_dart/mongo_dart.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../features/logbook/models/log_model.dart';
import '../helpers/log_helper.dart';

class MongoService {
  static final MongoService _instance = MongoService._internal();
  Db? _db;
  DbCollection? _collection;
  final String _source = "mongo_service.dart";

  factory MongoService() => _instance;
  MongoService._internal();

  Future<DbCollection> _getSafeCollection() async {
    if (_db == null || !_db!.isConnected || _collection == null) {
      await connect();
    }
    while (_db!.state == State.opening) {
      await Future.delayed(Duration(milliseconds: 500)); 
    }
    if (_db!.state != State.open) {
      await connect(); 
    }
    return _collection!;
  }

  Future<void> connect() async {
    try {
      final dbUri = dotenv.env['MONGODB_URI'];
      if (dbUri == null) throw Exception("MONGODB_URI missing");
      _db = await Db.create(dbUri);
      await _db!.open(secure: true);
      _collection = _db!.collection('logs');
      await LogHelper.writeLog("DATABASE: Terhubung & Koleksi Siap", source: _source);
    } catch (e) {
      await LogHelper.writeLog("DATABASE: Gagal Koneksi - $e", source: _source, level: 1);
    }
  }

  Future<void> close() async {
    await _db?.close();
    await LogHelper.writeLog("DATABASE: Koneksi Ditutup", source: _source);
  }

  Future<List<LogModel>> getLogs(String username, String teamId) async {
    try {
      final collection = await _getSafeCollection();
      // logs that belong to the team AND (owned by user OR public)
      final query = where
          .eq('teamId', teamId)
          .and(
            where.eq('author', username)
                .or(where.eq('isPublic', true)),
          );
      final data = await collection.find(query).toList();
      return data.map((json) => LogModel.fromMap(json)).toList();
    } catch (e) {
      await LogHelper.writeLog("DATABASE: Gagal getLogs - $e", source: _source, level: 1);
      return [];
    }
  }

  /// Insert or update a log document.  If the model already has an
  /// id we perform an upsert so that multiple sync attempts do not create
  /// duplicates on the server.
  Future<void> insertLog(LogModel log) async {
    try {
      final collection = await _getSafeCollection();
      if (log.id != null) {
        // use upsert to avoid duplicates if this method is called again
        await collection.updateOne(
          where.id(ObjectId.fromHexString(log.id!)),
          modify
              .set('title', log.title)
              .set('description', log.description)
              .set('category', log.category)
              .set('date', log.date)
              .set('author', log.author)
              .set('teamId', log.teamId)
              .set('isPublic', log.isPublic),
          upsert: true,
        );
      } else {
        await collection.insertOne(log.toMap());
      }
      await LogHelper.writeLog("INFO: Log ${log.author} disimpan", source: _source);
    } catch (e) {
      await LogHelper.writeLog("DATABASE: Gagal insertLog - $e", source: _source, level: 1);
    }
  }

  Future<void> updateLog(ObjectId id, LogModel newLog) async {
    try {
      final collection = await _getSafeCollection();
      await collection.updateOne(
        where.id(id).and(where.eq('author', newLog.author)), 
        modify
            .set('title', newLog.title)
            .set('description', newLog.description)
            .set('category', newLog.category)
            .set('isPublic', newLog.isPublic),
      );
    } catch (e) {
      await LogHelper.writeLog("DATABASE: Gagal updateLog - $e", source: _source, level: 1);
    }
  }

  Future<void> deleteLog(ObjectId id, String username) async {
    try {
      final collection = await _getSafeCollection();
      await collection.remove(where.id(id).and(where.eq('author', username)));
    } catch (e) {
      await LogHelper.writeLog("DATABASE: Gagal deleteLog - $e", source: _source, level: 1);
    }
  }
}