# 장비 Telnet 초기 응답 및 로그인/명령 흐름 디버그

$ip   = '192.168.50.40'
$port = 23
$user = 'administrator'
$pass = 'admin123'
$cmd  = 'sw i03 o01'

$client = New-Object System.Net.Sockets.TcpClient
$client.Connect($ip, $port)
$stream = $client.GetStream()
$stream.ReadTimeout = 3000

function Read-Raw([int]$waitMs = 1500) {
    Start-Sleep -Milliseconds $waitMs
    $all = [System.Collections.Generic.List[byte]]::new()
    try {
        $buf = New-Object byte[] 4096
        while ($stream.DataAvailable) {
            $n = $stream.Read($buf, 0, $buf.Length)
            for ($i = 0; $i -lt $n; $i++) { $all.Add($buf[$i]) }
            Start-Sleep -Milliseconds 100
        }
    } catch {}
    $hex   = ($all | ForEach-Object { '{0:X2}' -f $_ }) -join ' '
    $ascii = ($all | ForEach-Object { if ($_ -ge 32 -and $_ -lt 127) { [char]$_ } else { '.' } }) -join ''
    Write-Host "  HEX : $hex"
    Write-Host "  TEXT: $ascii"
    return $ascii
}

function Send-Line([string]$text) {
    Write-Host "  SEND: $text"
    $bytes = [System.Text.Encoding]::ASCII.GetBytes($text + "`r`n")
    $stream.Write($bytes, 0, $bytes.Length)
}

Write-Host "`n=== [1] 초기 응답 (연결 직후) ==="
$init = Read-Raw 2000

Write-Host "`n=== [2] Login 판단 ==="
if ($init -match 'login|username|user name') {
    Write-Host "  → Username 프롬프트 감지"
    Send-Line $user
    Write-Host "`n=== [3] Username 전송 후 응답 ==="
    $r = Read-Raw 800
    if ($r -match 'password|pass') {
        Write-Host "  → Password 프롬프트 감지"
        Send-Line $pass
        Write-Host "`n=== [4] Password 전송 후 응답 ==="
        Read-Raw 1000 | Out-Null
    }
} elseif ($init -match 'password|pass') {
    Write-Host "  → Password 프롬프트만 감지"
    Send-Line $pass
    Read-Raw 800 | Out-Null
} else {
    Write-Host "  → 로그인 프롬프트 없음 (직접 명령 가능)"
}

Write-Host "`n=== [5] 스위칭 명령 전송: $cmd ==="
Send-Line $cmd

Write-Host "`n=== [6] 명령 응답 ==="
Read-Raw 1500 | Out-Null

$client.Close()
Write-Host "`n=== 완료 ==="
