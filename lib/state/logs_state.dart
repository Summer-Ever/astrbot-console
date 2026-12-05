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

  /// 外网经 Cloudflare 等代理时 SSE 可能被整体缓冲而长时间无数据，
  /// 用静默计时器兜底：超时则改用历史接口增量补齐。
  Timer? _silenceTimer;
  bool _watchdogFilling = false;
  static const _silenceThreshold = Duration(seconds: 20);
  DateTime _lastLiveAt = DateTime.now();

  bool get isRunning => _running;

  /// 正在通过历史接口补齐（说明当前 SSE 可能被代理缓冲）。
  bool get backfilling => _watchdogFilling;

  List<LogEntry> get filtered {
    return _entries.where((e) => e.matches(query, levelFilter)).toList();
  }

  int get totalCount => _entries.length;

  Future<void> start() async {
    if (_running) return;
    _running = true;
    await loadHistory();
    if (!_running) return;
    _lastLiveAt = DateTime.now();
    _startWatchdog();
    unawaited(_connectLoop());
  }

  Future<void> stop() async {
    _running = false;
    _silenceTimer?.cancel();
    _silenceTimer = null;
    final done = _streamDone;
    if (done != null && !done.isCompleted) done.complete();
    await _subscription?.cancel();
    _subscription = null;
    liveStatus = 'idle';
    notifyListeners();
  }

  /// 每 10s 检查一次：已连上但超过阈值没有任何事件，就判定流被代理缓冲/半死。
  void _startWatchdog() {
    _silenceTimer?.cancel();
    _silenceTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!_running || liveStatus != 'connected') return;
      if (_watchdogFilling) return;
      final silentFor = DateTime.now().difference(_lastLiveAt);
      if (silentFor >= _silenceThreshold) {
        unawaited(_backfillFromHistory());
      }
    });
  }

  /// 用历史接口补一批新日志；配合 SSE 未收到数据时使用，按 key 去重。
  Future<void> _backfillFromHistory() async {
    _watchdogFilling = true;
    notifyListeners();
    try {
      final raw = await _api.logHistory();
      final entries = raw.map(LogEntry.fromJson).toList();
      var added = 0;
      for (final entry in entries) {
        final key = _keyOf(entry);
        if (_seen.contains(key)) continue;
        _remember(key);
        _entries.add(entry);
        added++;
      }
      if (added > 0) {
        _entries.sort((a, b) => a.time.compareTo(b.time));
        while (_entries.length > _maxEntries) {
          final removed = _entries.removeAt(0);
          final removedKey = _keyOf(removed);
          if (_seen.remove(removedKey)) _seenOrder.remove(removedKey);
        }
        notifyListeners();
      }
    } on AuthExpiredException {
      onAuthExpired?.call();
      _running = false;
    } catch (_) {
      // 兜底失败不影响主流程，等下一轮静默再试
    } finally {
      // 无论是否有新增都刷新计时，避免静默期间每 10s 就请求一次历史。
      _lastLiveAt = DateTime.now();
      _watchdogFilling = false;
      notifyListeners();
    }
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
        _lastLiveAt = DateTime.now();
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
        _lastLiveAt = DateTime.now();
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
    _silenceTimer?.cancel();
    _silenceTimer = null;
    final done = _streamDone;
    if (done != null && !done.isCompleted) done.complete();
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
