import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/models.dart';

class LogsState extends ChangeNotifier {
  LogsState(this._api, {this.onAuthExpired});

  final AstrBotApi _api;
  final void Function()? onAuthExpired;

  static const _maxEntries = 2000;

  final List<LogEntry> _entries = [];
  final Set<String> _seen = {};
  final List<String> _seenOrder = [];

  bool loadingHistory = false;
  String? error;
  String liveStatus = 'idle'; // idle / connected / reconnecting
  String? liveError;
  String query = '';
  String levelFilter = 'ALL';

  bool _running = false;
  String? _lastEventId;
  StreamSubscription<Map<String, dynamic>>? _subscription;
  Completer<void>? _streamDone;
  bool _gotEvent = false;

  bool get isRunning => _running;

  List<LogEntry> get filtered {
    return _entries.where((e) => e.matches(query, levelFilter)).toList();
  }

  int get totalCount => _entries.length;

  Future<void> start() async {
    if (_running) return;
    _running = true;
    await loadHistory();
    if (!_running) return;
    unawaited(_connectLoop());
  }

  Future<void> stop() async {
    _running = false;
    final done = _streamDone;
    if (done != null && !done.isCompleted) done.complete();
    await _subscription?.cancel();
    _subscription = null;
    liveStatus = 'idle';
    notifyListeners();
  }

  Future<void> loadHistory() async {
    loadingHistory = true;
    error = null;
    notifyListeners();
    try {
      final raw = await _api.logHistory();
      final entries = raw.map(LogEntry.fromJson).toList();
      _entries
        ..clear()
        ..addAll(entries.length > _maxEntries
            ? entries.sublist(entries.length - _maxEntries)
            : entries);
      _seen.clear();
      _seenOrder.clear();
      for (final entry in _entries) {
        _remember(_keyOf(entry));
      }
    } on AuthExpiredException {
      onAuthExpired?.call();
      _running = false;
    } on ApiException catch (e) {
      error = e.message;
    } finally {
      loadingHistory = false;
      notifyListeners();
    }
  }

  Future<void> _connectLoop() async {
    var backoff = const Duration(seconds: 1);
    while (_running) {
      try {
        liveStatus = 'connected';
        liveError = null;
        notifyListeners();
        await _listenOnce();
        if (_gotEvent) {
          backoff = const Duration(seconds: 1);
        }
      } on AuthExpiredException {
        onAuthExpired?.call();
        _running = false;
        return;
      } on ApiException catch (e) {
        liveError = e.message;
      } catch (e) {
        liveError = '日志流断开：$e';
      }
      if (!_running) return;
      liveStatus = 'reconnecting';
      notifyListeners();
      await Future<void>.delayed(backoff);
      backoff = Duration(seconds: math.min(backoff.inSeconds * 2, 10));
    }
  }

  Future<void> _listenOnce() {
    final done = Completer<void>();
    _streamDone = done;
    _gotEvent = false;
    Object? error;
    _subscription = _api.liveLogs(lastEventId: _lastEventId).listen(
      (payload) {
        if (!_running) return;
        _gotEvent = true;
        _lastEventId = payload['event_id']?.toString() ?? _lastEventId;
        _append(LogEntry.fromJson(payload));
      },
      onError: (Object e) {
        error = e;
        if (!done.isCompleted) done.complete();
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
      cancelOnError: true,
    );
    return done.future.then((_) {
      _subscription = null;
      if (error != null) throw error!;
    });
  }

  void _append(LogEntry entry) {
    final key = _keyOf(entry);
    if (_seen.contains(key)) return;
    _remember(key);
    _entries.add(entry);
    if (_entries.length > _maxEntries) {
      final removed = _entries.removeAt(0);
      final removedKey = _keyOf(removed);
      if (_seen.remove(removedKey)) {
        _seenOrder.remove(removedKey);
      }
    }
    notifyListeners();
  }

  String _keyOf(LogEntry entry) =>
      '${entry.time.millisecondsSinceEpoch}|${entry.text.hashCode}';

  void _remember(String key) {
    if (_seen.add(key)) {
      _seenOrder.add(key);
      if (_seenOrder.length > _maxEntries * 2) {
        final old = _seenOrder.removeAt(0);
        _seen.remove(old);
      }
    }
  }

  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  void setLevel(String value) {
    levelFilter = value;
    notifyListeners();
  }

  void clear() {
    _entries.clear();
    _seen.clear();
    _seenOrder.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _running = false;
    final done = _streamDone;
    if (done != null && !done.isCompleted) done.complete();
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
