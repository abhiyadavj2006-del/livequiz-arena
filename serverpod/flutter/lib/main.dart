// LiveQuiz Arena — Flutter screen (single-file MVP).
// Uses the generated Serverpod client: client.quiz.createRoom / joinRoom /
// startQuiz / answer / nextQuestion / watchRoom (stream).
// Set apiUrl in assets/config.json to the Serverpod Cloud API link:
//   https://PROJECT-ID.api.serverpod.space/
// NOTE: not compiled in the authoring environment (no Flutter toolchain);
// identical flow verified in ../../prototype/ (web version).
import 'package:flutter/material.dart';

// import 'package:livequiz_arena_client/livequiz_arena_client.dart';
// late final Client client;

void main() => runApp(const LiveQuizApp());

class LiveQuizApp extends StatelessWidget {
  const LiveQuizApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'LiveQuiz Arena',
        theme: ThemeData.dark(useMaterial3: true),
        home: const HomeScreen(),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _nick = TextEditingController();
  final _code = TextEditingController();

  void _enter(String code, bool isHost) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomScreen(
            code: code, nickname: _nick.text.trim(), isHost: isHost),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('🎯 LiveQuiz Arena')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            const Text(
                'Ek room, sabke phone, live leaderboard. Host room banata '
                'hai, dost 4-letter code se join karte hain.'),
            const SizedBox(height: 16),
            TextField(
                controller: _nick,
                decoration: const InputDecoration(labelText: 'Tumhara naam')),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                // final code = await client.quiz.createRoom(_nick.text.trim());
                // _enter(code, true);
              },
              child: const Text('Room banao (Host)'),
            ),
            const SizedBox(height: 20),
            TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                maxLength: 4,
                decoration:
                    const InputDecoration(labelText: 'Join code (ABCD)')),
            FilledButton(
              onPressed: () async {
                // await client.quiz.joinRoom(
                //     _code.text.trim().toUpperCase(), _nick.text.trim());
                // _enter(_code.text.trim().toUpperCase(), false);
              },
              child: const Text('Code se join karo'),
            ),
          ]),
        ),
      );
}

class RoomScreen extends StatelessWidget {
  const RoomScreen(
      {super.key,
      required this.code,
      required this.nickname,
      required this.isHost});
  final String code;
  final String nickname;
  final bool isHost;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Room $code')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Text(code,
                style: const TextStyle(
                    fontSize: 44, fontWeight: FontWeight.bold, letterSpacing: 8)),
            const SizedBox(height: 16),
            // StreamBuilder<RoomState>(
            //   stream: client.quiz.watchRoom(code),
            //   builder: (context, snapshot) {
            //     if (!snapshot.hasData) {
            //       return const CircularProgressIndicator();
            //     }
            //     final s = snapshot.data!;
            //     return Column(children: [
            //       if (s.state == 'waiting' && isHost)
            //         FilledButton(
            //           onPressed: () => client.quiz.startQuiz(code),
            //           child: const Text('Quiz shuru karo ▶')),
            //       if (s.questionText != null) ...[
            //         Text(s.questionText!,
            //             style: Theme.of(context).textTheme.headlineSmall),
            //         for (var i = 0; i < s.options.length; i++)
            //           ListTile(
            //             title: Text(s.options[i]),
            //             onTap: () =>
            //                 client.quiz.answer(code, nickname, i),
            //           ),
            //         if (isHost)
            //           FilledButton(
            //             onPressed: () => client.quiz.nextQuestion(code),
            //             child: const Text('Agla sawal →')),
            //       ],
            //       const Divider(),
            //       const Text('🏆 Leaderboard (live)'),
            //       for (final p in s.players)
            //         ListTile(
            //             title: Text(p.nickname),
            //             trailing: Text('${p.score}')),
            //     ]);
            //   },
            // ),
            const Text(
                'Serverpod client generate hone ke baad upar wala '
                'StreamBuilder uncomment karo — pura flow ready hai.'),
          ]),
        ),
      );
}
