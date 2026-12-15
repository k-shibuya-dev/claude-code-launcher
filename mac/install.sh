#!/bin/bash
# 補助プログラムを Chrome に登録し、設定ファイルを作る。フォルダを移動したら再実行すること。
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$DIR")"
EXT_ID="$(cat "$ROOT/extension_id.txt")"
BASE="$HOME/.claude-code-launcher"

command -v python3 >/dev/null 2>&1 && python3 -c 'pass' 2>/dev/null || {
  echo "python3 が使えません。ターミナルで xcode-select --install を実行してから、もう一度実行してください"; exit 1; }

CLAUDE_PATH="$(command -v claude || true)"
[ -z "$CLAUDE_PATH" ] && { echo "claude コマンドが見つかりません"; exit 1; }

mkdir -p "$BASE" && chmod 700 "$BASE"
chmod +x "$DIR/host/host.py" "$DIR/host/runner.py"

# 設定ファイル：既にあれば claude の場所だけ更新（Node の更新でパスが変わるため）
python3 - "$BASE/config.json" "$CLAUDE_PATH" <<'PY'
import json, os, sys
p, c = sys.argv[1], sys.argv[2]
cfg = {"permission_mode": "acceptEdits", "model": "", "max_budget_usd": 5}
if os.path.exists(p):
    cfg.update(json.load(open(p, encoding="utf-8")))
cfg["claude_path"] = c
cfg["path"] = os.path.dirname(c) + ":/usr/local/bin:/opt/homebrew/bin"
json.dump(cfg, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
PY

HOSTS="$HOME/Library/Application Support/Google/Chrome/NativeMessagingHosts"
mkdir -p "$HOSTS"
cat > "$HOSTS/jp.claude_code_launcher.json" <<JSON
{
  "name": "jp.claude_code_launcher",
  "description": "Claude Code に送る",
  "path": "$DIR/host/host.py",
  "type": "stdio",
  "allowed_origins": ["chrome-extension://$EXT_ID/"]
}
JSON
echo "登録しました（拡張ID: $EXT_ID）"
echo "設定: $BASE/config.json"
