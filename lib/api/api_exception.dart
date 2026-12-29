/// Typed REST failure. The backend renders `{ "error": { "code", "message" } }`.
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  /// Network-level failure (no HTTP response).
  const ApiException.network(this.message)
    : statusCode = 0,
      code = 'network';

  final int statusCode;
  final String code;
  final String message;

  bool get isUnauthorized => code == 'unauthorized' || code == 'forbidden';
  bool get isNotFound => code == 'not_found';
  bool get isConflict => code == 'conflict';
  bool get isRateLimited => code == 'rate_limited';

  /// Friendly Russian message for UI display.
  String get userMessage => switch (code) {
    'network' => 'Нет связи с сервером. Проверьте подключение.',
    'not_found' => 'Не найдено. Проверьте код комнаты или ссылку.',
    'unauthorized' => 'Неверный токен. Войдите заново.',
    'forbidden' => 'Это действие вам не разрешено.',
    'rate_limited' => 'Слишком много запросов. Подождите немного.',
    'conflict' => _conflictMessage(),
    'bad_request' => 'Некорректный запрос: $message',
    'database_error' || 'internal_error' => 'Ошибка на сервере. Попробуйте позже.',
    _ => message,
  };

  String _conflictMessage() {
    if (message.contains('room is full')) return 'Комната заполнена.';
    if (message.contains('already started')) return 'Игра уже началась.';
    if (message.contains('not joinable')) return 'К этой комнате нельзя присоединиться.';
    return message;
  }

  @override
  String toString() => 'ApiException($statusCode, $code, $message)';
}