import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

class _WorkerRequest {
  const _WorkerRequest(this.id, this.fn, this.arg);

  final int id;
  final dynamic Function(dynamic) fn;
  final dynamic arg;
}

class _WorkerResponse {
  const _WorkerResponse(this.id, {this.value, this.error});

  final int id;
  final dynamic value;
  final String? error;
}

/// Persistent single-worker Dart Isolate for CPU-heavy tasks (JSON decoding,
/// image preprocessing, JPEG encoding) so the UI thread stays smooth without
/// spawning a brand-new isolate on every frame or request.
class BackgroundExecutor {
  const BackgroundExecutor._();

  static const int _jsonIsolateThreshold = 2048;

  static Isolate? _isolate;
  static SendPort? _workerSendPort;
  static ReceivePort? _receivePort;
  static Completer<SendPort>? _starting;
  static int _nextId = 0;
  static final Map<int, Completer<dynamic>> _pending = {};

  static Future<SendPort> _ensureWorker() {
    final existing = _workerSendPort;
    if (existing != null) return Future<SendPort>.value(existing);
    final inflight = _starting;
    if (inflight != null) return inflight.future;

    final completer = Completer<SendPort>();
    _starting = completer;

    final receivePort = ReceivePort();
    _receivePort = receivePort;
    receivePort.listen((dynamic message) {
      if (message is SendPort) {
        _workerSendPort = message;
        if (!completer.isCompleted) completer.complete(message);
        return;
      }
      if (message is _WorkerResponse) {
        final task = _pending.remove(message.id);
        if (task == null) return;
        if (message.error != null) {
          task.completeError(StateError(message.error!));
        } else {
          task.complete(message.value);
        }
      }
    });

    Isolate.spawn(_workerEntry, receivePort.sendPort).then((iso) {
      _isolate = iso;
    }).catchError((Object e) {
      _starting = null;
      receivePort.close();
      if (!completer.isCompleted) completer.completeError(e);
    });

    return completer.future;
  }

  static void _workerEntry(SendPort mainPort) {
    final inbox = ReceivePort();
    mainPort.send(inbox.sendPort);
    inbox.listen((dynamic message) {
      if (message is! _WorkerRequest) return;
      try {
        final result = message.fn(message.arg);
        mainPort.send(_WorkerResponse(message.id, value: result));
      } catch (e) {
        mainPort.send(_WorkerResponse(message.id, error: e.toString()));
      }
    });
  }

  /// Runs a pure top-level/static function [fn] with [arg] on the reused worker.
  static Future<R> computeReused<A, R>(R Function(A) fn, A arg) async {
    if (kIsWeb) return fn(arg);
    final port = await _ensureWorker();
    final id = _nextId++;
    final completer = Completer<dynamic>();
    _pending[id] = completer;
    port.send(_WorkerRequest(id, (dynamic x) => fn(x as A), arg));
    return (await completer.future) as R;
  }

  /// Decodes large JSON strings off the UI thread using the reused worker.
  static Future<Map<String, dynamic>> decodeJsonMap(String raw) async {
    if (raw.isEmpty) return <String, dynamic>{};
    if (kIsWeb || raw.length < _jsonIsolateThreshold) {
      return _decodeToMap(raw);
    }
    return computeReused(_decodeToMap, raw);
  }

  static Map<String, dynamic> _decodeToMap(String raw) {
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'data': decoded};
  }

  /// Releases the worker isolate if the app wants to reclaim memory.
  static void dispose() {
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError(StateError('Worker disposed'));
    }
    _pending.clear();
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _workerSendPort = null;
    _receivePort?.close();
    _receivePort = null;
    _starting = null;
  }
}
