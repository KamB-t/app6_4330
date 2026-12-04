import 'package:flutter/material.dart';
import 'package:project6/screens/pantry_screen.dart';
import 'package:project6/screens/recipes_screen.dart';
import 'package:project6/screens/shopping_screen.dart';
import 'package:project6/theme/app_theme.dart';

/// One entry of the side menu. The order here is the order of the menu and of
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

  void _select(int i) {
    setState(() => _index = i);
    Navigator.of(context).pop(); // close the menu
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        // The menu button: a filled orange square with a shadow, so it reads
        // as the main control. Same 48 px size as a normal app bar button.
        leading: Builder(
          builder: (context) => Center(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Color(0x40220901),
                    blurRadius: 6,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: IconButton.filled(
                tooltip: 'Menu',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: AppColors.coffeeBean,
                  shape: const RoundedRectangleBorder(
                    side: BorderSide(color: AppColors.coffeeBean, width: 1.5),
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          _destinations[_index].label,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
        ),
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 28, 24, 20),
                child: Text(
                  'Menu',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.coffeeBean,
                  ),
                ),
              ),
              const Divider(height: 1),
              const SizedBox(height: 8),
              for (var i = 0; i < _destinations.length; i++)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  child: ListTile(
                    selected: i == _index,
                    selectedColor: AppColors.oxblood,
                    selectedTileColor: AppColors.navIndicator,
                    iconColor: AppColors.mutedBrown,
                    shape: const RoundedRectangleBorder(), // square, like buttons
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: Icon(
                      i == _index
                          ? _destinations[i].selectedIcon
                          : _destinations[i].icon,
                      size: 28,
                    ),
                    title: Text(
                      _destinations[i].label,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight:
                            i == _index ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    onTap: () => _select(i),
                  ),
                ),
            ],
          ),
        ),
      ),
      // All pages stay alive, so scroll positions and searches are kept.
      body: IndexedStack(
        index: _index,
        children: const [
          RecipesScreen(),
          PantryScreen(),
          ShoppingScreen(),
        ],
      ),
    );
  }
}
