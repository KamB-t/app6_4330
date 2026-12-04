import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Start the app right away so the loading screen shows while Firebase starts
  // (starting Firebase first leaves the phone on a blank window).
  runApp(const MealPlannerApp());
}

class MealPlannerApp extends StatefulWidget {
  const MealPlannerApp({super.key});
  @override
  State<MealPlannerApp> createState() => _MealPlannerAppState();
}

class _MealPlannerAppState extends State<MealPlannerApp> {
  AuthService? _auth; // created once Firebase has started
  String? _error;

  /// The loading screen stays up at least this long, so the name can be read.
  static const _minSplash = Duration(seconds: 2);
  bool _splashDone = false;

  bool _started = false;

  /// Called by the loading screen once its picture and name are on screen.
  /// Only then do the 2 seconds start and Firebase get going (starting
  /// Firebase first can delay the very first frame).
  void _begin() {
    if (_started) return;
    _started = true;
    Future.delayed(_minSplash, () {
      if (mounted) setState(() => _splashDone = true);
    });
    _signIn();
  }

  Future<void> _signIn() async {
    setState(() => _error = null);
    try {
      if (_auth == null) {
        await Firebase.initializeApp();
        if (!mounted) return;
        // Rebuild so the screen switches from the loading screen to the app.
        setState(() => _auth = AuthService());
      }
      await _auth!.signInAnonymously();
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message ?? e.code);
    } catch (e) {
      // Anything else (for example a network problem) also gets Retry.
      if (mounted) setState(() => _error = 'Could not sign in: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Stockpot',
      theme: AppTheme.light,
      // Never smaller than 115% text, but still follows a larger phone setting.
      builder: (context, child) {
        final scaler = MediaQuery.textScalerOf(context)
            .clamp(minScaleFactor: 1.15, maxScaleFactor: 1.6);
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: child!,
        );
      },
      home: _error != null
          ? Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(color: AppColors.oxblood),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _signIn,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : (_auth == null || !_splashDone)
              ? SplashScreen(onShown: _begin)
              : StreamBuilder<User?>(
                  stream: _auth!.authChanges,
                  builder: (context, snapshot) => snapshot.hasData
                      ? const HomeScreen()
                      : const SplashScreen(),
                ),
    );
  }
}
