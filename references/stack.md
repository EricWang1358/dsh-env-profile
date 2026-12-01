# 基线机：装了哪些、配成什么样

这是一份**事实清单**，不是建议。照着装之前先确认目标机器是不是 Windows，以及用户愿意接受同样的取舍。

## 系统

| 项 | 值 |
|---|---|
| 系统 | Windows 11 Home China（10.0.26100） |
| Shell | PowerShell 5.1（无管理员权限的会话） |
| 默认浏览器 | Chrome（`ChromeHTML`） |
| 时区 | 跟随当前档案，基线机上显示 `Taipei Standard Time` |

## 代理链

| 项 | 值 |
|---|---|
| 客户端 | Clash Verge Rev 2.5.10，`C:\Program Files\Clash Verge` |
| 系统服务 | `clash_verge_service`（自动，运行中），`C:\ProgramData\clash-verge-service\bin\clash-verge-service.exe` |
| 自启 | 计划任务 `Clash Verge Ready` |
| TUN | 开启，虚拟网卡名 `Meta`，默认路由下一跳 `198.18.0.2` |
| 端口 | mixed-port 7897、redir 7892、DNS 53（都由 `verge-mihomo` 持有） |
| 订阅 | 远程 profile `RHISEuhK4ewK`（YIY.ONE），每 1440 分钟自动更新 |

## DNS（收口后的样子）

以 Verge 数据目录里的 `dns_config.yaml` 为准：

| 键 | 值 |
|---|---|
| `respect-rules` | `true` |
| `nameserver` | `https://1.1.1.1/dns-query`、`https://1.0.0.1/dns-query` |
| `nameserver-policy` | `*.yiyonex.com` → 订阅自带四条；`geosite:geolocation-!cn` → Cloudflare；`geosite:cn,private` → doh.pub / 阿里 DoH / 223.5.5.5 |
| `proxy-server-nameserver` | doh.pub、`https://dns.alidns.com/dns-query`、`tls://223.5.5.5` |
| `direct-nameserver` | 223.5.5.5、119.29.29.29、doh.pub |
| `default-nameserver` | 纯 IP，不含 `system` |

## 档案层

| 项 | 值 |
|---|---|
| 工具 | FAswitch 3.2.104（**第三方**，官网 faswitch.futureapi.cc） |
| 安装 | `C:\Program Files\FAswitch` |
| 数据 | `C:\Users\Eric1\AppData\Local\FAswitch\Data` |
| 受管内核 | `Data\managed-proxies\bin\mihomo.exe`（Mihomo Meta v1.19.33） |
| 档案 | 「台湾」，节点 `R4-1\|台湾-NF\|家宽\|原生` |
| 出口 | `http://127.0.0.1:17900`（FA 自选，监听名 `fa-test-台湾`） |
| 账号 | Codex 1（启用、接管 CLI）、Claude 1 |
| 账号浏览器 | `chrome`（`accounts.json` 的 `browser_engine`） |

## 客户端

| 项 | 值 |
|---|---|
| Codex | `%LOCALAPPDATA%\OpenAI\Codex\bin\<hash>\codex.exe`，app-server 常驻 |
| Claude | MSIX：`C:\Program Files\WindowsApps\Claude_*\app\Claude.exe`，argv 带 `--proxy-server=http://127.0.0.1:17900` |
| Chrome | 158.0.8127.37，`C:\Program Files\Google\Chrome\Application\chrome.exe`，签名 Google LLC |
| Git | `user.name EricWang1358`，全局 `http.proxy` 曾指向已失效的 127.0.0.1:7890（见 troubleshooting） |

## 已经清掉的东西

| 项 | 处理 |
|---|---|
| Clash-Neo | 服务卸载 + 程序与数据目录删除 + 计划任务 `Clash-Neo` 删除 |
| Clash for Windows | 程序仍在，开机自启项（`HKCU\...\Run\com.lbyczf.clashwin`）已删除 |

## 出口现状

`1.162.141.45`，Taipei / TW，AS3462 HiNet。ECS 落在 `1.160.0.0/24`（也是 TW），与出口同国不同 /24——正常，是节点侧地址池。
