# Knownest Web Clipper 1.0.0

浏览器一键剪藏扩展（Chrome / Edge，MV3）：整页或划选文字一键投进本地 Knownest 收件箱；断网自动排队、恢复连接后自动补投；直连本机 127.0.0.1，零云账号。

Browser web-clipper extension (Chrome / Edge, MV3): clip the full page or just a selection into your local Knownest inbox; offline clips queue up and flush automatically on reconnect. Talks only to 127.0.0.1 — zero cloud accounts.

## 安装 / Install

**手动档 / Manual（个人电脑推荐 / recommended for personal computers）**
1. 下载并解压 `knownest-web-clipper-1.0.0.zip`
2. 打开 `chrome://extensions`（Edge 同址）→ 开启「开发人员模式」→「加载已解压的扩展程序」指向解压目录
3. 升级需手动重新加载

**一键档 / One-click（仅限域管理 / AD 加入机器 · domain-managed machines only）**
1. 下载 `install-clipper.ps1`
2. 右键 →「使用 PowerShell 运行」（或 `powershell -ExecutionPolicy Bypass -File install-clipper.ps1`）
3. UAC 弹窗点「是」（写 HKLM 机器级策略 + 收紧策略键 ACL）
4. 完全重启浏览器 → 自动安装并持续自动更新

> **个人电脑请注意 / personal computers**: Chrome/Edge 会把非受管设备上的强制安装策略标记 [BLOCKED] 拒绝执行（厂商安全设计：非域加入机器只允许商店扩展强装，Edge 官方文档明文）——个人电脑请走手动档。一键档在域管理机器上可用：浏览器出现「由贵单位管理」提示属预期，卸载运行 `uninstall-clipper.ps1`。

## 配对 / Pairing

打开扩展「详情 → 扩展程序选项」，粘贴桌面端 Knownest「设置 → 浏览器剪藏」设置卡中的 token，点「测试连接」见「配对成功」即完成。

Open the extension's Details → Extension options, paste the token from desktop Knownest (Settings → Browser Clipper), then Test — "paired" means done.

## 资产 / Assets

| 文件 | 用途 |
|---|---|
| `knownest-web-clipper-1.0.0.zip` | 手动安装包（带版本名） |
| `knownest-web-clipper-1.0.0.crx` | 策略安装包（带版本名） |
| `knownest-web-clipper.zip` / `.crx` | 同内容稳定名副本（官网/脚本永绿链接用） |
| `updates.xml` | 策略自动更新清单 |
| `install-clipper.ps1` / `uninstall-clipper.ps1` | 一键安装/卸载脚本 |

扩展 ID：`bbmhpdjeodgebananckocamcbodiddfh`（manifest 内嵌公钥锁定，升级不变）
Extension ID: `bbmhpdjeodgebananckocamcbodiddfh` (pinned via manifest public key)
