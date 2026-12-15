#!/usr/bin/env python3
"""Chrome Native Messaging host: 依頼を受け取り、runner.py を切り離して起動してすぐ返事をする。"""
import json, os, struct, subprocess, sys, uuid

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.expanduser("~/.claude-code-launcher")


def read_msg():
    raw = sys.stdin.buffer.read(4)
    if len(raw) < 4:
        return None
    n = struct.unpack("<I", raw)[0]
    return json.loads(sys.stdin.buffer.read(n).decode("utf-8"))


def send(obj):
    b = json.dumps(obj, ensure_ascii=False).encode("utf-8")
    sys.stdout.buffer.write(struct.pack("<I", len(b)) + b)
    sys.stdout.buffer.flush()


def main():
    msg = read_msg() or {}
    prompt = (msg.get("prompt") or "").strip()
    folder = os.path.expanduser((msg.get("folder") or "").strip())
    if not prompt:
        return send({"ok": False, "error": "依頼内容が空です"})
    if not os.path.isdir(folder):
        return send({"ok": False, "error": f"フォルダが見つかりません: {folder}"})
    sid = str(uuid.uuid4())
    os.umask(0o077)  # 依頼文やログを本人以外が読めないように
    jobs = os.path.join(BASE, "jobs")
    os.makedirs(jobs, mode=0o700, exist_ok=True)
    os.chmod(BASE, 0o700)
    os.chmod(jobs, 0o700)
    job = os.path.join(jobs, f"{sid}.json")
    with open(job, "w", encoding="utf-8") as f:
        json.dump({"prompt": prompt, "folder": folder}, f, ensure_ascii=False)
    subprocess.Popen(
        [sys.executable, os.path.join(HERE, "runner.py"), sid],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        start_new_session=True, close_fds=True,
    )
    send({"ok": True, "session": sid})


if __name__ == "__main__":
    main()
