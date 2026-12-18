#!/usr/bin/env python3
"""Full-game simulation: host + 2 players, all 5 questions, SSE check."""
import json, subprocess, sys, time, urllib.request

BASE = "http://localhost:8791"
proc = subprocess.Popen([sys.executable, "server.py", "8791"],
                        cwd="prototype", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(1)

def post(path, body):
    req = urllib.request.Request(BASE + path, data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req) as r:
        return json.loads(r.read())

try:
    host = post("/api/create", {"nickname": "Abhi"})
    code = host["code"]; assert len(code) == 4, code
    p2 = post("/api/join", {"code": code, "nickname": "Piyush"})
    p3 = post("/api/join", {"code": code, "nickname": "Tejasvi"})
    print(f"room {code}: host+2 players joined")

    # SSE: first event must arrive with 3 players
    req = urllib.request.Request(f"{BASE}/api/events/{code}")
    with urllib.request.urlopen(req, timeout=5) as r:
        line = r.readline().decode()
        assert line.startswith("data: "), line
        state = json.loads(line[6:])
        assert len(state["players"]) == 3, state
    print("SSE live state OK (3 players)")

    post("/api/start", {"code": code})
    answers = [1, 2, 3, 1, 1]  # correct options
    for qi, correct in enumerate(answers):
        a = post("/api/answer", {"code": code, "player_id": host["player_id"], "choice": correct})
        assert a["correct"], (qi, a)
        b = post("/api/answer", {"code": code, "player_id": p2["player_id"], "choice": correct})
        assert b["correct"]
        c = post("/api/answer", {"code": code, "player_id": p3["player_id"], "choice": (correct + 1) % 4})
        assert not c["correct"]
        # double answer must be rejected
        try:
            post("/api/answer", {"code": code, "player_id": host["player_id"], "choice": correct})
            raise AssertionError("double answer accepted")
        except urllib.error.HTTPError as e:
            assert e.code == 400
        post("/api/next", {"code": code})
    with urllib.request.urlopen(f"{BASE}/api/state/{code}") as r:
        final = json.loads(r.read())
    assert final["state"] == "ended", final
    board = final["players"]
    assert board[-1]["nickname"] == "Tejasvi" and board[-1]["score"] == 0, board
    assert board[0]["score"] >= 500, board
    print("final leaderboard:", [(p["nickname"], p["score"]) for p in board])

    with urllib.request.urlopen(BASE + "/") as r:
        assert r.status == 200 and b"LiveQuiz Arena" in r.read()
    try:
        urllib.request.urlopen(BASE + "/api/state/ZZZZ")
        raise AssertionError("bad room accepted")
    except urllib.error.HTTPError as e:
        assert e.code == 404
    print("ALL TESTS PASS")
finally:
    proc.terminate()
