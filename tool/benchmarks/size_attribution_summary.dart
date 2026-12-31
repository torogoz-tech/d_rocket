/// A bounded summary of the categories present in Flutter's App Size tree.
class SizeAttributionSummary {
  const SizeAttributionSummary(this.bytesByCategory);

  final Map<String, int> bytesByCategory;
}
