import 'package:flutter/material.dart';

import '../../features/home/home_placeholder_screen.dart';

/// Central route configuration for the CALORI application.
abstract final class AppRouter {
  static const String initialRoute = '/';

  static Map<String, WidgetBuilder> get routes => {
        initialRoute: (context) => const HomePlaceholderScreen(),
      };
}
