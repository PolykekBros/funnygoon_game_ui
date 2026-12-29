import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/api/api_exception.dart';
import 'package:funnygoon_game_ui/api/games_api.dart';
import 'package:funnygoon_game_ui/api/hosts_api.dart';
import 'package:funnygoon_game_ui/api/models.dart';
import 'package:funnygoon_game_ui/api/sessions_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

const _hostJson = {
  'id': 'h1',
  'display_name': 'Дед Мороз',
  'created_at': '2026-12-01T00:00:00Z',
};

void main() {
  group('ApiClient', () {
    test('attaches bearer token and decodes JSON', () async {
      late http.Request seen;
      final client = ApiClient(
        baseUrl: 'http://x/',
        httpClient: MockClient((request) async {
          seen = request;
          return _json({'ok': true});
        }),
      );
      final body = await client.get('/api/hosts/me', token: 'tok');
      expect(body, {'ok': true});
      expect(seen.url.toString(), 'http://x/api/hosts/me');
      expect(seen.headers['authorization'], 'Bearer tok');
    });

    test('maps error envelope to ApiException', () async {
      final client = ApiClient(
        baseUrl: 'http://x',
        httpClient: MockClient(
          (_) async => _json({
            'error': {'code': 'conflict', 'message': 'room is full'},
          }, status: 409),
        ),
      );
      await expectLater(
        client.post('/api/sessions/CODE/join'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 409)
              .having((e) => e.isConflict, 'isConflict', true)
              .having((e) => e.userMessage, 'userMessage', 'Комната заполнена.'),
        ),
      );
    });

    test('network failure becomes ApiException.network', () async {
      final client = ApiClient(
        baseUrl: 'http://x',
        httpClient: MockClient((_) async => throw Exception('boom')),
      );
      await expectLater(
        client.get('/healthz'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'network')),
      );
    });

    test('204 returns null', () async {
      final client = ApiClient(
        baseUrl: 'http://x',
        httpClient: MockClient((_) async => http.Response('', 204)),
      );
      expect(await client.delete('/api/games/g1', token: 't'), isNull);
    });

    test('getText returns plain text and maps failures', () async {
      final ok = ApiClient(
        baseUrl: 'http://x',
        httpClient: MockClient(
          (_) async => http.Response('# TYPE foo gauge\nfoo 1\n', 200),
        ),
      );
      expect(await ok.getText('/metrics'), contains('foo 1'));

      final down = ApiClient(
        baseUrl: 'http://x',
        httpClient: MockClient((_) async => throw Exception('down')),
      );
      await expectLater(
        down.getText('/metrics'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'network'),
        ),
      );

      final denied = ApiClient(
        baseUrl: 'http://x',
        httpClient: MockClient((_) async => http.Response('nope', 500)),
      );
      await expectLater(denied.getText('/metrics'), throwsA(isA<ApiException>()));
    });

    test('health is true only for status ok, false on failure', () async {
      final ok = ApiClient(
        baseUrl: 'http://x',
        httpClient: MockClient((_) async => _json({'status': 'ok'})),
      );
      final down = ApiClient(
        baseUrl: 'http://x',
        httpClient: MockClient((_) async => throw Exception('down')),
      );
      expect(await ok.health(), isTrue);
      expect(await down.health(), isFalse);
    });
  });

  group('HostsApi', () {
    test('register parses host + one-time token', () async {
      final api = HostsApi(
        ApiClient(
          baseUrl: 'http://x',
          httpClient: MockClient((request) async {
            expect(request.url.path, '/api/hosts');
            expect(jsonDecode(request.body), {'display_name': 'Дед Мороз'});
            return _json({'host': _hostJson, 'token': 'secret'}, status: 201);
          }),
        ),
      );
      final result = await api.register('Дед Мороз');
      expect(result.token, 'secret');
      expect(result.host.displayName, 'Дед Мороз');
    });

    test('me sends stored token', () async {
      final api = HostsApi(
        ApiClient(
          baseUrl: 'http://x',
          httpClient: MockClient((request) async {
            expect(request.headers['authorization'], 'Bearer tok');
            return _json(_hostJson);
          }),
        ),
      );
      expect((await api.me('tok')).id, 'h1');
    });
  });

  group('GamesApi', () {
    test('create serializes rounds playlist', () async {
      final api = GamesApi(
        ApiClient(
          baseUrl: 'http://x',
          httpClient: MockClient((request) async {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['slug'], 'ny-party');
            expect(body['rounds'], [
              {
                'module': 'betting',
                'config': {'timer': 30},
              },
            ]);
            return _json({
              'id': 'g1',
              'slug': 'ny-party',
              'title': 'Новый год',
              'description': '',
              'rounds': body['rounds'],
              'is_public': false,
              'owner_host_id': 'h1',
              'created_at': '2026-12-01T00:00:00Z',
              'updated_at': '2026-12-01T00:00:00Z',
            }, status: 201);
          }),
        ),
      );
      final game = await api.create(
        token: 't',
        slug: 'ny-party',
        title: 'Новый год',
        rounds: const [
          RoundSpec(module: 'betting', config: {'timer': 30}),
        ],
      );
      expect(game.rounds.single.module, 'betting');
      expect(game.rounds.single.config['timer'], 30);
    });

    test('update sends only provided fields', () async {
      final api = GamesApi(
        ApiClient(
          baseUrl: 'http://x',
          httpClient: MockClient((request) async {
            expect(request.method, 'PATCH');
            expect(jsonDecode(request.body), {'is_public': true});
            return _json({
              'id': 'g1',
              'slug': 's',
              'title': 't',
              'rounds': [],
              'is_public': true,
              'created_at': '2026-12-01T00:00:00Z',
              'updated_at': '2026-12-01T00:00:00Z',
            });
          }),
        ),
      );
      expect((await api.update('g1', token: 't', isPublic: true)).isPublic, true);
    });
  });

  group('SessionsApi', () {
    test('join parses player + reconnect token', () async {
      final api = SessionsApi(
        ApiClient(
          baseUrl: 'http://x',
          httpClient: MockClient((request) async {
            expect(request.url.path, '/api/sessions/ABCD/join');
            expect(jsonDecode(request.body), {'name': 'Ёлка', 'emoji': '🎄'});
            return _json({
              'player': {
                'id': 'p1',
                'session_id': 's1',
                'name': 'Ёлка',
                'emoji': '🎄',
                'score': 0,
                'is_active': true,
                'joined_at': '2026-12-01T00:00:00Z',
              },
              'reconnect_token': 'rt',
              'session_id': 's1',
            });
          }),
        ),
      );
      final result = await api.join('ABCD', name: 'Ёлка', emoji: '🎄');
      expect(result.player.id, 'p1');
      expect(result.reconnectToken, 'rt');
    });

    test('info parses session + roster', () async {
      final api = SessionsApi(
        ApiClient(
          baseUrl: 'http://x',
          httpClient: MockClient(
            (_) async => _json({
              'session': {
                'id': 's1',
                'game_id': null,
                'host_id': 'h1',
                'room_code': 'ABCD',
                'status': 'lobby',
                'state': {},
                'created_at': '2026-12-01T00:00:00Z',
                'finished_at': null,
              },
              'players': [],
            }),
          ),
        ),
      );
      final info = await api.info('ABCD');
      expect(info.session.status, SessionStatus.lobby);
      expect(info.players, isEmpty);
    });

    test('adjustScore returns null when server acks without score', () async {
      final api = SessionsApi(
        ApiClient(
          baseUrl: 'http://x',
          httpClient: MockClient((_) async => _json({'ok': true})),
        ),
      );
      expect(
        await api.adjustScore('ABCD', 'p1', token: 't', delta: 5),
        isNull,
      );
    });
  });
}