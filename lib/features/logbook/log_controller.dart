import 'dart:async';
import 'package:flutter/material.dart';
import 'package:logbook_app_088/services/mongo_service.dart';
import 'package:intl/intl.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:logbook_app_088/services/access_control_service.dart';
import 'models/log_model.dart';
import 'package:logbook_app_088/helpers/log_helper.dart';
import 'package:mongo_dart/mongo_dart.dart' hide Box;


class LogController {
  final ValueNotifier<List<LogModel>> logsNotifier = ValueNotifier([]);
  final ValueNotifier<List<LogModel>> filteredLogs = ValueNotifier([]);
  final ValueNotifier<bool> isOffline = ValueNotifier(false);
  
  /// Track synced logs untuk prevent duplikasi (key: log title + author, value: mongo ID)
  final Map<String, String> _syncedLogsMap = {};
  
  /// Logs yang pending untuk sync (belum masuk ke Atlas)
  final ValueNotifier<List<String>> pendingSyncLogs = ValueNotifier([]);

  /// IDs that were deleted offline and must be removed from cloud later
  final List<String> _pendingDeleteIds = [];
  late Box<String> _deleteBox;

  final String username;
  final String role;
  final String teamId;
  final MongoService _mongoService = MongoService();
  late Box<LogModel> _hiveBox;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _autoSyncTimer;

  LogController({required this.username, required this.role, required this.teamId}) {
    _hiveBox = Hive.box<LogModel>('offline_logs');
    // prepare a lightweight string box for pending delete ids
    _deleteBox = Hive.box<String>('pending_deletes');
    _pendingDeleteIds.addAll(_deleteBox.values);
    _initConnectivity();
    _initAutoSync();
    loadLogs();
  }

  /// Initialize background sync yang berjalan setiap 10 detik
  void _initAutoSync() {
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (!isOffline.value) {
        await _syncDeletes();
        await syncPending();
      }
    });
  }

  void _initConnectivity() {
    Connectivity().checkConnectivity().then((r) => _updateConnectionStatus(r));
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((r) => _updateConnectionStatus(r));
  }

  Future<void> _updateConnectionStatus(List<ConnectivityResult> results) async {
    final wasOffline = isOffline.value;
    isOffline.value = results.contains(ConnectivityResult.none);
    
    if (wasOffline && !isOffline.value) {
      // Terhubung kembali ke internet
      LogHelper.writeLog('Koneksi kembali aktif, melakukan sync...');
      await _syncDeletes();
      await syncPending();
      loadLogs();
    } else if (!wasOffline && isOffline.value) {
      // Kehilangan koneksi internet
      LogHelper.writeLog('Koneksi hilang, beralih ke mode offline');
    }
  }

  /// Sinkronisasi logs yang belum masuk ke MongoDB
  /// Dengan error handling dan prevent duplikasi
  List<LogModel> _applyPrivacy(List<LogModel> allLogs) {
    // only owner or public entries
    return allLogs.where((log) {
      return log.author == username || log.isPublic == true;
    }).toList();
  }

  Future<void> _syncDeletes() async {
    if (_pendingDeleteIds.isEmpty) return;
    final toTry = List<String>.from(_pendingDeleteIds);
    for (final id in toTry) {
      try {
        await _mongoService.deleteLog(ObjectId.fromHexString(id), username);
        _pendingDeleteIds.remove(id);
        await _deleteBox.delete(id);
        await LogHelper.writeLog('SYNC: pending delete $id flushed', source: 'LogController');
      } catch (e) {
        // leave it for next attempt
        await LogHelper.writeLog('SYNC-FW: failed to flush delete $id - $e', source: 'LogController', level: 1);
      }
    }
  }

  Future<void> syncPending() async {
    try {
      final List<String> successSync = [];
      
      for (int i = 0; i < _hiveBox.values.length; i++) {
        final log = _hiveBox.getAt(i);
        if (log == null) continue;

        try {
          // Cek apakah log sudah tersinkron
          final syncKey = '${log.title}_${log.author}';
          
          if (log.id == null) {
            // Log baru, belum pernah tersinkron.  generate an id ourselves so
            // we can update the local record before the next refresh.
            final newObjectId = ObjectId();
            final newIdStr = newObjectId.toHexString();

            final syncedLog = LogModel(
              id: newIdStr,
              title: log.title,
              description: log.description,
              category: log.category,
              date: log.date,
              author: log.author,
              teamId: log.teamId,
              isPublic: log.isPublic,
            );

            // insert using the log that already has id set
            await _mongoService.insertLog(syncedLog);
            // replace the Hive entry so later loadLogs won’t create a dup
            await _hiveBox.putAt(i, syncedLog);

            successSync.add(syncKey);
            _syncedLogsMap[syncKey] = newIdStr;

            await LogHelper.writeLog(
              'SYNC: Log "${log.title}" berhasil disinkron ke cloud',
              source: 'LogController',
            );
          } else {
            // Log sudah ada, update saja
            // Cek jika belum tersinkron sebelumnya
            if (!_syncedLogsMap.containsKey(syncKey)) {
              await _mongoService.updateLog(ObjectId.fromHexString(log.id!), log);
              successSync.add(syncKey);
              
              await LogHelper.writeLog(
                'SYNC: Log "${log.title}" diperbarui di cloud',
                source: 'LogController',
              );
            }
          }
        } catch (e) {
          await LogHelper.writeLog(
            'SYNC ERROR: Gagal sinkron "${log.title}" - $e',
            source: 'LogController',
            level: 1,
          );
        }
      }
      
      // Update synced logs map
      for (final key in successSync) {
        _syncedLogsMap[key] = 'synced';
      }

      // update local notifiers because hive entries may have changed
      final refreshed = _applyPrivacy(_hiveBox.values.toList());
      logsNotifier.value = refreshed;
      filteredLogs.value = refreshed;
      
      // Update pending sync list
      pendingSyncLogs.value = _getPendingLogs();
      
      if (successSync.isNotEmpty) {
        await LogHelper.writeLog(
          'SYNC: Total ${successSync.length} log(s) berhasil disinkron',
          source: 'LogController',
        );
      }
    } catch (e) {
      await LogHelper.writeLog(
        'SYNC FAILED: $e',
        source: 'LogController',
        level: 1,
      );
    }
  }

  /// Get list logs yang belum tersinkron
  List<String> _getPendingLogs() {
    final pending = <String>[];
    for (int i = 0; i < _hiveBox.values.length; i++) {
      final log = _hiveBox.getAt(i);
      if (log == null) continue;
      
      final syncKey = '${log.title}_${log.author}';
      if (!_syncedLogsMap.containsKey(syncKey)) {
        pending.add(syncKey);
      }
    }
    return pending;
  }

  void dispose() {
    _connectivitySubscription?.cancel();
    _autoSyncTimer?.cancel();
  }

  String formatTimestamp(String dateStr) {
    try {
      DateTime date = DateTime.parse(dateStr.replaceFirst(' ', 'T'));
      final Duration diff = DateTime.now().difference(date);
      if (diff.inSeconds < 60) return "Baru saja";
      if (diff.inMinutes < 60) return "${diff.inMinutes} menit yang lalu";
      if (diff.inHours < 24) return "${diff.inHours} jam yang lalu";
      if (diff.inDays == 1) return "Kemarin";
      return DateFormat('dd MMM yyyy', 'id_ID').format(date);
    } catch (e) {
      return dateStr;
    }
  }

  /// Load logs dari Hive dan MongoDB (jika online)
  /// Dengan prevent duplikasi
  Future<void> loadLogs() async {
    try {
      final localLogs = _applyPrivacy(_hiveBox.values.toList());
      logsNotifier.value = localLogs;
      filteredLogs.value = localLogs;
      
      // Load dari cloud hanya jika online
      if (!isOffline.value) {
        try {
          final cloudLogs = await _mongoService.getLogs(username, teamId);
          
          for (var cloudLog in cloudLogs) {
            // skip any document that we have queued for deletion
            if (cloudLog.id != null && _pendingDeleteIds.contains(cloudLog.id!)) {
              continue;
            }

            // find an existing local entry by id OR by unique combination
            // (title/author/date) to catch duplicates caused by earlier bugs.
            final allLocal = _hiveBox.values.toList();
            final existingIdx = allLocal.indexWhere((l) {
              if (l.id != null && cloudLog.id != null) {
                return l.id == cloudLog.id;
              }
              return l.title == cloudLog.title &&
                  l.author == cloudLog.author &&
                  l.date == cloudLog.date;
            });

            if (existingIdx == -1) {
              // genuinely new log from cloud
              _hiveBox.add(cloudLog);
              final syncKey = '${cloudLog.title}_${cloudLog.author}';
              _syncedLogsMap[syncKey] = cloudLog.id ?? 'synced';
              await LogHelper.writeLog(
                'LOADED: Log "${cloudLog.title}" dimuat dari cloud',
                source: 'LogController',
              );
            } else {
              // already have something; ensure our local record has the
              // cloud id so future syncs don't re-insert
              final local = _hiveBox.getAt(existingIdx);
              if (local != null && local.id == null && cloudLog.id != null) {
                _hiveBox.putAt(existingIdx, cloudLog);
              }
              final syncKey = '${cloudLog.title}_${cloudLog.author}';
              _syncedLogsMap[syncKey] = cloudLog.id ?? 'synced';
            }
          }
          
          // Refresh UI dengan data terbaru (jangan lupa apply privacy)
          final refreshed = _applyPrivacy(_hiveBox.values.toList());
          logsNotifier.value = refreshed;
          filteredLogs.value = refreshed;
          
          // Update pending list
          pendingSyncLogs.value = _getPendingLogs();
        } catch (e) {
          await LogHelper.writeLog(
            'LOAD ERROR: Gagal load dari cloud - $e',
            source: 'LogController',
            level: 1,
          );
          // Tetap tampilkan data local meski cloud error
        }
      } else {
        // Offline: hanya tampilkan local logs
        pendingSyncLogs.value = _getPendingLogs();
      }
    } catch (e) {
      await LogHelper.writeLog(
        'LOAD FAILED: $e',
        source: 'LogController',
        level: 1,
      );
    }
  }

  /// Add log: simpan ke Hive dulu, sync ke MongoDB jika online
  Future<void> addLog(String title, String desc, String category,
      {bool isPublic = false}) async {
    if (!AccessControlService.canPerform(role, AccessControlService.actionCreate)) {
      await LogHelper.writeLog(
        'SECURITY: Unauthorized create attempt by $username',
        level: 1,
      );
      return;
    }
    
    try {
      // generate an ObjectId locally so that the same id travels to both
      // Hive and Mongo; this prevents the cloud from creating a second
      // document on retry or after an edit.
      final localId = ObjectId().oid;
      final newLog = LogModel(
        id: localId,
        title: title,
        description: desc,
        category: category,
        date: DateTime.now().toIso8601String(),
        author: username,
        teamId: teamId,
      );
      
      // 1. Simpan ke Hive (OFFLINE-FIRST)
      await _hiveBox.add(newLog);
      await LogHelper.writeLog(
        'LOCAL: Log "$title" disimpan ke storage lokal',
        source: 'LogController',
      );
      
      // 2. Refresh UI immediately
      await loadLogs();
      
      // 3. Sync ke MongoDB jika online (asynchronous)
      if (!isOffline.value) {
        try {
          await _mongoService.insertLog(newLog);
          
          // Mark sebagai synced
          final syncKey = '${title}_${username}';
          _syncedLogsMap[syncKey] = 'synced';
          pendingSyncLogs.value = _getPendingLogs();
          
          await LogHelper.writeLog(
            'SYNC: Log "$title" berhasil disinkron ke cloud',
            source: 'LogController',
          );
        } catch (e) {
          // Sync gagal, tapi data sudah aman di Hive
          await LogHelper.writeLog(
            'SYNC FAIL: Log "$title" disimpan lokal, sync ke cloud gagal - $e',
            source: 'LogController',
            level: 1,
          );
          pendingSyncLogs.value = _getPendingLogs();
        }
      } else {
        // Offline: Mark sebagai pending
        pendingSyncLogs.value = _getPendingLogs();
      }
    } catch (e) {
      await LogHelper.writeLog(
        'CREATE FAILED: $e',
        source: 'LogController',
        level: 1,
      );
      rethrow;
    }
  }

  /// Update log dengan verification
  Future<void> updateLog(int index, String title, String desc, String category,
      {bool isPublic = false}) async {
    final targetLog = filteredLogs.value[index];
    
    if (targetLog.id == null) {
      await LogHelper.writeLog(
        'UPDATE ERROR: Log ID null untuk index $index',
        level: 1,
      );
      return;
    }
    
    if (!AccessControlService.canPerform(role, AccessControlService.actionUpdate,
        isOwner: targetLog.author == username)) {
      await LogHelper.writeLog(
        'SECURITY: Unauthorized update attempt by $username on ${targetLog.author}\'s log',
        level: 1,
      );
      return;
    }
    
    try {
      final updatedLog = LogModel(
        id: targetLog.id,
        title: title,
        description: desc,
        category: category,
        date: targetLog.date,
        author: username,
        teamId: teamId,
        isPublic: isPublic,
      );
      
      // 1. Update Hive.  locate the record in the box by its id rather than
      // assuming the UI index is aligned with the Hive index.
      if (targetLog.id != null) {
        final hiveIdx = _hiveBox.values.toList().indexWhere((l) => l.id == targetLog.id);
        if (hiveIdx != -1) {
          await _hiveBox.putAt(hiveIdx, updatedLog);
        }
      }
      await LogHelper.writeLog(
        'LOCAL: Log "$title" diperbarui di storage lokal',
        source: 'LogController',
      );
      
      // 2. Refresh UI
      await loadLogs();
      
      // 3. Sync ke MongoDB jika online
      if (!isOffline.value) {
        try {
          await _mongoService.updateLog(ObjectId.fromHexString(targetLog.id!), updatedLog);
          await LogHelper.writeLog(
            'SYNC: Log "$title" diperbarui di cloud',
            source: 'LogController',
          );
        } catch (e) {
          await LogHelper.writeLog(
            'SYNC FAIL: Update lokal berhasil, sync gagal - $e',
            source: 'LogController',
            level: 1,
          );
        }
      }
    } catch (e) {
      await LogHelper.writeLog(
        'UPDATE FAILED: $e',
        source: 'LogController',
        level: 1,
      );
      rethrow;
    }
  }

  /// Delete log by comparing a full model instance.  This is the
  /// preferred entry point for UI code: the widget already holds the
  /// `LogModel` object so there's no need to pass indices or IDs.
  Future<void> removeLogModel(LogModel log) async {
    // find the position inside filteredLogs first so we can perform
    // permission checks and also refresh the UI after deletion.
    final idx = filteredLogs.value.indexWhere((l) => identical(l, log) || l.id == log.id);
    if (idx == -1) return;
    await removeLog(idx);
  }

  /// Delete log dengan verification
  ///
  /// The index refers to the position in the current filtered list; the
  /// method will resolve the corresponding Hive record by `id` or by
  /// object equality so that we delete the correct entry no matter how the
  /// lists have been filtered or reordered.
  Future<void> removeLog(int index) async {
    final targetLog = filteredLogs.value[index];
    
    if (!AccessControlService.canPerform(role, AccessControlService.actionDelete,
        isOwner: targetLog.author == username)) {
      await LogHelper.writeLog(
        'SECURITY: Unauthorized delete attempt by $username on ${targetLog.author}\'s log',
        level: 1,
      );
      return;
    }
    
    try {
      // 1. Delete dari Hive.  key off either the permanent ID (when synced)
      // or object equality when the log has not been assigned an ID yet.
      final hiveValues = _hiveBox.values.toList();
      int hiveIdx;
      if (targetLog.id != null) {
        hiveIdx = hiveValues.indexWhere((l) => l.id == targetLog.id);
      } else {
        hiveIdx = hiveValues.indexWhere((l) => identical(l, targetLog) ||
            (l.title == targetLog.title && l.date == targetLog.date));
      }
      if (hiveIdx != -1) {
        await _hiveBox.deleteAt(hiveIdx);
      }
      await LogHelper.writeLog(
        'LOCAL: Log "${targetLog.title}" dihapus dari storage lokal',
        source: 'LogController',
      );
      
      // 2. Refresh UI
      await loadLogs();
      
      // 3. Make sure cloud record is removed as well; queue if offline
      if (targetLog.id != null) {
        if (!isOffline.value) {
          try {
            await _mongoService.deleteLog(ObjectId.fromHexString(targetLog.id!), username);
            await LogHelper.writeLog(
              'SYNC: Log "${targetLog.title}" dihapus dari cloud',
              source: 'LogController',
            );
          } catch (e) {
            await LogHelper.writeLog(
              'SYNC FAIL: could not delete cloud copy - $e',
              source: 'LogController',
              level: 1,
            );
            _pendingDeleteIds.add(targetLog.id!);
            await _deleteBox.put(targetLog.id!, targetLog.id!);
          }
        } else {
          _pendingDeleteIds.add(targetLog.id!);
          await _deleteBox.put(targetLog.id!, targetLog.id!);
        }
      }
    } catch (e) {
      await LogHelper.writeLog(
        'DELETE FAILED: $e',
        source: 'LogController',
        level: 1,
      );
      rethrow;
    }
  }

  void searchLog(String query) {
    if (query.isEmpty) {
      filteredLogs.value = logsNotifier.value;
    } else {
      final lower = query.toLowerCase();
      filteredLogs.value = logsNotifier.value
          .where((log) =>
              log.title.toLowerCase().contains(lower) ||
              log.description.toLowerCase().contains(lower))
          .toList();
    }
  }

  bool isLogSynced(String title, String author) {
    final syncKey = '${title}_${author}';
    return _syncedLogsMap.containsKey(syncKey);
  }

  int getPendingSyncCount() => pendingSyncLogs.value.length;
}