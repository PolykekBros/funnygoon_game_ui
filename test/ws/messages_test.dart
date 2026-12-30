import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/ws/messages.dart';

void main() {
  group('ServerMessage.decode', () {
    test('parses lobby state snapshot', () {
      final message = ServerMessage.decode(
        jsonEncode({
          'type': 'state',
          'role': 'player',
          'view': {
            'status': 'lobby',
            'scores': [
              {
                'player_id': 'p1',
                'name': 'Аня',
                'emoji': '🎄',
                'score': 100,
                'is_active': true,
              },
            ],
          },
        }),
      );
      expect(message, isA<StateMessage>());
      final state = message as StateMessage;
      expect(state.role, WsRole.player);
      expect(state.view['status'], 'lobby');
      expect((state.view['scores'] as List), hasLength(1));
    });

    test('parses running snapshot with cached view', () {
      final message =
          ServerMessage.decode(
                jsonEncode({
                  'type': 'state',
                  'role': 'screen',
                  'view': {
                    'status': 'running',
                    'round_index': 2,
                    'total_rounds': 5,
                    'module': 'betting',
                    'scores': <Object>[],
                    'view': {'type': 'timer', 'seconds': 30},
                  },
                }),
              )
              as StateMessage;
      expect(message.view['view'], {'type': 'timer', 'seconds': 30});
      expect(message.view['module'], 'betting');
    });

    test('parses render for each target', () {
      for (final target in ['screen', 'host', 'player']) {
        final message =
            ServerMessage.decode(
                  jsonEncode({
                    'type': 'render',
                    'target': target,
                    'view': {'type': 'text_display', 'text': 'привет'},
                  }),
                )
                as RenderMessage;
        expect(message.target.name, target);
        expect(message.view['text'], 'привет');
      }
    });

    test('parses scores', () {
      final message =
          ServerMessage.decode(
                jsonEncode({
                  'type': 'scores',
                  'scores': [
                    {'player_id': 'p1', 'name': 'Аня', 'score': 300},
                  ],
                }),
              )
              as ScoresMessage;
      expect(message.scores.single.score, 300);
      expect(message.scores.single.emoji, '🙂');
      expect(message.scores.single.isActive, isTrue);
    });

    test('parses round events with and without index', () {
      final started =
          ServerMessage.decode(
                jsonEncode({
                  'type': 'round',
                  'event': 'started',
                  'module': 'guess_the_answer',
                  'title': 'Угадай ответ',
                  'index': 1,
                  'total': 3,
                }),
              )
              as RoundMessage;
      expect(started.module, 'guess_the_answer');
      expect(started.title, 'Угадай ответ');
      expect(started.index, 1);
      expect(started.total, 3);

      final finished =
          ServerMessage.decode('{"type":"round","event":"finished"}')
              as RoundMessage;
      expect(finished.event, 'finished');
      expect(finished.module, isNull);
      expect(finished.index, isNull);
    });

    test('parses sound, error, pong', () {
      expect(
        (ServerMessage.decode('{"type":"sound","name":"win"}') as SoundMessage)
            .name,
        'win',
      );
      expect(
        (ServerMessage.decode('{"type":"error","message":"kicked by host"}')
                as ErrorMessage)
            .message,
        'kicked by host',
      );
      expect(ServerMessage.decode('{"type":"pong"}'), isA<PongMessage>());
    });

    test('unknown types and malformed frames never throw', () {
      expect(
        ServerMessage.decode('{"type":"hologram","x":1}'),
        isA<UnknownServerMessage>(),
      );
      expect(ServerMessage.decode('not json'), isA<UnknownServerMessage>());
      expect(ServerMessage.decode('[1,2]'), isA<UnknownServerMessage>());
      expect(ServerMessage.decode('{}'), isA<UnknownServerMessage>());
    });
  });

  group('ClientMessage encode', () {
    test('player_action wraps payload', () {
      expect(
        jsonDecode(const PlayerActionMessage({'text': 'олень'}).encode()),
        {
          'type': 'player_action',
          'payload': {'text': 'олень'},
        },
      );
    });

    test('host_action defaults payload to empty map', () {
      expect(jsonDecode(const HostActionMessage('show').encode()), {
        'type': 'host_action',
        'action': 'show',
        'payload': <String, Object>{},
      });
      expect(
        jsonDecode(
          const HostActionMessage('award:p1', {'points': 100}).encode(),
        ),
        {
          'type': 'host_action',
          'action': 'award:p1',
          'payload': {'points': 100},
        },
      );
    });

    test('ping', () {
      expect(jsonDecode(const PingMessage().encode()), {'type': 'ping'});
    });
  });
}
