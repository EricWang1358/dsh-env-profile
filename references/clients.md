# Codex 与 Claude：只能从档案里启动

## 为什么要这么较真

FAswitch 的档案承诺是"这份档案里的客户端，出口和时区都固定"。它靠给启动的进程带上代理环境来实现。你在开始菜单、桌面快捷方式、或客户端自己的界面里启动，那个进程就没有这层环境，于是绕过档案直接走系统网络——FA 会把它关掉，这就是你看到的"已经关掉 Claude"。

## Codex

| 项 | 值 |
|---|---|
| 主程序 | `%LOCALAPPDATA%\OpenAI\Codex\bin\<hash>\codex.exe` |
| 常驻形态 | `codex.exe ... app-server`，另带若干 `*-computer-use-*`、`codex-windows-sandbox-service` 子进程 |
| 代理注入 | **环境变量**，argv 里看不到 |
| 怎么判断在档案里 | `Get-NetTCPConnection` 里它的已建立连接指向 `127.0.0.1:<档案端口>` |

因为 argv 里没有代理参数，**不能靠命令行判断 Codex 走没走档案**，要看连接。

## Claude

| 项 | 值 |
|---|---|
| 主程序 | `C:\Program Files\WindowsApps\Claude_*\app\Claude.exe`（MSIX） |
| 代理注入 | **启动参数** `--proxy-server=http://127.0.0.1:<档案端口>` 加 `--proxy-bypass-list=localhost;127.0.0.1;[::1];*.local` |
| 怎么判断在档案里 | argv 里有 `--proxy-server`，且指向档案端口 |

Claude 是 Electron 应用，只有主进程带这个参数，renderer / utility 子进程没有——判断只看主进程（不带 `--type=` 的那个）。

## 验证

```powershell
Get-CimInstance Win32_Process |
  Where-Object { $_.Name -in @('claude.exe','codex.exe') } |
  ForEach-Object { 'PID ' + $_.ProcessId + ' :: ' + $_.CommandLine }
```

再对照连接：

```powershell
Get-NetTCPConnection -State Established |
  Where-Object { $_.RemotePort -eq <档案端口> } |
  ForEach-Object { $_.OwningProcess }
```

## 添加账号

在 FA 的当前档案里，GPT / Claude 页点「添加账号」，按提示登录。**不要让 AI 代填密码或验证码**，也不要替用户创建账号。

## 账号档案 vs 供应商档案

- **账号档案**：官方登录态，只走官方接口。不要往它的 `config.toml` / `auth.json` 里写第三方中转地址、模型或 API Key。
- **供应商档案**：只用 API Key，连第三方中转站。不要混进官方登录态。

两者不要同名，也不要共用同一份浏览器数据。
