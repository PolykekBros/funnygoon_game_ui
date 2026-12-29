/// Known round modules for the editor's picker (convenience only — an
/// arbitrary module id must also be accepted). Config hints mirror the
/// Lua modules in funnygoon-game-api/games/*/round.lua.
library;

class RoundModuleInfo {
  const RoundModuleInfo({
    required this.id,
    required this.title,
    required this.configHint,
  });

  final String id;
  final String title;
  final String configHint;
}

const knownRoundModules = <RoundModuleInfo>[
  RoundModuleInfo(
    id: 'funniest_answer',
    title: 'Самый смешной ответ',
    configHint: 'question, timers.input / timers.vote, scoring.per_vote',
  ),
  RoundModuleInfo(
    id: 'guess_the_answer',
    title: 'Угадай ответ',
    configHint: 'timers.input, scoring.per_award',
  ),
  RoundModuleInfo(
    id: 'betting',
    title: 'Ставки',
    configHint: 'question, options [{id,label}], max_number, timers',
  ),
  RoundModuleInfo(
    id: 'truth_or_lie',
    title: 'Правда или ложь',
    configHint: 'timers.story / timers.vote, scoring.per_guess, voting',
  ),
  RoundModuleInfo(
    id: 'word_blitz',
    title: 'Словесный блиц',
    configHint: 'timers.turn, scoring.survivor_bonus, category',
  ),
  RoundModuleInfo(
    id: 'ping_pong',
    title: 'Пинг-понг (тест)',
    configHint: 'без настроек',
  ),
];

RoundModuleInfo? roundModuleById(String id) {
  for (final m in knownRoundModules) {
    if (m.id == id) return m;
  }
  return null;
}

String roundModuleTitle(String id) => roundModuleById(id)?.title ?? id;