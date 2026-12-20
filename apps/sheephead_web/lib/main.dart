import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import 'src/account_keeper.dart';

import 'src/browser_seat_store.dart';
import 'src/browser_settings_store.dart';
import 'src/game_factory.dart';
import 'src/home_screen.dart';
import 'src/http_account.dart';

/// The API server. Override at build time:
///   flutter build web --dart-define=API=http://localhost:8080
const _api = String.fromEnvironment(
  'API',
  defaultValue: 'https://api.sheephead.club',
);

void main() {
  // A sign-in link opens the app with ?signIn=<code>; take the code and
  // clear it from the address bar so it isn't bookmarked or shared.
  final code = Uri.base.queryParameters['signIn'];
  if (code != null) {
    final rest = {...Uri.base.queryParameters}..remove('signIn');
    final query = rest.isEmpty ? '' : '?${Uri(queryParameters: rest).query}';
    final fragment = Uri.base.hasFragment ? '#${Uri.base.fragment}' : '';
    web.window.history.replaceState(
      null,
      '',
      '${Uri.base.path}$query$fragment',
    );
  }
  final account = AccountKeeper(
    HttpAccount(Uri.parse(_api)),
    const BrowserSettingsStore('sheephead.session'),
  );
  final signIn = account.start(code);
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
        learners: const BrowserSettingsStore('sheephead.learners'),
        signInNote: const BrowserSettingsStore('sheephead.trainingNote'),
        account: account,
        signIn: code == null ? null : signIn,
        // An invite link: play.sheephead.club/?t=<table code>.
        inviteCode: Uri.base.queryParameters['t'],
        // A human ranked match: play.sheephead.club/?h=<table code>.
        humanRankedCode: Uri.base.queryParameters['h'],
      ),
    ),
  );
}
