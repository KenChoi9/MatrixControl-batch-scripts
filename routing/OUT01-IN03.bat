@echo off
REM OUT01 <- IN03  (Output 01 에 Input 03 연결)
REM IP/Port 설정: batch-scripts\config.ini 참조
start "" powershell.exe -WindowStyle Hidden -NonInteractive -ExecutionPolicy Bypass -File "%~dp0..\core\telnet-switch.ps1" -OutputPort 1 -InputPort 3
