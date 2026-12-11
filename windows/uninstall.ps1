# Claude Code に送る – Windows 用アンインストーラ
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$AppDir = Join-Path $env:LOCALAPPDATA "ClaudeCodeLauncher"
Remove-Item "HKCU:\Software\Google\Chrome\NativeMessagingHosts\jp.claude_code_launcher" -Force -ErrorAction SilentlyContinue
Remove-Item $AppDir -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "補助プログラムを削除しました。Chrome の拡張は chrome://extensions から削除してください。"
