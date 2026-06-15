@echo off
REM ALL-IN03  (전체 Output 을 Input 03 로 일괄 전환 - 프리셋 로드)
REM IP/Port 설정: batch-scripts\config.ini 참조
REM 장치에 프로파일 03 번으로 저장된 프리셋이 있어야 합니다.
start "" powershell.exe -WindowStyle Hidden -NonInteractive -ExecutionPolicy Bypass -File "%~dp0..\core\telnet-switch.ps1" -Command "profile f 03 load"
