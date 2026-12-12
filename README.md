# ZCode 接入 Command Code（Windows 版）

[English](#english)

把 ZCode 桌面端（Windows）通过本地代理接入 [Command Code](https://api.commandcode.ai)：

```
ZCode ──► 127.0.0.1:8799 (cmdcode-proxy, Python) ──► https://api.commandcode.ai
```

> 与 ChatGPT/Codex 桥接是**两个独立项目**：本仓库只负责 Command Code 渠道（8799），Codex 渠道在 `zcode-codex-windows-bridge`。本仓库只含代码与脱敏模板，**不含任何真实 API Key**。

## 为什么需要本地代理

ZCode 的 MCP 工具名形如 `mcp__plugin_<插件>_<服务>__<工具>`，部分超过 OpenAI 规范的 64 字符上限。宽容上游能容忍，严格上游（如 Meta Muse Ember）会对整个请求返回 400。代理的动作：请求里把超长工具名替换为 `tl_<md5前10>` 短名转发，响应（含 SSE 流）里把短名还原为原名，映射持久化在 `cmdcode-proxy/namemap.json`。

## 目录结构

```
cmdcode-proxy/
  proxy.py            转发 + 超长工具名缩短/还原（含 SSE），监听 127.0.0.1:8799
  namemap.json        长名 -> tl_<hash> 持久映射（运行时状态，已被 .gitignore 排除；缺文件会自动重建）
scripts/
  start-cmdcode-proxy.cmd   启动代理（带日志重定向到 logs\）
  proxy-launch.vbs          隐藏启动代理（无窗口，守护用）
  watchdog.ps1              每 5 秒巡检 8799，挂了自动复活（互斥锁单例）
  watchdog-launch.vbs       隐藏启动看门狗
zcode-config/providers.redacted.json  脱敏后的供应商 + 模型规则模板（apiKey 已替换）
```

## 前置条件

1. 注册并登录 [Command Code](https://api.commandcode.ai)，拿到 API Key
2. Python 3.9+（代理零依赖）
3. ZCode 桌面端（Windows 版）

## 一、启动代理

手动：

```
scripts\start-cmdcode-proxy.cmd
```

等价于 `python cmdcode-proxy\proxy.py 8799`（自动探测 `python` / `py`）。

常驻推荐（开机自启 + 挂了自动复活）：在 `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\` 放一个快捷方式，目标指向 `scripts\watchdog-launch.vbs`。看门狗通过 explorer 委托以隐藏窗口拉起代理，无任务栏图标、无可误关的窗口。

## 二、在 ZCode 里配置供应商

| 字段 | 值 |
|---|---|
| 名称 | `Command Code` |
| 类型 | API Key |
| 接口 | `openai-chat-completions` |
| Base URL | `http://127.0.0.1:8799/provider/v1` |
| API Key | 你的 Command Code 密钥 |

模型与参数照 `zcode-config/providers.redacted.json` 的 `manualProviderModelRules` 填（`meta/muse-ember-1.1:free`、`stealth/crux-alpha:free`、`subquadratic/subq-savant-1.4:free`）。

## 三、验证

代理启动后发一条短消息试模型；或直接请求 `http://127.0.0.1:8799/provider/v1/models` 看是否返回 200。日志：`logs\cmdcode-proxy.log`。

## 安全提醒

- `credentials.local.json` / `namemap.json` 已被 `.gitignore` 排除，**不要提交到 git、不要外传**；密钥可在 Command Code 平台轮换。
- `ConnectionResetError` 堆栈出现在日志里是客户端取消请求时的正常噪音，不是故障。

---

## English

# Connect ZCode to Command Code (Windows)

Connect the ZCode desktop app (Windows) to [Command Code](https://api.commandcode.ai) through a local proxy:

```
ZCode ──► 127.0.0.1:8799 (cmdcode-proxy, Python) ──► https://api.commandcode.ai
```

> The ChatGPT/Codex bridge is a **separate project**: this repository only handles the Command Code channel (port 8799); the Codex channel lives in `zcode-codex-windows-bridge`. This repository contains code and redacted templates only, **no real API keys**.

## Why a local proxy?

ZCode's MCP tool names look like `mcp__plugin_<plugin>_<service>__<tool>`, and some exceed OpenAI's 64-character limit. Tolerant upstreams accept them, but strict ones (e.g. Meta Muse Ember) reject the whole request with a 400. The proxy replaces over-long tool names with a short `tl_<md5-10>` name on the way out and restores the original names on the way back (including SSE streams). The mapping is persisted in `cmdcode-proxy/namemap.json`.

## Repository layout

```
cmdcode-proxy/
  proxy.py            forwarding + long-name shortening/restoring (incl. SSE); listens on 127.0.0.1:8799
  namemap.json        long-name -> tl_<hash> persistent mapping (runtime state, gitignored; recreated automatically if missing)
scripts/
  start-cmdcode-proxy.cmd   start the proxy (logs to logs\)
  proxy-launch.vbs          launch the proxy hidden (no window; used by the watchdog)
  watchdog.ps1              patrols port 8799 every 5s and revives it if down (mutex singleton)
  watchdog-launch.vbs       launch the watchdog hidden
zcode-config/providers.redacted.json  redacted provider + model-rules template (apiKey replaced)
```

## Prerequisites

1. Register and sign in to [Command Code](https://api.commandcode.ai) and obtain an API key
2. Python 3.9+ (the proxy has zero dependencies)
3. ZCode desktop app (Windows edition)

## 1. Start the proxy

Manually:

```
scripts\start-cmdcode-proxy.cmd
```

Equivalent to `python cmdcode-proxy\proxy.py 8799` (auto-detects `python` / `py`).

Recommended for always-on use (autostart at logon + auto-revival): put a shortcut in `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\` pointing at `scripts\watchdog-launch.vbs`. The watchdog launches the proxy hidden via explorer delegation — no taskbar icon, no window that can be accidentally closed.

## 2. Configure the provider in ZCode

| Field | Value |
|---|---|
| Name | `Command Code` |
| Type | API Key |
| Interface | `openai-chat-completions` |
| Base URL | `http://127.0.0.1:8799/provider/v1` |
| API Key | your Command Code key |

Copy the models and parameters from `manualProviderModelRules` in `zcode-config/providers.redacted.json` (`meta/muse-ember-1.1:free`, `stealth/crux-alpha:free`, `subquadratic/subq-savant-1.4:free`).

## 3. Verify

Send a short message to test a model, or request `http://127.0.0.1:8799/provider/v1/models` and check for HTTP 200. Logs: `logs\cmdcode-proxy.log`.

## Security notes

- `credentials.local.json` / `namemap.json` are excluded via `.gitignore` — **never commit them or share them**; keys can be rotated on the Command Code platform.
- `ConnectionResetError` tracebacks in the log are normal noise when a client cancels a request, not a failure.
