import 'package:flutter/foundation.dart';

/// A fixed-capacity FIFO buffer.
///
/// When [length] reaches [capacity], adding a new item evicts the oldest one.
/// [items] returns a newest-first, unmodifiable snapshot suitable for direct
/// rendering in a list.
///
/// Backed by a plain [List]: eviction shifts elements (a contiguous memmove,
/// no allocation), and [replace] is a single index assignment.
class RingBuffer<T> {
  /// Creates a ring buffer holding at most [capacity] items.
  ///
  /// [capacity] must be greater than zero. [onMutate], if given, is invoked
  /// after every mutation ([add], a successful [replace], or [clear]) — this
  /// is the single choke point all buffer writes pass through, regardless of
  /// which inspector owns the buffer.
  RingBuffer(this.capacity, {this.onMutate})
    : assert(capacity > 0, 'capacity must be > 0');

  /// Maximum number of retained items.
  final int capacity;

  /// Invoked after every mutation. See constructor doc.
  ///
  /// Must not call [add], [replace], or [clear] on this same buffer —
  /// doing so re-enters the mutation that is still on the call stack.
  final VoidCallback? onMutate;

  // Oldest item first, newest last.
  final List<T> _items = <T>[];
  List<T>? _cachedItems;

  /// Appends [item], evicting the oldest item if at capacity.
  void add(T item) {
    if (_items.length >= capacity) {
      _items.removeAt(0);
    }
    _items.add(item);
    _cachedItems = null;
    onMutate?.call();
  }

  /// Replaces [oldItem] with [newItem], keeping its position. Returns `false`
  /// when [oldItem] is no longer buffered (e.g. already evicted).
  ///
  /// The very instance is preferred; only if it is absent does the first `==`
  /// match win. Two equal-but-distinct items (e.g. network entries that differ
  /// only by `id`) therefore never swap slots.
  bool replace(T oldItem, T newItem) {
    var index = _items.indexWhere((e) => identical(e, oldItem));
    if (index < 0) index = _items.indexOf(oldItem);
    if (index < 0) return false;
    _items[index] = newItem;
    _cachedItems = null;
    onMutate?.call();
    return true;
  }

  /// A newest-first, unmodifiable snapshot of the buffered items.
  List<T> get items {
    _cachedItems ??= List<T>.unmodifiable(_items.toList().reversed);
    return _cachedItems!;
  }

  /// Removes all items.
  void clear() {
    _items.clear();
    _cachedItems = null;
    onMutate?.call();
  }

  /// The current number of buffered items.
  int get length => _items.length;

  /// Whether the buffer holds no items.
  bool get isEmpty => _items.isEmpty;
}
