---
name: env-profile
description: 把一台 Windows 机器配成"固定出口 + 干净 DNS + 客户端由档案托管"的同一套环境——照着一份真实机器的基线，装 Clash Verge 走 TUN、装 FAswitch 建固定出口档案、让 Codex 和 Claude 只能从档案里启动，并逐项验收。当用户说「照我这台机器配一遍」「把环境同步到新电脑」「发给 AI 让它帮我配同样的工具」「检查我这套代理/档案配得对不对」，或者提到 Clash Verge、FAswitch、Codex、Claude 的组合配置时使用。内含只读体检脚本、DNS 收口配方、FA 档案创建流程和今天踩过的坑。
---

# env-profile：照一台真机器配出同样的环境

这份技能描述的是一台具体的 Windows 机器（下面叫"基线机"）上真实跑着的组合：**Clash Verge Rev 走 TUN + FAswitch 建固定出口档案 + Codex / Claude 由档案托管**。目标不是复刻外观，是复刻那几条会出事的约束。

三条不可违反的规矩，先记住再动手：

1. **一台机器只能有一个 TUN 客户端。** 两个都开 TUN，会抢同一块虚拟网卡和默认路由，表现为时通时不通。
2. **DNS 的出口要和网页出口同一个国家。** 不然检测页会报 ECS 子网不一致，而且你的真实网段会被解析器转给权威服务器。
3. **Codex / Claude 必须从 FAswitch 的账号卡启动。** 从开始菜单或客户端自己的界面启动，会拉起一个不带档案代理的进程，FAswitch 会把它关掉——那是保护，不是故障。

## 0. 动手前先问清三件事

不要直接开始装。先问：

- **代理怎么来的？** 有没有现成订阅（机场），还是一个节点都不给。没有订阅就只能直连档案或本地代理，方案完全不同。
- **要不要 TUN？** TUN 要装 Clash Verge 的系统服务（管理员确认一次）。不要 TUN 就只能用系统代理，有些程序不走。
- **客户端要管哪几家？** Codex、Claude，还是都要。这决定 FAswitch 档案里勾哪几个。

## 1. 先体检，别先装

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/audit.ps1
```

它只读不写，列出：装了哪些代理客户端、服务与自启项、TUN 网卡与默认路由、监听端口、时区、出口 IP、FAswitch 档案与账号、账户浏览器引擎。对照 `references/stack.md` 的基线，缺什么一目了然。

**判读顺序**：先看"几个 TUN 客户端在跑"，再看"出口和退出在不在同一个国家"，最后才看细节。顺序颠倒会修错地方。

## 2. 代理层（Clash Verge Rev）

装官方发布版，装完在设置里打开 **TUN 模式**——第一次会弹管理员确认装系统服务 `clash_verge_service`，这一步只能人来点。

关键认知，动手前务必读完 `references/clash-verge.md`：

- **Verge 的 DNS 有两层。** 订阅自带的 DNS 会被 `dns_config.yaml` 覆盖，而这一层是否生效由 `verge.yaml` 里 `profile_dns_settings[<订阅uid>].enabled` 决定。只改订阅、或只改脚本层，都会出现"改了没生效"。
- **`nameserver` 必须用 IPv4 字面量 DoH。** 写成主机名会走 IPv6 出节点，解析器看到节点另一个国家的地址，ECS 又对不上。
- **`proxy-server-nameserver` 永远是国内可达的解析器。** 它是拿来解决代理节点域名本身的，换掉就整条隧道起不来。

配置改完要重启 Verge 才生效，重启带几秒断网，先跟用户说一声。

## 3. 档案层（FAswitch）

**FAswitch 是第三方工具，官网 https://faswitch.futureapi.cc/ ，不归这个仓库、也不归基线机的维护者。** 用之前先跑 `& '<安装路径>\FAswitch.exe' --help` 看这一版的用法，别照抄记忆里的参数。

建一个固定出口档案（以档案「台湾」为例）：

```powershell
& 'C:\Program Files\FAswitch\FAswitch.exe' --new '台湾' --node '<真实存在的节点名>'
```

- 端口不要自己挑，`--node` 这条路 FA 会自己从 17900 起真探一个空闲口，并写进受管内核。
- 节点名必须和它清单里的完全一致，对不上它会列出可选的让你挑，**不要自己编一个名字顶替**。
- 建完看回执：`FAswitch-receipt` 里 `stage=prepared`、`prepared=true`、`next=activate-profile` 就算建好了；`ready=false` 是正常的，出口要等激活、切换之后才实测。
- 接下来请用户回 FAswitch 点「激活档案」→ 勾客户端 → 「激活」，再到右上角选中该档案点「切换」。

GUI 程序的输出有个坑：`$out = & FAswitch.exe ...` 这种写法 PowerShell 不等它退出，输出是空的、退出码还是上一条命令的。要么接 `2>&1 | Tee-Object -Variable lines` 再读 `$LASTEXITCODE`，要么用 `Start-Process -Wait -RedirectStandardOutput`。

细节（浏览器引擎、客户端接管规则、时区跟随）见 `references/faswitch.md`。

## 4. 客户端层（Codex / Claude）

安装照官方来，装完**不要**从开始菜单启动它们来做验证——那样会被 FA 关掉。正确姿势是回到 FAswitch，在账号卡上点「启动」。

- Codex：`%LOCALAPPDATA%\OpenAI\Codex\bin\<hash>\codex.exe`，argv 里看不到代理，代理是环境变量注入的；判断它走没走档案，看它的 TCP 连接是不是指向 `127.0.0.1:<档案端口>`。
- Claude：MSIX 包装在 `C:\Program Files\WindowsApps\Claude_*\app\Claude.exe`，argv 里带 `--proxy-server=http://127.0.0.1:<档案端口>`，这个参数就是"在档案里"的凭证。

两块都验证过：`Get-NetTCPConnection -State Established` 里它们都指向档案端口，就算进去了。

## 5. 验收

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/verify.ps1
```

五件事全过才算完：

1. 出口国家 = 期望档案的国家；
2. `whoami.ds.akahelp.net` 的 ECS 落在同一个国家（不是你家宽带那个段）；
3. TUN 适配器在线，默认路由是它；
4. 档案端口在听，且只有一个代理客户端在跑 TUN；
5. 国内站 1 秒内、海外站能打开。

## 6. 出问题先看这份

`references/troubleshooting.md` 是按今天真实踩过的坑写的：DNS 改了没生效、ECS 漂到别的国家、两个 TUN 抢网卡、FA 把客户端关掉、浏览器用了 Edge、git 卡在死代理端口。九成的"怎么又不对了"能在里面找到对应条目。

## 7. 边界

- 不要替用户登录任何账号，也不要索取密码、验证码、API Key。
- 账号档案（官方登录态）和供应商档案（第三方中转 + API Key）是两种东西，不要混。
- 装软件、装服务、改系统时区这类需要管理员确认的动作，让用户点，不要绕过。
- 换客户端（比如从 A 代理换到 B 代理）时，旧客户端要完整卸载，而不是只关掉——它的服务、自启项、TUN 驱动都可能残留。今天的基线机就是从 Clash-Neo + Clash for Windows 迁过来的，卸载项清单见 `references/troubleshooting.md`。
