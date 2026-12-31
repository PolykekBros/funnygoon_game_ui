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

enum RoundFieldKind {
  /// Single question shown on the TV (`config.question`).
  question,

  /// Editable list of questions (`config.questions: [{text}]`).
  questions,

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
    this.scoringKey,
    this.defaultValue,
    this.hint,
  });

  final RoundFieldKind kind;
  final String label;

  /// Top-level config key (question/text/toggle/number kinds).
  final String? configKey;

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
        kind: RoundFieldKind.score,
        scoringKey: 'per_vote',
        label: 'Очков за каждый голос',
        defaultValue: 100,
      ),
    ],
  ),
  RoundModuleInfo(
    id: 'guess_the_answer',
    title: 'Угадай, что ответил(а)',
    description:
        'Каждому игроку — свой вопрос. Остальные выбирают ответ из четырёх вариантов.',
    fields: [
      RoundField(
        kind: RoundFieldKind.questions,
        label: 'Свои вопросы и варианты ответов',
        hint: 'Задайте три варианта на вопрос. Четвёртый добавит игрок.',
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
        'Числовой ответ и ставка очками. Ближайший ответ выигрывает банк.',
    fields: [
      RoundField(
        kind: RoundFieldKind.question,
        configKey: 'question',
        label: 'Вопрос для ставок',
        hint: 'Укажите вместе с ответом или оставьте пустым для случайного вопроса',
      ),
      RoundField(
        kind: RoundFieldKind.number,
        configKey: 'answer',
        label: 'Правильный числовой ответ',
      ),
      RoundField(
        kind: RoundFieldKind.number,
        configKey: 'min_stake',
        label: 'Минимальная ставка',
        defaultValue: 10,
      ),
      RoundField(
        kind: RoundFieldKind.score,
        scoringKey: 'winner_bonus',
        label: 'Бонус победителю сверх выигрыша',
        defaultValue: 0,
      ),
    ],
  ),
  RoundModuleInfo(
    id: 'new_year_challenge',
    title: 'Новогодний вызов',
    description: 'Ведущий задаёт число участников для каждой картинки; игроки голосуют, кто выполнит задание.',
    fields: [
      RoundField(kind: RoundFieldKind.text, configKey: 'image_url', label: 'Ссылка на картинку', hint: 'HTTPS; пусто — встроенный снеговик'),
      RoundField(kind: RoundFieldKind.text, configKey: 'caption', label: 'Описание задания'),
      RoundField(kind: RoundFieldKind.number, configKey: 'participants_per_image', label: 'Участников на каждой картинке', defaultValue: 1),
      RoundField(kind: RoundFieldKind.score, scoringKey: 'per_challenge', label: 'Очков за выполнение', defaultValue: 100),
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
        kind: RoundFieldKind.score,
        scoringKey: 'per_guess',
        label: 'Очков за верную догадку',
        defaultValue: 50,
      ),
    ],
  ),
  RoundModuleInfo(
    id: 'bluff_club',
    title: 'Блеф-клуб',
    description: 'Игроки придумывают правдоподобные варианты пропущенного слова и голосуют за правду.',
    fields: [
      RoundField(kind: RoundFieldKind.question, configKey: 'statement', label: 'Факт с пропуском', hint: 'Например: В декабре учёные обнаружили ___ на ёлке.'),
      RoundField(kind: RoundFieldKind.text, configKey: 'answer', label: 'Правильное слово или фраза'),
      RoundField(kind: RoundFieldKind.score, scoringKey: 'per_truth', label: 'Очков за угаданную правду', defaultValue: 100),
      RoundField(kind: RoundFieldKind.score, scoringKey: 'per_bluff', label: 'Бонус за каждый успешный блеф', defaultValue: 50),
    ],
  ),
  RoundModuleInfo(
    id: 'auction',
    title: 'Аукцион',
    description: 'Ведущий записывает игрока и ставку, затем вручную отмечает успех за 30 секунд.',
    fields: [
      RoundField(kind: RoundFieldKind.question, configKey: 'category', label: 'Категория аукциона', hint: 'Новогодние фильмы, персонажи Naruto, футболисты…'),
      RoundField(kind: RoundFieldKind.score, scoringKey: 'default_stake', label: 'Ставка по умолчанию', defaultValue: 100),
    ],
  ),
  RoundModuleInfo(
    id: 'word_blitz',
    title: 'Словесный блиц',
    description:
        'Называйте слова по кругу. Ведущий отмечает выбывших, последний получает бонус.',
    fields: [
      RoundField(
        kind: RoundFieldKind.text,
        configKey: 'category',
        label: 'Категория / правило',
        defaultValue: 'Назовите слово на последнюю букву предыдущего!',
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
    description: 'Тестовый раунд: кнопка «Пинг» на телефоне приносит очки.',
    fields: [
      RoundField(
        kind: RoundFieldKind.score,
        scoringKey: 'per_ping',
        label: 'Очков за пинг',
        defaultValue: 10,
      ),
    ],
  ),
];

RoundModuleInfo? roundModuleById(String id) {
  for (final m in knownRoundModules) {
    if (m.id == id) return m;
  }
  return null;
}

String roundModuleTitle(String id) => roundModuleById(id)?.title ?? id;
