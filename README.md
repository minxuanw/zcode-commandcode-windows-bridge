# ZCode 接入 Command Code（Windows 版）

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
