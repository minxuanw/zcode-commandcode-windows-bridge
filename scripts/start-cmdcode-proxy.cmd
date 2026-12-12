@echo off
rem cmdcode-proxy: ZCode -> https://api.commandcode.ai (localhost:8799)
rem Why a proxy: ZCode MCP tool names can exceed 64 chars; strict upstreams reject them with 400.
rem This proxy shortens long names to tl_<hash> outbound and restores them inbound (incl. SSE).
rem namemap.json is persistent state -- do not delete.
rem Run directly: scripts\start-cmdcode-proxy.cmd   (watchdog also uses this; log goes to logs\)
setlocal
cd /d "%~dp0\..\cmdcode-proxy"
if not exist "%~dp0\..\logs" mkdir "%~dp0\..\logs"
where python >nul 2>nul && (set "PY=python") || (set "PY=py")
echo Starting cmdcode-proxy on 127.0.0.1:8799 ... (Ctrl+C to stop)
%PY% -u proxy.py 8799 >> "%~dp0\..\logs\cmdcode-proxy.log" 2>&1
