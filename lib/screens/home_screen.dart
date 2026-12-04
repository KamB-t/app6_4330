import 'package:flutter/material.dart';
import 'package:project6/screens/pantry_screen.dart';
import 'package:project6/screens/recipes_screen.dart';
import 'package:project6/screens/shopping_screen.dart';
import 'package:project6/theme/app_theme.dart';
import 'package:project6/widgets/kitchen_background.dart';

/// One page button in the header. The order here is the order of the buttons and of
/// the pages in the [IndexedStack] below, so keep them in step.
class _Destination {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  const _Destination(this.label, this.icon, this.selectedIcon);
}

const _destinations = [
  _Destination('Recipes', Icons.menu_book_outlined, Icons.menu_book),
  _Destination('Pantry', Icons.kitchen_outlined, Icons.kitchen),
  _Destination('Shopping', Icons.shopping_cart_outlined, Icons.shopping_cart),
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0; // Recipes is the first page you see

  void _select(int i) => setState(() => _index = i);

  /// One round page button in the header. The current page is filled with the
  /// app's button orange; the others are white with a dark outline.
  Widget _pageButton(int i) {
    final selected = i == _index;
    final d = _destinations[i];
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: IconButton(
        tooltip: d.label,
        isSelected: selected,
        onPressed: () => _select(i),
        icon: Icon(selected ? d.selectedIcon : d.icon, size: 26),
        style: IconButton.styleFrom(
          fixedSize: const Size(50, 50),
          minimumSize: const Size(50, 50),
          padding: EdgeInsets.zero,
          shape: CircleBorder(
            side: BorderSide(
              color: AppColors.coffeeBean,
              width: 2,
            ),
          ),
          backgroundColor: selected ? AppColors.orange : Colors.white,
          foregroundColor: AppColors.coffeeBean,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: 16,
        title: Text(
          _destinations[_index].label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
        ),
        // The three page buttons sit to the right of the page name.
        actions: [
          for (var i = 0; i < _destinations.length; i++) _pageButton(i),
          const SizedBox(width: 12),
        ],
      ),
      // A slightly darker beige with a faint kitchen drawing on top. The pages
      // below are made see-through so it shows behind their content.
      backgroundColor: kPageBeige,
      body: KitchenBackground(
        // All pages stay alive, so scroll positions and searches are kept.
        child: Theme(
          data: Theme.of(context)
              .copyWith(scaffoldBackgroundColor: Colors.transparent),
          child: IndexedStack(
            index: _index,
            children: const [
              RecipesScreen(),
              PantryScreen(),
              ShoppingScreen(),
            ],
          ),
        ),
      ),
    );
  }
}
