import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer(adminToken: 'maintainer-secret');

  test('a player\'s feedback, with their game attached, reaches the '
      'maintainer intact', () async {
    // Given
    final report = {
      'tags': ['computer played oddly'],
      'comment': 'Why did Player 2 lead the J♦?',
      'state': {
        'view': {
          'phase': 'trickPlay',
          'hand': ['QC', '7D'],
        },
        'recent': [
          {'phase': 'pick'},
        ],
        'appVersion': '1.2.3',
      },
    };

    // When
    final id = await game().sendFeedback(report);

    // Then
    expect(id, isNotNull);
    final reports = await game().feedbackReports('maintainer-secret');
    expect(reports, hasLength(1));
    expect(reports!.single['id'], id);
    expect(reports.single['comment'], 'Why did Player 2 lead the J♦?');
    expect(reports.single['state'], report['state']);
    expect(reports.single['receivedAt'], isA<String>());
  });

  test('nobody else can read the feedback', () async {
    // Given
    await game().sendFeedback({'comment': 'private'});

    // Then
    expect(await game().feedbackReports('a guess'), isNull);
  });

  test('a report that is not a JSON object is refused', () async {
    // When
    final response = await game().driver.postRaw('/feedback', '[1, 2]');

    // Then
    expect(response.status, 400);
  });

  test('a report too big to be a game\'s state is refused', () async {
    // When
    final id = await game().sendFeedback({'comment': 'x' * (4 << 20)});

    // Then
    expect(id, isNull);
  });
}
