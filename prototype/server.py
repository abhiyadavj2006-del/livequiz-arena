#!/usr/bin/env python3
"""LiveQuiz Arena prototype backend (stdlib only).

Mirrors the planned Serverpod design:
  Room (code, state waiting/live/ended), Player (nickname, score),
  Question flow host-controlled, live state pushed to all clients via SSE
  (Serverpod streaming method equivalent).
Run: python3 server.py [port]   (default 8765)
"""
import json, random, string, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

QUESTIONS = [
    {"q": "Which language is Flutter written in?", "options": ["Kotlin", "Dart", "Swift", "Go"], "answer": 1},
    {"q": "Serverpod backend runs on which language?", "options": ["Python", "Java", "Dart", "Ruby"], "answer": 2},
    {"q": "Which database does Serverpod use?", "options": ["MySQL", "MongoDB", "SQLite", "PostgreSQL"], "answer": 3},
    {"q": "What does a join code do in LiveQuiz Arena?", "options": ["Pays fee", "Joins a room", "Deletes room", "Changes theme"], "answer": 1},
    {"q": "Live leaderboard updates without refresh using?", "options": ["Email", "Streaming", "Print", "SMS"], "answer": 1},
]
QUESTION_SECONDS = 20

rooms = {}
lock = threading.Lock()
subscribers = {}  # code -> list of queues (simple list of threading.Event + state version)


def new_code():
    while True:
        code = "".join(random.choices(string.ascii_uppercase, k=4))
        if code not in rooms:
            return code


def public_state(room):
    q = None
    if room["state"] == "live" and room["q_index"] < len(QUESTIONS):
        cur = QUESTIONS[room["q_index"]]
        q = {"index": room["q_index"], "total": len(QUESTIONS), "text": cur["q"],
             "options": cur["options"],
             "seconds_left": max(0, round(room["q_deadline"] - time.time()))}
    return {
        "code": room["code"], "state": room["state"], "question": q,
        "players": sorted(
            [{"nickname": p["nickname"], "score": p["score"],
              "answered": room["q_index"] in p["answers"]} for p in room["players"].values()],
            key=lambda x: -x["score"]),
        "version": room["version"],
    }


def bump(room):
    room["version"] += 1
    for ev in subscribers.get(room["code"], []):
        ev.set()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send_json(self, obj, status=200):
        body = json.dumps(obj).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def read_json(self):
        n = int(self.headers.get("Content-Length", 0))
        return json.loads(self.rfile.read(n) or b"{}")

    def do_GET(self):
        if self.path in ("/", "/index.html"):
            data = (Path(__file__).parent / "static" / "index.html").read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        if self.path.startswith("/api/events/"):
            code = self.path.rsplit("/", 1)[1].upper()
            with lock:
                room = rooms.get(code)
            if not room:
                return self.send_json({"error": "room not found"}, 404)
            ev = threading.Event()
            subscribers.setdefault(code, []).append(ev)
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Cache-Control", "no-cache")
            self.end_headers()
            last = -1
            try:
                while True:
                    with lock:
                        state = public_state(room)
                    if state["version"] != last:
                        last = state["version"]
                        self.wfile.write(f"data: {json.dumps(state)}\n\n".encode())
                        self.wfile.flush()
                    ev.wait(timeout=15)
                    ev.clear()
                    self.wfile.write(b": ping\n\n")
                    self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError):
                pass
            finally:
                subscribers.get(code, []).remove(ev)
            return
        if self.path.startswith("/api/state/"):
            code = self.path.rsplit("/", 1)[1].upper()
            with lock:
                room = rooms.get(code)
                if not room:
                    return self.send_json({"error": "room not found"}, 404)
                return self.send_json(public_state(room))
        self.send_json({"error": "not found"}, 404)

    def do_POST(self):
        try:
            data = self.read_json()
        except Exception:
            return self.send_json({"error": "bad json"}, 400)
        with lock:
            if self.path == "/api/create":
                code = new_code()
                rooms[code] = {"code": code, "state": "waiting", "players": {},
                               "q_index": 0, "q_deadline": 0, "version": 0,
                               "host": data.get("nickname", "Host")}
                room = rooms[code]
                pid = self._add_player(room, data.get("nickname", "Host"))
                bump(room)
                return self.send_json({"code": code, "player_id": pid, "state": public_state(room)})
            room = rooms.get(str(data.get("code", "")).upper())
            if not room:
                return self.send_json({"error": "room not found"}, 404)
            if self.path == "/api/join":
                if room["state"] == "ended":
                    return self.send_json({"error": "quiz ended"}, 400)
                pid = self._add_player(room, data.get("nickname", "Player"))
                bump(room)
                return self.send_json({"code": room["code"], "player_id": pid, "state": public_state(room)})
            if self.path == "/api/start":
                if room["state"] != "waiting":
                    return self.send_json({"error": "already started"}, 400)
                room["state"] = "live"
                room["q_index"] = 0
                room["q_deadline"] = time.time() + QUESTION_SECONDS
                bump(room)
                return self.send_json(public_state(room))
            if self.path == "/api/answer":
                p = room["players"].get(data.get("player_id"))
                if not p or room["state"] != "live":
                    return self.send_json({"error": "cannot answer now"}, 400)
                qi = room["q_index"]
                if qi in p["answers"]:
                    return self.send_json({"error": "already answered"}, 400)
                choice = data.get("choice")
                p["answers"][qi] = choice
                correct = choice == QUESTIONS[qi]["answer"]
                if correct:
                    left = max(0, room["q_deadline"] - time.time())
                    p["score"] += 100 + int(left * 5)  # speed bonus
                bump(room)
                return self.send_json({"correct": correct, "score": p["score"],
                                       "state": public_state(room)})
            if self.path == "/api/next":
                if room["state"] != "live":
                    return self.send_json({"error": "not live"}, 400)
                room["q_index"] += 1
                if room["q_index"] >= len(QUESTIONS):
                    room["state"] = "ended"
                else:
                    room["q_deadline"] = time.time() + QUESTION_SECONDS
                bump(room)
                return self.send_json(public_state(room))
        self.send_json({"error": "not found"}, 404)

    @staticmethod
    def _add_player(room, nickname):
        pid = "".join(random.choices(string.ascii_lowercase + string.digits, k=8))
        room["players"][pid] = {"nickname": str(nickname)[:20] or "Player",
                                "score": 0, "answers": {}}
        return pid


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
    print(f"LiveQuiz Arena prototype on http://localhost:{port}")
    ThreadingHTTPServer(("0.0.0.0", port), Handler).serve_forever()
