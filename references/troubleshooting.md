# 踩过的坑

按症状查。

## DNS 改了没生效

| 可能 | 怎么确认 | 怎么办 |
|---|---|---|
| 改的是订阅文件 | 看生成出来的 `clash-verge.yaml` 里那几行 | 改 `dns_config.yaml` |
| Verge 的 DNS 设置没启用 | `verge.yaml` 的 `profile_dns_settings[<uid>].enabled` | 置 `true` |
| 只改了脚本层 | 脚本跑在 `dns_config.yaml` 之前，后者会覆盖 `nameserver` | 把 `nameserver` 写进 `dns_config.yaml` |
| 没重启 | 文件时间对不上 | 重启 Verge（断几秒网） |

## ECS 落在别的国家

出口在 TW，ECS 却在 HK 或 CN：

- CN：DNS 查询根本没走隧道 → `respect-rules` 要 `true`。
- HK：`nameserver` 写的是主机名，内核用 IPv6 拨号，解析器看到节点另一个国家的 v6 段 → 换成 IPv4 字面量 `https://1.1.1.1/dns-query`。

## 两个客户端抢 TUN

症状：网络时通时断、DNS 忽好忽坏、`Get-NetRoute` 的默认路由在两个网卡之间跳。

处置：只留一个。旧客户端要**完整卸载**——自带的 uninstaller 需要管理员，先卸服务，再删程序与数据目录，最后清计划任务。

```powershell
# 服务（需要管理员）
& 'C:\Program Files\<旧客户端>\resources\<service>-uninstall.exe'

# 开机自启（用户级，不需要管理员）
Unregister-ScheduledTask -TaskName '<任务名>' -Confirm:$false
Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name '<值名>'
```

注意：**SYSTEM 权限的残留进程杀不掉**，等重启自然消失，不用硬来。

## FA 把客户端关了

见 `clients.md`。这是保护。从账号卡启动，别从开始菜单。

## 账号浏览器用了 Edge

Windows 上新建的 Codex 账号默认 Edge。要 Chrome 就在账号卡的地球图标里手动切换；改 `accounts.json` 的 `browser_engine` 可以，但 `browser_engine_source` 不能自己编值——`manual` 会被拒（"浏览器选择来源无法识别"）。

## git 卡在 127.0.0.1:7890

症状：`git clone` 报 "Failed to connect to github.com:443 over proxy 127.0.0.1"。

原因：全局 `http.proxy` 指向了旧客户端的端口，换代理软件后那个口没人听。

```powershell
git config --global --get http.proxy      # 看当前值
```

两条路：改成现在的 mixed-port（如 7897），或者干脆删掉——开着 TUN 时 git 走默认路由就能通。

临时绕过（不改全局）：

```powershell
git -c http.proxy=http://127.0.0.1:7897 clone <url>
```

## FA 的命令看不到输出

GUI 子系统的程序，`$out = & FAswitch.exe ...` 不等它退出。用管道或 `Start-Process -Wait`，见 `faswitch.md`。

## 端口不是 7897

Verge 想用 7897，被占就顺延（见过 7900）。不要写死端口，以 `Get-NetTCPConnection` 为准。

## 时区自己变了

FA 档案激活后会让系统时区跟随档案，退出时恢复。这是设计，不要手动改回去。
