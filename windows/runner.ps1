# claude -p を裏で実行し、終わったらデスクトップアプリでそのセッションを開く（Windows）
param([Parameter(Mandatory = $true)][string]$Sid)
$ErrorActionPreference = "Stop"
$AppDir = Join-Path $env:LOCALAPPDATA "ClaudeCodeLauncher"
$LogKeepDays = 30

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
$logDir = Join-Path $AppDir "logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir "$Sid.log"

try {
    # 古いログを削除
    Get-ChildItem $logDir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-$LogKeepDays) } |
        Remove-Item -ErrorAction SilentlyContinue

    $cfg = Get-Content (Join-Path $AppDir "config.json") -Raw -Encoding UTF8 | ConvertFrom-Json
    $prompt = Get-Content $promptFile -Raw -Encoding UTF8
    $folder = (Get-Content $folderFile -Raw -Encoding UTF8).Trim()
    $head = ($prompt -split "`r?`n")[0]
    if ($head.Length -gt 40) { $head = $head.Substring(0, 40) }

    $mode = if ($cfg.permission_mode) { $cfg.permission_mode } else { "acceptEdits" }
    $opts = "-p --output-format json --session-id $Sid --permission-mode $mode"
    if ($cfg.model) { $opts += " --model $($cfg.model)" }
    if ($cfg.max_budget_usd) { $opts += " --max-budget-usd $($cfg.max_budget_usd)" }
    # 作業フォルダの外でも読んでよいフォルダ（例: Stock API のトークン置き場）。裏で動くので、許可を聞かれると止まってしまう
    foreach ($d in @($cfg.add_dirs)) {
        if ($d) {
            $dd = [Environment]::ExpandEnvironmentVariables([string]$d)
            if (Test-Path $dd) { $opts += " --add-dir `"$dd`"" }
        }
    }
    # Claude in Chrome をつなぐ（Chrome を操作する依頼のため）
    if ($cfg.chrome -ne $false) { $opts += " --chrome" }

    # 依頼文は日本語や記号を含むため、コマンドライン引数ではなく UTF-8 のファイルから標準入力で渡す
    $line = "`"$($cfg.claude_path)`" $opts < `"$promptFile`" > `"$log`" 2>&1"

    Show-Toast "Claude Code：実行開始" $head
    $start = Get-Date
    $p = Start-Process -FilePath "cmd.exe" -ArgumentList "/d /s /c `"$line`"" `
        -WorkingDirectory $folder -WindowStyle Hidden -Wait -PassThru
    $mins = [int][math]::Floor(((Get-Date) - $start).TotalMinutes)

    $result = $null
    try {
        $last = (Get-Content $log -Encoding UTF8 | Where-Object { $_.Trim() }) | Select-Object -Last 1
        $result = $last | ConvertFrom-Json
    } catch { }
    if (-not $result) {
        # claude 自体が動かなかった（セッションが無いので開かない）
        Show-Toast "Claude Code：エラーで終了" "$head ／ ログ: $log"
        return
    }

    $where = "アプリで開きました"
    try { Start-Process "claude://resume?session=$Sid" } catch { $where = "アプリで開けませんでした" }
    if ($result.permission_denials -and @($result.permission_denials).Count -gt 0) {
        Show-Toast "Claude Code：権限が足りず停止" "$head ／ $where。続きはアプリで頼んでください"
    } elseif ($p.ExitCode -ne 0 -or $result.is_error) {
        Show-Toast "Claude Code：エラーで終了" "$head ／ $where。ログ: $log"
    } else {
        Show-Toast "Claude Code：完了" "$head（$mins 分）$where"
    }
} catch {
    Add-Content -Path $log -Value "runner error: $($_.Exception.Message)" -Encoding UTF8
    Show-Toast "Claude Code：エラーで終了" "起動に失敗しました ／ ログ: $log"
} finally {
    Remove-Item $promptFile, $folderFile -ErrorAction SilentlyContinue
}
