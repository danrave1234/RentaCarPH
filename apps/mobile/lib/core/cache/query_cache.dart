import 'dart:async';

class QueryCache {
  static const maxEntries = 128;
  final _values = <String, ({Object? data, DateTime time})>{};
  final _pending = <String, Future<Object?>>{};
  final _streams = <String, ReplayQuery<Object?>>{};

  T? peek<T>(String key) => _values[key]?.data as T?;

  void seed<T>(String key, T value) {
    _values.remove(key);
    if (_values.length >= maxEntries) _values.remove(_values.keys.first);
    _values[key] = (data: value, time: DateTime.now());
  }

  Future<T> fetch<T>(
    String key,
    Future<T> Function() loader, {
    Duration staleTime = const Duration(seconds: 60),
    bool force = false,
    void Function(T)? onFresh,
  }) {
    final pending = _pending[key];
    if (pending != null) return pending as Future<T>;
    final cached = _values[key];
    if (!force &&
        cached != null &&
        DateTime.now().difference(cached.time) < staleTime) {
      return Future.value(cached.data as T);
    }
    late final Future<T> request;
    request = Future.sync(loader)
        .then((value) {
          // A write or account change can invalidate this request before it returns.
          if (identical(_pending[key], request)) {
            seed(key, value);
            onFresh?.call(value);
          }
          return value;
        })
        .whenComplete(() {
          if (identical(_pending[key], request)) _pending.remove(key);
        });
    _pending[key] = request;
    return request;
  }

  T? peekStream<T>(String key) => _streams[key]?.latest as T?;

  void updateStream<T>(String key, T Function(T) update) {
    final stream = _streams[key] as ReplayQuery<T>?;
    if (stream != null && stream._hasValue) {
      stream._emit(update(stream.latest as T));
    }
  }

  Stream<T> watch<T>(String key, Stream<T> Function() factory) =>
      _streams.putIfAbsent(key, () => ReplayQuery<T>(factory))
          as ReplayQuery<T>;

  void invalidate([String? prefix]) {
    bool matches(String key) => prefix == null || key.startsWith(prefix);
    _values.removeWhere((key, _) => matches(key));
    _pending.removeWhere((key, _) => matches(key));
    for (final entry in _streams.entries) {
      if (matches(entry.key)) entry.value.refresh();
    }
  }

  void refreshStaleStreams() {
    for (final stream in _streams.values) {
      if (DateTime.now().difference(stream.updated) >
          const Duration(seconds: 60)) {
        stream.refresh();
      }
    }
  }

  void clear() {
    _values.clear();
    _pending.clear();
    for (final stream in _streams.values) {
      stream.dispose();
    }
    _streams.clear();
  }
}

/// Shares one source across listeners and retains its latest value between routes.
class ReplayQuery<T> extends Stream<T> {
  final Stream<T> Function() _factory;
  final _events = StreamController<T>.broadcast();
  StreamSubscription<T>? _source;
  int _generation = 0;
  bool _closed = false, _hasValue = false, _starting = false;
  Future<void>? _cancellation;
  T? latest;
  ({Object error, StackTrace stack})? _failure;
  DateTime updated = DateTime.fromMillisecondsSinceEpoch(0);

  ReplayQuery(this._factory);

  late final Stream<T> _replay = Stream.multi((listener) {
    if (_closed) {
      listener.close();
      return;
    }
    if (_hasValue) {
      listener.add(latest as T);
    } else if (_failure case final failure?) {
      listener.addError(failure.error, failure.stack);
    }
    final sub = _events.stream.listen(
      listener.addSync,
      onError: listener.addErrorSync,
      onDone: listener.closeSync,
    );
    listener.onCancel = sub.cancel;
    listener.onPause = sub.pause;
    listener.onResume = sub.resume;
    if (_source == null && !_starting) unawaited(_start());
  }, isBroadcast: true);

  @override
  bool get isBroadcast => true;

  @override
  StreamSubscription<T> listen(
    void Function(T)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _replay.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  Future<void> _start() async {
    _starting = true;
    final generation = ++_generation;
    try {
      if (_cancellation != null) await _cancellation;
      if (_closed || generation != _generation) return;
      _source = _factory().listen(
        (value) {
          if (generation != _generation) return;
          _emit(value);
        },
        onError: (Object error, StackTrace stack) {
          if (generation == _generation) _onError(error, stack);
        },
        onDone: () {
          if (generation == _generation) _source = null;
        },
      );
    } catch (error, stack) {
      if (generation == _generation) _onError(error, stack);
    } finally {
      if (generation == _generation) _starting = false;
    }
  }

  void _emit(T value) {
    _failure = null;
    latest = value;
    _hasValue = true;
    updated = DateTime.now();
    _events.add(value);
  }

  void _onError(Object error, StackTrace stack) {
    // Retain the last successful snapshot while realtime reconnects.
    if (_hasValue) return;
    _failure = (error: error, stack: stack);
    _events.addError(error, stack);
  }

  void refresh() {
    if (_closed) return;
    final source = _source;
    _source = null;
    if (source != null) _cancellation = source.cancel();
    if (source != null || _events.hasListener || _starting) unawaited(_start());
  }

  void dispose() {
    _closed = true;
    ++_generation;
    latest = null;
    unawaited(_source?.cancel());
    unawaited(_events.close());
  }
}
