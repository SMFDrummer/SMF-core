# 项目说明
本项目为基于 Neoforge1.21.1 开发的 Modern-industrialization 附属模组项目，使用的主要语言为 kotlin
本项目采用 vibecoding 此前的聊天记录存储在 .refer/.ignored/neoforge-1-21-1-modern-industrialization-deepseek-v4-flash.json 与 .refer/.ignored/neoforge-1-21-1-modern-industrialization-gpt-5.6.md

**本文件只放规则（硬约束、口径、会踩的坑）。技术细节按主题拆到 `.dsh/skills/` 的五个 skill，
见下文「Skill 索引」—— 动手前先按任务加载对应 skill。**

# .refer 文件夹说明

2026-11-17 逐目录实测订正：删掉两条**不存在**的错记（`.refer/Create-mc1.21.1-dev`、
`.refer/miviewer`，全盘搜不到，`src/` 与 `tools/` 里也从未引用过），补上四条漏记的。

| 目录 | 是什么 | 引用它的 tools 脚本 |
|---|---|---|
| `.refer/Modern-Industrialization-1.21.x` | 主模组源码（787 java / 2610 png） | 21 |
| `.refer/Extended-Industrialization-1.21.1` | 官方附属源码（269 java / 1587 png） | 0 |
| `.refer/MI-Tweaks-1.21.1` | 官方调整工具源码（89 java） | 0 |
| `.refer/Industrialization-Overdrive-master` | IO 模组源码（45 java） | 0 |
| `.refer/tesseract-neoforge-1.21.1` | MI 前置源码（333 java） | 0 |
| `.refer/Mekanism-1.21.x` | 部分纹理与物品信息参考（2455 java / 1283 png） | 0 |
| `.refer/LDLib2-1.21` | UI 库源码（1123 java / 37 kt / 175 png）。**入口 `.refer/LDLib2-1.21/doc/ui/agent_guide.md`，优先用 Kotlin Dsl** | 0 |
| `.refer/GregTech-Modern-1.21` | **GTCEu 1.21（现代版）**源码（1709 java / 3787 png）。gcym 面板美术的唯一来源 | **46** |
| `.refer/GT5-Unofficial-5.09.54.265` | **GT5-Unofficial 1.7.10**（GTNH 2.9.0 内含版本）完整解包（3458 java / 12331 png / 15224 resources / 75.8 MB）。多方块结构、配方与机器逻辑的一手来源 | 0 |
| `.refer/gt-multiblock-structures` | 上一份的 **350 个多方块结构提炼归档**（239 类）+ 62 份手工文档 + 4 个 python 脚本。**入口 `INDEX.md`** | 0 |
| `.refer/CTMI` | **完整资源包**（`assets` + `pack.mcmeta` + `pack.png`）：`pack_format 34`，`§bCraftoria §7× §9Modern Industrialization §8Resourcepack`，3 个命名空间 `modern_industrialization`(1233) / `extended_industrialization`(228) / `industrialization_overdrive`(4)，1327 png，31 个 athena blockstate，**无 `smfcore`**。与 `run/resourcepacks/CTMI.zip`（14 006 395 B）是同一套东西的两份 | **11** |
| `.refer/GregTech_Refreshed_v0.7_Modern` | 格雷 Refreshed 资源包（`assets/gtceu`，10965 png，`pack_format 15`）。**物品线主源**，`$GtRoot` 的落脚点 | **77** |
| `.refer/Modern REIndustrialization` | 资源包（`assets/modern_industrialization`，1020 png，`pack_format 34`），重画 MI 裂变反应堆面板 | 1 |
| `.refer/GTNH-core-mods-1.7.10` | 5 个 GTNH 老 jar（`gregtech-5.09.51.482` 等），只作多方块结构风格参考 | 0 |
| `.refer/.ignored` | 上面那两份聊天记录（22 247 330 B + 521 595 B） | 0 |

- **GT5 与 GTCEu 不是一回事，绝不能互相套用。** `GregTech-Modern-1.21` 是 1.21 的 GTCEu
  （`StructureDefinition.addShape`），`GT5-Unofficial-5.09.54.265` 是 1.7.10 的 GT5（StructureLib）。
  读结构去 GT5，读 1.21 美术去 GTCEu。
- `CTMI` 不是「贴图集」，是**完整资源包**；`assets` 下没有 `smfcore` 命名空间，`smfcore` 的东西
  一律是本项目自己的产物。

请勿参考MI原模组贴图纹理（Maven缓存）
请勿拆解MI原模组参考纹理（Maven缓存）

# Agent 验证与上下文约束

代码修改后的自动验证执行 `./gradlew build`（Windows 环境为 `./gradlew.bat build`），用于确认项目能够编译构建且不存在语法错误。

**Agent 可以自由执行的三类动作**（2026-11-14 02:58 用户明确授权）：

- `./gradlew.bat build`（`$env:GRADLE_USER_HOME='D:\.env\.gradle'`）；
- `tools/` 下任何脚本，包括 `build-*.ps1`、`port-*.ps1` 与 `validate-gt-pack.ps1`；
- 读取、编辑、新建项目内文件。

**禁止**任何会启动 Minecraft 进程的动作：`runClient`、`runServer`、`runData`，以及以任何方式间接拉起它们的
Gradle 任务。游戏内运行与灰度测试由用户自行完成。

若任务因缓存清理或上下文压缩而续接，续接提示必须明文要求 Agent 优先完整阅读本 `AGENT.md`，再继续分析或修改项目。

## 任务收尾：`docs/worklog.md` 是必写项

`docs/worklog.md` 曾从 2026-11-05 20:45 一直停到 11-14，期间 11-11 起的整条物品批量移植线（22 个脚本、
400+ 张纹理）**完全没有进文档**，唯一线索只剩 `tools/` 里的文件名。教训：**长任务不收尾就等于没做。**

1. **每完成一个可验收的单元**（一个脚本跑通、一次口径变更、一个用户决定），立刻追加一条，格式固定一行：
   `- 2026-11-14 01:53 port-batteries.ps1 改为第 8 帧口径；13 px 缺口按亮度模板上色；5 个电池已重跑`
   只写「什么变了、为什么变、验证数字」，不写过程。
2. **每轮任务结束前**，把 worklog 里属于「结构性知识」的条目提炼进本文件或对应 skill。
   worklog 是流水账，规则文档是规则；**流水账可以长，规则必须准**。

`docs/worklog.md` 不存在就建。不需要好看，只需要能让人一眼看出「上次停在哪、下一步是什么」。
写盘时**不要用可展开 here-string `@"…"@` 写含反引号的 markdown** —— 反引号会被当转义符，
行首的反引号词会变成 ESC + 后半截；用 `$bt=[char]96` 拼，并
`[System.IO.File]::WriteAllText($p,$t,(New-Object System.Text.UTF8Encoding($false)))` 保纯 LF 无 BOM。

## 三份文档的分工

**`AGENT.md` 是规则**（契约、口径、坑）；**`docs/worklog.md` 是流水账**（什么变了、为什么、验证数字）；
**`docs/history-3bff05fe-blocks.md` 是取证底本**（每条决策的原始对话与实测数据，642 KB，按
`## bNNN 时间 (seq 区间)` 定位）。写新规则进 AGENT.md，写新流水进 worklog，
**不要往历史底本里追加** —— 它是已封存的历史，只读。

没有 worklog 时的兜底取证顺序（已验证可行）：`tools/*.ps1` 的 mtime 时间线 →
`build-gt-pack.ps1` 的 `[post]` 数组（重建链路的完整真相）→ `%TEMP%\<任务>-before\` 里的备份 →
资源包与 `run/resourcepacks/CTMI.zip` 的逐文件 MD5 差异（能直接算出哪些物品被移植过）。

## 新会话开场（复制这段当第一条消息）

```
先完整读 AGENT.md，再读 docs/worklog.md 最后 30 条。要查某件事的来龙去脉时读
docs/history-3bff05fe-blocks.md（2026-11-05~11-13 的 183 个取证块，按 `## bNNN` 搜关键词）。
按任务加载 .dsh/skills/ 下对应 skill：项目约定 / 多方块结构 / 纹理与资源包 / 物品移植 / 机器前面板。
要写或改多方块机器时读 .refer/gt-multiblock-structures/INDEX.md（350 个 GT 多方块结构 +
每字母方块对照），机器逻辑去 .refer/GT5-Unofficial-5.09.54.265 找同名类。
工作目录 D:\IdeaProjects\SMF-core，资源包 run/resourcepacks/GregTech-Refreshed-SMF。
上一步：<一句话>。这次要做：<具体目标>。
改完只跑 ./gradlew.bat build，不要 runClient；收尾跑 tools/validate-gt-pack.ps1 并在 worklog 追加一条。
```

# MI 版本升级：编译通过 ≠ 兼容

**升级任何 MI 版本后，`gradlew build` 成功没有任何含义。** NeoForge 1.20.2+ 不再生成 refmap，
项目里 28 个 mixin 注入点、30 个 `@Shadow`、1 个 `@Accessor("activeShape")`、以及 `@At` 里
硬编码的 INVOKE 描述符**全部不受编译期校验**：`@Shadow` 找不到目标是运行时
`InvalidMixinException`，`@At` 的 INVOKE 消失是启动即炸（`smfcore.mixins.json` 设了
`defaultRequire: 1`），MI 新增的字段/状态机被我们整体替换掉是**编译与启动都不报错、只在游戏里行为错**。

2026-12-03 从 2.5.6 升到 2.5.14 的实测分布：3 处要改，其中只有 1 处是编译错误
（`getTooltips()` 改签名），1 处是 Kotlin 类型错（`ofMultilines` 的 provider 从 2 参变 3 参），
最危险的第 3 处（`CrafterComponent` 新增 `finishedRecipe` / `resetFinishedState` 契约，
被本项目的 `tickRecipe` HEAD 取消注入整体绕过）**编译和启动都毫无提示**。

## 升级流程（照做）

```powershell
# 1) 改 gradle.properties 的 modern_industrialization_version 与 version_range
# 2) 一键体检：把当前版本与基线版本对着 jar 逐项对表
.\tools\check-mi-compat.ps1          # 退出码 0 才是过；MI_NEW_VER / MI_OLD_VER 可覆盖
# 3) 编译
$env:GRADLE_USER_HOME='D:\.env\gradle'; .\gradlew.bat build
# 4) 资源包
.\tools\validate-gt-pack.ps1         # 期望 VALIDATION PASSED
```

`check-mi-compat.ps1` 聚合 6 个探针（`tools/_mi-*.ps1`，用 `javap` 读 jar，jar 缓存在
`%TEMP%\mi-jars\x\<version>\`）。**必须看住 `PROBLEMS: none`** —— 脚本自己踩过 5 个坑
（`Write-Host` 要用 `*>&1` 抓、`none` 的否定前瞻、`javap` 不带 `-s` 没有描述符、
`@Shadow` 正则漏「注解单独一行」、`TankFacingMixin` 目标是 `Block` 不是 `TankBlock`），
改探针后要用**真改文件**的反向对照验证，改检查脚本自己不算对照。

## 已确认的 2.5.14 断点与结论

| 成员 | 变化 | 本项目处置 |
|---|---|---|
| `MachineBlockEntity#getTooltips` | `()` → `(Item.TooltipContext)` | 已改（`LargeGasGeneratorBlockEntity`），**编译期就能发现** |
| `GeneratorMultiblockBlockEntity#getTooltips` | 同上 | 未覆写，无影响 |
| `MITooltips.TooltipAttachment.ofMultilines` | `BiFunction` → `Provider(context, stack, item)` | 已改（`SMFCore.kt`），Kotlin 类型错 |
| `MITooltips.attachTooltip` | 加 `Item.TooltipContext` | 源码零调用 |
| `MIText.ConfigCardHelpItems1/2/3`、`DoubleFluidFuelEfficiency` | 删除 | 源码零调用 |
| `FluidItemConsumerComponent.ofFluidFuels(long)` | 加 `double` 参数 | 源码零调用（用的是 `ofFluid(long, map)`） |
| `CrafterComponent#finishedRecipe` / `resetFinishedState` | **新增状态机** | 已补进 `CrafterComponentMixin`，见下 |

**`CrafterComponent` 的 `finishedRecipe` 契约（重灾区）**：2.5.14 起 `getProgress()` 在
`finishedRecipe` 为真时返回 1，`resetFinishedState()` 在**下一 tick 开头**清它并释放输出锁。
这是「完工 tick 显示 100%、下一 tick 才解锁」的唯一实现路径。凡是像本项目这样在
`tickRecipe` 上用 `@Inject(HEAD, cancellable=true)` 整体替换方法体的 mixin，都必须自己
镜像这两步：开头调 `resetFinishedState()`、完工处置 `finishedRecipe = true`，
并且**不能自己提前 `clearLocks()`**（2.5.14 已把它并进 `resetFinishedState`，提前清锁就是
进度条闪空的原因）。局部变量别叫 `finishedRecipe`，会遮蔽 `@Shadow` 字段。

## 2.5.14 实测「不用动」的部分（省得下次重查）

- **mixin 目标**：28 个注入点、30 个 `@Shadow`、1 个 `@Accessor`、6 个目标类方法全在位；
  `fusionReactor` 的 8 个 `ShapeTemplate$Builder.add` 字节偏移
  457/471/487/504/527/541/557/574 逐字节相同；`BarrelRenderer` 与
  `DeferredBarrelTextRenderer` 的 `translate(DDD)` 序数（DDD=2 与 DDD=5，序数 1/2/4）不变。
- **数据侧只增不删**：`data/` 3837→4041 文件、删除 0；25 个配方类型与 `MIMachineRecipeTypes`
  的 24 个注册 id 全在；`fluid_pipes` / `item_pipes` 仍是 item tag。
- **本项目覆盖的 16 个 MI 资产**（8 储罐 + 5 线圈 + 5 机壳的 blockstate/model）在 2.5.14 内
  MD5 全等，资源包不用重建。
- **`MIMachineRecipeTypes` 在 `machines/init/` 下**，不在 `machines/recipe/`（找错过一次）。
- **依赖链**：MI POM 只带 `GrandPower 3.0.0` / `jspecify 1.0.0` / `guideme 21.1.19`（runtime）；
  `guideme` 需求从 `[21.1.5,21.2)` 提到 `[21.1.19,21.2)`，Gradle 自动解析到 21.1.19 即可。
  `mi-tweaks` 要跟着升：POM 的 MI 依赖是编译时的真实版本（1.9.3→2.5.0，1.9.8→2.5.6），
  它的 `versionRange` 声明比它实际编译的版本宽松，别看声明看 POM。

# Skill 索引（`.dsh/skills/`）

| skill | 什么时候加载 |
|---|---|
| `smf-project-conventions` | **任何在本仓库动手之前。** `.refer` 全表、构建边界、worklog 规则、开场模板、PowerShell 5.1 全表、mixin 清单、储罐/桶偏移 |
| `smf-gt-multiblock-structures` | 写或改自研多方块机器：StructureLib `[c][b][a]` 语义、transpose 两种写法、保留字符、350 结构归档怎么查、四脚本重生成 |
| `smf-gt-texture-pipeline` | 改资源包、`smfcore:gt_ctm` 连接纹理、MI 机壳模型、跑 `tools/build-*.ps1`：模型 JSON 契约、大图格子语义、`gtceu:` CTM 陷阱、athena 槽位、隔离区、验收口径 |
| `smf-gt-item-port` | 改或新增 `tools/port-*.ps1`、移植格雷物品贴图：三模式七 Mode、参数契约、`[post]` 55 条、电池/桶/流体/三个 smfcore 自家脚本的全部实测数字 |
| `smf-gt-machine-faces` | 换机器前面板、改 coils/active、emissive 发光层或 bloom：MI 无 emissive 路径的绕过、双层 coils、`GtBloomStaleHaloMixin`、逐帧配对 bug、八台机器面板口径 |

**下面六节是最短铁律。细节一律以 skill 为准，本文件不重复。**

# 多方块结构参考

两个目录是配套证据链：**读形状**去 `.refer/gt-multiblock-structures`（入口 `INDEX.md`），
**读机器逻辑**去 `.refer/GT5-Unofficial-5.09.54.265/src/main/java/<包路径>/<类名>.java`。
两者同版本，交叉验证过：`verify_orientation.py` 拿源码 `checkPiece(piece, a, b, c)` 的字面量反查
归档里 `~` 的位置，75 条全吻合、0 条不符。

四条铁律（完整说明见 skill `smf-gt-multiblock-structures`）：

1. **`addShape` 收到的数组下标序是 `[c][b][a]`**，不是 `[a][b][c]`。a=宽（左→右）、b=高（顶→底）、
   c=深（靠玩家→远离）。源码写 `transpose(...)` 时外层才是 b、组内是 c；**不写 transpose 时外层就是 c**。
   全库 136 个类全用 transpose、99 个一次不用、4 个内部混用（`MTEDroneCentre` / `MTENanoForge` /
   `MTESteamCompressor` / `MTESteamMacerator`）—— **必须逐 piece 判断，不能按类套用**。
2. **`beginStructureBlock(w, h, l, ...)` 只影响 JEI/提示显示，不参与结构判定，而且经常写错。**
   归档实测出 4 处：`MTERefinery` 写 3×9×3 实际 **3×8×3**、`MTEBECStorage` 写 45 宽实际 **35**、
   `MTEBECAssembler` 写 61 宽实际 **51**、`MTELargeBoiler` 写 5×6×3 实际 **3×5×3**。
   （单 piece 机器的 tooltip 偏差共 26 条，完整表在 `INDEX.md` §4.5。）**永远以 shape 为准。**
3. **`MTELargeBoiler`（旧）与 `MTELargeBoilerBase`（新）都写 `beginStructureBlock(5, 6, 3, false)`，
   但旧版 transpose 后实测 3×5×3、新版不 transpose 实测 5×6×3 —— a 与 c 恰好互换**，读错就搭反。
4. **迁到 MI 时必须换算坐标，不能直接搬数组**。`ShapeTemplate.java:194` 是
   `innerBuilder.add(kAdjusted, jAdjusted, -iAdjusted, ...)`，即 `x=k-kc`、`y=j-jc`、`z=-(i-ic)`
   ⇒ **`i = cMax-c`（控制器落最后一层）、`j = bMax-b`（row 0 = 控制器地面层）、`k = a`**。
   空格与 `#` 不占位（`ShapeTemplate.java:157/188`）。落地后必须逐格反查一遍：用正则把字面量
   读回来展开成坐标集，与 `structures.json` 的 `shape_canonical` 展开的集合比（差集必须为空）。

重生成：`tools/` 下四个 python 脚本，**必须显式调 3.12 解释器**（PATH 上的 `python` 是 WindowsApps
存根，退出码 9009）：

```powershell
$py = "C:\Users\XOS\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe"
$R  = "D:\IdeaProjects\SMF-core\.refer\gt-multiblock-structures"
$S  = "D:\IdeaProjects\SMF-core\.refer\GT5-Unofficial-5.09.54.265\src\main\java"
$env:PYTHONIOENCODING = "utf-8"; $env:PYTHONDONTWRITEBYTECODE = "1"

& $py "$R\tools\extract_structures.py"  --src $S --out "$R\auto"   # 350 结构，约 20 秒
& $py "$R\tools\build_index.py"         --root $R                  # 重写 INDEX.md
& $py "$R\tools\verify_archive.py"      --root $R                  # 必须「问题 0 条」
& $py "$R\tools\verify_orientation.py"  --src $S --data "$R\auto\structures.json"   # 必须「✗ 不吻合 0 条」
```

改归档后**只跑 python，不需要 `gradlew`** —— 归档不进构建，`.refer/` 也在 `.gitignore:41` 里。

# GregTech 连接纹理支持（smfcore:gt_ctm）

`src/main/java/com/smf/core/client/model/gtctm/` 的几何加载器让本模组直接渲染格雷的 32×32 连接纹理大图，
资源包放原图即可，不再需要切成 athena 的五张碎图。契约与全部陷阱见 skill `smf-gt-texture-pipeline`。

最短铁律：

- 模型 `loader: smfcore:gt_ctm`，`textures` 必须有 `all` / `particle` / `ctm`；可选 `render_type`、
  `top{,_ctm}` / `bottom{,_ctm}`、`active{,_ctm}`、`emissive{,_ctm}`。未声明的键就没有那一层。
  `parent` 必须写，否则手持时是一个巨大方块。
- **带 `loader` 的模型不能当物品模型用，也不能被物品模型继承**（`BlockModel` 对 custom geometry
  返回空 elements，物品烘出 0 quad）。每个这样的方块都要另放纯方块 `models/item/<id>.json`。
- **`textures` 里绝不能出现 `gtceu:` 命名空间的贴图。** 格雷的 `onModifyBakingResult` 会把整个烘焙模型
  换成 `CTMBakedModel`，包装器丢掉 `ModelData`，MI 拿不到 `MachineModelClientData`，
  `frontDirection` 回落到 NORTH，正面 overlay 贴到北面。正确做法：把格雷基础贴图与大图**逐字节复制**
  进资源包，用自己的命名空间引用。
- 大图格子：`row` 是**竖直**象限、`col` 是**水平**象限，格子像素矩形 `x=8*col`、`y=8*row`；
  `!h&&!v` 用普通图、`h&&v&&d` 用 `(row,col)`、`h&&v&&!d` 用 `(row+2,col+2)`、
  `h&&!v` 用 `(row,col+2)`、`!h&&v` 用 `(row+2,col)`。写反就会出现「边框跑到墙中央」。
- MI 机器外壳取自 `models/machine_casing/<casing key>.json`，想让机器也带连接纹理就写这个文件，
  **不要改 `blockstates/`**；线圈、玻璃这类非机壳方块**绝不能**写它（MI 永不加载）。

# 资源包工具约定

- 资源包在 `run/resourcepacks/GregTech-Refreshed-SMF/`，覆盖 `modern_industrialization` / `smfcore` /
  `extended_industrialization` / `industrialization_overdrive` 四个命名空间。
- **一个脚本只管理它自己产出的文件。** 历史上把多个物品塞进同一张映射表，跑一次就覆盖了别人
  （含用户手改）的产物。不要把某工具的条目并进另一个工具的表。
- 动手前把目标备份到 `%TEMP%\<任务名>-before\`，**备份路径必须带来源根**（`<mod>/` vs `<pack>/`），
  否则同名相对路径互相吞掉。历史上就是这样**永久丢失了用户手绘的两块 CTM tile**。
- 收尾必跑 `.\tools\validate-gt-pack.ps1`，期望以 `VALIDATION PASSED` 结束；恒有 1 条良性警告
  （`gravichestplate` 不在包内）。**PowerShell 7 与 5.1 都能跑**（7 走
  `ConvertFrom-Json -AsHashtable`，5.1 走 `JavaScriptSerializer`，因为 5.1 的 `ConvertFrom-Json`
  不接受 `"athena:loader"` 这种含冒号的键）。两条分支都要留着。
- **每加一个方块，数据侧四件套要齐**：blockstate/model/item model + `lang/{en_us,zh_cn}` 的
  `block.smfcore.<id>`（BlockItem 沿用 `block.*`，写 `item.*` 是死键）+ `loot_table/blocks/<id>.json`
  + **`mineable/{pickaxe,shovel}.json` 必须收它**。`ofFullCopy` 会继承
  `requiresCorrectToolForDrops`，正则抓不到；层级标签（`needs_*_tool`）与 `mineable/*` 是两条
  独立的路，只进层级不进 mineable 一样不掉落。这两处**没有任何脚本生成**，全手写。
  细节与 2026-11-17 审计出的 11 个漏项见 skill `smf-project-conventions`。
- **`tools/.ignore/` 是隔离区，不是删除区。** 一次性探针用 `tools/quarantine-oneoffs.ps1` 搬进去
  （默认干跑，`-Apply` 才落盘）。再建新探针时**顺手把名字加进 `$OneOffs`**。
  **绝不能搬**：`_vanilla/`、`_palette_*.png`、`_analog_circuit_palette.png`、`_ref_*_gate_frame0.png`、
  `_src_qubit.png`、`_jetpack_gt16.png`；`_mi_ShapeSelection.java` / `_mi_LargeTank.java` /
  `_mi_renderer.txt` 是 javap 转储，保持原地不动。
- **MC Asset MCP（`mc-asset`）是「专用纹理工具」，不属于构建流水线。** 用户明确要求不要把它接进
  `tools/build-*.ps1`，也不要一次调用连带影响其他纹理：只针对**单张**文件按需使用
  （`preview_asset` / `compare_assets` / `tile_asset` / `palette_asset` / `analyze_asset`），
  写盘类操作只在显式给出的**单个** `outputPath` 落盘，永不指回资源包目录。它看不到模组与 athena 的
  `ctm_textures`，**不能替代 `validate-gt-pack.ps1`**。
- 旧的 athena 五块方案槽位语义易错：athena 按 `particle=0, empty=1, center=2, vertical=3,
  horizontal=4` 取图。能用 `smfcore:gt_ctm` 的优先迁移。遗留 8 个 EI blockstate
  （`aluminum_tesla_winding` `annealed_copper_tesla_winding` `copper_tesla_winding`
  `electrum_tesla_winding` `superconductor_tesla_winding` `large_configurable_chest`
  `polished_silver_machine_casing` `steel_plated_bricks`）**等用户逐个点名再迁，绝不批量**。

# 物品批量移植（`tools/port-*.ps1`）

`tools/` 下 27 个 `port-*.ps1`。**全部契约、七种 Mode、每支脚本的实测数字都在 skill
`smf-gt-item-port`** —— 不认识那一篇就没法改任何一个 port 脚本。

最短铁律：

- 每个物品只可能是三种结果：**`gt`**（格雷有渲染图，128×128 干净 8× 放大，`Test-CleanUpscale`
  逐块证明同色后按 `(x*8, y*8)` 采样）、**`tint`**（有材料无图，遮罩按 tintindex 上色）、
  **`keep`**（连材料都没有，保留 MI 原画，**不写盘**）。
- **没有 `-All` 的脚本一次都不写盘**，只打印发现结果。`-WhatIf` 走完整计算只跳过落盘；
  `-List` 是纯报告（`Save-Png` / `Backup-File` 在两种模式下直接 return）。
- 三个 `port-smfcore-*.ps1`（cobalt 12 件 / annealed copper 2 件 / 散件收口 8 件）写的是**模组自己**的
  `src/main/resources/assets/smfcore/`，**不在 `[post]` 数组里**（`-Clean` 只删 `$PackRoot/assets`，
  碰不到 `src/`）。**新增散件在 `port-smfcore-items.ps1` 的 `$Table` 加一行，不新建脚本。**
- `build-gt-pack.ps1` 的 `[post]` 数组是重建链路的真相，实测 **55 条**（25 条 `build-*` + `tint-casings` +
  `recolor-replicator` + 28 条 `port-*` 调用 / 24 个 port 脚本），顺序有意义：
  `port-dusts` 跑三次（默认 / `-Kind tiny` / `-Kind crushed`）、`port-ingots` 两次（`-All` /
  `-Kind hot -All`）、`port-wires` 两次（默认 / `-Kind fine`）；`port-doped-silicon` 依赖 `port-plates`
  已写出 `silicon_plate.png`；`port-fluids` 最后一条。条目是字符串 + `-split '\s+'` 解析，
  **命名参数必须装进 hashtable 再 splat**，直接 splat 数组会按位置绑定、`-All` 静默失效。
- 备份统一进 `%TEMP%\<任务名>-before\`，路径**必须带来源根**。

# 脚本与 PowerShell 5.1 陷阱

完整清单（14 条，逐条都真）在 skill `smf-project-conventions`。最常咬人的六条：

1. **变量名大小写不敏感**：`$B`（Bitmap）被循环变量 `$b`（Color）覆盖后不报错，静默算错。
2. **`continue` 在 `switch` 里只跳出 `switch`**，不是跳出外层 `foreach`/`for` —— 失败的行照样把文件
   写出去。要「跳过整件」只能在 `switch` 里用 `break` 并在循环顶部判 `$failed` 标志。
3. **函数返回多值要返回 hashtable，不要返回数组**：`return $mask, $count, $threshold` 出来是
   `object[]`，`$r.Count` 会变成「掩码数组长度」而不是「刀头像素数」。
4. **`@($hashtable[$missingKey]).Count` 等于 1**（`$null` 包进 `@()` 就是单元素数组）。按文件名查表时
   忘了剥扩展名，报的错是「has 8 shades, expected 1」而不是「查不到」。先 `ContainsKey` 再取值。
5. **`New-Object System.Drawing.Bitmap(16, 16 * $n, $fmt)` 会报 UInt32 转换错** —— 参数列表里逗号比
   乘号结合更紧，先把高度算进变量：`$stripHeight = 16 * $n`。
6. **带中文注释的 `.ps1` 若以无 BOM UTF-8 保存，会被按 ANSI 解码而语法报错 —— 脚本注释用英文。**
   另外：写盘时 GDI+ 会占住源文件句柄，先写 `.new` 再 `Move-Item`；`ConvertFrom-Json` 不接受含 `:`
   的键（如 `"athena:loader"`）。

运行时：PATH 上的 `python` 是 WindowsApps 存根（exit 9009）。本机可用
`C:\Users\XOS\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe`（3.12.14，
带 numpy/pandas/docx/pptx/openpyxl/Pillow/lxml/XlsxWriter）与
`C:\Users\XOS\AppData\Local\Programs\Python\Python39\python.exe`（3.9.10），一律 `& $py script.py`。
多行 python 用 here-string `& $py -c @"…"@`（`@"` 必须行首）。

# 机器前面板、发光层与 bloom

八台机器的外观在「穿格雷衣服」：线圈、制冷机面板、等离子涡轮面板、裂变炉面板（fritting furnace）、
大型化学浴面板、深冷分馏塔面板、超压反应堆面板、EI 批处理阵列面板。**口径、机制、实测数字全在 skill `smf-gt-machine-faces`。**
其中只有超压反应堆面板另加一道**色调压暗**（跟 bath 的深灰对齐），不是纯移植 —— 见下文与 skill。

三条底层约束（违反其中任何一条都会渲染错）：

1. **MI 没有 overlay 的 emissive 路径**（`ModelHelper.bakeSprite` 写四个白顶点并 `setLight(0)`）。
   `_emissive` 层必须 source-over 进 sprite，不能声明成第二层。
2. **格雷的 `overlay_front_active.png` 与 `overlay_front_active_emissive.png` 都是 16×48 三帧条带**，
   合成时**每一帧必须配它自己那一帧的底图** —— 三个面板脚本都中过这个逐帧配对 bug。
3. **MI 的 `OverlaysJson` 没有 paused 槽位**（27 个 sprite：0 front / 1 front_active / 2 left /
   3 left_active / 4 back / 5 back_active / 6 right / 7 right_active / 8..15 top / 16..23 bottom /
   24 output / 25 item_auto / 26 fluid_auto），所以格雷的 `overlay_front_paused(_emissive)` 一律不移植。

另外两条：emissive 层必须是格雷 bloom 原文件**逐字节、绝不重绘**（128/192 alpha 就是模糊 pass 的
光晕权重，旁边写 `{"gtceu": {"bloom": true}}` 的 `.png.mcmeta`，里面**不能**有 `connection_texture`）；
亮态模型必须声明 `render_type: minecraft:cutout_mipped`，闲置模型**不能**声明。
`GtBloomStaleHaloMixin` 修的是格雷 safe-mode 的陈旧光晕（`@Pseudo`，目标
`BloomRenderer$SafeMode#bakeBloomChunkBuffers`）。

**「只移面、不改色」有一个例外，且只能写在脚本里。** 超压反应堆那台（`build-reactor-face.ps1`）
把非动画的灰色部分重映射到 `modern_industrialization:electric_blast_furnace` 的**七档暖灰阶梯**
（`#312E29`…`#85807B`，本体 `#595652`），做法是两段：框线灰（六档，含面内分隔线）清成 alpha 0
交给 casing 收口，余下灰按 EBF 那七档升序重映射（格雷存活灰也恰好七档，1:1 对应）。
**参考源必须可验证**：脚本的 `Test-ToneReference` 钉死 EBF 两张图的 md5 并逐色确认七个目标色
真的出现在那份调色板里，缺一个就 throw。`#191919` 必须是**恒等条目**，因为它是 emissive 的屏幕底色、
写进表才能让别的未映射灰照样 throw。这两段写在生成脚本里，**绝不手改包内 PNG** ——
手改的下场是下次重建被格雷浅灰盖回去。判据：色带（彩度非零）逐像素不变、帧间运动不变、
清掉的框线数恰好钉死。详见 skill。

**别照 bath 压到近黑**：第一版按 `large_chemical_bath` 压到 `#2F2F2F` 被用户判定「太深了」。
bath 本体是有色族（黄铜/液面），EBF 才是中性机壳族，机器面板应对齐后者。亮度参照点：
格雷原图 111.8 → 被否掉的 bath 版 41.7 → 现在 EBF 版 **67.2**。
