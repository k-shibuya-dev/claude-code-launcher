# Claude Code に送る – Windows 用インストーラ
# install.bat をダブルクリックすると、このファイルが実行されます。
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$SrcDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$AppDir = Join-Path $env:LOCALAPPDATA "ClaudeCodeLauncher"
$HostName = "jp.claude_code_launcher"
$ExtId = (Get-Content (Join-Path (Split-Path -Parent $SrcDir) "extension_id.txt") -Raw).Trim()

Write-Host "=== Claude Code に送る のインストール ==="

# 1. Claude Code の場所（ネイティブ版 claude.exe → npm 版 claude.cmd の順に探す）
$claude = Get-Command claude.exe, claude.cmd -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $claude) {
    Write-Host "claude コマンドが見つかりません。Claude Code をインストールしてから、もう一度実行してください。" -ForegroundColor Red
    exit 1
}
Write-Host "Claude Code: $($claude.Source)"

# 2. 補助プログラムを配置
New-Item -ItemType Directory -Force -Path $AppDir | Out-Null
foreach ($f in @("host.bat", "host.ps1", "runner.ps1")) {
    Copy-Item (Join-Path $SrcDir $f) $AppDir -Force
}

# 3. 設定ファイル（既にあれば claude の場所だけ更新）
$cfgPath = Join-Path $AppDir "config.json"
if (Test-Path $cfgPath) {
    $cfg = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $cfg.claude_path = $claude.Source
    if (-not ($cfg.PSObject.Properties.Name -contains "max_budget_usd")) {
        $cfg | Add-Member -NotePropertyName max_budget_usd -NotePropertyValue 5
    }
} else {
    $cfg = [ordered]@{ claude_path = $claude.Source; permission_mode = "acceptEdits"; model = ""; max_budget_usd = 5 }
}
$utf8 = New-Object Text.UTF8Encoding $false
[IO.File]::WriteAllText($cfgPath, ($cfg | ConvertTo-Json), $utf8)

# 4. Chrome に補助プログラムを登録（マニフェスト＋レジストリ）
$manifestPath = Join-Path $AppDir "$HostName.json"
$manifest = [ordered]@{
    name            = $HostName
    description     = "Claude Code launcher"
    path            = (Join-Path $AppDir "host.bat")
    type            = "stdio"
    allowed_origins = @("chrome-extension://$ExtId/")
}
[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json), $utf8)
$regKey = "HKCU:\Software\Google\Chrome\NativeMessagingHosts\$HostName"
New-Item -Path $regKey -Value $manifestPath -Force | Out-Null

Write-Host ""
Write-Host "インストールが完了しました（拡張ID: $ExtId）" -ForegroundColor Green
Write-Host "設定ファイル: $cfgPath"
Write-Host ""
Write-Host "次に Chrome で拡張を読み込んでください:"
Write-Host "  1. chrome://extensions を開き、右上の「デベロッパーモード」をオン"
Write-Host "  2. 「パッケージ化されていない拡張機能を読み込む」で extension フォルダを選ぶ"
