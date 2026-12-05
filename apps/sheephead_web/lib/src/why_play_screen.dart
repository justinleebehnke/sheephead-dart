import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_widget.dart';

/// C.0: why Sheephead is worth learning, in a few pages. Skippable; not a
/// gate.
class WhyPlayScreen extends StatefulWidget {
  const WhyPlayScreen({super.key, required this.onFinished});

  final void Function(int stars) onFinished;

  @override
  State<WhyPlayScreen> createState() => _WhyPlayScreenState();
}

class _WhyPlayScreenState extends State<WhyPlayScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _jd = Card(Suit.diamonds, Rank.jack);

  static const _story = [
    (
      text:
          'Sheephead is a card game where you often don\'t know who your '
          'partner is.',
      cards: [_jd],
    ),
    (
      text:
          'One player picks up the two-card blind and takes on the table. '
          'Their secret partner is whoever holds the jack of diamonds.',
      cards: [Card(Suit.clubs, Rank.queen), Card(Suit.diamonds, Rank.seven)],
    ),
    (
      text:
          'Nobody knows who that is, not even the picker, until the J♦ '
          'hits the table. Every card played is a clue.',
      cards: [
        Card(Suit.hearts, Rank.ace),
        _jd,
        Card(Suit.spades, Rank.ten),
        Card(Suit.hearts, Rank.king),
      ],
    ),
    (
      text:
          'Reading the table, counting trump, trusting a partner you can\'t '
          'see: that is what makes it great. This path gets you to your '
          'first game, one short step at a time.',
      cards: <Card>[],
    ),
  ];

  void _finish() {
    widget.onFinished(3);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLast = _page == _story.length - 1;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Why play Sheephead?'),
        actions: [TextButton(onPressed: _finish, child: const Text('Skip'))],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (page) => setState(() => _page = page),
                  children: [
                    for (final page in _story)
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (page.cards.isNotEmpty)
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (final card in page.cards)
                                      Padding(
                                        padding: const EdgeInsets.all(6),
                                        child: CardWidget(
                                          card,
                                          width: 80,
                                          isHintShown: false,
                                          selected: card == _jd,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 24),
                          Text(
                            page.text,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: isLast
                      ? _finish
                      : () => _pages.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                        ),
                  child: Text(isLast ? 'Start learning' : 'Next'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
