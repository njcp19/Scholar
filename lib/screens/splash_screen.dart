import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/logo_mark.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  static const _topBlue = Color(0xFF1E5AA8);
  static const _bottomBlue = Color(0xFF123F86);
  static const _gold = Color(0xFFEFC45F);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: _bottomBlue,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _bottomBlue,
        body: SizedBox.expand(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_topBlue, _bottomBlue],
              ),
            ),
            child: Stack(
              children: [
                const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LogoMark(size: 168),
                      SizedBox(height: 22),
                      Text(
                        'Scholar Wallet',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Your scholarship allowance wallet',
                        style: TextStyle(
                          color: Color(0xFFD5E3F7),
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 84,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: SizedBox(
                      width: 120,
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        backgroundColor: Colors.white.withValues(alpha: .25),
                        color: _gold,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
