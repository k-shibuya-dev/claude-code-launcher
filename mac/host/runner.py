#!/usr/bin/env python3
"""claude -p を裏で実行し、終わったらデスクトップアプリでそのセッションを開く。"""
import json, os, subprocess, sys, time

BASE = os.path.expanduser("~/.claude-code-launcher")
CONFIG = os.path.join(BASE, "config.json")


def notify(title, text):
    s = lambda x: x.replace("\\", "\\\\").replace('"', '\\"')
    subprocess.run(["osascript", "-e",
                    f'display notification "{s(text)}" with title "{s(title)}"'],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main():
    sid = sys.argv[1]
    job_path = os.path.join(BASE, "jobs", f"{sid}.json")
    with open(job_path, encoding="utf-8") as f:
        job = json.load(f)
    with open(CONFIG, encoding="utf-8") as f:
        cfg = json.load(f)
    prompt, folder = job["prompt"], job["folder"]
    head = prompt.splitlines()[0][:40]
    log_dir = os.path.join(BASE, "logs")
    os.makedirs(log_dir, exist_ok=True)

    cmd = [cfg["claude_path"], "-p", prompt, "--session-id", sid,
           "--permission-mode", cfg.get("permission_mode", "acceptEdits")]
    if cfg.get("model"):
        cmd += ["--model", cfg["model"]]
    env = dict(os.environ)
    env["PATH"] = cfg.get("path", "") + ":" + env.get("PATH", "/usr/bin:/bin")
    # ログイン情報の読み出しに USER が要る（無いと Not logged in になる）
    import pwd
    user = pwd.getpwuid(os.getuid()).pw_name
    env.setdefault("USER", user)
    env.setdefault("LOGNAME", user)

    notify("Claude Code：実行開始", head)
    start = time.time()
    with open(os.path.join(log_dir, f"{sid}.log"), "w", encoding="utf-8") as log:
        r = subprocess.run(cmd, cwd=folder, env=env, stdin=subprocess.DEVNULL,
                           stdout=log, stderr=subprocess.STDOUT)
    mins = int((time.time() - start) // 60)
    subprocess.run(["open", f"claude://resume?session={sid}"])
    if r.returncode == 0:
        notify("Claude Code：完了", f"{head}（{mins}分）アプリで開きました")
    else:
        notify("Claude Code：エラーで終了", f"{head} ／ ログ: {log_dir}/{sid}.log")
    os.remove(job_path)


if __name__ == "__main__":
    main()
