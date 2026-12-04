import 'package:flutter/material.dart';
import 'package:project6/widgets/kitchen_background.dart';

/// Shown while the app signs in. Same look as the Android launch screen (the
/// beige background and the Stockpot name, set in the Gloock font), but with
/// the kitchen drawing and a small progress ring.
///
/// The pictures are loaded first, so the screen never appears as plain beige.
/// [onShown] is called once, when the full screen is on display.
class SplashScreen extends StatefulWidget {
  final VoidCallback? onShown;
  const SplashScreen({super.key, this.onShown});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const _kitchen = AssetImage('assets/images/kitchen_bg.png');
  static const _wordmark = AssetImage('assets/images/wordmark.png');

  bool _ready = false;
  bool _loading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading) return;
    _loading = true;
    Future.wait([
      precacheImage(_kitchen, context),
      precacheImage(_wordmark, context),
    ]).catchError((Object _) => <void>[]).whenComplete(() {
      if (!mounted) return;
      setState(() => _ready = true);
      // Report after the frame with the pictures has been drawn.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onShown?.call();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kPageBeige,
      body: !_ready
          ? const SizedBox.expand()
          : KitchenBackground(
              child: Stack(
                children: [
                  // The name sits in the exact middle, like the launch screen.
                  Center(
                    child: Image(
                      image: _wordmark,
                      width: 200,
                      semanticLabel: 'Stockpot',
                    ),
                  ),
                  const Align(
                    alignment: Alignment(0, 0.3),
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
