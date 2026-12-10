@echo off
setlocal EnableExtensions

REM Read-only check. Does not change execution policy, elevate, start or stop
REM processes, connect to the network, or write files.
REM UTF-8 PowerShell after the marker is data. cmd does not run it.

set "ORIG_CP="
for /f "tokens=2 delims=:" %%A in ('chcp') do set "ORIG_CP=%%A"
if defined ORIG_CP set "ORIG_CP=%ORIG_CP: =%"
if defined ORIG_CP for /f "delims=0123456789" %%B in ("%ORIG_CP%") do set "ORIG_CP="
chcp 65001 >nul
if not defined ORIG_CP echo Code page was set to 65001. The previous code page could not be saved, so it will not be restored.

set "PS_EXIT=1"
set "DEVPORT_SELF=%~f0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command "$ErrorActionPreference='Stop'; $p=$env:DEVPORT_SELF; if ([string]::IsNullOrWhiteSpace($p) -or -not (Test-Path -LiteralPath $p)) { Write-Output 'The check could not be completed because the script file could not be opened. The result is unknown, not zero.'; exit 1 }; $enc=New-Object System.Text.UTF8Encoding $false; $lines=[System.IO.File]::ReadAllLines($p,$enc); $idx=-1; for ($n=0; $n -lt $lines.Length; $n++) { if ($lines[$n] -eq '___POWERSHELL___') { $idx=$n; break } }; if ($idx -lt 0 -or $idx -ge ($lines.Length-1)) { Write-Output 'The check could not be completed because the script body could not be read. The result is unknown, not zero.'; exit 1 }; $body=$lines[($idx+1)..($lines.Length-1)] -join [char]10; $global:DevPortResult=1; try { & ([scriptblock]::Create($body)) } catch { Write-Output 'The check could not be completed. The result is unknown, not zero.'; exit 1 }; exit $global:DevPortResult"
set "PS_EXIT=%ERRORLEVEL%"

pause >nul
if defined ORIG_CP chcp %ORIG_CP% >nul
endlocal & exit /b %PS_EXIT%

___POWERSHELL___
# Read-only snapshot of TCP Listen entries owned by known dev runtimes.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Show-Hint {
  Write-Host ''
  Write-Host '確認したら、何かキーを押すと終了します。'
}

try {
  [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
  $OutputEncoding = [Console]::OutputEncoding
} catch {
  Write-Host '表示用の文字コード設定に失敗しました。確認処理は続行します。'
}

$allow = @{
  'node'     = $true
  'python'   = $true
  'pythonw'  = $true
  'py'       = $true
  'java'     = $true
  'javaw'    = $true
  'ruby'     = $true
  'php'      = $true
  'php-cgi'  = $true
  'perl'     = $true
  'deno'     = $true
  'bun'      = $true
  'dotnet'   = $true
  'erl'      = $true
  'beam.smp' = $true
}

$global:DevPortResult = 1

try {
  $conns = $null
  try {
    $conns = @(Get-NetTCPConnection -State Listen -ErrorAction Stop)
  } catch {
    Write-Host '開発サーバー候補の確認を完了できませんでした。'
    Write-Host 'TCPの待ち受け情報を取得できませんでした。'
    Write-Host '検出件数は不明です。0件ではありません。'
    $conns = $null
    $global:DevPortResult = 1
  }

  if ($null -ne $conns) {
    $nameCache = @{}
    $candidates = New-Object System.Collections.Generic.List[object]
    $seenCandidate = @{}
    $unresolved = New-Object System.Collections.Generic.List[object]
    $seenUnresolved = @{}

    foreach ($conn in $conns) {
      $state = [string]$conn.State
      if ($state -ne 'Listen') { continue }

      $procId = 0
      $port = 0
      try {
        $procId = [int]$conn.OwningProcess
        $port = [int]$conn.LocalPort
      } catch {
        continue
      }
      if ($procId -le 4 -or $port -lt 1) { continue }

      $addr = [string]$conn.LocalAddress
      $procKey = [string]$procId
      if (-not $nameCache.ContainsKey($procKey)) {
        $resolved = ''
        try {
          $proc = Get-Process -Id $procId -ErrorAction Stop
          $resolved = [string]$proc.ProcessName
          if ([string]::IsNullOrWhiteSpace($resolved)) { $resolved = '' }
        } catch {
          $resolved = ''
        }
        $nameCache[$procKey] = $resolved
      }

      $procName = [string]$nameCache[$procKey]
      $rowKey = '{0}|{1}|{2}' -f $addr, $port, $procId

      if ([string]::IsNullOrWhiteSpace($procName)) {
        if (-not $seenUnresolved.ContainsKey($rowKey)) {
          $seenUnresolved[$rowKey] = $true
          [void]$unresolved.Add($procId)
        }
        continue
      }

      if (-not $allow.ContainsKey($procName.ToLowerInvariant())) { continue }

      if (-not $seenCandidate.ContainsKey($rowKey)) {
        $seenCandidate[$rowKey] = $true
        [void]$candidates.Add([pscustomobject]@{
          Address = $addr
          Port    = $port
          Name    = $procName
          ProcId  = $procId
        })
      }
    }

    $sorted = @($candidates | Sort-Object Port, Address, ProcId)
    $unresolvedPidCount = @($unresolved | Select-Object -Unique).Count

    Write-Host '開発サーバー候補'
    Write-Host ''

    if ($unresolved.Count -eq 0) {
      if ($sorted.Count -eq 0) {
        Write-Host '稼働中の開発サーバー候補は見つかりませんでした。'
        Write-Host '表示件数: 0'
        Write-Host '件数は表示行数です。同一のPIDとポートでも、IPv4とIPv6は別の待ち受けとしてそれぞれ1件と数えます。'
      } else {
        Write-Host '待ち受けアドレス  ポート  プロセス名  PID'
        foreach ($row in $sorted) {
          Write-Host ('{0}  {1}  {2}  {3}' -f $row.Address, $row.Port, $row.Name, $row.ProcId)
        }
        Write-Host ''
        Write-Host ('表示件数: {0}' -f $sorted.Count)
        Write-Host '件数は表示行数です。同一のPIDとポートでも、IPv4とIPv6は別の待ち受けとしてそれぞれ1件と数えます。'
      }
      $global:DevPortResult = 0
    } else {
      if ($sorted.Count -gt 0) {
        Write-Host '待ち受けアドレス  ポート  プロセス名  PID'
        foreach ($row in $sorted) {
          Write-Host ('{0}  {1}  {2}  {3}' -f $row.Address, $row.Port, $row.Name, $row.ProcId)
        }
        Write-Host ''
        Write-Host '上の一覧は、名前を取得できた候補だけです。'
      }

      Write-Host ('名前を取得できた候補の表示件数: {0}' -f $sorted.Count)
      Write-Host '件数は、名前を取得できた待ち受けの表示行数です。同一のPIDとポートでも、IPv4とIPv6は別の待ち受けとしてそれぞれ1件と数えます。'
      if ($sorted.Count -eq 0) {
        Write-Host 'プロセス名を取得できなかった待ち受けがあるため、検出結果が0件とは判断できません。'
      } else {
        Write-Host '未確認の待ち受けは表示件数に含まれません。'
      }
      Write-Host ('未確認プロセス数: {0}' -f $unresolvedPidCount)
      Write-Host ('未確認の待ち受け行数: {0}' -f $unresolved.Count)
      $global:DevPortResult = 2
    }
  }
} catch {
  Write-Host '開発サーバー候補の確認を完了できませんでした。'
  Write-Host '予期しないエラーのため、検出件数は不明です。0件ではありません。'
  $global:DevPortResult = 1
}

Show-Hint
