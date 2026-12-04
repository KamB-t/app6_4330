import 'package:flutter/material.dart';

/// The beige page background and how visible the kitchen drawing is on top of
/// it (0 to 1). Shared by the main pages and the loading screen.
const kPageBeige = Color(0xFFF1DDC2);
const kKitchenOpacity = 0.22;

/// Beige with the faint kitchen drawing, and [child] on top.
class KitchenBackground extends StatelessWidget {
  final Widget child;
  const KitchenBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: kPageBeige,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/kitchen_bg.png',
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            opacity: const AlwaysStoppedAnimation(kKitchenOpacity),
          ),
          child,
        ],
      ),
    );
  }
}
