import 'package:flutter_test/flutter_test.dart';
import 'package:project6/services/catalog_cache.dart';

void main() {
  final saved = DateTime(2026, 1, 1);
  final meals = [
    {'idMeal': '1', 'strMeal': 'Tacos', 'strIngredient1': 'Beef'},
    {'idMeal': '2', 'strMeal': 'Pie', 'strIngredient1': 'Apple'},
  ];

  setUp(CatalogCache.clear);
  tearDown(CatalogCache.clear);

  test('No cache file gives null', () async {
    expect(await CatalogCache.load(), isNull);
  });

  test('Saved meals come back unchanged', () async {
    await CatalogCache.save(meals, now: saved);

    final back = await CatalogCache.load(now: saved.add(const Duration(days: 1)));

    expect(back, meals);
  });

  test('An old cache is ignored unless stale is allowed', () async {
    await CatalogCache.save(meals, now: saved);
    final later = saved.add(CatalogCache.maxAge + const Duration(days: 1));

    expect(await CatalogCache.load(now: later), isNull);
    expect(await CatalogCache.load(now: later, allowStale: true), meals);
  });
}
