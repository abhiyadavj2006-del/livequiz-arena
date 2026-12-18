# LiveQuiz Arena

**LightHouse Hackathon × Serverpod — Challenge 01: Here, Together**

Host ek room banata hai, dost 4-letter code se apne phone se join karte hain.
Host quiz chalata hai, aur har sawal ke baad **live leaderboard sabke phone par
ek saath update** hota hai — refresh karne ki zarurat nahi.

## Team

- **Abhi Yadav** (Team Leader)
- **Tejasvi Yadav**

## Honest status

| Hissa | Status |
|---|---|
| `prototype/` — working web version (Python stdlib backend + SSE live updates) | ✅ Chalta hai, full-game test pass |
| `serverpod/server/` — models (`.spy.yaml`) + `QuizEndpoint` (create/join/start/answer/next + `watchRoom` stream) | 📝 Source ready, abhi compile nahi hua |
| `serverpod/flutter/lib/main.dart` — host/join/room screens | 📝 Source ready, client generate hone par wire karna hai |
| Serverpod Cloud deploy | ⏳ Bacha hai — account + credits claim ke baad |
| Final submission | ⏳ 25 Dec 2026 se pehle |

Ye README imaandaari se batata hai ki kya ready hai aur kya bacha hai — prototype
poori tarah chalta hai, Serverpod version ka source taiyaar hai lekin deploy
abhi nahi hua.

## Prototype chalao

Koi dependency nahi chahiye, sirf Python 3:

```bash
cd prototype
python3 server.py 8765
# Browser: http://localhost:8765
# Dusre phone se (same Wi-Fi): http://<laptop-ip>:8765
```

Test chalao (host + 2 players, 5 sawal, scoring, double-answer reject,
final leaderboard, SSE live updates):

```bash
python3 test_game.py
```

## Serverpod deploy steps

1. App Studio install karo: https://serverpod.dev/appstudio
   (Windows x64 / Apple-silicon Mac, 16 GB RAM recommended)
   — ya CLI route: Flutter 3.44.4+ phir `dart install serverpod_cli`
2. Serverpod Cloud credits claim karo (30-day trial):
   https://serverpod.dev/to/lighthouse-console
3. Naya project banao aur is repo ka Serverpod source copy karo:

   ```bash
   serverpod create livequiz_arena
   # serverpod/server/lib/src/models/*.spy.yaml  ->  <project>/server/lib/src/models/
   # serverpod/server/lib/src/endpoints/quiz_endpoint.dart  ->  <project>/server/lib/src/endpoints/
   # serverpod/flutter/lib/main.dart  ->  <project>/flutter/lib/main.dart
   ```

4. Generate + local test:

   ```bash
   serverpod generate
   # migration apply karo, phir:
   serverpod start
   ```

5. Cloud par deploy karo:

   ```bash
   serverpod cloud auth login
   serverpod cloud launch
   ```

   Deploy ke baad links milenge:
   - Web: `https://PROJECT-ID.serverpod.space/`
   - API: `https://PROJECT-ID.api.serverpod.space/` (Flutter `assets/config.json` me dalo)

6. Live link dusre device par test karo (2+ devices par demo), phir
   submission form me Cloud link + is repo ka link do.

## Structure

```
.
├── prototype/                  # Working web prototype (Python + SSE)
│   ├── server.py
│   └── static/index.html
├── serverpod/
│   ├── server/lib/src/
│   │   ├── endpoints/quiz_endpoint.dart
│   │   └── models/             # quiz_room, quiz_player, room_state (.spy.yaml)
│   └── flutter/lib/main.dart
└── test_game.py                # Full-game prototype test
```

## Demo flow (3 minute)

1. Host phone par room banao, bada join code dikhao
2. Dusra phone code se join kare — naam leaderboard me live aata hai
3. Quiz shuru karo, dono jawab dein, score live badle
4. Galat jawab par score na badhe, dikhao
5. Final leaderboard — Serverpod streaming + PostgreSQL rooms par based
