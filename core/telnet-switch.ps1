<#
.SYNOPSIS
    ATEN VM0404HB/VM0808HB Matrix Switcher - Telnet 명령 전송 스크립트

.DESCRIPTION
    Telnet(TCP Port 23)으로 장치에 연결하여 스위칭 명령을 전송합니다.
    config.ini 파일에서 IP/Port/로그인 정보를 읽어 사용합니다.
    이 스크립트는 직접 실행하지 않고 VBS 파일을 통해 hidden으로 실행됩니다.

.PARAMETER Input
    연결할 Input 포트 번호 (1~4 또는 1~8)

.PARAMETER Output
    연결할 Output 포트 번호 (1~4 또는 1~8)

.PARAMETER Command
    직접 CLI 명령 전송 (지정 시 Input/Output 무시)

.EXAMPLE
    .\telnet-switch.ps1 -Input 2 -Output 1
    → "sw i02 o01" 명령 전송 (OUT01 에 IN02 연결)
#>

param(
    [int]    $InputPort  = 0,
    [int]    $OutputPort = 0,
    [string] $Command    = "",
    [int]    $TimeoutMs  = 5000
)

# ── config.ini 읽기 ─────────────────────────────────────────────────────────
$scriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path (Split-Path $scriptDir) "config.ini"

$cfg = @{ ip = "192.168.0.60"; port = "23"; username = "administrator"; password = "admin123" }

if (Test-Path $configPath) {
    Get-Content $configPath | ForEach-Object {
        if ($_ -match '^\s*([^#;=]+?)\s*=\s*(.*?)\s*$') {
            $cfg[$matches[1].Trim()] = $matches[2].Trim()
        }
    }
}

$ip       = $cfg['ip']
$port     = [int]$cfg['port']
$username = $cfg['username']
$password = $cfg['password']

# ── 전송할 명령 결정 ─────────────────────────────────────────────────────────
if ($Command -eq "" -and $InputPort -gt 0 -and $OutputPort -gt 0) {
    $Command = "sw i{0:D2} o{1:D2}" -f $InputPort, $OutputPort
}

if (-not $Command) { exit 1 }

# ── Telnet(TCP) 연결 및 명령 전송 ────────────────────────────────────────────
try {
    $client = New-Object System.Net.Sockets.TcpClient
    $client.ReceiveTimeout = $TimeoutMs
    $client.SendTimeout    = $TimeoutMs
    $client.Connect($ip, $port)

    $stream = $client.GetStream()

    # 데이터 전송 함수
    function Send-Line([string]$text) {
        $bytes = [System.Text.Encoding]::ASCII.GetBytes($text + "`r`n")
        $stream.Write($bytes, 0, $bytes.Length)
    }

    # 수신 함수 - waitMs 동안 계속 폴링하여 네트워크 지연에도 안정적으로 수집
    function Read-All([int]$waitMs = 1500) {
        $deadline = (Get-Date).AddMilliseconds($waitMs)
        $all = [System.Collections.Generic.List[byte]]::new()
        $buf = New-Object byte[] 4096

        while ((Get-Date) -lt $deadline) {
            if ($stream.DataAvailable) {
                $n = $stream.Read($buf, 0, $buf.Length)
                for ($i = 0; $i -lt $n; $i++) { $all.Add($buf[$i]) }
            } else {
                Start-Sleep -Milliseconds 50
            }
        }

        # IAC 협상 3바이트 제거 + 출력 가능 문자만 반환
        $sb = [System.Text.StringBuilder]::new()
        $i = 0
        while ($i -lt $all.Count) {
            if ($all[$i] -eq 0xFF -and ($i + 2) -lt $all.Count) {
                $i += 3; continue
            }
            $b = $all[$i]
            if ($b -ge 32 -or $b -eq 10 -or $b -eq 13) {
                [void]$sb.Append([char]$b)
            }
            $i++
        }
        return $sb.ToString()
    }

    # ── 로그인 처리 ────────────────────────────────────────────────────────
    $init = Read-All 2000   # 초기 IAC 협상 + 프롬프트 모두 수신

    if ($init -match "username|user name|login") {
        Send-Line $username
        $resp = Read-All 1000
        if ($resp -match "password|pass") {
            Send-Line $password
            Read-All 1500 | Out-Null   # "Password Successful" 대기
        }
    } elseif ($init -match "password|pass") {
        Send-Line $password
        Read-All 1500 | Out-Null
    }

    # ── 명령 전송 ──────────────────────────────────────────────────────────
    Send-Line $Command
    Read-All 1500 | Out-Null   # "Command OK" 수신 후 종료

    $client.Close()

} catch {
    # 창 없는 실행 환경 → 에러 무시 (로그가 필요하면 아래 주석 해제)
    # $_ | Out-File "$scriptDir\error.log" -Append
}
