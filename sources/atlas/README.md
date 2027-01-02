# LSCards 六模组油画版

本目录按 DeepShawn 署名生成六个独立安装文件。它们使用本地扩容客户端，不参与正式目录的打包或签名。原有安装包内容保持原样。试用步骤见[候选包说明](../../candidates/atlas/README.md)，导出后的离线包用法见 [START.txt](START.txt)，资料和署名见 [SOURCES.md](SOURCES.md)。

| 模组 | 本地版本 | 新增可组牌 | 可组牌合计 | 新增预组 | 全部预组 |
|---|---|---:|---:|---:|---:|
| SCP | 1.2.1 | 1,592 | 2,130 | 6 | 22 |
| MC | 1.2.1 | 1,000 | 1,462 | 7 | 22 |
| WWII | 1.3.1 | 3,000 | 3,528 | 12 | 37 |
| WWI | 1.0.1 | 2,500 | 2,500 | 10 | 10 |
| WWIII | 1.0.1 | 4,000 | 4,000 | 16 | 16 |
| 三体 | 1.0.1 | 3,500 | 3,500 | 14 | 14 |
| 合计 | | 15,592 | 17,120 | 65 | 121 |

六包另含 352 张衍生牌和 65 张总部。加上客户端的基础包，一共 17,944 条卡牌记录、85 个阵营、126 套预组。各版本互相独立，切换到相同编号的其他版本时原始卡组和进度留在原存储空间，可用卡组分享码迁移。

## 内容和玩法

- SCP 增加 1,500 个编号项目和 92 支机动特遣队，覆盖基金会和中国分部。包括原版和衍生牌在内，1,528 个异常单位按 SCP-编号命名，145 支 MTF 使用队号和名称。原名放在搜索别名字段，保留原始卡牌 ID。原有指令、总部及普通人员仍使用各自的卡名。
- MC 的 250 种生物各有四种不同费用段、行为或战术分工的形态。主世界 200 张，下界 72 张，末地 60 张，暮色森林 180 张，荒野 300 张，冰火群岛 88 张，水产养殖 100 张。主世界的群居奖励相邻部署，末地的异界折返能收回主动出击后存活的单位，暮色单位击毁敌军会成长并补牌。
- WWII 沿用中国与日本的 deepshawn 编号及旧卡、南京和东京总部。新阵营包括美国、英国、苏联、德国、法国、意大利、波兰、加拿大、巴西和芬兰。中国守城编制结合共御与抵抗，淞沪守城营对阵日本时额外抽牌。
- WWI 有 10 个国家。WWIII 是虚构的现代战争设定，含 16 个国家。三体用 14 个作品主题组织阵营。三体包可从红岸监听站、二维跌落边界、真理祭坛等牌入手。
- 战争与科幻合计 52 个阵营，每阵营新增 160 张单位、60 张常规指令、28 张反制和 2 张可手选的开发指令。104 条新开发路线各自有两个专属结果，208 个产物不计入可组牌。每个阵营的预组含两条开发路线和一张专属单位。
- 大牌库按人工编制的主题、物种、阵营、部署效果与标签，用固定种子组合费用、触发条件和技能。通过规则校验、分费用段属性对照和自动对战做初筛，实际对战强度仍需玩家反馈。

## 插画

这次换画覆盖 17,120 张可组牌、352 张衍生牌和 65 张总部。卡牌 ID、名称、规则、数值、预组和客户端卡框保持原样。基础包独立于六个模组。

- 用图像生成工具创作了 28 张画稿，每张由 6 行 6 列的油画风场景组成，共 1,008 幅。相同题材会共享底图。每张牌按自身编号单独取景、调整光色并叠加环境效果。少数抽象效果、历史装备、相近物种和异常项目用意象近似表达。
- 一战、二战、现代战争的军服、车辆、飞机、阵地、指令和总部按时期和战区匹配。科幻包按作品和岗位选图。MC 优先匹配物种，SCP 优先匹配编号、项目标题和特遣队任务。
- 生成器先读出完整卡表，逐一确定画稿和位置。每个模组含一组 8 × 8 的 WebP 图集，单幅插画宽高比为 4 比 3。每个卡面都有自己的图格。新图集按剩余容量调节压缩质量，每个安装包控制在 24 MiB 内。
- 图鉴提供大图和紧凑两种排列。完整下载包的 source/sources/atlas/oils 目录保存画稿，tables/illustrations.csv 对应卡牌 ID、原稿和位置。行列从 1 开始计算。独立模组下载包可以直接导入，重建时另需完整画稿。
- audit.cjs 逐张解码图集并检查尺寸、空白、相同像素及 ID 重复问题。像素检查无法判断绘画内容是否准确，也不能用来统计独立原画。

## 本地重建

从 LSCards-Mods 的仓库根目录运行。原始包为同一检出中的 mods/scp/1.1.0.kpack、mods/mc/1.1.0.kpack、mods/deepshawn/1.2.0.kpack。使用 Python 3.12、Node.js 24、Flutter 3.50 和应用了 [client.patch](client.patch) 的 LSCards。先按照[试用步骤](../../candidates/atlas/README.md)在独立检出中使用 git apply --index 应用测试补丁并设置 CLIENT。导出脚本根据该检出的 Git 暂存区打包客户端源码。

~~~sh
(cd "$CLIENT" && flutter pub get)
npm ci --prefix sources/atlas
python3 sources/atlas/collection.py
config="$CLIENT/.dart_tool/package_config.json"
dart --packages="$config" sources/atlas/build.dart --probe
node sources/atlas/art.cjs
node sources/atlas/audit.cjs
dart --packages="$config" sources/atlas/build.dart
python3 sources/atlas/review.py --client "$CLIENT" --compare
dart --packages="$config" sources/atlas/check.dart "$CLIENT" --play
dart --packages="$config" sources/atlas/index.dart
node sources/atlas/thumbs.cjs
(cd "$CLIENT" && flutter build web --wasm --release --no-web-resources-cdn)
python3 sources/atlas/export.py "$CLIENT"
~~~

输出目录为 draft/collection/export。校验程序将六个独立包和基础包组合，检测逆序网络规则、旧卡组分享码、单位命名、所有新增卡与专属产物的合法打出方式、反制触发与开发分支。传入 --play 还会运行 121 场自动对战，对动作序列进行序列化并由第二个引擎重演。

下面的可选测试在客户端中逐个安装、启用并冷启动，模拟手机键盘出现后搜索中文、英文、编号与旧名。另用客户端组件渲染十二张跨包卡面和六张各包示例图，图片存至客户端 build/review 目录。测试脚本临时放在客户端，完成后删除。

~~~sh
set -eu
directory="$PWD/draft/collection"
path="$CLIENT/test/widgets/atlas_local_test.dart"
test ! -e "$path"
cp sources/atlas/client_test.dart.in "$path"
trap 'rm -- "$path"' EXIT
(cd "$CLIENT" && flutter test --timeout=10m --dart-define=PACKS="$directory" test/widgets/atlas_local_test.dart)
~~~

## 维护数据

data/anomalies.tsv 记录项目和来源，teams.txt 记录新增队号，legacy_names.json 映射原卡。creatures.txt 的行号、行内物种顺序和 teams.txt 的行号参与卡牌 ID。发布后请从末尾追加。fronts.txt 描述国家、题材、总部和战区，leads.txt 及 encounters.txt 保存专属单位效果。collection.py 负责规则和预组，subjects.cjs 将卡名和资料映射到画稿。art.cjs 负责取景、环境光和图集打包。原卡改名后若与包内其他牌同名，build.dart 会在引用它的效果中注明费用和类别，例如「SCP-166（4K 衍生步兵）」，卡名和旧名检索不变。每个模组内校验新增名称及规则组合的唯一性，规则校验排除卡牌 ID、阵营、稀有度和流亡字段。

正式客户端原有容量不够。正式发行仍需客户端扩容与官方验证器升级，验证器继续沿用已发布版本。本地文件不应直接写入签名目录。
