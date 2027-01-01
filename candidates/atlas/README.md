# 六包油画版试用

DeepShawn · **17,120 张可组牌，121 套预组**。下表的安装包供扩容客户端本地导入。它们还没有签名，也不会随修订 8 在工坊上架。1.19.0 和 1.19.1 的单包容量都无法载入这些包。

| 模组 | 安装包 | 新增可组牌 | 可组牌总数 | 预组 | 实测卡面 |
|---|---|---:|---:|---:|---|
| SCP | [1.2.1](mods/scp/1.2.1.kpack) | 1,592 | 2,130 | 22 | [异常与机动特遣队](mods/scp/screenshots/cards.webp) |
| MC | [1.2.1](mods/mc/1.2.1.kpack) | 1,000 | 1,462 | 22 | [生物与红石](mods/mc/screenshots/cards.webp) |
| WWII | [1.3.1](mods/deepshawn/1.3.1.kpack) | 3,000 | 3,528 | 37 | [亚洲、欧洲与美洲战场](mods/deepshawn/screenshots/cards.webp) |
| WWI | [1.0.1](mods/wwi/1.0.1.kpack) | 2,500 | 2,500 | 10 | [一战](mods/wwi/screenshots/cards.webp) |
| WWIII | [1.0.1](mods/wwiii/1.0.1.kpack) | 4,000 | 4,000 | 16 | [架空现代战争](mods/wwiii/screenshots/cards.webp) |
| 三体 | [1.0.1](mods/three/1.0.1.kpack) | 3,500 | 3,500 | 14 | [刘慈欣科幻作品](mods/three/screenshots/cards.webp) |
| 合计 | [校验和](SHA256SUMS.txt) | **15,592** | **17,120** | **121** | |

![六个模组在客户端内的卡面](cards.webp)

新增数量以 SCP、MC 1.1.0 和亚洲战场 1.2.0 为基准。WWII 沿用中国与日本的 `deepshawn` 编号和原有卡组。另有 352 张衍生牌和 65 个总部。共 17,537 个卡面使用 1,008 幅油画风底图，同题材会共用底图，实际卡面按卡牌取景、调色。详见[构建和玩法](../../sources/atlas/README.md)及[资料来源和署名](../../sources/atlas/SOURCES.md)。

## 本地试用

在 GitHub 打开安装包后，点 **Download raw file** 下载。扩容客户端中依次进入「模组工坊 → 导入模组」，选取下载的文件，逐包导入并启用。相同编号的不同版本只能同时启用一个。六包和基础库合计 17,944 条记录、85 个阵营、126 套预组。搜索可以试试「万能钥匙」「SCP-005」「MTF Zeta-9」或「暮色松鼠」。

### 运行扩容客户端

[客户端补丁](../../sources/atlas/client.patch)用于本地测试，基于 [LSCards #22](https://github.com/wd-fz/LSCards/pull/22) 的提交 `1959178`。它支持单包 4,096 条卡牌和组合后 20,480 条卡牌，修复手机键盘展开时搜索框丢失焦点的问题，并支持旧名检索。元数据中的 1.20.0 是测试构建版本号。以下命令从 LSCards-Mods 仓库根目录运行，需安装 Flutter、Python 3 和 Git。

```sh
export CLIENT="$(mktemp -d)/LSCards"
git clone --no-checkout https://github.com/wd-fz/LSCards.git "$CLIENT"
git -C "$CLIENT" fetch origin refs/pull/22/head
git -C "$CLIENT" checkout --detach 1959178
git -C "$CLIENT" apply --check "$PWD/sources/atlas/client.patch"
git -C "$CLIENT" apply --index "$PWD/sources/atlas/client.patch"
(cd "$CLIENT" && flutter pub get --enforce-lockfile)
python3 sources/atlas/review.py --client "$CLIENT"
(cd "$CLIENT" && flutter run -d chrome)
```

校验程序把这六个包复制到临时目录，使用仓库的检查程序和扩容客户端生成独立的未签名草稿，核对数量、身份和 SHA-256。正式目录和本地的 `draft/collection` 均保持原样。重新生成卡包后，可以加 `--compare` 逐包对照重建结果。

## 正式上架前

- 修订 8 的正式目录仅更新 SCP 和 MC 至 1.1.0。仓库固定的 1.18.0 验证器无法解码候选包。上架前需发布支持新容量的客户端，并让官方验证器使用兼容版本。
- 发布工具会核对同一编号各历史版本的标题、作者和编号。SCP、MC 和 WWII 使用了新标题，上架前还需解决历史标题兼容，保留原安装文件和旧卡组。
