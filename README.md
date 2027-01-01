# LSCards 官方模组仓库

[浏览与下载](https://cards-mods.wd-fz.org/) · [签名目录](https://cards-mods.wd-fz.org/catalog.json) · [进入游戏](https://cards.wd-fz.org/) · [客户端源码](https://github.com/wd-fz/LSCards)

在 LSCards 1.18.0 及以上版本打开「模组工坊 → 官方仓库」。安装后可以断网使用，切换到另一个已安装版本可以回退。官方文件只读。需要改牌时先创建个人副本。登录账号和额外付费服务均不需要。

| 模组 | 作者 | 可组牌 | 内容 | 下载 |
|---|---|---:|---|---|
| 中国与日本 | DeepShawn | 528 | 亚洲战场 · 6 个主阵营、10 个纯盟国、25 套预组 | [版本与截图](https://cards-mods.wd-fz.org/#deepshawn) |
| SCP · 收容失效 | DeepShawn | 538 | 8 个总部、16 套预组、8 条新开发路线 | [1.1.0 卡包](mods/scp/1.1.0.kpack) · [新牌图鉴](docs/expansion/scp.md) |
| MC · 红石纪元 | DeepShawn | 462 | HOME 总部、15 套预组、12 条新开发路线 | [1.1.0 卡包](mods/mc/1.1.0.kpack) · [新牌图鉴](docs/expansion/mc.md) |

修订 8 将 SCP 和 MC 更新到 1.1.0。修订 4 下架的旧模组仍可从本机使用。

## 六包油画版试用

[安装包与客户端要求](candidates/atlas/README.md) · [实测卡面](candidates/atlas/cards.webp) · [手稿、来源和授权](sources/atlas/SOURCES.md)

SCP、MC、WWII、WWI、WWIII 和三体共 17,120 张可组牌。六包保存在独立的候选目录，供扩容客户端试用。1.19.0 和仓库当前使用的 1.18.0 验证器无法加载这些大包。修订 8 的正式目录仍只更新 SCP 和 MC 到 1.1.0。

## SCP 和 MC 1.1.0

[20 条开发路线、预组与实测数据](docs/EXPANSION.md) · [SCP 初版图鉴](docs/SCP.md) · [MC 初版图鉴](docs/MC.md)

两包共有 **1000 张可组牌**。保留原来的 296 张，新增 684 张常规牌与 20 张开发入口牌。52 张新产物在对局中手选获得，总部和各类衍生牌均单独计算。复制「双脉冲工厂」或「超精加工」预组即可尝试连续两次开发，每次选择的牌都以印刷费用加入手牌。

单包需要 LSCards 1.18.0 或更高版本。两包同开需要 1.19.0 或更高版本。实测 1.19.0 同开时含基础库共 1533 条定义，保留基础牌和 5 套基础预组。该版上限为 1536 条，无法同时叠加「亚洲战场」。即使停用 MC，基础库 407 条、亚洲战场 1.2.0 的 561 条和 SCP 1.1.0 的 622 条仍合计 1,590 条。使用 1.19.0 时请先停用亚洲战场或保留 SCP 1.0.0，已下载文件可继续保留。联机双方请启用相同的模组和版本。

[SCP 源文件](sources/scp/1.0.0) 和 [MC 源文件](sources/mc/1.0.0) 共保留 368 条手稿记录。每条记录都含原文、行号、实装卡面、规则及图集位置。两份图鉴逐牌列出了原文和实装效果，包含手稿存疑标记、特殊效果适配与素材署名。

[SCP 扩展源文件](sources/scp/1.1.0) 和 [MC 扩展源文件](sources/mc/1.1.0) 只存新增内容。准备好下文的 `.validator` 后，在仓库根目录执行以下命令。第一条逐字节比对两包的新旧版本，第二条测试出牌、手选研发、转化、反制、新词条、预组对战和动作回放。其中[专项用例](sources/check_effects.dart)覆盖「信仰」的原预组开局、同名单位结算、隐蔽保护和费用变化等场景。

```sh
dart --packages=.validator/.dart_tool/package_config.json sources/build_packs.dart
dart --packages=.validator/.dart_tool/package_config.json sources/check_play.dart
```

## 中国与日本 1.2.0 · 亚洲战场

[入门与卡牌图鉴](docs/ASIA.md) · [18 套新预组与打法](docs/asia/decks.md) · [对战数据](docs/ASIA_BALANCE.md) · [源文件](sources/deepshawn/1.2.0)

**日本快攻**可以从「疾行纵队」开始。39 张牌里有 30 张只需 1K 或 2K。对付抵抗铺场可用「分割战线」，五种指令分别提供单解、收回、移除抵抗和两种群解。**中国的「自愿参军」现为 5K**，仍抽 3 张，己方总部 +6 防御。

中日各 146 张可组牌，新增美国太平洋军、英印军、澳大利亚和苏联远东军。10 个纯盟国各有 8 张牌。每个新阵营都有预组可试。1.2.0 包含所有必需素材，下载约 10.94 MiB。更新合包无需重装游戏或下载新 APK。

[![亚洲战场客户端卡面](mods/deepshawn/screenshots/asia.webp)](docs/ASIA.md)

### 升级和回退

升级前在旧版点「分享卡组」，启用新版后再点「导入卡组」。7 套旧预组仍在，原有牌的 ID 不变。规则有变动的版本分开保存，旧对局请切回原版本继续。联机时双方请启用同一版本。

- **1.1.0 日本篇**保留在版本列表里。中日各 130 张可组牌。[日本篇图鉴](docs/JAPAN.md)和[旧版对战数据](docs/JAPAN_BALANCE.md)仍按当时的规则展示。
- **1.0.1 和 1.0.0** 共用原规则及进度。继续「第一簇火」「刀锋开路」「空中补给」三关追加训练时请启用其中一版。

历史发布材料保留在 [修订 3 的 Git 快照](https://github.com/wd-fz/LSCards-Mods/tree/31f2043f5ae855ad0d4a446e5bdf89c6372cc3843de72b661bc7d1612ceeb7b1)，不会打入新站点。请保留自己需要的旧副本。

### 验证合包

准备好下文的 `.validator` 后，运行 `dart --packages=.validator/.dart_tool/package_config.json tools/check_deepshawn.dart`。脚本逐字节重建 1.0.0、1.1.0 和 1.2.0，验证旧卡组码、新卡、反制和对局回放，不会覆盖已发布文件。1.0.1 是 1.0.0 的压缩版。请使用完整 Git 克隆，以便回归测试读取早期样本。

在隔离的本机网络中运行 `dart --packages=.validator/.dart_tool/package_config.json tools/asia_lan.dart` 可通过两个独立客户端验证 WebSocket 对战、重连和换卡组再战。图鉴和卡表由 `python3 tools/asia_guide.py` 从规则、史料和预组定义生成。复测方法见[亚洲战场对战数据](docs/ASIA_BALANCE.md)。

## 提交新模组或新版本

1. 在工坊测试并导出独立模组。在 `mods/<slug>/` 下放置 `X.Y.Z.kpack`、`mod.json` 和 `screenshots/`。slug 以小写字母开头，只用小写字母、数字及短横线。不要提交密钥、可执行文件或构建输出。
2. 参照 [mod.json](mods/deepshawn/mod.json) 填写包 ID、标题、作者、简介、分类、许可证、1 至 6 张静态 WebP 截图及版本说明。每张图不超过 1 MiB，最长边 2560。分类可用阵营、合集、玩法、卡牌、美术、其他。每个版本声明 `minClient`，须为正式三段版本。包上限 24 MiB，脚本引擎 2 最低 1.16.0。请确认素材授权并在 PR 说明来源。
3. 新版本加在数组最前面，保留已发布的版本、元数据及文件。每次发布将根目录 `revision` 增一。已发布的下载路径长期缓存，禁止覆盖。回退请切换历史版本，或把修正作为新版本提交。
4. 提交 PR，等待 `validate` 通过。维护者检查授权、截图、牌库、规则、联机和压缩前后差异，确认后合入 `main`。不提交 `catalog.sig` 或任何密钥。合并后 Actions 会签名、验签并发布。涉及构建脚本、工作流和签名程序的更改应单独审核。

使用 Python 3.11+、OpenSSL 3 和 Flutter 3.50.4。验证器固定使用已发布的 v1.18.0，复用客户端的 `KPack.decode`、`CardLinter`、`ModProfile` 与 `withMod`。本地检查无需密钥。

```sh
git clone --branch v1.18.0 --depth 1 https://github.com/wd-fz/LSCards.git .validator
(cd .validator && flutter pub get --enforce-lockfile)
python3 -m unittest discover -s tests -v
python3 tools/catalog.py --draft
```

已有这一版客户端检出时可以指定 `--client ../LSCards`。更新验证器前需检查所有旧包。要公开复核已发布的版本，请在与该次发布相同的提交上执行以下命令。验证器会独立重建目录，用固定公钥核对签名，并通过正式客户端校验所有文件。

```sh
curl -fsS https://cards-mods.wd-fz.org/catalog.json -o .validator/published.json
python3 tools/catalog.py --verify-catalog .validator/published.json
python3 tools/check_site.py dist
```

修改素材或重新打包时，验证器按模组 ID 与规则哈希对照新旧版本的组合联机哈希及历史训练可用性。签发后还会让客户端本身读取目录、验签并逐项核对下载文件。联机时双方仍使用本机实际组合的 `networkRulesHash`。普通投稿沿用固定版本的验证器即可。只有采用新引擎或格式时，才需要单独评估并更新验证器。

## 减少包体积

合包 1.0.1 沿用全部规则与图集分辨率，较 1.0.0 节省约 34% 的下载体积。可在发布前运行 `python3 tools/compact.py mods/deepshawn/1.0.1.kpack 1.0.2`。它只处理本机文件，检查新版本号，去重本体图集和音效，压缩 JSON，调用游戏验证器核对转换前后规则。新文件写在原文件旁，不覆盖旧版本。请把新版本登记到 `mod.json`，复用本体文件的最低版本填写 1.18.0 或更高。工具不会降低图片质量。对于自带插图的模组，可在导出前另外压缩一次 WebP，保持分辨率、格数及裁剪区域不变。首次收录的中日图集使用 WebP 质量 82、method 6，并保留较小者。

如果模组明确跟随客户端的默认音效，可在上述命令中追加 `--inherit-stock-sfx`。工具先核验所有既有引用，只对与本体逐字节相同的音效应用此选项。即使文件名相同，自定义音效也原样保留。工具通过客户端核对转换前后的组合规则、历史支持和合并后的全部音效。任一项不同就删除本次生成的文件。需要固定旧音效或继续在其他程序中单独编辑音频时，请保留原始文件。

## 目录与部署

`catalog.json` 的 `format` 为 1。签名覆盖去掉 `signature` 后的全部对象，递归按键排序，数组保序，UTF-8、紧凑 JSON、整数、无 BOM 或尾部换行。签名为标准 Base64 的 Ed25519 原始 64 字节。每项带有稳定 ID、分类、截图、版本数组、最低客户端、引擎、大小、SHA-256、包规则哈希和固定域名下载 URL。独立包的 `rulesHash` 只用于安装校验。联机仍由游戏比较实际组合后的 `networkRulesHash`。

### 自动签名与发布

[GitHub Actions](.github/workflows/catalog.yml) 使用只读仓库权限。签名随 `catalog.json` 发布，工作流无需向分支回写，普通模组更新不需要重发 APK。

| 任务 | 检查与权限 |
|---|---|
| `validate` | PR 仅执行这一项。验证 ZIP、元数据、版本历史、规则、资源、卡包与公钥。生成无签名草稿，无法使用生产签名密钥。 |
| `authorize` | 核对当前提交仍位于 `main` 顶端，且与 GitHub 中已经合入本仓库 `main` 的 PR 相符。直接推送或重跑旧提交不会签发。 |
| `sign` | 单独的 Linux 运行器使用 `production` 环境。只检出独立签名程序，按产物 ID 获取目录，检查 SHA-256、规范格式和体积。仅签名步骤收到加密 PEM 与密码。程序通过两个独立管道调用 OpenSSL，用固定公钥验签后只输出公开签名。 |
| `verify` | 在无签名密钥的新运行器从同一提交重建目录。通过 OpenSSL 与正式客户端双重验签，校验所有包和截图，生成只含静态文件的产物。 |
| `publish` | 校验产物、目录摘要及 `main` 的最新提交。仅部署步骤读取 Cloudflare 仓库 Secrets，发布后检查两个公网域名。 |

在 GitHub **Settings → Environments → production** 的部署规则中只允许 `main` 分支。两个签名 Secret 都要放在这个环境中。不要把它们放入仓库级 Secrets、Variables、PR、构建产物或日志。

| Environment Secret | 应填写的内容 |
|---|---|
| `MOD_SIGNING_KEY_PEM` | 已加密的 PKCS#8 PEM 全文，保留真实换行和首尾的 `ENCRYPTED PRIVATE KEY` 标记。无需再次编码。 |
| `MOD_SIGNING_KEY_PASSWORD` | 这份 PEM 的解锁密码，保留大小写与空格。 |

环境有权使用这两个值就能执行签名。应限制 `main` 的写入权限，保护工作流和签名程序的改动，建议开启分支保护并要求 CODEOWNERS 审核。如需人工确认每次发布，可再给 `production` 设置必要审核人。不要在未受信的代码中运行带私钥的命令。加密备份与密码仍应分开离线保管。信任根固定于 `review.pem`、签名程序及客户端，密钥轮换需要协调客户端升级。

缺少 Secret、密码不符、密钥不匹配或验签失败时，部署步骤不会运行。修正设置后可在 Actions → Review and publish official mods → Run workflow 选择当前已合并的 `main` 重试。重跑不能绕过合并检查。无法从旧提交直接覆盖生产目录，回退内容请通过新 PR 发布新版本。

离线应急签名仍可在可信检出中执行 `python3 tools/catalog.py --sign "$HOME/.config/lscards-mods/LSCards-Mods-backup.pem"`，文件需位于仓库外并设为 0600。OpenSSL 交互读取密码，成功后生成本地忽略的 `catalog.sig`。运行 `python3 tools/catalog.py` 可离线复核这份本地签名。历史修订 2 的签名单独保存在 `tests/fixtures/revision-2.sig` 用于回归测试，线上发布不采用该文件。

### Cloudflare Pages

部署作业使用仓库 Secrets `CLOUDFLARE_API_TOKEN` 和 `CLOUDFLARE_ACCOUNT_ID`，令牌仅需目标账户的 Cloudflare Pages 编辑权限。配置 Pages 直传项目 `lscards-mods`，生产分支 main，自定义域名 `cards-mods.wd-fz.org`。无需更改游戏发版、WebSocket Worker、数据库或域名之外的服务。

`_headers` 允许跨源只读访问。目录每次重验证，包按版本、截图按内容哈希缓存一年。上线检查分别比对 Pages 生产地址和自定义域名的目录、CORS、缓存、所有截图与下载文件。

修订 4 同时核验四个下架条目的十个版本。检查会区分新部署仍在供应文件和旧直链命中历史缓存。只有签名目录与该次修订的完整摘要相符时，部署任务才会尝试用现有令牌定向清理自定义域名上的这十个地址。没有清理权限也能使用 Pages 部署，无需扩大令牌权限。合包、其他站点、浏览器已存副本和本地存档都不在清理范围内。若项目不存在，流程会创建同名静态 Pages 项目并提交域名绑定。DNS 需要将 `cards-mods` 的 CNAME 指向 `lscards-mods.pages.dev`。已有 Worker 自定义域名需要先从旧项目解绑。失败时先检查 Pages 生产分支、自定义域名和令牌权限。不要绕过签名或在日志中打印凭据。

### 域名和服务分工

| 域名 | 入口 | 用途 |
|---|---|---|
| `cards-mods.wd-fz.org` | Cloudflare Pages 项目 `lscards-mods` | 网页、签名目录、截图和历史包 |
| `cards.wd-fz.org` | GitHub Pages | 游戏客户端和浏览器离线资源 |
| `lscards-api.wd-fz.org` | 原有 Cloudflare Worker 和 Durable Objects | 好友房间及 WSS 对局 |

在 Cloudflare DNS 中保留 `cards-mods` 指向 `lscards-mods.pages.dev` 的 CNAME，可开启代理（橙云）。CNAME 让自定义域名找到 Pages 项目，Pages 负责证书和静态响应。模组发布不调用房间服务，不消耗其请求或存储配额。网页安装模组后，浏览器内的 Service Worker 负责离线启动，不需要在 Cloudflare 新建同名 Worker。

### 复核上线结果

签名目录生成后，使用 `python3 tools/check_site.py dist` 可复查两个公网域名。脚本要求目录与本地验签产物完全相同，检查每份图片和历史包的字节数、SHA-256、跨域和缓存响应头。边缘节点同步时，旧目录、短暂的 404、限流或网络中断允许有限重试。重定向、校验值不符或错误的响应头会立即终止检查。

## 许可与来源

工具和首批模组代码沿用 [GNU AGPL v3](LICENSE)。卡牌作者信息来自每个原包。首批截图来自 LSCards 的公开文档和游戏实机运行。图像和音效的来源见[上游素材说明](https://github.com/wd-fz/LSCards#许可与素材)。独立字体、素材和第三方内容仍遵循各自授权。后续模组请逐个查看 `license` 及作者提供的许可说明。
