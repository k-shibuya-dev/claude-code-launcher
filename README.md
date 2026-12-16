# Claude Code に送る（Chrome拡張）

Chrome から自由入力で Claude Code に依頼を送ると、裏で実行して、終わったら Claude デスクトップアプリに新しいセッションとして開きます。開いたセッションでそのまま会話を続けられます。

はじめての人は、手順をやさしく書いた [手順書.md](手順書.md) から始めてください。

## 必要なもの
- Google Chrome
- Claude デスクトップアプリ（ログイン済み）
- Claude Code の CLI（`claude` コマンド。ターミナルで一度ログインしておく）
  - デスクトップアプリだけでは入りません。Windows は install.bat が、無ければ自動で入れるか聞きます（手動なら PowerShell で `irm https://claude.ai/install.ps1 | iex`）。Mac は install_mac.command が、同じように入れてログインまで案内します。ログインは、デスクトップアプリと同じアカウントで
- Mac のみ：Python 3（入っていなければ、ターミナルで `xcode-select --install`）

## インストール

### Mac
1. このフォルダを置きたい場所に置く（**あとで移動したら、手順2をやり直す**）
2. `mac/install_mac.command` をダブルクリック
   - 「開けません」と出たら、右クリック →「開く」
3. Chrome で `chrome://extensions` を開き、右上の「デベロッパーモード」をオン
4. 「パッケージ化されていない拡張機能を読み込む」で `extension` フォルダを選ぶ

### Windows
1. `windows/install.bat` をダブルクリック
   - 「WindowsによってPCが保護されました」と出たら「詳細情報」→「実行」
2. Chrome で `chrome://extensions` を開き、右上の「デベロッパーモード」をオン
3. 「パッケージ化されていない拡張機能を読み込む」で `extension` フォルダを選ぶ
   - Windows では、`extension` フォルダは読み込んだあとも消したり動かしたりしないでください

## 使い方
1. Option+Shift+C（Windows は Alt+Shift+C）か、拡張のアイコンで入力欄を開く
2. 依頼を書き、作業フォルダを選んで ⌘+Enter（Windows は Ctrl+Enter）
3. 「実行開始」の通知が出たら、あとは待つだけ。終わると「完了」の通知が出て、アプリにセッションが開く

作業フォルダの一覧は、入力欄の下の「フォルダの一覧を編集」で変えられます（1行に1つ。`~` はホームフォルダ）。

## 知っておくこと
- **見ているページの内容は送られません。** 送るのは入力した文章だけです。
- **実行中のようすは見えません。** 結果は終わってからアプリにまとめて出ます。
- **コマンドの実行は許可していません**（ファイルの編集は許可）。権限が足りずに止まると「権限が足りず停止」と通知が出ます。アプリで開いたセッションで続きを頼むと、いつもの権限で進みます。
  変えたいときは設定ファイルの `permission_mode` を書き換えます（`bypassPermissions` で全部許可。その場合、貼り付けた文章の指示もそのまま実行されるので注意）。
- **1回の依頼で使う上限額を決めています**（設定ファイルの `max_budget_usd`、初期値は 5 ドル）。超えると途中で止まります。

| | Mac | Windows |
|---|---|---|
| 設定ファイル | `~/.claude-code-launcher/config.json` | `%LOCALAPPDATA%\ClaudeCodeLauncher\config.json` |
| 実行の記録（30日で自動削除） | `~/.claude-code-launcher/logs/` | `%LOCALAPPDATA%\ClaudeCodeLauncher\logs\` |

## うまくいかないとき
- 「補助プログラムに接続できません」→ インストール（Mac は手順2、Windows は手順1）をやり直して、Chrome を再起動
- 「エラーで終了」の通知 → 記録フォルダのログを見る。`Not logged in` なら、ターミナルで `claude` を起動してログインし直す
- 完了したのにアプリに出ない → Claude デスクトップアプリを起動してから、もう一度送る

## 更新したとき
このリポジトリを新しくしたら、インストール（Mac は `mac/install_mac.command`、Windows は `windows/install.bat`）をもう一度実行し、`chrome://extensions` で拡張の再読み込みボタンを押してください。Windows は補助プログラムを別の場所にコピーして使うため、再実行しないと古いままです。設定ファイルの内容は引き継がれます。

## アンインストール
- Mac：ターミナルで `bash mac/uninstall.sh`
- Windows：`windows/uninstall.bat` をダブルクリック
- どちらも、Chrome の拡張は `chrome://extensions` から削除
