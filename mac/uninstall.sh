#!/bin/bash
# 補助プログラムの登録と、設定・ログを削除する。Chrome の拡張は chrome://extensions から削除すること。
rm -f "$HOME/Library/Application Support/Google/Chrome/NativeMessagingHosts/jp.claude_code_launcher.json"
rm -rf "$HOME/.claude-code-launcher"
echo "補助プログラムを削除しました。Chrome の拡張は chrome://extensions から削除してください。"
