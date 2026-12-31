import 'dart:async';

import 'package:flutter/material.dart';

import 'src/account_keeper.dart';
import 'src/below_status_fade.dart';
import 'src/browser_page.dart';
import 'src/browser_seat_store.dart';
import 'src/browser_settings_store.dart';
import 'src/game_factory.dart';
import 'src/handover.dart';
import 'src/home_screen.dart';
import 'src/home_screen_tip.dart';
import 'src/http_account.dart';
import 'src/learner_merge.dart';
import 'src/phone.dart';
import 'src/symbol_fonts.dart';

/// The API server. Override at build time:
///   flutter build web --dart-define=API=http://localhost:8080
const _api = String.fromEnvironment(
  'API',
  defaultValue: 'https://api.sheephead.club',
);

/// The address the app moved to, set by tool/deploy_web.sh. Players who open
/// the old one are sent there; empty, nobody is.
const _newHome = String.fromEnvironment('NEW_HOME');

/// The address players are sent from.
const _oldHost = String.fromEnvironment(
  'OLD_HOST',
  defaultValue: 'play.sheephead.club',
);

void main() {
  const page = BrowserPage();
  final handover = Handover(
    Uri.parse(_newHome),
    const LearnerMerge(),
    BrowserSettingsStore.new,
  );
  final opened = Uri.base;
  if (_newHome.isNotEmpty && opened.authority == _oldHost) {
    page.goTo(handover.leave(opened, page.kept));
    return;
  }
  final link = handover.arrive(opened);
  if (link != opened) page.showAddress(link);
  // A sign-in link opens the app with ?signIn=<code>; clear the code from
  // the address bar so it isn't bookmarked or shared. The home screen asks
  // before using it.
  final code = link.queryParameters['signIn'];
  if (code != null) {
    final rest = {...link.queryParameters}..remove('signIn');
    final query = rest.isEmpty ? '' : '?${Uri(queryParameters: rest).query}';
    final fragment = link.hasFragment ? '#${link.fragment}' : '';
    page.showAddress(Uri.parse('${link.path}$query$fragment'));
  }
  final account = AccountKeeper(
    HttpAccount(Uri.parse(_api)),
    const BrowserSettingsStore('sheephead.session'),
  );
  unawaited(account.start());
  const learners = BrowserSettingsStore('sheephead.learners');
  // Not at the address the app is leaving: a shortcut saved there would keep
  // opening it.
  final phone = opened.authority == _oldHost ? null : page.phoneWithoutShortcut;
  final isTopFaded = page.isFromHomeScreen && page.phone == Phone.iPhone;
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sheephead',
      theme: ThemeData(
        colorSchemeSeed: Colors.green,
        useMaterial3: true,
        fontFamilyFallback: symbolFonts,
      ),
      builder: (_, child) =>
          BelowStatusFade(isFaded: isTopFaded, child: child!),
      home: HomeScreen(
        games: GameFactory(
          Uri.parse(_api),
          const BrowserSeatStore(),
          const BrowserSettingsStore('sheephead.pace'),
        ),
        settings: const BrowserSettingsStore('sheephead.settings'),
        pace: const BrowserSettingsStore('sheephead.pace'),
        learners: learners,
        signInNote: const BrowserSettingsStore('sheephead.trainingNote'),
        account: account,
        signInLink: code == null ? null : link.toString(),
        // An invite link: sheephead.club/?t=<table code>.
        inviteCode: link.queryParameters['t'],
        // A human ranked match: sheephead.club/?h=<table code>.
        humanRankedCode: link.queryParameters['h'],
        tip: phone == null
            ? null
            : HomeScreenTip(
                phone: phone,
                note: const BrowserSettingsStore('sheephead.homeScreenTip'),
                learners: learners,
              ),
      ),
    ),
  );
}
