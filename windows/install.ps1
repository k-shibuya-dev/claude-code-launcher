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
function Find-Claude {
    $c = Get-Command claude.exe, claude.cmd -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    foreach ($p in @((Join-Path $env:USERPROFILE ".local\bin\claude.exe"), (Join-Path $env:APPDATA "npm\claude.cmd"))) {
        if (Test-Path $p) { return $p }
    }
    return $null
}
$claudePath = Find-Claude
if (-not $claudePath) {
    Write-Host "Claude Code（claude コマンド）が、このパソコンに入っていません。" -ForegroundColor Yellow
    Write-Host "デスクトップアプリだけでは、このコマンドは入りません。"
    $ans = Read-Host "今、自動で入れますか？ (Y/N)"
    if ($ans -match '^[Yy]') {
        try {
            Write-Host "Claude Code をインストールしています。1〜2分かかります..."
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "irm https://claude.ai/install.ps1 | iex"
        } catch {
            Write-Host "自動インストールに失敗しました: $($_.Exception.Message)" -ForegroundColor Red
        }
        $claudePath = Find-Claude
    }
}
if (-not $claudePath) {
    Write-Host "Claude Code が見つからないため、ここで止めます。" -ForegroundColor Red
    Write-Host "PowerShell で次を実行してから、もう一度 install.bat を実行してください:"
    Write-Host "  irm https://claude.ai/install.ps1 | iex"
    exit 1
}
$claude = [pscustomobject]@{ Source = $claudePath }
Write-Host "Claude Code: $($claude.Source)"

# 1.5 ログイン確認（コマンド版はデスクトップアプリとは別にログインが必要）
function Test-Login {
    try {
        $j = (& $claude.Source auth status 2>$null | Out-String) | ConvertFrom-Json
        return [bool]$j.loggedIn
    } catch { return $false }
}
if (-not (Test-Login)) {
    Write-Host ""
    Write-Host "Claude Code にログインしていません。ブラウザが開くので、Claude デスクトップアプリと同じアカウントでサインインしてください。" -ForegroundColor Yellow
    try { & $claude.Source auth login } catch { }
    if (Test-Login) {
        Write-Host "ログインできました。" -ForegroundColor Green
    } else {
        Write-Host "ログインを確認できませんでした。あとで PowerShell で「claude auth login」を実行してください。" -ForegroundColor Red
    }
}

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
    $cfg = [ordered]@{ claude_path = $claude.Source; permission_mode = "acceptEdits"; model = ""; max_budget_usd = 5; chrome = $true; add_dirs = @("%USERPROFILE%\.stock-api") }
}
# 既存の設定にも、新しい項目が無ければ足す
if ($cfg -isnot [System.Collections.IDictionary]) {
    if (-not ($cfg.PSObject.Properties.Name -contains "chrome")) { $cfg | Add-Member -NotePropertyName chrome -NotePropertyValue $true }
    if (-not ($cfg.PSObject.Properties.Name -contains "add_dirs")) { $cfg | Add-Member -NotePropertyName add_dirs -NotePropertyValue @("%USERPROFILE%\.stock-api") }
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
