import '../../command.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'equal_cards.interface.dart';

/// When the chosen card has equals (e.g. the top three trump on lead), the
/// hint names them all and says any will do, rather than pretend the one
/// played is better. The card played is unchanged.
class NameEqualCards implements IAdvisor {
  const NameEqualCards(this._inner, this._equal);

  final IAdvisor _inner;
  final IEqualCards _equal;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final advice = _inner.advise(view);
    final command = advice?.command;
    if (advice == null || command is! PlayCardCommandDto) return advice;
    final same = _equal.equalTo(command.card, view);
    if (same.length < 2) return advice;
    final named = [for (final c in same) 'the ${c.label}'];
    final head = named.take(named.length - 1).join(', ');
    final both = '$head and ${named.last}';
    final pick = same.length == 2 ? 'either' : 'any of them';
    return AdviceDto(
      command: command,
      summary: advice.summary.replaceFirst(
        'the ${command.card.label}',
        '$head or ${named.last}',
      ),
      reasons: [
        ...advice.reasons,
        '${both[0].toUpperCase()}${both.substring(1)} are equal here: '
            '$pick will do.',
      ],
    );
  }
}
