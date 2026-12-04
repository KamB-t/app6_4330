import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:project6/models/recipe.dart';
import 'package:project6/models/pantry_item.dart';
import 'package:project6/models/shopping_item.dart';
import 'package:project6/services/ingredient_match.dart';
import 'package:project6/services/shopping_list_service.dart';

class FirestoreService {
  FirestoreService._();

  static final FirestoreService instance = FirestoreService._();

  final _db = FirebaseFirestore.instance;

  // Every document lives under users/{uid}/..., matching the security rules.
  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  CollectionReference<Map<String, dynamic>> get _recipes =>
      _db.collection('users').doc(_uid).collection('recipes');

  // ---------- Recipes ----------

  Stream<List<Recipe>> streamRecipes() {
    return _recipes.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => Recipe.fromMap(d.data(), id: d.id))
          .toList();
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return list;
    });
  }

  Future<void> addRecipe(Recipe recipe) async {
    final doc = _recipes.doc(); // Firestore generates the id
    recipe.id = doc.id;
    await doc.set(recipe.toMap());
  }

  /// Saves changes to an existing recipe.
  Future<void> updateRecipe(Recipe recipe) =>
      _recipes.doc(recipe.id).set(recipe.toMap());

  /// Starts a recipe: subtracts its ingredients from the pantry (items used up
  /// are deleted) and marks it in progress, in one batch. Returns the names of
  /// ingredients the pantry couldn't fully cover.
  Future<List<String>> startRecipe(Recipe recipe) async {
    final snap = await _pantry.get();
    final pantry = snap.docs
        .map((d) => PantryItem.fromMap(d.data(), id: d.id))
        .toList();
    final result = deductFromPantry(recipe.ingredients, pantry);

    final batch = _db.batch();
    result.newQty.forEach((id, qty) {
      if (qty <= 0) {
        batch.delete(_pantry.doc(id));
      } else {
        batch.update(_pantry.doc(id), {'qty': qty});
      }
    });
    batch.update(_recipes.doc(recipe.id), {'inProgress': true});
    await batch.commit();
    return result.shortfall;
  }

  /// Marks a started recipe completed. The pantry is not changed.
  Future<void> completeRecipe(String id) =>
      _recipes.doc(id).update({'inProgress': false});

  Future<void> deleteRecipe(String id) => _recipes.doc(id).delete();

  // ---------- Pantry ----------

  CollectionReference<Map<String, dynamic>> get _pantry =>
      _db.collection('users').doc(_uid).collection('pantry');

  Stream<List<PantryItem>> streamPantry() {
    return _pantry.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => PantryItem.fromMap(d.data(), id: d.id))
          .toList();
      list.sort((a, b) => a.name.compareTo(b.name));
      return list;
    });
  }

  Future<void> addPantryItem(PantryItem item) async {
    final doc = _pantry.doc();
    item.id = doc.id;
    await doc.set(item.toMap());
  }

  Future<void> deletePantryItem(String id) => _pantry.doc(id).delete();

  /// Deletes several pantry items at once (one batch: all or none).
  Future<void> deletePantryItems(List<String> ids) async {
    final batch = _db.batch();
    for (final id in ids) {
      batch.delete(_pantry.doc(id));
    }
    await batch.commit();
  }

  // ---------- Shopping list ----------

  CollectionReference<Map<String, dynamic>> get _shopping =>
      _db.collection('users').doc(_uid).collection('shoppingList');

  Stream<List<ShoppingItem>> streamShoppingList() {
    return _shopping.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => ShoppingItem.fromMap(d.data()))
          .toList();
      list.sort((a, b) => a.name.compareTo(b.name));
      return list;
    });
  }

  /// Replaces the stored list with [items]. Items that still exist keep their
  /// checked state; items no longer needed are deleted.
  Future<void> saveShoppingList(List<ShoppingItem> items) async {
    final existing = await _shopping.get();
    final oldChecked = {
      for (final d in existing.docs) d.id: (d.data()['checked'] ??
          false) as bool
    };
    final newIds = items.map((i) => i.id).toSet();

    final batch = _db.batch();
    for (final d in existing.docs) {
      if (!newIds.contains(d.id)) batch.delete(d.reference);
    }
    for (final item in items) {
      item.checked = oldChecked[item.id] ?? false;
      batch.set(_shopping.doc(item.id), item.toMap());
    }
    await batch.commit();
  }

  /// Removes every item from the shopping list (one batch: all or none).
  Future<void> clearShoppingList() async {
    final snap = await _shopping.get();
    final batch = _db.batch();
    for (final d in snap.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }

  Future<void> setShoppingItemChecked(String id, bool checked) =>
      _shopping.doc(id).update({'checked': checked});

  /// Adds [items] to the pantry, removes fully bought items from the shopping
  /// list, and for partly bought items lowers the quantity to what is still
  /// needed (and unchecks them). One batch: all of it happens or none of it.
  Future<void> markBought(List<PantryItem> items,
      List<String> removeIds,
      Map<String, double> remaining,) async {
    final batch = _db.batch();
    for (final item in items) {
      final doc = _pantry.doc();
      item.id = doc.id;
      batch.set(doc, item.toMap());
    }
    for (final id in removeIds) {
      batch.delete(_shopping.doc(id));
    }
    remaining.forEach((id, qty) {
      batch.update(_shopping.doc(id), {'qty': qty, 'checked': false});
    });
    await batch.commit();
  }

  /// Works out which of [recipe]'s ingredients the pantry doesn't cover (same
  /// calculation as before: unit conversion, expired items ignored) and adds
  /// them to the shopping list. Existing list items are kept. If an item with
  /// the same name and unit is already on the list, the quantities are added
  /// together, the recipe name is appended, and the item is unchecked (its
  /// quantity changed). Returns how many items were added or updated; 0 means
  /// the pantry already covers the recipe.
  Future<int> addMissingToShoppingList(Recipe recipe) async {
    final pantrySnap = await _pantry.get();
    final pantry = pantrySnap.docs
        .map((d) => PantryItem.fromMap(d.data(), id: d.id))
        .toList();
    final missing = generateShoppingList([recipe], pantry);
    if (missing.isEmpty) return 0;

    final existing = await _shopping.get();
    // Look items up by food + unit, so "tomatoes" and "tomato" are one line.
    String foodKey(ShoppingItem i) => '${canonicalName(i.name)}|${i.unit}';
    final existingByFood = <String, ({String docId, ShoppingItem item})>{
      for (final d in existing.docs)
        foodKey(ShoppingItem.fromMap(d.data())):
            (docId: d.id, item: ShoppingItem.fromMap(d.data())),
    };

    final batch = _db.batch();
    for (final item in missing) {
      final found = existingByFood[foodKey(item)];
      final old = found?.item;
      if (found != null && old != null) {
        item.id = found.docId; // update that line instead of adding a twin
        item.qty = double.parse((old.qty + item.qty).toStringAsFixed(4));
        item.fromRecipes = [
          ...old.fromRecipes,
          for (final r in item.fromRecipes)
            if (!old.fromRecipes.contains(r)) r,
        ];
      }
      item.checked = false;
      batch.set(_shopping.doc(item.id), item.toMap());
    }
    await batch.commit();
    return missing.length;
  }

}