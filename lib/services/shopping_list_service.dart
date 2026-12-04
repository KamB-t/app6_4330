import 'package:project6/models/pantry_item.dart';
import 'package:project6/models/recipe.dart';
import 'package:project6/models/shopping_item.dart';
import 'package:project6/services/ingredient_match.dart';

// Name matching and unit conversion live in ingredient_match.dart.

/// The (non-expired) pantry, reduced to amounts that can be compared and used
/// up. Rows for the same food and unit family are added together. A recipe
/// ingredient can draw from any stock whose name matches (see [namesMatch]),
/// exact names first, and each stock is only spent once.
class _PantryPool {
  final List<_Stock> _stocks = [];

  _PantryPool(List<PantryItem> pantryItems, DateTime? now) {
    for (final p in pantryItems) {
      if (p.isExpired(now)) continue; // expired food can't cover a recipe
      final name = canonicalName(p.name);
      final m = measure(p.name, p.qty, p.unit);
      _Stock? same;
      for (final s in _stocks) {
        if (s.name == name && s.family == m.family) same = s;
      }
      if (same != null) {
        same.base += m.base;
      } else {
        _stocks.add(_Stock(name, m.family, m.base));
      }
    }
  }

  /// True if the pantry holds this food in any unit (even if used up above).
  bool hasName(String canonical) =>
      _stocks.any((s) => canonicalNamesMatch(s.name, canonical));

  /// Uses up to [need] of the food from the pantry and returns how much was
  /// found. Same unit family only.
  double take(String canonical, String family, double need) {
    final supply = [
      for (final s in _stocks)
        if (s.family == family && canonicalNamesMatch(s.name, canonical)) s,
    ]..sort((a, b) {
        final ea = a.name == canonical ? 0 : 1;
        final eb = b.name == canonical ? 0 : 1;
        return ea.compareTo(eb);
      });
    var taken = 0.0;
    for (final s in supply) {
      if (taken >= need) break;
      final use = s.base < need - taken ? s.base : need - taken;
      if (use <= 0) continue;
      s.base -= use;
      taken += use;
    }
    return taken;
  }
}

class _Stock {
  final String name; // canonical
  final String family;
  double base;
  _Stock(this.name, this.family, this.base);
}

/// Whole pieces can't be bought in parts: 0.4 of an onion means 1 onion.
double _wholeCount(double q) {
  final up = (q - 0.001).ceilToDouble();
  return up < 1 ? 1 : up;
}

/// Builds the shopping list.
///
/// [planRecipes] has one entry per recipe, so a recipe passed twice counts
/// its ingredients twice.
///
/// Names are matched loosely ("tomatoes" = "tomato", pantry "chicken" covers
/// "chicken breast"), units convert (see ingredient_match.dart), amounts within
/// 5% count as covered, water is never listed, and anything you own in
/// salt or pepper counts as enough. Counts round up to whole pieces. Expired
/// pantry items are ignored.
List<ShoppingItem> generateShoppingList(
    List<Recipe> planRecipes,
    List<PantryItem> pantryItems, {
    DateTime? now, // only tests pass this, to pin "today"
    }) {
  // Collect and group by food + unit. The first spelling seen is the name
  // shown on the list.
  final grouped = <String, ShoppingItem>{};
  for (final recipe in planRecipes) {
    for (final ing in recipe.ingredients) {
      final name = ing.name.trim().toLowerCase();
      final key = '${canonicalName(name)}|${ing.unit}';
      final item = grouped.putIfAbsent(
        key,
            () => ShoppingItem(
            name: name, qty: 0, unit: ing.unit, fromRecipes: <String>[]),
      );
      item.qty += ing.qty;
      if (!item.fromRecipes.contains(recipe.name)) {
        item.fromRecipes.add(recipe.name);
      }
    }
  }

  // Subtract the pantry. Each pantry amount is used up once, so two recipe
  // lines for the same food in different units can't both spend it.
  final pantry = _PantryPool(pantryItems, now);

  final result = <ShoppingItem>[];
  for (final item in grouped.values) {
    final canon = canonicalName(item.name);
    if (isAlwaysAvailable(canon)) continue;
    if (isSeasoningStaple(canon) && pantry.hasName(canon)) continue;
    final need = measure(item.name, item.qty, item.unit);
    final taken = pantry.take(canon, need.family, need.base);
    final remaining = need.base - taken;
    if (remaining <= need.base * kAmountTolerance + 0.001) continue;
    final qty = fromMeasure(item.name, remaining, item.unit);
    item.qty = item.unit == 'count' ? _wholeCount(qty) : _round(qty);
    if (item.qty <= 0) continue;
    result.add(item);
  }

  // Sort alphabetically by name.
  result.sort((a, b) {
    final byName = a.name.compareTo(b.name);
    return byName != 0 ? byName : a.unit.compareTo(b.unit);
  });
  return result;
}

// Avoids results like 0.30000000000000004 from decimal arithmetic.
double _round(double v) => (v * 10000).round() / 10000;

/// Monday and Sunday (both at midnight) of the week containing [now].
List<DateTime> currentWeekRange([DateTime? now]) {
  final t = now ?? DateTime.now();
  final monday = DateTime(t.year, t.month, t.day - (t.weekday - 1));
  return [monday, DateTime(monday.year, monday.month, monday.day + 6)];
}

// ---------------------------------------------------------------------------
// Pantry-based recipe recommendations
// ---------------------------------------------------------------------------

/// How well one recipe is covered by the pantry.
class RecipeMatch {
  final Recipe recipe;

  /// Ingredients fully covered: same name and enough quantity (units convert
  /// within a family, e.g. 4 l covers 2 tbsp).
  final int have;

  /// Ingredients where the pantry has the name, but not enough of it, or it
  /// is stored in a unit that can't convert (e.g. grams vs. count).
  final int low;

  /// Total ingredients in the recipe.
  final int total;

  /// Names of ingredients that are missing or low (what you would still buy).
  final List<String> missing;

  const RecipeMatch({
    required this.recipe,
    required this.have,
    required this.low,
    required this.total,
    required this.missing,
  });

  /// 0 to 1. A "low" ingredient counts as half, because you own some of it.
  double get score => total == 0 ? 0 : (have + 0.5 * low) / total;

  /// Every ingredient is in the pantry in a big enough amount.
  bool get canMakeNow => total > 0 && have == total;
}

/// Scores every recipe against the pantry, best match first.
///
/// Uses the same rules as [generateShoppingList]: loose name matching, unit
/// conversion, 5% tolerance, and expired pantry items ignored. Ties are broken
/// by fewer missing ingredients, then by recipe name.
List<RecipeMatch> rankRecipesByPantry(
  List<Recipe> recipes,
  List<PantryItem> pantryItems, {
  DateTime? now, // only tests pass this, to pin "today"
}) {
  final matches = <RecipeMatch>[];
  for (final recipe in recipes) {
    // A fresh pantry per recipe: its ingredients draw from it one by one.
    final pantry = _PantryPool(pantryItems, now);
    var have = 0;
    var low = 0;
    final missing = <String>[];
    for (final ing in recipe.ingredients) {
      final name = ing.name.trim().toLowerCase();
      final canon = canonicalName(name);
      if (isAlwaysAvailable(canon) ||
          (isSeasoningStaple(canon) && pantry.hasName(canon))) {
        have++;
        continue;
      }
      final need = measure(ing.name, ing.qty, ing.unit);
      final taken = pantry.take(canon, need.family, need.base);
      if (taken >= need.base - need.base * kAmountTolerance - 0.001) {
        have++;
      } else if (pantry.hasName(canon)) {
        low++; // you own some, but not enough (or in a unit we can't convert)
        missing.add(name);
      } else {
        missing.add(name);
      }
    }
    matches.add(RecipeMatch(
      recipe: recipe,
      have: have,
      low: low,
      total: recipe.ingredients.length,
      missing: missing,
    ));
  }

  matches.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    final byMissing = a.missing.length.compareTo(b.missing.length);
    if (byMissing != 0) return byMissing;
    return a.recipe.name.compareTo(b.recipe.name);
  });
  return matches;
}


// ---------------------------------------------------------------------------
// Using a recipe's ingredients up
// ---------------------------------------------------------------------------

/// What starting a recipe does to the pantry.
class PantryDeduction {
  /// Pantry item id -> quantity left, in that item's own unit. 0 means the
  /// item is used up and should be removed. Items not listed are untouched.
  final Map<String, double> newQty;

  /// Ingredients the pantry couldn't fully cover (everything usable was used).
  final List<String> shortfall;

  const PantryDeduction(this.newQty, this.shortfall);
}

/// Subtracts [ingredients] from [pantryItems]. Same rules as the shopping
/// list: loose name matching, unit conversion, expired items are never used.
/// Items with the exact name go first, then the ones that expire soonest.
PantryDeduction deductFromPantry(
  List<Ingredient> ingredients,
  List<PantryItem> pantryItems, {
  DateTime? now, // only tests pass this, to pin "today"
}) {
  int byExpiry(PantryItem a, PantryItem b) {
    final ea = a.expiryDate, eb = b.expiryDate;
    if (ea == null && eb == null) return 0;
    if (ea == null) return 1; // no expiry date: use last
    if (eb == null) return -1;
    return ea.compareTo(eb);
  }

  final usable = pantryItems.where((p) => !p.isExpired(now)).toList();
  final measures = {
    for (final p in usable) p.id: measure(p.name, p.qty, p.unit),
  };
  final leftBase = {for (final p in usable) p.id: measures[p.id]!.base};
  final touched = <String>{};
  final shortfall = <String>[];

  for (final ing in ingredients) {
    final name = ing.name.trim().toLowerCase();
    final canon = canonicalName(name);
    if (isAlwaysAvailable(canon)) continue; // water: nothing to use up
    final need = measure(ing.name, ing.qty, ing.unit);
    var left = need.base;

    // Items with exactly this name first, then looser matches; within those,
    // the item that expires soonest first.
    final candidates = [
      for (final p in usable)
        if (measures[p.id]!.family == need.family &&
            canonicalNamesMatch(canonicalName(p.name), canon))
          p,
    ]..sort((a, b) {
        final ea = canonicalName(a.name) == canon ? 0 : 1;
        final eb = canonicalName(b.name) == canon ? 0 : 1;
        return ea != eb ? ea.compareTo(eb) : byExpiry(a, b);
      });
    for (final p in candidates) {
      if (left <= 0.001) break;
      final avail = leftBase[p.id]!;
      if (avail <= 0) continue;
      final take = avail < left ? avail : left;
      leftBase[p.id] = avail - take;
      left -= take;
      touched.add(p.id);
    }

    if (left > need.base * kAmountTolerance + 0.001) {
      // Owning any salt or pepper is enough, whatever the amount or unit.
      final enough = isSeasoningStaple(canon) &&
          usable.any((p) => canonicalNamesMatch(canonicalName(p.name), canon));
      if (!enough) shortfall.add(name);
    }
  }

  final newQty = <String, double>{};
  for (final p in usable) {
    if (!touched.contains(p.id)) continue;
    final rest = _round(fromMeasure(p.name, leftBase[p.id]!, p.unit));
    newQty[p.id] = rest <= 0.0001 ? 0 : rest;
  }
  return PantryDeduction(newQty, shortfall);
}
