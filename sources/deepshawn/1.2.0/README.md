# 亚洲战场 1.2.0 源文件

[入门与卡牌图鉴](../../../docs/ASIA.md) · [实测对战数据](../../../docs/ASIA_BALANCE.md) · [发布元数据](../../../mods/deepshawn/mod.json)

## 组合方式

构建器读取已发布的 [1.1.0](../../../mods/deepshawn/1.1.0.kpack)，保留现有的 ID、图集、中文本地化和预组。只在构建期间需要该文件。玩家单独安装 1.2.0 就能离线游玩。

| 文件 | 用途 |
|---|---|
| [tuning.json](tuning.json) | 三张日本单位的行动费或防御，以及中国指令 `china.volunteer` 的 5K 费用。其他字段原样保留。 |
| [cards](cards) | 每个 JSON 文件对应一张图集。`rule` 为客户端 CardDef，`name` 和 `text` 写入中文本地化。`history` 与 `ref` 供图鉴使用。 |
| [keywords.json](keywords.json) | 共享脚本词条。客户端在绘制时自动加入词条名，卡面正文无需再写一遍。 |
| [factions.json](factions.json) 与 [insignia](insignia) | 4 个主阵营和 10 个纯盟国的名称、主题色与徽记。徽记按阵营 ID 查找。 |
| [presets.json](presets.json) | 每套 39 张。`title` 写入本地化，`guide` 留在仓库。客户端按主阵营补入总部。 |
| [references.json](references.json) | 104 条参考资料，仅收录标题和链接。战史与条目供背景核对，不复制原文或网站图片。 |

## 素材与发布

原合包由 DeepShawn 创作。亚洲战场由 chorusfruit-233 维护，沿用 [AGPL-3.0-only](../../../LICENSE)。本版新增插画由 OpenAI 图像生成工具按战场、单位与装备题材生成。14 枚新阵营图标为本扩展单独绘制，以 192×192 透明 PNG 随包提供。截图来自 LSCards 1.18.5 的卡牌组件。

[17 张图集](art)分别按从左至右、从上至下的顺序排列 16 幅插图。`art` 用页名与 0 至 15 的位置关联，例 `rush/0` 为 `ap-rush.webp` 左上角。原始图集按 1448×1086 编为 WebP，质量 68、method 6，共 5,190,070 字节。历史插画不再转码。图鉴、史料链接、测试数据和截图不打入游戏包。

## 复现与检查

从仓库根目录运行，先按[仓库说明](../../../README.md)准备 `.validator`。重建对照使用客户端发布版 1.18.0。下面的检查不会写入历史包。

```sh
dart --packages=.validator/.dart_tool/package_config.json tools/build_asia.dart
dart --packages=.validator/.dart_tool/package_config.json tools/check_asia.dart
python3 -m unittest discover -s tests -v
```

如需导出到新路径，传入尚不存在的目标文件。发布文件以内容哈希校验，修订已发布的规则请另开版本。下列最后两条命令分别生成图鉴和战报。

```sh
dart --packages=.validator/.dart_tool/package_config.json tools/build_asia.dart ./asia-check.kpack
cmp ./asia-check.kpack mods/deepshawn/1.2.0.kpack
python3 tools/asia_guide.py
python3 -m tools.asia_results
```

### 文件标识

- 1.2.0 文件大小为 11,473,270 字节。
- 文件 SHA-256 为 `773923097d732e3af92c3b6a21efa0ee16f118430c2c10da87910c9c03c1f4bb`。
- 模组 `rulesHash` 为 `f681719b0adb2f2c27ca827903f3e0ecef8d50d09851e38e832b7524d2481619`。
- 1.18.5 基础包与本模组组合后的 `networkRulesHash` 为 `9db6fa7ef4916c7f4b2ab88492e0abf467f4c03a82702f4bfc47782d362c0dd8`。客户端按本地组合结果握手。更换基础包可能改变该值。
