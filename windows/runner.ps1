# claude -p を裏で実行し、終わったらデスクトップアプリでそのセッションを開く（Windows）
param([Parameter(Mandatory = $true)][string]$Sid)
$ErrorActionPreference = "Stop"
$AppDir = Join-Path $env:LOCALAPPDATA "ClaudeCodeLauncher"

function Show-Toast([string]$Title, [string]$Text) {
    try {
        [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
        [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
        $t = [Security.SecurityElement]::Escape($Title)
        $x = [Security.SecurityElement]::Escape($Text)
        $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
        $xml.LoadXml("<toast><visual><binding template='ToastGeneric'><text>$t</text><text>$x</text></binding></visual></toast>")
        $appId = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
        [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($appId).Show(
            (New-Object Windows.UI.Notifications.ToastNotification $xml))
    } catch { }
}

$jobs = Join-Path $AppDir "jobs"
$promptFile = Join-Path $jobs "$Sid.prompt.txt"
$folderFile = Join-Path $jobs "$Sid.folder.txt"
$cfg = Get-Content (Join-Path $AppDir "config.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$prompt = Get-Content $promptFile -Raw -Encoding UTF8
$folder = (Get-Content $folderFile -Raw -Encoding UTF8).Trim()
$head = ($prompt -split "`r?`n")[0]
if ($head.Length -gt 40) { $head = $head.Substring(0, 40) }

$logDir = Join-Path $AppDir "logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir "$Sid.log"

$mode = if ($cfg.permission_mode) { $cfg.permission_mode } else { "acceptEdits" }
$opts = "-p --session-id $Sid --permission-mode $mode"
if ($cfg.model) { $opts += " --model $($cfg.model)" }

# 依頼文は日本語や記号を含むため、コマンドライン引数ではなく UTF-8 のファイルから標準入力で渡す
$line = "`"$($cfg.claude_path)`" $opts < `"$promptFile`" > `"$log`" 2>&1"

Show-Toast "Claude Code：実行開始" $head
$start = Get-Date
$p = Start-Process -FilePath "cmd.exe" -ArgumentList "/d /s /c `"$line`"" `
    -WorkingDirectory $folder -WindowStyle Hidden -Wait -PassThru
$mins = [int][math]::Floor(((Get-Date) - $start).TotalMinutes)

Start-Process "claude://resume?session=$Sid"
if ($p.ExitCode -eq 0) {
    Show-Toast "Claude Code：完了" "$head（$mins 分）アプリで開きました"
} else {
    Show-Toast "Claude Code：エラーで終了" "$head ／ ログ: $log"
}
Remove-Item $promptFile, $folderFile -ErrorAction SilentlyContinue
