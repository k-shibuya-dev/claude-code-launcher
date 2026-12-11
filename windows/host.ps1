# Chrome Native Messaging ホスト（Windows）
# 依頼を受け取り、runner.ps1 を Chrome から切り離して起動し、すぐに返事をする。
# 注意: 標準出力は Chrome との通信に使うため、ほかの出力は必ず Out-Null で捨てる。
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$AppDir = Join-Path $env:LOCALAPPDATA "ClaudeCodeLauncher"

function Read-Msg {
    $s = [Console]::OpenStandardInput()
    $lenBuf = New-Object byte[] 4
    $r = 0
    while ($r -lt 4) { $n = $s.Read($lenBuf, $r, 4 - $r); if ($n -le 0) { return $null }; $r += $n }
    $size = [BitConverter]::ToInt32($lenBuf, 0)
    $buf = New-Object byte[] $size
    $r = 0
    while ($r -lt $size) { $n = $s.Read($buf, $r, $size - $r); if ($n -le 0) { break }; $r += $n }
    return ([Text.Encoding]::UTF8.GetString($buf, 0, $r) | ConvertFrom-Json)
}

function Send-Msg($obj) {
    $json = $obj | ConvertTo-Json -Compress
    $b = [Text.Encoding]::UTF8.GetBytes($json)
    $o = [Console]::OpenStandardOutput()
    $o.Write([BitConverter]::GetBytes([int32]$b.Length), 0, 4)
    $o.Write($b, 0, $b.Length)
    $o.Flush()
}

try {
    $msg = Read-Msg
    $prompt = ("" + $msg.prompt).Trim()
    $folder = ("" + $msg.folder).Trim()
    if ($folder -like "~*") { $folder = $env:USERPROFILE + $folder.Substring(1) }
    $folder = $folder -replace "/", "\"
    if (-not $prompt) { Send-Msg @{ ok = $false; error = "依頼内容が空です" }; exit }
    if (-not (Test-Path -LiteralPath $folder -PathType Container)) {
        Send-Msg @{ ok = $false; error = "フォルダが見つかりません: $folder" }; exit
    }

    $sid = [guid]::NewGuid().ToString()
    $jobs = Join-Path $AppDir "jobs"
    New-Item -ItemType Directory -Force -Path $jobs | Out-Null
    $utf8 = New-Object Text.UTF8Encoding $false
    [IO.File]::WriteAllText((Join-Path $jobs "$sid.prompt.txt"), $prompt, $utf8)
    [IO.File]::WriteAllText((Join-Path $jobs "$sid.folder.txt"), $folder, $utf8)

    # WMI 経由で起動する（Chrome がホストを終了しても巻き添えで止まらないように）
    $runner = Join-Path $AppDir "runner.ps1"
    $cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$runner`" $sid"
    $si = New-CimInstance -ClassName Win32_ProcessStartup -ClientOnly -Property @{ ShowWindow = [uint16]0 }
    $res = Invoke-CimMethod -ClassName Win32_Process -MethodName Create `
        -Arguments @{ CommandLine = $cmd; ProcessStartupInformation = $si }
    if ($res.ReturnValue -ne 0) { Send-Msg @{ ok = $false; error = "実行の開始に失敗しました（$($res.ReturnValue)）" }; exit }
    Send-Msg @{ ok = $true; session = $sid }
} catch {
    Send-Msg @{ ok = $false; error = "補助プログラムでエラー: $($_.Exception.Message)" }
}
