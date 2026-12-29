/// Round module catalog for the editor's form builder. Field metadata
/// mirrors the Lua modules in funnygoon-game-api/games/*/round.lua —
/// the client only builds the `config` JSON, it never runs game logic.
library;

/// Default question packs shipped with the backend
/// (`games/<module>/questions.json`). Used as a starting point when the host
/// enables custom questions; the server falls back to its own pack when the
/// config list is empty.
const funniestAnswerDefaultQuestions = <String>[
  'Что кот думает о вашей работе?',
  'Худший совет для первого свидания?',
  'Что на самом деле написано в инструкции к IKEA?',
  'Почему голуби смотрят на нас так странно?',
  'Самая бесполезная суперспособность?',
  'Что говорит навигатор, когда сдаётся?',
  'Название вашей автобиографии?',
  'Что происходит в чате домохозяек в 3 часа ночи?',
];

const guessTheAnswerDefaultQuestions = <String>[
  'Какое ваше самое странное пищевое пристрастие?',
  'Что вы гуглили последним?',
  'Ваш самый нелепый страх?',
  'Какую суперспособность вы бы выбрали и почему?',
  'Самая бесполезная покупка в вашей жизни?',
  'Что вы делаете, когда думаете, что никто не видит?',
  'Ваш худший подкат в истории?',
  'Какой звук вас бесит больше всего?',
  'Что бы вы сделали первым делом в зомби-апокалипсис?',
  'Ваше самое странное сновидение?',
];

enum RoundFieldKind {
  /// Single question shown on the TV (`config.question`).
  question,

  /// Editable list of questions (`config.questions: [{text}]`).
  questions,

  /// Whole seconds (`config.timers.<key>`).
  timer,

  /// Points (`config.scoring.<key>`).
  score,

  /// Plain text (`config.<key>`).
  text,

  /// On/off switch (`config.<key>`).
  toggle,

  /// Two betting option labels (`config.options: [{id: a|b, label}]`).
  bettingOptions,

  /// Number bound (`config.<key>`).
  number,
}

class RoundField {
  const RoundField({
    required this.kind,
    required this.label,
    this.configKey,
    this.timersKey,
    this.scoringKey,
    this.defaultValue,
    this.hint,
  });

  final RoundFieldKind kind;
  final String label;

  /// Top-level config key (question/text/toggle/number kinds).
  final String? configKey;

  /// Key inside `config.timers` (timer kind).
  final String? timersKey;

  /// Key inside `config.scoring` (score kind).
  final String? scoringKey;

  /// Module default, shown as hint; omitted from config when unchanged.
  final Object? defaultValue;
  final String? hint;
}

class RoundModuleInfo {
  const RoundModuleInfo({
    required this.id,
    required this.title,
    required this.description,
    this.fields = const [],
    this.defaultQuestions = const [],
  });

  final String id;
  final String title;
  final String description;
  final List<RoundField> fields;

  /// Seed list for the questions editor (backend's shipped pack).
  final List<String> defaultQuestions;
}

const knownRoundModules = <RoundModuleInfo>[
  RoundModuleInfo(
    id: 'funniest_answer',
    title: 'Самый смешной ответ',
    description:
        'Игроки придумывают смешные ответы на вопрос, потом голосуют за лучший.',
    defaultQuestions: funniestAnswerDefaultQuestions,
    fields: [
      RoundField(
        kind: RoundFieldKind.question,
        configKey: 'question',
        label: 'Вопрос на экране',
        hint: 'Пусто — случайный вопрос из списка ниже',
      ),
      RoundField(
        kind: RoundFieldKind.questions,
        label: 'Свои вопросы',
        hint: 'Каждый раунд берёт случайный вопрос из списка',
      ),
      RoundField(
        kind: RoundFieldKind.timer,
        timersKey: 'input',
        label: 'Время на ответ, сек',
        defaultValue: 60,
      ),
      RoundField(
        kind: RoundFieldKind.timer,
        timersKey: 'vote',
        label: 'Время на голосование, сек',
        defaultValue: 30,
      ),
      RoundField(
        kind: RoundFieldKind.score,
        scoringKey: 'per_vote',
        label: 'Очков за каждый голос',
        defaultValue: 100,
      ),
    ],
  ),
  RoundModuleInfo(
    id: 'guess_the_answer',
    title: 'Угадай ответ',
    description:
        'Каждому игроку — свой вопрос. Остальные угадывают вслух, что он ответил.',
    defaultQuestions: guessTheAnswerDefaultQuestions,
    fields: [
      RoundField(
        kind: RoundFieldKind.questions,
        label: 'Вопросы для игроков',
        hint: 'Раздаются по одному уникальному вопросу на игрока',
      ),
      RoundField(
        kind: RoundFieldKind.timer,
        timersKey: 'input',
        label: 'Время на ответ, сек',
        defaultValue: 60,
      ),
      RoundField(
        kind: RoundFieldKind.score,
        scoringKey: 'per_award',
        label: 'Очков за угаданный ответ',
        defaultValue: 100,
      ),
    ],
  ),
  RoundModuleInfo(
    id: 'betting',
    title: 'Ставки',
    description:
        'Бинарный вопрос («мандарины или конфеты?»), ставки очками и прогноз числа.',
    fields: [
      RoundField(
        kind: RoundFieldKind.question,
        configKey: 'question',
        label: 'Вопрос для ставок',
        defaultValue: 'Что съедят быстрее: мандарины или конфеты?',
      ),
      RoundField(
        kind: RoundFieldKind.bettingOptions,
        label: 'Варианты ответа',
      ),
      RoundField(
        kind: RoundFieldKind.number,
        configKey: 'max_number',
        label: 'Максимальное число прогноза',
        defaultValue: 20,
      ),
      RoundField(
        kind: RoundFieldKind.number,
        configKey: 'min_stake',
        label: 'Минимальная ставка',
        defaultValue: 10,
      ),
      RoundField(
        kind: RoundFieldKind.timer,
        timersKey: 'choice',
        label: 'Время на выбор стороны, сек',
        defaultValue: 30,
      ),
      RoundField(
        kind: RoundFieldKind.timer,
        timersKey: 'stake',
        label: 'Время на ставку, сек',
        defaultValue: 45,
      ),
    ],
  ),
  RoundModuleInfo(
    id: 'truth_or_lie',
    title: 'Правда или ложь',
    description:
        'Игроки по очереди рассказывают истории, остальные голосуют «правда/ложь».',
    fields: [
      RoundField(
        kind: RoundFieldKind.toggle,
        configKey: 'voting',
        label: 'Голосование на телефонах',
        defaultValue: true,
        hint: 'Выключите, чтобы начислять баллы только вручную',
      ),
      RoundField(
        kind: RoundFieldKind.timer,
        timersKey: 'story',
        label: 'Время на историю, сек',
        defaultValue: 60,
      ),
      RoundField(
        kind: RoundFieldKind.timer,
        timersKey: 'vote',
        label: 'Время на голосование, сек',
        defaultValue: 20,
      ),
      RoundField(
        kind: RoundFieldKind.score,
        scoringKey: 'per_guess',
        label: 'Очков за верную догадку',
        defaultValue: 50,
      ),
    ],
  ),
  RoundModuleInfo(
    id: 'word_blitz',
    title: 'Словесный блиц',
    description:
        'Называйте слова по кругу; не успел — выбыл. Последний получает бонус.',
    fields: [
      RoundField(
        kind: RoundFieldKind.text,
        configKey: 'category',
        label: 'Категория / правило',
        defaultValue: 'Назовите слово на последнюю букву предыдущего!',
      ),
      RoundField(
        kind: RoundFieldKind.timer,
        timersKey: 'turn',
        label: 'Время на ход, сек',
        defaultValue: 10,
      ),
      RoundField(
        kind: RoundFieldKind.score,
        scoringKey: 'survivor_bonus',
        label: 'Бонус победителю',
        defaultValue: 300,
      ),
    ],
  ),
  RoundModuleInfo(
    id: 'ping_pong',
    title: 'Пинг-понг (тест)',
    description: 'Тестовый раунд: кнопка «Пинг» на телефоне приносит 10 очков.',
  ),
];

RoundModuleInfo? roundModuleById(String id) {
  for (final m in knownRoundModules) {
    if (m.id == id) return m;
  }
  return null;
}

String roundModuleTitle(String id) => roundModuleById(id)?.title ?? id;