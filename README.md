# Hark 远程操作 Windows（Windows-MCP + Cloudflare Quick Tunnel）

让手机上的 Hark 通过 MCP 远程操作一台 Windows 电脑：截图、桌面点击输入、PowerShell、文件操作，并可经 PowerShell 调用本机 Codex。

> ⚠️ 这是**高权限**远程入口：PowerShell 与 FileSystem 可读写删除文件、执行任意命令。按需连接，用完立即断开。

## 架构

```
Hark (手机/云端)
   │  HTTPS + Authorization: Bearer <token>
   ▼
Cloudflare Quick Tunnel  https://<random>.trycloudflare.com/mcp
   │
   ▼
本机 Windows-MCP  127.0.0.1:8000  (Streamable HTTP, 15 个工具)
   │
   ▼
桌面 / PowerShell / 文件系统 / codex exec
```

- MCP 只绑定 `127.0.0.1`，不直接暴露在局域网；公网入口只有临时隧道。
- 认证：Windows-MCP `--auth-key`（Bearer token）。token 在本机生成，用 Windows **当前用户 DPAPI** 加密保存为 `token.dpapi`，不写日志、不发普通聊天。
- 所有脚本用 `$PSScriptRoot` 定位文件，放在任意目录（下文称 `<TOOL_DIR>`）都可用。

## 文件

| 文件 | 作用 |
|---|---|
| `tool/init-token.cmd` / `.ps1` | 首次使用：本机生成 token，DPAPI 加密存为 `token.dpapi`（已存在则不覆盖） |
| `tool/connect.cmd` / `connect.ps1` | 一键连接：启动 MCP + 隧道，认证自检通过后复制 MCP 地址 |
| `tool/disconnect.cmd` / `stop.ps1` | 一键断开：只结束本工具启动且身份匹配的进程 |
| `tool/copy-token.cmd` / `.ps1` | 把 token 复制到剪贴板，只粘贴到 Hark 安全表单 |
| `tool/session-common.ps1` | 进程身份记录、启动/停止、健康检查 |
| `tool/start-server.ps1` | 启动 Windows-MCP（由 connect 隐藏启动） |
| `tool/start-tunnel.ps1` | 启动 Cloudflare Quick Tunnel（由 connect 隐藏启动） |

## 依赖安装（一次性）

把 `tool/` 复制到本机任意目录 `<TOOL_DIR>`，然后在该目录内放入：

1. **uv**：下载 Windows 版 uv（https://github.com/astral-sh/uv/releases ，`uv-x86_64-pc-windows-msvc.zip`），解压到 `<TOOL_DIR>\uv\`，确保存在 `<TOOL_DIR>\uv\uvx.exe`。
   - Python 3.13 和 windows-mcp 包会在首次连接时由 uvx 自动下载到 `<TOOL_DIR>\python\` 与 `<TOOL_DIR>\cache\`。
2. **cloudflared**：下载 `cloudflared-windows-amd64.exe`（https://github.com/cloudflare/cloudflared/releases ），重命名为 `<TOOL_DIR>\cloudflared.exe`。
   - 不需要 Cloudflare 账号，Quick Tunnel 免登录。
3. 双击 `init-token.cmd` 生成 token。

以上二进制、缓存、token 都在 `.gitignore` 中，不会提交。

## 使用流程

### 1. 连接

双击 `connect.cmd`：

- 已有健康会话 → 直接复用并复制地址，不重复启动；
- 只剩半个会话（只有服务或只有隧道）→ 提示先断开；
- 8000 端口被其他程序占用 → 报错退出，**不结束任何其他进程**；
- 启动 MCP → 本地 initialize 认证自检 → 启动隧道 → 从隧道日志取 `https://<random>.trycloudflare.com` → 公网 initialize 自检 → 复制 `https://<random>.trycloudflare.com/mcp`；
- 任一步失败 → 显示明确原因，并清理**本次**启动的进程。

### 2. 在 Hark 配置认证

把复制到的地址发给 Hark，请它注册 MCP：

- 地址：`https://<random>.trycloudflare.com/mcp`（**不要加尾部斜杠**，`/mcp/` 会被重定向到 `127.0.0.1`）
- 传输：Streamable HTTP
- 认证：`Authorization: Bearer <token>`
- token：双击 `copy-token.cmd`，**只**粘贴到 Hark 的安全凭据表单；只填 token 本身，不带 `Bearer`、引号、空格或尖括号。

每次重新连接隧道域名都会变，需要把新地址告诉 Hark；token 可复用。

### 3. 断开

双击 `disconnect.cmd`。脚本通过 PID + 进程创建时间 + 启动脚本路径核对身份后，才结束对应进程树；PID 被别的程序复用时只清除记录、不动该进程。不影响其他 Codex 或 MCP 服务。重复断开不报错。

## 开放的权限（15 个工具）

`App, DisplayInventory, PowerShell, FileSystem, Snapshot, Screenshot, Click, Type, Scroll, Move, Shortcut, Wait, WaitFor, MultiSelect, MultiEdit`

- FileSystem 含读、写、复制、移动、删除。
- 未单独开放 Registry 工具，但 PowerShell 本身权限广，**工具白名单不等于文件或系统权限隔离**。
- 如需收紧，修改 `start-server.ps1` 中的 `$tools`（例如只留 `Screenshot`）。

## 关闭与安全须知

- 不配置开机自启、不安装系统服务；只在双击 connect 后运行。
- 断开后旧地址立刻失效，但**不会撤回**已发给 Hark 的数据，也不保证终止脱离服务另行启动的后台任务。
- 电脑需开机、联网、不休眠；远程桌面操作时避免本人同时操作鼠标键盘。
- `token.dpapi` 只能被同一 Windows 用户解密，换用户或换电脑需重新 `init-token`。
- 不要上传：`token.dpapi`、任何 token、日志、`address.txt`、`*.pid`、`*.session.json`、截图、二进制、Python/uv 缓存。

## 测试结果（2026-11）

| 项目 | 状态 |
|---|---|
| 公网无凭据请求返回 401；正确 Bearer initialize 返回 200 | ✅ 已验证 |
| Screenshot 返回真实 PNG（Hark 端展示成功） | ✅ 已验证 |
| 15 个工具 tools/list（公网） | ✅ 已验证 |
| 桌面操作：启动记事本并输入文字后截图 | ✅ 已验证 |
| 直接 PowerShell / FileSystem（列目录、读文件） | ✅ 已验证 |
| `codex exec` 纯文字回复（`CODEX_EXEC_OK`，退出码 0） | ✅ 已验证 |
| Codex 自己执行命令（如 Get-ChildItem） | ❌ 未解决，见已知问题 |
| 本仓库整理后的脚本 | 仅做了 PowerShell 语法解析检查，未在本机实跑 |

## 已知问题

1. **Codex 内置 shell 无法启动**：经 MCP 的 PowerShell 调用桌面版附带的 `codex exec`，当任务需要 Codex 自己执行命令时报错
   `Failed to create unified exec process: registered Core launch requires an installed app`；
   Codex 转用 MCP 工具时又因 `approval: never` 被拒。纯文字任务正常。目前未修复，独立 Codex CLI 方案**未安装、未测试**。
2. **`mcpcall` 类客户端丢图**：部分 MCP 客户端只输出文本内容，Screenshot 的 `image/png` 需直接走 MCP 协议读取。
3. **App 按名称启动**：中文开始菜单下 `App launch name=notepad` 找不到，改用 `launch_executable` + 完整 exe 路径。
4. **Windows-MCP 窗口列表**：Screenshot 文本里偶尔报告 “No windows found”，但图片中窗口正常。
5. 曾观察到某个 Codex skill 的 `agents/openai.yaml` 有 UTF-8 读取警告，与本工具无关，未处理。

## 未来计划（本次未配置）

- 固定域名：Cloudflare Named Tunnel + 自有域名，避免每次换地址。需要域名和 Cloudflare 账号，本次不配置。
- 解决 Codex 内部命令执行的启动环境问题。

## 参考

- Windows-MCP：https://github.com/CursorTouch/Windows-MCP
- Cloudflare Quick Tunnel：https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/
