// Friendlier ingredient names and amounts for the pantry logic. Pure Dart.
//
// NAMES. "Tomatoes", "fresh tomato" and "tomato" are the same food, and a
// pantry "chicken" covers a recipe's "chicken breast". But "milk" does not
// cover "coconut milk" and "tomato" does not cover "tomato sauce".
//
// AMOUNTS. Units convert inside a family (g/kg/lbs, ml/l/tsp/tbsp/cup/fl oz).
// For a small list of common foods, volumes and counts also convert to grams
// (2 cups of flour, 1 onion), so a pantry in grams can cover a recipe in cups.
// These conversions are approximate on purpose. Anything not in the tables
// keeps the old rule: it only matches its own family.

/// Words that describe how food is prepared or sold, not what it is.
const _noise = <String>{
  'fresh', 'freshly', 'frozen', 'dried', 'dry', 'chopped', 'diced', 'minced',
  'sliced', 'grated', 'shredded', 'peeled', 'ripe', 'large', 'medium', 'small',
  'big', 'extra', 'virgin', 'boneless', 'skinless', 'organic', 'finely',
  'roughly', 'thinly', 'coarsely', 'optional', 'taste', 'to', 'of', 'a', 'an',
  'the', 'and', 'or', 'for', 'with', 'unsalted', 'salted', 'plain', 'lean',
  'raw', 'pure', 'good', 'quality', 'fine', 's',
};

/// Different spellings or names for the same food. Keys are already in the
/// cleaned, singular form (see [canonicalName]).
const _synonyms = <String, String>{
  'scallion': 'green onion',
  'spring onion': 'green onion',
  'capsicum': 'bell pepper',
  'coriander': 'cilantro',
  'coriander leaf': 'cilantro',
  'aubergine': 'eggplant',
  'courgette': 'zucchini',
  'beef mince': 'ground beef',
  'pork mince': 'ground pork',
  'all purpose flour': 'flour',
  'caster sugar': 'sugar',
  'granulated sugar': 'sugar',
  'white sugar': 'sugar',
  'icing sugar': 'powdered sugar',
  'confectioner sugar': 'powdered sugar',
  'double cream': 'heavy cream',
  'whipping cream': 'heavy cream',
  'heavy whipping cream': 'heavy cream',
  'chilli': 'chili',
  'chile': 'chili',
  'prawn': 'shrimp',
  'garbanzo bean': 'chickpea',
  'rocket': 'arugula',
  'bicarbonate soda': 'baking soda',
  'sweetcorn': 'corn',
  'sea salt': 'salt',
  'kosher salt': 'salt',
  'table salt': 'salt',
  'black pepper': 'pepper',
  'ground black pepper': 'pepper',
  'white pepper': 'pepper',
  'yoghurt': 'yogurt',
  'tomato puree': 'tomato paste',
  'cornflour': 'cornstarch',
  'corn flour': 'cornstarch',
  'beetroot': 'beet',
};

const _irregularPlurals = <String, String>{
  'leaves': 'leaf',
  'loaves': 'loaf',
  'knives': 'knife',
};

/// When one name is the start of a longer one ("tomato" / "tomato sauce"),
/// these extra words mean the longer one is a different product.
const _differentProduct = <String>{
  'sauce', 'paste', 'puree', 'juice', 'vinegar', 'powder', 'flour', 'oil',
  'stock', 'broth', 'milk', 'cream', 'extract', 'syrup', 'seasoning', 'soup',
  'wine', 'noodle', 'bread', 'cake', 'chip', 'flake', 'pickle', 'jam',
  'jelly', 'butter', 'sprout', 'salt', 'starch',
};

/// Seasonings: if you own any, we assume there is enough for a recipe.
const _seasoningStaples = <String>{'salt', 'pepper'};

/// Share of a recipe amount that may be missing before it counts as short
/// (so 450 g covers 1 lb, and 1.96 cups covers 2 cups).
const double kAmountTolerance = 0.05;

final Map<String, String> _canonicalCache = {};

/// The cleaned-up form of an ingredient name that two names are compared by:
/// lowercase, without prep words ("fresh", "chopped"), numbers or brackets,
/// singular, with common synonyms merged.
String canonicalName(String raw) {
  return _canonicalCache.putIfAbsent(raw, () {
    final lower = raw
        .toLowerCase()
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        // "minced" is dropped below as a prep word, but "minced beef" is meat.
        .replaceAllMapped(
            RegExp(r'\bminced (beef|pork)\b'), (m) => '${m[1]} mince');
    final words = lower
        .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
        .where((w) => w.isNotEmpty && !RegExp(r'^\d+$').hasMatch(w))
        .toList();
    final kept = [
      for (final w in words)
        if (!_noise.contains(w)) _singular(w),
    ];
    final tokens = kept.isEmpty ? [for (final w in words) _singular(w)] : kept;
    final joined = tokens.join(' ');
    return _synonyms[joined] ?? joined;
  });
}

String _singular(String w) {
  final irregular = _irregularPlurals[w];
  if (irregular != null) return irregular;
  if (w.length <= 3) return w;
  if (w.endsWith('ies') && w.length > 4) {
    return '${w.substring(0, w.length - 3)}y';
  }
  if (w.endsWith('oes') ||
      w.endsWith('ches') ||
      w.endsWith('shes') ||
      w.endsWith('sses') ||
      w.endsWith('xes')) {
    return w.substring(0, w.length - 2);
  }
  if (w.endsWith('s') &&
      !w.endsWith('ss') &&
      !w.endsWith('us') &&
      !w.endsWith('is')) {
    return w.substring(0, w.length - 1);
  }
  return w;
}

/// True if two ingredient names are the same food, or one is a plainer
/// version of the other: "chicken" and "chicken breast" match, "milk" and
/// "coconut milk" do not.
bool namesMatch(String a, String b) =>
    canonicalNamesMatch(canonicalName(a), canonicalName(b));

/// [namesMatch] for names that are already canonical.
bool canonicalNamesMatch(String x, String y) {
  if (x == y) return true;
  final xt = x.split(' ');
  final yt = y.split(' ');
  final short = xt.length <= yt.length ? xt : yt;
  final long = xt.length <= yt.length ? yt : xt;
  if (short.length == long.length) return false;
  // The shorter name must be the first words of the longer one.
  for (var i = 0; i < short.length; i++) {
    if (short[i] != long[i]) return false;
  }
  // ...and the extra words must not make it a different product.
  for (var i = short.length; i < long.length; i++) {
    if (_differentProduct.contains(long[i])) return false;
  }
  return true;
}

/// Water is never bought or used up.
bool isAlwaysAvailable(String canonical) => canonical == 'water';

bool isSeasoningStaple(String canonical) =>
    _seasoningStaples.contains(canonical);

// ---------------------------------------------------------------------------
// Amounts
// ---------------------------------------------------------------------------

const Map<String, double> _gramsPerUnit = {'g': 1, 'kg': 1000, 'lbs': 453.592};
const Map<String, double> _mlPerUnit = {
  'ml': 1,
  'l': 1000,
  'tsp': 4.92892,
  'tbsp': 14.7868,
  'cup': 236.588,
  'fl oz': 29.5735,
};

/// Grams per millilitre for common foods, so cups and tbsp can meet grams.
const Map<String, double> _density = {
  'water': 1.0,
  'milk': 1.03,
  'cream': 1.0,
  'heavy cream': 1.0,
  'yogurt': 1.03,
  'oil': 0.92,
  'olive oil': 0.92,
  'vegetable oil': 0.92,
  'canola oil': 0.92,
  'butter': 0.96,
  'flour': 0.53,
  'sugar': 0.85,
  'brown sugar': 0.93,
  'powdered sugar': 0.5,
  'rice': 0.8,
  'oat': 0.35,
  'honey': 1.42,
  'salt': 1.2,
  'soy sauce': 1.15,
};

/// Typical grams in one piece, so "2 onions" can meet "300 g of onion".
const Map<String, double> _gramsPerPiece = {
  'onion': 150,
  'egg': 50,
  'tomato': 120,
  'potato': 170,
  'carrot': 70,
  'apple': 180,
  'banana': 120,
  'bell pepper': 150,
  'cucumber': 300,
  'zucchini': 200,
  'avocado': 170,
  'chicken breast': 200,
};

/// An amount reduced to a comparable form: [family] says what it can be
/// compared with, [base] is the amount in that family's base unit.
class Measure {
  final String family;
  final double base;
  const Measure(this.family, this.base);
}

/// Reduces [qty] [unit] of [name] to a [Measure]. Mass is grams, volume is
/// ml, counts are pieces. If the food is in the density or piece tables,
/// volumes and counts are turned into grams ("mass") so they compare with
/// weights. Unknown units only match themselves.
Measure measure(String name, double qty, String unit) {
  final grams = _gramsPerUnit[unit];
  if (grams != null) return Measure('mass', qty * grams);
  final key = canonicalName(name);
  final ml = _mlPerUnit[unit];
  if (ml != null) {
    final density = _density[key];
    return density == null
        ? Measure('volume', qty * ml)
        : Measure('mass', qty * ml * density);
  }
  if (unit == 'count') {
    final piece = _gramsPerPiece[key];
    if (piece != null) return Measure('mass', qty * piece);
  }
  return Measure(unit, qty);
}

/// Inverse of [measure]: turns a base amount back into [unit] for [name].
double fromMeasure(String name, double base, String unit) {
  final grams = _gramsPerUnit[unit];
  if (grams != null) return base / grams;
  final key = canonicalName(name);
  final ml = _mlPerUnit[unit];
  if (ml != null) {
    final density = _density[key];
    return density == null ? base / ml : base / (ml * density);
  }
  if (unit == 'count') {
    final piece = _gramsPerPiece[key];
    if (piece != null) return base / piece;
  }
  return base;
}
