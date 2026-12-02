import 'package:flutter/material.dart';

import 'src/browser_seat_store.dart';
import 'src/browser_settings_store.dart';
import 'src/game_factory.dart';
import 'src/home_screen.dart';

/// The API server. Override at build time:
///   flutter build web --dart-define=API=http://localhost:8080
const _api = String.fromEnvironment(
  'API',
  defaultValue: 'https://api.sheephead.club',
);

void main() {
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sheephead',
      theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
      home: HomeScreen(
        games: GameFactory(
          Uri.parse(_api),
          const BrowserSeatStore(),
          const BrowserSettingsStore('sheephead.pace'),
        ),
        settings: const BrowserSettingsStore('sheephead.settings'),
        pace: const BrowserSettingsStore('sheephead.pace'),
      ),
    ),
  );
}
