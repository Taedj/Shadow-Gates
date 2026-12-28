/// Bounded, idempotent event & reward receipt log (`M7.1`, `R-14`).
///
/// Prevents repeat triggers or replayed commands from double-granting rewards
/// while keeping save storage bounded to [maxEntries].
class EventReceiptLog {
  EventReceiptLog({
    this.maxEntries = 256,
    Iterable<String> initialReceipts = const [],
  }) {
    for (final id in initialReceipts) {
      _order.add(id);
      _seen.add(id);
    }
    _trim();
  }

  final int maxEntries;
  final List<String> _order = [];
  final Set<String> _seen = {};

  bool hasReceipt(String receiptId) => _seen.contains(receiptId);

  /// Records [receiptId] and returns `true` only the first time it is seen.
  bool recordOnce(String receiptId) {
    if (receiptId.isEmpty || _seen.contains(receiptId)) return false;
    _order.add(receiptId);
    _seen.add(receiptId);
    _trim();
    return true;
  }

  List<String> toJson() => List.unmodifiable(_order);

  void _trim() {
    while (_order.length > maxEntries) {
      final oldest = _order.removeAt(0);
      _seen.remove(oldest);
    }
  }
}
