@echo off
rem cmdcode-proxy: ZCode -> https://api.commandcode.ai (localhost:8799)
rem cmdcode-proxy：ZCode -> https://api.commandcode.ai（监听本机 8799）
rem Why a proxy: ZCode MCP tool names can exceed 64 chars; strict upstreams reject them with 400.
rem 为什么需要代理：ZCode 的 MCP 工具名可能超过 64 字符，严格上游会以 400 拒绝整个请求。
rem This proxy shortens long names to tl_<hash> outbound and restores them inbound (incl. SSE).
rem 本代理对外把长工具名缩短为 tl_<hash>，对内还原（含 SSE 流式响应）。
rem namemap.json is persistent state -- do not delete.
rem namemap.json 是持久化映射状态 -- 不要删除。
rem Run directly: scripts\start-cmdcode-proxy.cmd   (watchdog also uses this; log goes to logs\)
rem 可以直接运行本脚本启动；看门狗也是走这个入口，日志写入 logs\ 目录。
setlocal
cd /d "%~dp0\..\cmdcode-proxy"
if not exist "%~dp0\..\logs" mkdir "%~dp0\..\logs"
where python >nul 2>nul && (set "PY=python") || (set "PY=py")
echo Starting cmdcode-proxy on 127.0.0.1:8799 ... (Ctrl+C to stop)
%PY% -u proxy.py 8799 >> "%~dp0\..\logs\cmdcode-proxy.log" 2>&1
