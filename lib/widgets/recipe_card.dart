import 'package:flutter/material.dart';
import 'package:project6/models/recipe.dart';
import 'package:project6/services/shopping_list_service.dart';
import 'package:project6/theme/app_theme.dart';

/// Vertical recipe card, built to sit two per row (see RecipesScreen).
/// Tinted header with a meal icon, then name, chips, and (when a [match] is
/// given) how much of the recipe your pantry already covers.
class RecipeCard extends StatelessWidget {
  final Recipe recipe;
  final VoidCallback onTap;

  /// Pantry match for this recipe. Null hides the pantry section, e.g. when
  /// the pantry is empty.
  final RecipeMatch? match;

  // A started recipe turns green (same greens as fresh pantry items).
  static const _greenBg = Color(0xFF94D194);
  static const _greenBorder = Color(0xFF2E7D32);
  static const _greenAccent = Color(0xFF123F18);
  static const _greenHeader = Color(0xFF6FBF73);

  const RecipeCard({
    super.key,
    required this.recipe,
    required this.onTap,
    this.match,
  });

  // Same icons as the the meal rows; falls back to a generic one.
  IconData get _icon {
    if (recipe.tags.contains('breakfast')) return Icons.free_breakfast;
    if (recipe.tags.contains('lunch')) return Icons.lunch_dining;
    if (recipe.tags.contains('dinner')) return Icons.dinner_dining;
    return Icons.restaurant_menu;
  }

  // A started recipe shows only the picture, name and "In progress" tag. The
  // card has a fixed height and the picture takes all the room the text does
  // not need (about 75%), also when the card is stretched to match its row.
  static const _startedCardHeight = 350.0;
  double? get _headerHeight =>
      recipe.inProgress ? null : (recipe.imageUrl == null ? 76 : 110);

  /// The recipe's photo when it has one (and while it loads or fails, the
  /// tinted icon header).
  Widget _header(ColorScheme scheme) {
    final iconHeader = Container(
      height: _headerHeight,
      color: recipe.inProgress ? _greenHeader : scheme.primaryContainer,
      alignment: Alignment.center,
      child: Icon(
        _icon,
        size: 38,
        color: recipe.inProgress ? _greenAccent : scheme.onPrimaryContainer,
      ),
    );
    final url = recipe.imageUrl;
    if (url == null) return iconHeader;
    return SizedBox(
      height: _headerHeight,
      width: double.infinity,
      child: Image.network(
        url,
        fit: BoxFit.cover,
        cacheWidth: 600,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : iconHeader,
        errorBuilder: (context, error, stack) => iconHeader,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final count = recipe.ingredients.length;
    final card = AppCard(
      radius: 0, // square corners
      margin: EdgeInsets.zero, // spacing is handled by the grid in RecipesScreen
      color: recipe.inProgress ? _greenBg : null,
      borderColor: recipe.inProgress ? _greenBorder : null,
      borderWidth: recipe.inProgress ? 2 : 1,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (recipe.inProgress)
            Expanded(child: _header(scheme))
          else
            _header(scheme),
          Padding(
            padding: EdgeInsets.all(recipe.inProgress ? 10 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  recipe.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                SizedBox(height: recipe.inProgress ? 6 : 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (recipe.inProgress)
                      const InfoChip(
                        icon: Icons.play_circle_outline,
                        label: 'In progress',
                      ),
                    if (!recipe.inProgress && recipe.prepTimeMinutes > 0)
                      InfoChip(
                        icon: Icons.schedule,
                        label: '${recipe.prepTimeMinutes} min',
                      ),
                    if (!recipe.inProgress && match == null)
                      InfoChip(
                        icon: Icons.shopping_basket_outlined,
                        label: '$count item${count == 1 ? '' : 's'}',
                      ),
                  ],
                ),
                if (!recipe.inProgress && match != null) ...[
                  const SizedBox(height: 12),
                  PantryMatchSection(match: match!),
                ],
                if (!recipe.inProgress && recipe.tags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    recipe.tags.join(' · '),
                    style: textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return recipe.inProgress
        ? SizedBox(height: _startedCardHeight, child: card)
        : card;
  }
}

/// "Ready to cook" badge, or a progress bar + "You have 4 of 5" + what is
/// missing. Shared by the recipe list and the online "Add recipe" list.
class PantryMatchSection extends StatelessWidget {
  final RecipeMatch match;
  const PantryMatchSection({super.key, required this.match});

  @override
  Widget build(BuildContext context) {
    final m = match;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (m.canMakeNow) {
      return const InfoChip(icon: Icons.check_circle, label: 'Ready to cook');
    }

    final shown = m.missing.take(3).join(', ');
    final extra = m.missing.length - 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(value: m.score, minHeight: 6),
        const SizedBox(height: 8),
        Text(
          'You have ${m.have} of ${m.total}',
          style: textTheme.titleSmall,
        ),
        if (m.missing.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            'Need: $shown${extra > 0 ? ' +$extra more' : ''}',
            style:
                textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}
