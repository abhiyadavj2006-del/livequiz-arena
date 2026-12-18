// LiveQuiz Arena — Serverpod endpoint (Challenge 01: Here, Together).
//
// Drop into a project created with Serverpod App Studio / `serverpod create`,
// run `serverpod generate`, apply the migration, then deploy:
//   serverpod cloud auth login && serverpod cloud launch
// NOTE: written against the guide's Serverpod 4 structure; not compiled in
// the authoring environment (no Dart/Flutter toolchain there). The identical
// game logic is verified in ../../prototype/server.py.
import 'dart:async';
import 'dart:math';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';

class _Question {
  const _Question(this.text, this.options, this.answer);
  final String text;
  final List<String> options;
  final int answer;
}

const _questions = <_Question>[
  _Question('Which language is Flutter written in?',
      ['Kotlin', 'Dart', 'Swift', 'Go'], 1),
  _Question('Serverpod backend runs on which language?',
      ['Python', 'Java', 'Dart', 'Ruby'], 2),
  _Question('Which database does Serverpod use?',
      ['MySQL', 'MongoDB', 'SQLite', 'PostgreSQL'], 3),
  _Question('What does a join code do in LiveQuiz Arena?',
      ['Pays fee', 'Joins a room', 'Deletes room', 'Changes theme'], 1),
  _Question('Live leaderboard updates without refresh using?',
      ['Email', 'Streaming', 'Print', 'SMS'], 1),
];

class QuizEndpoint extends Endpoint {
  String _channel(String code) => 'quiz-room-$code';

  Future<RoomState> _state(Session session, QuizRoom room) async {
    final players = await QuizPlayer.db.find(
      session,
      where: (t) => t.roomCode.equals(room.code),
      orderBy: (t) => t.score,
      orderDescending: true,
    );
    final live = room.state == 'live' &&
        room.questionIndex < _questions.length;
    return RoomState(
      code: room.code,
      state: room.state,
      questionIndex: room.questionIndex,
      questionText: live ? _questions[room.questionIndex].text : null,
      options: live ? _questions[room.questionIndex].options : const [],
      players: players,
    );
  }

  Future<void> _broadcast(Session session, QuizRoom room) async {
    final state = await _state(session, room);
    await session.messages.postMessage(_channel(room.code), state);
  }

  Future<QuizRoom> _room(Session session, String code) async {
    final room = await QuizRoom.db.findFirstRow(
      session,
      where: (t) => t.code.equals(code.toUpperCase()),
    );
    if (room == null) throw Exception('Room not found');
    return room;
  }

  /// Host creates a room; returns the 4-letter join code.
  Future<String> createRoom(Session session, String nickname) async {
    final rnd = Random();
    String code;
    do {
      code = String.fromCharCodes(
          List.generate(4, (_) => 65 + rnd.nextInt(26)));
    } while (await QuizRoom.db.findFirstRow(session,
            where: (t) => t.code.equals(code)) !=
        null);
    final room = await QuizRoom.db.insertRow(
      session,
      QuizRoom(
        code: code,
        state: 'waiting',
        questionIndex: 0,
        hostNickname: nickname,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    await QuizPlayer.db.insertRow(
      session,
      QuizPlayer(
          roomCode: code, nickname: nickname, score: 0, answeredCount: 0),
    );
    await _broadcast(session, room);
    return code;
  }

  /// Player joins with the code + nickname (anonymous, per guide).
  Future<RoomState> joinRoom(
      Session session, String code, String nickname) async {
    final room = await _room(session, code);
    if (room.state == 'ended') throw Exception('Quiz ended');
    await QuizPlayer.db.insertRow(
      session,
      QuizPlayer(
          roomCode: room.code,
          nickname: nickname,
          score: 0,
          answeredCount: 0),
    );
    await _broadcast(session, room);
    return _state(session, room);
  }

  Future<void> startQuiz(Session session, String code) async {
    final room = await _room(session, code);
    if (room.state != 'waiting') throw Exception('Already started');
    room.state = 'live';
    room.questionIndex = 0;
    await QuizRoom.db.updateRow(session, room);
    await _broadcast(session, room);
  }

  /// Returns true if correct. Score = 100 per correct answer
  /// (speed bonus lives in the verified prototype; add server-side
  /// question timestamps here if time permits).
  Future<bool> answer(Session session, String code, String nickname,
      int choice) async {
    final room = await _room(session, code);
    if (room.state != 'live') throw Exception('Quiz not live');
    final player = await QuizPlayer.db.findFirstRow(
      session,
      where: (t) => t.roomCode.equals(room.code) & t.nickname.equals(nickname),
    );
    if (player == null) throw Exception('Player not in room');
    if (player.answeredCount > room.questionIndex) {
      throw Exception('Already answered');
    }
    final correct = choice == _questions[room.questionIndex].answer;
    player.answeredCount = room.questionIndex + 1;
    if (correct) player.score += 100;
    await QuizPlayer.db.updateRow(session, player);
    await _broadcast(session, room);
    return correct;
  }

  Future<void> nextQuestion(Session session, String code) async {
    final room = await _room(session, code);
    if (room.state != 'live') throw Exception('Quiz not live');
    room.questionIndex += 1;
    if (room.questionIndex >= _questions.length) room.state = 'ended';
    await QuizRoom.db.updateRow(session, room);
    await _broadcast(session, room);
  }

  /// Live state stream — every phone in the room updates together.
  Stream<RoomState> watchRoom(Session session, String code) async* {
    final room = await _room(session, code);
    yield await _state(session, room); // late joiner sees current state
    final controller = StreamController<RoomState>();
    session.messages.addListener(_channel(room.code), (message) {
      if (message is RoomState && !controller.isClosed) {
        controller.add(message);
      }
    });
    yield* controller.stream;
  }
}
