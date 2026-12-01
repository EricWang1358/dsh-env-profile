# dsh-env-profile

一份**可执行的机器档案**：把这台 Windows 机器上真实跑着的代理与客户端组合，写成 AI 能照着做的配置流程。

把仓库地址丢给一个 agent，再说一句"照这个把我的新电脑配成一样"，它就能按 `SKILL.md` 的顺序体检、安装、配置、验收。

## 这套环境是什么

**Clash Verge Rev（TUN）→ FAswitch（固定出口档案）→ Codex / Claude（由档案托管）**

一句话说清三者的分工：Clash Verge 负责把整台机器的流量接到机场节点；FAswitch 在自己的受管内核里再开一条**只属于某个档案**的出口，让指定的客户端走固定的国家和地区；Codex 和 Claude 从 FAswitch 的账号卡启动，跑在档案里，DNS 和国家跟着走。

核心不是"装了什么"，是三条约束：

1. 一台机器只允许一个 TUN 客户端；
2. DNS 的出口国家要和网页出口一致；
3. 客户端只能从档案启动，否则会被 FA 关掉。

## 装法

```bash
git clone https://github.com/EricWang1358/dsh-env-profile.git ~/.agents/skills/env-profile
```

Windows 上是 `C:\Users\<you>\.agents\skills\env-profile`。DSH 的技能目录热发现，放进去就生效。

## 它怎么工作

- `scripts/audit.ps1` 只读体检，告诉你这台机器离基线差多少；
- `references/` 里是按组件拆开的配置细节和踩坑记录；
- 安装和改配置由 agent 按 `SKILL.md` 逐条执行，需要管理员确认的地方会停下来让用户点。

## 关于 FAswitch

**FAswitch 是第三方软件**，官网是 <https://faswitch.futureapi.cc/>，作者和运营方不是这个仓库的维护者，也和 DSH 无关。这里只记录"怎么用它"，不包含它的任何代码，也不对它的问题负责——遇到程序本身的 bug，走它自己的反馈入口。

同理，Clash Verge Rev、Codex、Claude 都是各自的第三方产品，这里只写配置方法。

## 相关

DNS 那一段单独拆开写成了 [dsh-web-ipcleaner](https://github.com/EricWang1358/dsh-web-ipcleaner)：ECS 是什么、为什么开了 TUN 还会漏、怎么验证。这份仓库只讲"整台机器怎么搭起来"。

## 安全

- 不碰用户的账号密码、验证码、API Key；
- 改 DNS、装服务、改系统时区都会先说明再动手；
- 卸载旧客户端前会列出"删什么、留什么"，得到明确同意才执行。

## License

MIT
