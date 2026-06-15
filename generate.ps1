<#
.SYNOPSIS
    ATEN Matrix Switcher BAT 파일 일괄 생성 스크립트

.DESCRIPTION
    config.ini 의 port_count 값을 기준으로
    routing\ : OUT×IN 조합 전체 BAT 생성
    preset\  : 전체 Output을 특정 Input으로 일괄 전환하는 BAT 생성

    BAT 파일은 PowerShell을 Hidden 모드로 호출하여
    명령창이 거의 보이지 않도록 처리합니다.
#>

# ── config.ini 읽기 ───────────────────────────────────────────────────────────
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path $scriptRoot "config.ini"

$portCount = 8  # 기본값

if (Test-Path $configPath) {
    Get-Content $configPath | ForEach-Object {
        if ($_ -match '^\s*port_count\s*=\s*(\d+)') {
            $portCount = [int]$matches[1]
        }
    }
}

$routingDir = Join-Path $scriptRoot "routing"
$presetDir  = Join-Path $scriptRoot "preset"

# 기존 파일 정리
Get-ChildItem $routingDir -Filter "*.bat" | Remove-Item -Force
Get-ChildItem $routingDir -Filter "*.vbs" | Remove-Item -Force
Get-ChildItem $presetDir  -Filter "*.bat" | Remove-Item -Force
Get-ChildItem $presetDir  -Filter "*.vbs" | Remove-Item -Force

# ── routing BAT 생성 함수 ─────────────────────────────────────────────────────
function New-RoutingBat([int]$inp, [int]$out) {
    $inStr  = $inp.ToString("D2")
    $outStr = $out.ToString("D2")
    # %~dp0 = 현재 BAT 파일이 있는 폴더 경로 (trailing backslash 포함)
    # start "" 로 CMD 창을 즉시 닫고 PowerShell을 별도 프로세스로 실행
    return @"
@echo off
REM OUT$outStr <- IN$inStr  (Output $outStr 에 Input $inStr 연결)
REM IP/Port 설정: batch-scripts\config.ini 참조
start "" powershell.exe -WindowStyle Hidden -NonInteractive -ExecutionPolicy Bypass -File "%~dp0..\core\telnet-switch.ps1" -OutputPort $out -InputPort $inp
"@
}

# ── preset BAT 생성 함수 ──────────────────────────────────────────────────────
function New-PresetBat([int]$inp) {
    $inStr = $inp.ToString("D2")

    $lines = @()
    $lines += "@echo off"
    $lines += "REM ALL-IN$inStr  (전체 Output 을 Input $inStr 로 일괄 전환 - 프리셋 로드)"
    $lines += "REM IP/Port 설정: batch-scripts\config.ini 참조"
    $lines += "REM 장치에 프로파일 $inStr 번으로 저장된 프리셋이 있어야 합니다."
    $lines += "start `"`" powershell.exe -WindowStyle Hidden -NonInteractive -ExecutionPolicy Bypass -File `"%~dp0..\core\telnet-switch.ps1`" -Command `"profile f $inStr load`""
    return $lines -join "`r`n"
}

# ── routing\ BAT 생성 ─────────────────────────────────────────────────────────
$count = 0
for ($out = 1; $out -le $portCount; $out++) {
    for ($inp = 1; $inp -le $portCount; $inp++) {
        $outStr  = $out.ToString("D2")
        $inStr   = $inp.ToString("D2")
        $batPath = Join-Path $routingDir "OUT$outStr-IN$inStr.bat"
        New-RoutingBat $inp $out | Set-Content -Path $batPath -Encoding Default
        $count++
    }
}

Write-Host "✅ routing\ : $count 개 BAT 생성 완료" -ForegroundColor Green

# ── preset\ BAT 생성 ──────────────────────────────────────────────────────────
$presetCount = 0
for ($inp = 1; $inp -le $portCount; $inp++) {
    $inStr   = $inp.ToString("D2")
    $batPath = Join-Path $presetDir "ALL-IN$inStr.bat"
    New-PresetBat $inp | Set-Content -Path $batPath -Encoding Default
    $presetCount++
}

Write-Host "✅ preset\  : $presetCount 개 BAT 생성 완료" -ForegroundColor Green
Write-Host ""
Write-Host "총 $(($count + $presetCount)) 개 BAT 파일이 생성되었습니다." -ForegroundColor Cyan
Write-Host "config.ini 에서 IP/Port 를 확인한 후 BAT 파일을 더블클릭하여 실행하세요." -ForegroundColor Yellow
