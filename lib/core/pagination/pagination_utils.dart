List<T> appendUniqueById<T>({
  required List<T> existing,
  required List<T> incoming,
  required String Function(T item) idOf,
}) {
  final seenIds = existing.map(idOf).toSet();
  final merged = List<T>.from(existing);

  for (final item in incoming) {
    final id = idOf(item);
    if (seenIds.add(id)) {
      merged.add(item);
    }
  }

  return merged;
}
