import 'package:flutter/material.dart';
import 'package:project6/models/pantry_item.dart';
import 'package:project6/models/recipe.dart';
import 'package:project6/screens/browse_recipes_screen.dart';
import 'package:project6/screens/recipe_detail_screen.dart';
import 'package:project6/services/firestore_service.dart';
import 'package:project6/services/shopping_list_service.dart';
import 'package:project6/theme/app_theme.dart';
import 'package:project6/widgets/recipe_card.dart';

/// How the recipe list is ordered / filtered.
enum _Mode { best, all, ready }

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});
  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  final _service = FirestoreService.instance;
  late final Stream<List<Recipe>> _stream;
  late final Stream<List<PantryItem>> _pantryStream;
  String _search = '';
  _Mode _mode = _Mode.best;

  @override
  void initState() {
    super.initState();
    _stream = _service.streamRecipes();
    _pantryStream = _service.streamPantry();
  }

  void _openAdd() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BrowseRecipesScreen(
          onSave: _service.addRecipe,
          pantryStream: _service.streamPantry(),
        ),
      ),
    );
  }

  Widget _modeChip(String label, _Mode mode) {
    return ChoiceChip(
      label: Text(label),
      selected: _mode == mode,
      onSelected: (_) => setState(() => _mode = mode),
    );
  }

  /// Every word typed must appear in the recipe's name or in one of its tags
  /// (the words shown at the bottom of each card), e.g. "dinner chicken".
  bool _matchesSearch(Recipe r) {
    if (_search.isEmpty) return true;
    final name = r.name.toLowerCase();
    final tags = [for (final t in r.tags) t.toLowerCase()];
    return _search.split(RegExp(r'\s+')).every(
        (w) => name.contains(w) || tags.any((t) => t.contains(w)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              style: const TextStyle(fontSize: 17),
              decoration: const InputDecoration(
                hintText: 'Search by name or tag',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) =>
                  setState(() => _search = v.trim().toLowerCase()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  _modeChip('Best match', _Mode.best),
                  _modeChip('Ready to cook', _Mode.ready),
                  _modeChip('All recipes', _Mode.all),
                ],
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Recipe>>(
              stream: _stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final all = snapshot.data!;
                if (all.isEmpty && _search.isEmpty) {
                  return EmptyState(
                    icon: Icons.menu_book,
                    title: 'Your recipe book is empty',
                    message: 'No recipes yet. Tap Add recipe to find or create one.',
                    actionLabel: 'Add a recipe',
                    onAction: _openAdd,
                  );
                }
                return StreamBuilder<List<PantryItem>>(
                  stream: _pantryStream,
                  builder: (context, pantrySnap) {
                    // Expired items don't count as "in the pantry" here.
                    final pantry = (pantrySnap.data ?? const <PantryItem>[])
                        .where((p) => !p.isExpired())
                        .toList();
                    return _buildList(context, all, pantry);
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAdd,
        icon: const Icon(Icons.add),
        label: const Text('Add recipe'),
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    List<Recipe> all,
    List<PantryItem> pantry,
  ) {
    final ranked = rankRecipesByPantry(all, pantry); // best match first
    final readyCount =
        ranked.where((m) => m.canMakeNow && !m.recipe.inProgress).length;

    // "All recipes" is A-Z; the other filters use the pantry ranking.
    List<RecipeMatch> ordered = ranked;
    if (_mode == _Mode.all) {
      ordered = [...ranked]..sort((a, b) =>
          a.recipe.name.toLowerCase().compareTo(b.recipe.name.toLowerCase()));
    }

    // Started recipes always come first, whatever the filter, and drop back
    // into their normal place once completed.
    final started = [
      for (final r in all)
        if (r.inProgress && _matchesSearch(r)) r,
    ];
    var shown = ordered
        .where((m) =>
            !m.recipe.inProgress && _matchesSearch(m.recipe))
        .toList();
    if (_mode == _Mode.ready) {
      shown = shown.where((m) => m.canMakeNow).toList();
    }

    if (shown.isEmpty && started.isEmpty) {
      if (_mode == _Mode.ready && _search.isEmpty) {
        return EmptyState(
          icon: Icons.kitchen,
          title: 'Nothing ready to cook yet',
          message: pantry.isEmpty
              ? 'Add items on the Pantry page and the recipes you can make will show up here.'
              : 'Every recipe is missing at least one ingredient. Try Best match to see which are closest.',
        );
      }
      return const EmptyState(
        icon: Icons.search_off,
        title: 'No matches',
        message: 'No recipes match your search.',
      );
    }

    Widget card(Recipe r, RecipeMatch? m) => RecipeCard(
          recipe: r,
          match: m,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => RecipeDetailScreen(recipe: r)),
          ),
        );

    final cards = [
      for (final r in started) card(r, null), // no pantry bar once started
      for (final m in shown) card(m.recipe, pantry.isEmpty ? null : m),
    ];

    // Two cards per row. IntrinsicHeight makes both cards in a row the same
    // height, so nothing overflows at larger text sizes.
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      children: [
        if (pantry.isEmpty || readyCount > 0)
          _summary(context, pantry.isEmpty, readyCount),
        for (var i = 0; i < cards.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[i]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: i + 1 < cards.length
                        ? cards[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// One line above the grid that tells the user what the ranking means.
  Widget _summary(BuildContext context, bool pantryEmpty, int readyCount) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final String text;
    final IconData icon;
    if (pantryEmpty) {
      text = 'Add what you have on the Pantry page, and these recipes will be '
          'ranked by what you can cook.';
      icon = Icons.lightbulb_outline;
    } else {
      text = 'You can cook $readyCount recipe${readyCount == 1 ? '' : 's'} '
          'right now.';
      icon = Icons.check_circle;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        margin: EdgeInsets.zero,
        color: scheme.secondaryContainer,
        borderColor: AppColors.orange,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: scheme.secondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: textTheme.bodyLarge
                      ?.copyWith(color: scheme.onSecondaryContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
