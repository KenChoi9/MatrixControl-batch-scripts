@echo off
REM OUT03 <- IN01  (Output 03 에 Input 01 연결)
REM IP/Port 설정: batch-scripts\config.ini 참조
start "" powershell.exe -WindowStyle Hidden -NonInteractive -ExecutionPolicy Bypass -File "%~dp0..\core\telnet-switch.ps1" -OutputPort 3 -InputPort 1
