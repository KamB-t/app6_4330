import 'package:flutter_test/flutter_test.dart';
import 'package:project6/models/pantry_item.dart';
import 'package:project6/models/recipe.dart';
import 'package:project6/services/ingredient_match.dart';
import 'package:project6/services/shopping_list_service.dart';

Recipe recipe(String name, List<Ingredient> ingredients) =>
    Recipe(name: name, ingredients: ingredients);

Ingredient ing(String name, double qty, String unit) =>
    Ingredient(name: name, qty: qty, unit: unit);

PantryItem pantryItem(String name, double qty, String unit) =>
    PantryItem(name: name, qty: qty, unit: unit);

void main() {
  group('canonicalName', () {
    test('plurals, prep words, brackets and case are ignored', () {
      expect(canonicalName('Tomatoes'), 'tomato');
      expect(canonicalName('fresh chopped Parsley'), 'parsley');
      expect(canonicalName('Boneless, skinless chicken breasts'),
          'chicken breast');
      expect(canonicalName('Spaghetti (dry)'), 'spaghetti');
      expect(canonicalName('Large Eggs'), 'egg');
      expect(canonicalName('extra virgin olive oil'), 'olive oil');
    });

    test('common synonyms are merged', () {
      expect(canonicalName('scallions'), 'green onion');
      expect(canonicalName('plain flour'), 'flour');
      expect(canonicalName('minced beef'), 'ground beef');
      expect(canonicalName('Freshly ground black pepper'), 'pepper');
      expect(canonicalName('courgette'), 'zucchini');
    });

    test('ground beef keeps its "ground"', () {
      expect(canonicalName('Ground beef'), 'ground beef');
    });
  });

  group('namesMatch', () {
    test('a plainer name matches a more specific one', () {
      expect(namesMatch('chicken', 'chicken breast'), isTrue);
      expect(namesMatch('garlic cloves', 'garlic'), isTrue);
      expect(namesMatch('tomatoes', 'Tomato'), isTrue);
      expect(namesMatch('ground beef', 'minced beef'), isTrue);
    });

    test('different products do not match', () {
      expect(namesMatch('milk', 'coconut milk'), isFalse);
      expect(namesMatch('tomato', 'tomato sauce'), isFalse);
      expect(namesMatch('egg', 'egg noodles'), isFalse);
      expect(namesMatch('butter', 'peanut butter'), isFalse);
      expect(namesMatch('oil', 'olive oil'), isFalse);
      expect(namesMatch('pepper', 'bell pepper'), isFalse);
      expect(namesMatch('rice', 'rice vinegar'), isFalse);
    });
  });

  group('shopping list and ranking use the friendlier matching', () {
    test('pantry chicken covers chicken breast', () {
      final r = recipe('Stir fry', [ing('chicken breast', 400, 'g')]);
      final pantry = [pantryItem('chicken', 500, 'g')];

      expect(generateShoppingList([r], pantry), isEmpty);
      expect(rankRecipesByPantry([r], pantry).single.canMakeNow, isTrue);
    });

    test('plural and singular names are the same food', () {
      final r = recipe('Salad', [ing('tomato', 2, 'count')]);
      final pantry = [pantryItem('Tomatoes', 3, 'count')];

      expect(generateShoppingList([r], pantry), isEmpty);
    });

    test('coconut milk does not cover milk', () {
      final r = recipe('Pancakes', [ing('milk', 300, 'ml')]);
      final pantry = [pantryItem('coconut milk', 400, 'ml')];

      expect(generateShoppingList([r], pantry).single.qty, 300);
      final m = rankRecipesByPantry([r], pantry).single;
      expect(m.have, 0);
      expect(m.low, 0);
    });

    test('flour in grams covers flour in cups', () {
      final r = recipe('Pancakes', [ing('flour', 2, 'cup')]);
      final pantry = [pantryItem('flour', 500, 'g')];

      expect(generateShoppingList([r], pantry), isEmpty);
    });

    test('onions by weight cover onions by count', () {
      final r = recipe('Soup', [ing('onion', 2, 'count')]);
      final pantry = [pantryItem('onion', 300, 'g')];

      expect(generateShoppingList([r], pantry), isEmpty);
    });

    test('a missing count rounds up to a whole piece', () {
      final r = recipe('Soup', [ing('onion', 2, 'count')]);
      final pantry = [pantryItem('onion', 100, 'g')];

      final list = generateShoppingList([r], pantry);
      expect(list.single.unit, 'count');
      expect(list.single.qty, 2); // 200 g short is 1.33 onions, so buy 2
    });

    test('within 5% counts as covered (450 g for 1 lb)', () {
      final r = recipe('Burgers', [ing('ground beef', 1, 'lbs')]);
      final pantry = [pantryItem('ground beef', 450, 'g')];

      expect(generateShoppingList([r], pantry), isEmpty);
    });

    test('water is never listed; any salt or pepper is enough', () {
      final r = recipe('Soup', [
        ing('water', 1, 'l'),
        ing('salt', 2, 'tbsp'),
        ing('pepper', 1, 'tsp'),
      ]);
      final pantry = [
        pantryItem('sea salt', 1, 'tsp'),
        pantryItem('black pepper', 1, 'count'),
      ];

      expect(generateShoppingList([r], pantry), isEmpty);
      expect(rankRecipesByPantry([r], pantry).single.canMakeNow, isTrue);
    });

    test('salt you do not own is still listed', () {
      final r = recipe('Soup', [ing('salt', 1, 'tsp')]);

      expect(generateShoppingList([r], []).single.name, 'salt');
    });

    test('two recipe lines share one pantry stock (ranking too)', () {
      final r = recipe('Sauce', [
        ing('tomato', 2, 'count'),
        ing('tomatoes', 2, 'count'),
      ]);
      final pantry = [pantryItem('tomato', 2, 'count')];

      final m = rankRecipesByPantry([r], pantry).single;
      expect(m.have, 1);
      expect(m.low, 1);
    });
  });

  group('starting a recipe', () {
    test('uses the exact-name item before a looser one', () {
      final d = deductFromPantry(
        [ing('chicken', 300, 'g')],
        [
          PantryItem(id: 'breast', name: 'chicken breast', qty: 500, unit: 'g'),
          PantryItem(id: 'plain', name: 'chicken', qty: 500, unit: 'g'),
        ],
      );

      expect(d.newQty, {'plain': 200});
    });

    test('does not use up water or invent a shortfall for it', () {
      final d = deductFromPantry([ing('water', 1, 'l')], []);

      expect(d.newQty, isEmpty);
      expect(d.shortfall, isEmpty);
    });
  });
}
