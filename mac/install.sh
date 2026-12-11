#!/bin/bash
# 補助プログラムを Chrome に登録し、設定ファイルを作る。フォルダを移動したら再実行すること。
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$DIR")"
EXT_ID="$(cat "$ROOT/extension_id.txt")"
BASE="$HOME/.claude-code-launcher"
mkdir -p "$BASE"
chmod +x "$DIR/host/host.py" "$DIR/host/runner.py"

CLAUDE_PATH="$(command -v claude || true)"
[ -z "$CLAUDE_PATH" ] && { echo "claude コマンドが見つかりません"; exit 1; }
if [ ! -f "$BASE/config.json" ]; then
  cat > "$BASE/config.json" <<JSON
{
  "claude_path": "$CLAUDE_PATH",
  "path": "$(dirname "$CLAUDE_PATH"):/usr/local/bin:/opt/homebrew/bin",
  "permission_mode": "acceptEdits",
  "model": ""
}
JSON
fi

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
