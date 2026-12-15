#!/usr/bin/env python3
"""claude -p を裏で実行し、終わったらデスクトップアプリでそのセッションを開く。"""
import json, os, pwd, subprocess, sys, time

BASE = os.path.expanduser("~/.claude-code-launcher")
CONFIG = os.path.join(BASE, "config.json")
LOG_KEEP_DAYS = 30


def notify(title, text):
    s = lambda x: x.replace("\\", "\\\\").replace('"', '\\"')
    subprocess.run(["osascript", "-e",
                    f'display notification "{s(text)}" with title "{s(title)}"'],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def clean_old_logs(log_dir):
    limit = time.time() - LOG_KEEP_DAYS * 86400
    for name in os.listdir(log_dir):
        p = os.path.join(log_dir, name)
        try:
            if os.path.getmtime(p) < limit:
                os.remove(p)
        except OSError:
            pass


def run(sid, job_path, log_path):
    with open(job_path, encoding="utf-8") as f:
        job = json.load(f)
    with open(CONFIG, encoding="utf-8") as f:
        cfg = json.load(f)
    prompt, folder = job["prompt"], job["folder"]
    head = prompt.splitlines()[0][:40]

    cmd = [cfg["claude_path"], "-p", "--output-format", "json", "--session-id", sid,
           "--permission-mode", cfg.get("permission_mode", "acceptEdits")]
    if cfg.get("model"):
        cmd += ["--model", cfg["model"]]
    if cfg.get("max_budget_usd"):
        cmd += ["--max-budget-usd", str(cfg["max_budget_usd"])]

    env = dict(os.environ)
    env["PATH"] = ":".join(p for p in [cfg.get("path", ""), env.get("PATH", "/usr/bin:/bin")] if p)
    # ログイン情報の読み出しに USER が要る（無いと Not logged in になる）
    user = pwd.getpwuid(os.getuid()).pw_name
    env.setdefault("USER", user)
    env.setdefault("LOGNAME", user)

    notify("Claude Code：実行開始", head)
    start = time.time()
    # 依頼文は引数ではなく標準入力で渡す（- で始まる文の誤解釈や ps での露出を防ぐ）
    r = subprocess.run(cmd, cwd=folder, env=env, input=prompt.encode("utf-8"),
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    out = r.stdout.decode("utf-8", "replace")
    with open(log_path, "w", encoding="utf-8") as log:
        log.write(out)
    mins = int((time.time() - start) // 60)

    try:
        result = json.loads(out.strip().splitlines()[-1])
    except (ValueError, IndexError):
        result = None
    if result is None:
        # claude 自体が動かなかった（セッションが無いので開かない）
        notify("Claude Code：エラーで終了", f"{head} ／ ログ: {log_path}")
        return

    opened = subprocess.run(["open", f"claude://resume?session={sid}"]).returncode == 0
    where = "アプリで開きました" if opened else "アプリで開けませんでした"
    if result.get("permission_denials"):
        notify("Claude Code：権限が足りず停止", f"{head} ／ {where}。続きはアプリで頼んでください")
    elif r.returncode != 0 or result.get("is_error"):
        notify("Claude Code：エラーで終了", f"{head} ／ {where}。ログ: {log_path}")
    else:
        notify("Claude Code：完了", f"{head}（{mins}分）{where}")


def main():
    os.umask(0o077)
    sid = sys.argv[1]
    job_path = os.path.join(BASE, "jobs", f"{sid}.json")
    log_dir = os.path.join(BASE, "logs")
    os.makedirs(log_dir, mode=0o700, exist_ok=True)
    os.chmod(log_dir, 0o700)
    log_path = os.path.join(log_dir, f"{sid}.log")
    try:
        clean_old_logs(log_dir)
        run(sid, job_path, log_path)
    except Exception as e:
        with open(log_path, "a", encoding="utf-8") as log:
            log.write(f"runner error: {e!r}\n")
        notify("Claude Code：エラーで終了", f"起動に失敗しました ／ ログ: {log_path}")
    finally:
        try:
            os.remove(job_path)
        except OSError:
            pass


if __name__ == "__main__":
    main()
