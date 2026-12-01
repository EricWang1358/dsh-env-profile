# FAswitch：固定出口档案

> **FAswitch 是第三方软件**，官网 <https://faswitch.futureapi.cc/>。它不属于这个仓库，也不属于基线机的维护者；这里只记录怎么用它、以及它的坑在哪。程序本身的问题走它自己的反馈入口。

## 它在整条链里的位置

Clash Verge 管的是"整台机器去哪个节点"。FAswitch 在自己的受管内核里再开一条**只属于某个档案**的本机端口（`127.0.0.1:179xx`），把指定客户端的流量钉在档案选的那个节点上。这样同一台机器可以有多份档案，各走各的国家，互不干扰。

## 命令行用法

先看这一版支持什么（版本之间参数会变）：

```powershell
& 'C:\Program Files\FAswitch\FAswitch.exe' --help
```

常用：

```powershell
# 建一个固定出口档案：只给档案名和节点名
& '...\FAswitch.exe' --new '台湾' --node 'R4-1|台湾-NF|家宽|原生'

# 建档时预选启用哪几家客户端（不写就是都不启用）
& '...\FAswitch.exe' --new '台湾' --node '<节点名>' --manage-apps codex,claude

# 查看现有档案
& '...\FAswitch.exe' --list
```

### 三条纪律

- **端口不要自己挑。** `--node` 这条路里 FA 会从 17900 起真探一个没人占的口，再写成受管内核里的一条监听（先备份、写完复读核对）。你只需要把档案名和节点名给对。
- **节点名必须真实存在。** 对不上它会列出可选的让你挑，**不要编一个名字顶替**，也不要拿别的节点凑。建档前的核对没过时，它一个字节都不写。
- **`--proxy` 只收非空 HTTP/HTTPS。** 想手动指定出口才用它；socks5 它不收。

### 回执怎么读

命令最后一行是 `FAswitch-receipt {...}` 的紧凑 JSON：

| 字段 | 含义 |
|---|---|
| `stage` | `prepared` 表示只做了准备，还没启动监听 |
| `prepared` | 磁盘上的准备态还在；不等于能用 |
| `ready` | 只有确认过监听、且是本档案的监听才为 true |
| `reason` | `none` / `name-taken` / `unknown-node` / `listener-failed` … |
| `next` | 下一步该干什么，`activate-profile` 就是"去界面点激活" |

`--new … --node …` 正常建完是退出码 0、`next=activate-profile`、`ready=false`。**`ready=false` 不是失败**，出口要等激活并切换之后才实测。

### GUI 程序的输出坑

FAswitch 是窗口程序，`$out = & FAswitch.exe …` 这种写法 PowerShell **不等它退出**，输出是空的、`$LASTEXITCODE` 还是上一条命令的。两种正确写法：

```powershell
& '...\FAswitch.exe' --list 2>&1 | Tee-Object -Variable lines
$LASTEXITCODE
```

```powershell
$p = Start-Process -FilePath '...\FAswitch.exe' -ArgumentList @('--list') -Wait -PassThru -NoNewWindow -RedirectStandardOutput out.txt
$p.ExitCode
```

注意 `Start-Process -ArgumentList` 不保留参数边界，带空格的参数要自己加引号，或者干脆用第一种写法。

## 档案里有什么

`Data\profiles\<档案名>\`：

- `accounts.json`：每个客户端下的账号列表，含 `browser_engine` / `browser_engine_source`、登录态摘要；
- `.runtime-v2.json`：档案 id 等运行信息；
- `account-data\`：该档案的账号数据。

`Data\settings.json` 里 `profileClientManagement[<档案id>]` 记录这份档案启用了哪几家（`enabled` / `managed` / `manage_cli`）以及 `activated`。

## 账号浏览器用哪个引擎

- **Windows 上新建、或从未打开过账号浏览器的 Codex 账号，默认用 Edge**（它的使用指南原话）。
- 用过 Chrome 的账号继续用原来的浏览器；也可以在账号卡的**地球图标**里手动切换，切换后可能要重新登录该浏览器。
- 记录写在 `accounts.json` 的 `browser_engine`（`chrome` / `edge` / 空）。`browser_engine_source` **只认程序自己写的值**，手改成 `manual` 之类会被拒："浏览器选择来源无法识别"。

也就是说：**想换引擎，走界面手动切换，比改文件可靠。**

## 它会关掉"不在档案里"的客户端

FA 开着、当前又是代理档案时，从开始菜单或客户端自己的界面启动的 Codex / Claude 不带档案环境，会被它结束掉并给出原因（"命令行里没有档案出口"）。这是保护，不是 bug。

正确用法：从 FA 的账号卡点「启动」；更新客户端去 FA 的「客户端」页，不要在客户端界面里点检查更新（那会拉起一个不带环境的新进程，然后被关）。

## 时区

档案激活后，FA 会让系统时区跟随档案所在地区（基线机上变成了 `Taipei Standard Time`），退出时恢复原值。不要手动改时区去"对齐"，那会和档案打架。
