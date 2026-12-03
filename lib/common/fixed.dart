class _Ring<T> {
  _Ring(this.capacity) : _buffer = List<T?>.filled(capacity, null);

  final int capacity;
  final List<T?> _buffer;
  int _start = 0;
  int _length = 0;

  int get length => _length;

  void add(T item) {
    if (_length < capacity) {
      _buffer[(_start + _length) % capacity] = item;
      _length++;
      return;
    }
    _buffer[_start] = item;
    _start = (_start + 1) % capacity;
  }

  void addAll(Iterable<T> items) {
    for (final item in items) {
      add(item);
    }
  }

  T operator [](int index) => _buffer[(_start + index) % capacity] as T;

  void operator []=(int index, T value) {
    _buffer[(_start + index) % capacity] = value;
  }

  void clear() {
    for (var index = 0; index < _length; index++) {
      _buffer[(_start + index) % capacity] = null;
    }
    _start = 0;
    _length = 0;
  }

  List<T> toList() =>
      List<T>.generate(_length, (index) => this[index], growable: false);
}

class FixedList<T> {
  final int maxLength;
  final _Ring<T> _ring;

  final int _revision;
  List<T>? _snapshot;

  FixedList(this.maxLength, {List<T>? list})
    : assert(maxLength > 0, 'FixedList without a cap grows without bound'),
      _ring = _Ring<T>(maxLength)..addAll(list ?? const []),
      _revision = 0;

  FixedList._(this.maxLength, this._ring, this._revision);

  int get revision => _revision;

  void add(T item) {
    _ring.add(item);
    _snapshot = null;
  }

  void clear() {
    _ring.clear();
    _snapshot = null;
  }

  FixedList<T> append(T item) {
    add(item);
    return FixedList._(maxLength, _ring, _revision + 1);
  }

  FixedList<T> replace(Map<int, T> items) {
    items.forEach((index, item) => _ring[index] = item);
    _snapshot = null;
    return FixedList._(maxLength, _ring, _revision + 1);
  }

  List<T> get list => _snapshot ??= List.unmodifiable(_ring.toList());

  int get length => _ring.length;

  T operator [](int index) => _ring[index];

  FixedList<T> copyWith() {
    return FixedList(maxLength, list: _ring.toList());
  }

  @override
  bool operator ==(Object other) =>
      other is FixedList<T> &&
      identical(other._ring, _ring) &&
      other._revision == _revision;

  @override
  int get hashCode => Object.hash(identityHashCode(_ring), _revision);
}

/// Restores the head that [latest] trimmed off [current] so a paused view
/// stays anchored; the result is capped at [limit] from the tail.
List<T> retainTrimmedHead<T>(
  List<T> current,
  List<T> latest,
  int limit, {
  Object Function(T item)? keyOf,
}) {
  if (current.isEmpty || latest.isEmpty) {
    return latest;
  }
  final first = latest.first;
  final index = keyOf == null
      ? current.indexWhere((item) => identical(item, first))
      : current.indexWhere((item) => keyOf(item) == keyOf(first));
  if (index == 0) {
    return latest;
  }
  final head = index > 0 ? current.sublist(0, index) : current;
  return List.unmodifiable([...head, ...latest].take(limit));
}
