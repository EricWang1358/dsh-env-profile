# Clash Verge Rev：TUN + DNS 收口

## 装与开

1. 装官方发布版，启动后进「设置」打开 **TUN 模式**。第一次会要求管理员确认安装 `clash_verge_service`——这一步只能由用户点，不要试图绕过。
2. 确认服务状态：`Get-Service clash_verge_service` 应为 Running；`C:\ProgramData\clash-verge-service\bin\clash-verge-service.exe` 存在。
3. 导入订阅（机场给的订阅链接），设为当前 profile。
4. 打开 TUN 后看一眼：`Get-NetAdapter` 里出现名为 `Meta` 的网卡，`Get-NetRoute -DestinationPrefix 0.0.0.0/0` 的 InterfaceAlias 是它。

## DNS 的两层结构（最容易搞错的地方）

Verge 生成运行时配置的链路是：

```
订阅 profile（含 dns 段）
   → 每份订阅挂的 Merge / Script（profile enhancement）
   → Verge 自己的 DNS 设置（dns_config.yaml）
   → 最终写进 clash-verge.yaml
```

**`dns_config.yaml` 这一层是否生效**，由 `verge.yaml` 里的 `profile_dns_settings[<订阅 uid>].enabled` 决定。基线机上是 `true`，所以订阅自带的 `nameserver` 会被这一层覆盖，而 `nameserver-policy` 这类它没设置的键会保留订阅与脚本的写法——表现为"有些键改了生效、有些没反应"。

排查原则：**改完看 `clash-verge.yaml` 里最终的值**，不要只看源文件。

## 目标 DNS 配置

写进 `%APPDATA%\io.github.clash-verge-rev.clash-verge-rev\dns_config.yaml`，整段替换：

```yaml
dns:
  enable: true
  ipv6: true
  listen: :53
  enhanced-mode: fake-ip
  fake-ip-range: 198.18.0.1/16
  fake-ip-filter-mode: blacklist
  prefer-h3: false
  respect-rules: true
  use-hosts: false
  use-system-hosts: false
  fake-ip-filter:
  - '*.lan'
  - '*.local'
  - '*.arpa'
  - time.*.com
  - ntp.*.com
  - +.market.xiaomi.com
  - localhost.ptlogin2.qq.com
  - '*.msftncsi.com'
  - www.msftconnecttest.com
  default-nameserver:
  - 223.6.6.6
  - 119.29.29.29
  - 8.8.8.8
  nameserver:
  - https://1.1.1.1/dns-query
  - https://1.0.0.1/dns-query
  fallback: []
  nameserver-policy:
    '*.yiyonex.com':                       # 订阅自己的域名，照抄订阅里的四条
    - https://cdn1.nexolinkapi.com:25985/0x3f
    - https://cdn2.nexolinkapi.com/0x3f
    - https://cdnhost.nexolinkapi.com:25985/0x3f
    - https://118.128.63.250/0x3f
    'geosite:geolocation-!cn':
    - https://1.1.1.1/dns-query
    - https://1.0.0.1/dns-query
    'geosite:cn,private':
    - https://doh.pub/dns-query
    - https://dns.alidns.com/dns-query
    - 223.5.5.5
  proxy-server-nameserver:
  - https://doh.pub/dns-query
  - https://dns.alidns.com/dns-query
  - tls://223.5.5.5
  direct-nameserver:
  - 223.5.5.5
  - 119.29.29.29
  - https://doh.pub/dns-query
  direct-nameserver-follow-policy: false
  fallback-filter:
    geoip: true
    geoip-code: CN
    ipcidr:
    - 240.0.0.0/4
    - 0.0.0.0/32
hosts: {}
```

改完要重启 Verge（它是应用启动时生成配置），重启会断几秒网，先告诉用户。

## 每条为什么这么写

- **`respect-rules: true`**：DNS 查询跟着分流规则走，才可能从节点出去。默认 `false` 时内核直接用自己的物理网卡问解析器——解析器看到你的真实 IP，按 RFC 7871 把网段截成 /24 当 ECS 转给权威服务器，检测页就会报"ECS 与出口不一致"。
- **`nameserver` 用 IP 字面量 DoH**：写成 `dns.google` / `cloudflare-dns.com` 这类主机名，内核可能优先用 IPv6 拨号，解析器看到节点另一个国家的 v6 段，ECS 又漂走。`1.1.1.1` 的证书含 IP SAN，可以直接连。
- **`proxy-server-nameserver` 必须国内可达**：它专门用来解出代理节点自己的域名。换成境外解析器时，节点域名解不出来，隧道起不来——这是最常见的一步自杀。
- **`default-nameserver` 去掉 `system`**：系统 DNS 此时指向 TUN 适配器，留着会形成解析回环。
- **`nameserver-policy` 里的 `*.yiyonex.com`**：订阅把自家域名钉到机场自己的 DoH，抄漏了节点域名可能被污染。

## 端口与冲突

- mixed-port 默认想用 7897。如果 7897 被别的客户端占着，Verge 会顺延（基线上曾出现 7900），所以**不要假设端口是固定的**，以 `Get-NetTCPConnection` 为准。
- 换客户端时，旧客户端必须先完全退出；两个 TUN 同时开，表现为网络时断时续、DNS 忽好忽坏。

## 从别的客户端迁移过来

1. 旧客户端**完整卸载**（用它自带的 uninstaller，需要管理员），不要只关窗口——服务、计划任务、TUN 驱动会残留。
2. 检查自启：`HKCU/HKLM\Software\Microsoft\Windows\CurrentVersion\Run`、启动文件夹、`Get-ScheduledTask`。
3. 确认旧服务消失：`Get-Service | Where-Object { $_.Name -match 'clash|verge' }` 只剩 `clash_verge_service`。
4. 再开 Verge 的 TUN。
