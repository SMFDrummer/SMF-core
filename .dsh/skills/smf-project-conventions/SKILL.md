---
name: smf-project-conventions
description: SMF-core 项目的通用约定：.refer 参照源码目录各是什么、构建验证边界（只 gradlew build、禁 runClient）、docs/worklog.md 收尾规则、新会话开场模板、PowerShell 5.1 踩坑全表、以及给 MI 加 BlockStateProperties 与改 renderer 偏移的 mixin 清单。任何在本仓库动手之前都该先读。
---

# SMF-core 项目约定

## 项目是什么

基于 **NeoForge 1.21.1** 的 **Modern Industrialization 附属模组**，主语言 **Kotlin**
（少数 mixin 用 Java）。工作目录 `D:\IdeaProjects\SMF-core`，
资源包在 `run/resourcepacks/GregTech-Refreshed-SMF`。

采用 vibecoding，此前的聊天记录在
`.refer/.ignored/neoforge-1-21-1-modern-industrialization-deepseek-v4-flash.json`（22 247 330 B）
与 `.refer/.ignored/neoforge-1-21-1-modern-industrialization-gpt-5.6.md`（521 595 B）。

## `.refer` 参照目录（2026-11-17 实测订正版）

| 目录 | 是什么 | 被多少脚本引用 |
|---|---|---|
| `.refer/Modern-Industrialization-1.21.x` | 主模组源码（787 java / 1 jar / 2610 png） | 21 |
| `.refer/Extended-Industrialization-1.21.1` | 官方附属源码（269 java / 1587 png） | 0 |
| `.refer/MI-Tweaks-1.21.1` | 官方调整工具源码（89 java） | 0 |
| `.refer/Industrialization-Overdrive-master` | IO 模组源码（45 java） | 0 |
| `.refer/tesseract-neoforge-1.21.1` | MI 前置源码（333 java） | 0 |
| `.refer/Mekanism-1.21.x` | 部分纹理与物品信息参考（2455 java / 1283 png） | 0 |
| `.refer/LDLib2-1.21` | 正在做的 UI 库（1123 java / 37 kt / 175 png）。**Agent 入口 `.refer/LDLib2-1.21/doc/ui/agent_guide.md`，优先用 Kotlin DSL** | 0 |
| `.refer/GregTech-Modern-1.21` | **GTCEu 1.21（现代版）**源码（1709 java / 3787 png）。gcym 面板美术的唯一来源 | 46 |
| `.refer/GT5-Unofficial-5.09.54.265` | **GT5-Unofficial 1.7.10**（= GTNH 2.9.0 内含版本）完整解包（3458 java / 12331 png / 15224 resources / 75.8 MB）。多方块结构、配方与机器逻辑的一手来源 | 0（但配套归档被 4 个 python 脚本用） |
| `.refer/gt-multiblock-structures` | 上面那份的 **350 个多方块结构提炼归档**（239 类）+ 62 份手工文档 + 4 个提取脚本。入口 `INDEX.md` | 0 |
| `.refer/CTMI` | **完整资源包**（`assets` + `pack.mcmeta` 131 B + `pack.png` 2 255 203 B）：`pack_format 34`，描述 `§bCraftoria §7× §9Modern Industrialization §8Resourcepack`，3 个命名空间 `modern_industrialization`(1233) / `extended_industrialization`(228) / `industrialization_overdrive`(4)，1327 png，31 个 athena blockstate，**无 `smfcore`**。与 `run/resourcepacks/CTMI.zip`（14 006 395 B）是同一套东西的两份 | **11** |
| `.refer/GregTech_Refreshed_v0.7_Modern` | 格雷 Refreshed 资源包（`assets/gtceu`，10965 png，`pack_format 15`）。**物品线的主要源**，`$GtRoot` 的落脚点 | **77** |
| `.refer/Modern REIndustrialization` | 资源包（`assets/modern_industrialization`，1020 png，`pack_format 34`，`Port of textures from the Statech Industry by Ln_s1`），重画 MI 裂变反应堆面板 | 1（`build-plain-faces.ps1`） |
| `.refer/GTNH-core-mods-1.7.10` | 5 个 GTNH 老 jar：`gregtech-5.09.51.482` / `GTNewHorizonsCoreMod-2.7.268` / `GTNH-TC-Wands-1.4.6` / `gtnhlib-0.7.10` / `GTTweaker-2.3.1`。只作多方块结构风格参考 | 0 |
| `.refer/.ignored` | 上面那两份聊天记录 | 0 |

**已订正的两条错记**：`.refer/Create-mc1.21.1-dev`（机械动力参考）与 `.refer/miviewer`
（多方块预览）**目录不存在**，全盘也搜不到，已在文档里删除。真要做多方块旋转动画，
从 `.refer/Modern-Industrialization-1.21.x` 与 `LDLib2-1.21` 找。

**别把 GT5 与 GTCEu 混用**：`GregTech-Modern-1.21` 是 1.21 的 GTCEu，`GT5-Unofficial-5.09.54.265`
是 1.7.10 的 GT5-Unofficial。多方块 API 完全不同（StructureLib vs GTCEu 的 `StructureDefinition`
`addShape`），结构定义不可互相套用。

**不要参考、不要拆解 MI 原模组贴图纹理（Maven 缓存）。**

## 构建验证边界

代码修改后的自动验证：`./gradlew.bat build`（先 `$env:GRADLE_USER_HOME='D:\.env\.gradle'`），
用于确认能编译且无语法错误。

**可以自由执行的三类动作**（2026-11-14 02:58 用户明确授权）：

- `./gradlew.bat build`；
- `tools/` 下任何脚本，包括 `build-*.ps1`、`port-*.ps1` 与 `validate-gt-pack.ps1`；
- 读取、编辑、新建项目内文件。

**禁止**任何会启动 Minecraft 进程的动作：`runClient`、`runServer`、`runData`，以及以任何方式
间接拉起它们的 Gradle 任务。游戏内运行与灰度测试由用户自行完成。

若任务因缓存清理或上下文压缩而续接，续接提示必须明文要求先完整阅读 `AGENT.md`。

## 任务收尾：`docs/worklog.md` 是必写项

本文件曾从 2026-11-05 20:45 一直停到 11-14，期间 11-11 起的整条物品批量移植线（22 个脚本、
400+ 张纹理）**完全没有进文档**，唯一的线索只剩 `tools/` 里的文件名。教训：
**长任务不收尾就等于没做。**

两条规则，缺一不可：

1. **每完成一个可验收的单元**（一个脚本跑通、一次口径变更、一个用户决定），立刻在
   `docs/worklog.md` 追加一条，固定一行格式：
   `- 2026-11-14 01:53 port-batteries.ps1 改为第 8 帧口径；13 px 缺口按亮度模板上色；5 个电池已重跑`
   只写「什么变了、为什么变、验证数字」，不写过程。
2. **每轮任务结束前**，把 worklog 里属于「结构性知识」的条目提炼进 `AGENT.md` 或对应 skill
   （新契约进物品线、新坑进 PowerShell 陷阱、新方块机制进对应小节）。
   worklog 是流水账，规则文档是规则；**流水账可以长，规则必须准**。

`docs/worklog.md` 不存在就建。不需要好看，只需要能让人一眼看出「上次停在哪、下一步是什么」。

写 worklog 时注意：**不要用 PowerShell 的可展开 here-string `@"…"@` 写含反引号的 markdown**
—— `` ` `` 会被当转义符，`` `extract`` 变成 ESC + `xtract`。检测：
`[regex]::Matches($s,"[\x00-\x08\x0B\x0C\x0E-\x1F]").Count` 必须为 0。
正确做法是用 `$bt=[char]96` 拼反引号，再
`[System.IO.File]::WriteAllText($w, $out + "`n", (New-Object System.Text.UTF8Encoding($false)))`
保持纯 LF + 无 BOM。

## 每加一个方块，数据侧要齐四件（2026-11-17 全量审计后新增）

注册一个方块只保证它能放出来，**能不能挖下来、叫什么名字**全在 `data/` 与 `lang/` 里，
而这两处**没有任何脚本自动生成**（`tools/*.ps1` 里 grep `mineable|loot_table` 零命中，全是手写的）。
漏了的症状是「放下去能看见，挖了什么都不掉」，很容易被当成别的问题。

四件套清单（`src/main/resources/` 下）：

1. `assets/smfcore/blockstates/<id>.json`、`assets/smfcore/models/block/<id>.json`、
   `assets/smfcore/models/item/<id>.json`；
2. `assets/smfcore/lang/{en_us,zh_cn}.json` 的 `block.smfcore.<id>`。
   **BlockItem 沿用 `block.*` 这条键**，不要再写 `item.smfcore.<id>` —— 写了是死键。
3. `data/smfcore/loot_table/blocks/<id>.json`（块本身的掉落表，方块 id 与文件路径必须同名）；
4. **工具标签：`data/minecraft/tags/block/mineable/{pickaxe,shovel}.json` 必须收它**，
   否则 `requiresCorrectToolForDrops()` 的方块**永远不掉**。

两条容易漏的判据：

- `.ofFullCopy(...)` 会**继承** `requiresCorrectToolForDrops`，正则搜属性原文抓不到。
  `heat_vent` 抄 `IRON_BLOCK`、`adamantine_debris` 抄 `ANCIENT_DEBRIS`、
  `adamantine_block` 抄 `NETHERITE_BLOCK` 都属于这种，判定要按 `ofFullCopy` 的源方块来算。
- 层级标签（`needs_stone_tool` / `needs_iron_tool` / `needs_diamond_tool` / `needs_netherite_tool`）
  只决定「什么镐才挖得动」，**不进 `mineable/*` 就等于没接上**，两者是两条独立的路。

2026-11-17 审计实测：31 个注册方块里 **11 个** 在 `mineable/pickaxe` 里缺席
（`titanium_scaffolding`、`titanium_machine_pipe_casing`、`fusion_casing`、`large_electrolyzer`、
`large_gas_generator`、`cryogenic_fractionation_tower`、`large_chemical_bath`、`large_autoclave`、
`large_vacuum_freezer`、`hyper_pressure_reactor`、`rotating_glass_reactor`），
3 份 loot_table 缺失（`fusion_casing` / `large_electrolyzer` / `hyper_pressure_reactor`）。
MI 自己的 `data/minecraft/tags/block/mineable/pickaxe.json`（jar 内 232 条）里机器方块**全在**，
所以这几台漏掉纯属本模组的疏漏，不是 MI 的约定。

再往上一层：**有配方的方块才拿得到**。`high_temperature_smelting_machine_casing` 一直没配方，
而烧结炉多方块（`SHAPE_LAYERS` 五行）要 **41 格** `a` 型外壳 —— 等于整台机器不可合成。
`adamantine_block` 同样只有掉落表没有配方，且缺 `c:ingots/adamantine` /
`c:storage_blocks/adamantine` 两个标签。审计这类问题时用一次可达性遍历：从配方图里
沿 `item_inputs` / `key` / `ingredients` 与 `c:` 标签展开，把经由多方块机器（如
`smfcore:electric_fritting_furnace`）才能做的中间件标成「已 gate」，
就能一眼看出新配方有没有自己套住自己。

## 三份文档的分工

- `AGENT.md` —— **规则**（契约、口径、坑）。已瘦身为「指针 + 铁律」，细节在 `.dsh/skills/`。
- `docs/worklog.md` —— **流水账**（什么变了、为什么、验证数字）。
- `docs/history-3bff05fe-blocks.md` —— **取证底本**（每条决策的原始对话与实测数据，642 KB，
  按 `## bNNN 时间 (seq 区间)` 定位）。**它是已封存的历史，只读，不要往里追加。**

没有 worklog 时的兜底取证顺序（已验证可行）：`tools/*.ps1` 的 mtime 时间线 →
`build-gt-pack.ps1` 的 `[post]` 数组（重建链路的完整真相）→ `%TEMP%\<任务>-before\` 里的备份 →
资源包与 `run/resourcepacks/CTMI.zip` 的逐文件 MD5 差异（能直接算出哪些物品被移植过）。

## 新会话开场模板

```
先完整读 AGENT.md，再读 docs/worklog.md 最后 30 条。要查某件事的来龙去脉时读
docs/history-3bff05fe-blocks.md（2026-11-05~11-13 的 183 个取证块，按 `## bNNN` 搜关键词）。
按任务加载 .dsh/skills/ 下对应 skill：多方块结构 / 纹理与资源包 / 物品移植 / 机器前面板 / 项目约定。
工作目录 D:\IdeaProjects\SMF-core，资源包 run/resourcepacks/GregTech-Refreshed-SMF。
上一步：<一句话>。这次要做：<具体目标>。
改完只跑 ./gradlew.bat build，不要 runClient；收尾跑 tools/validate-gt-pack.ps1 并在 worklog 追加一条。
```

## PowerShell 5.1 陷阱（踩过的，逐条都真）

- 变量名**大小写不敏感**：`$B`（Bitmap）被循环变量 `$b`（Color）覆盖后不报错，静默算错。
- 数组字面量里的减法要先算好：`@(0, 1, $Size - 2, $Size - 1)` 会被解析成减法表达式。
- `New-Object System.Drawing.Bitmap(16, 16 * $n, $fmt)` 报
  `Cannot convert the "System.Object[]" value of type "System.Object[]" to type "System.UInt32"`
  —— 参数列表里逗号比乘号结合更紧，先把高度算进变量：`$stripHeight = 16 * $n`。
- 多行字符串（`.SYNOPSIS` 块）里的 `''` 是转义的单引号；`Write-Host` 普通字符串里要写
  `'...GregTech''s...'`，否则字符串提前闭合。
- 二维数组索引不要直接当方法实参，改用一维扁平数组（`index = y * Size + x`）。
- **函数返回多值要返回 hashtable，不要返回数组**：`return $mask, $count, $threshold` 出来是
  `object[]`，但 `Count` 属性会被数组展开规则吃掉（`$r.Count` 变成「掩码数组长度」而不是
  「刀头像素数」）。`port-smfcore-items.ps1` 的 `Get-BitMask` 因此返回
  `@{ Mask = ...; Count = ...; Threshold = ... }`。
- **`continue` 在 `switch` 里只跳出 `switch`**，不是跳出外层 `foreach`/`for`。要「跳过整件」
  只能在 `switch` 里用 `break` 并在循环顶部判一个 `$failed` 标志。
- `ConvertFrom-Json` 不接受含 `:` 的键（如 `"athena:loader"`），需手写解析。
- 带中文注释的 `.ps1` 若以无 BOM UTF-8 保存，会被按 ANSI 解码而语法报错；**脚本注释用英文**。
- 写盘时 GDI+ 会占住源文件句柄：先写 `.new` 再 `Move-Item`。
- `@($hashtable[$missingKey]).Count` **等于 1**：`$null` 包进 `@()` 就是单元素数组。
  按文件名查表时若忘了剥扩展名，`$want` 变成 `@($null)`，报的错是「has 8 shades, expected 1」
  而不是「查不到」—— 极易看错。先 `ContainsKey` 判定再取值。
- `@( @(3,3,12,7) )` 必须写成一元逗号 `,@(3,3,12,7)`；否则被摊平成四个 Int32，
  索引时报 `Unable to index into an object of type System.Int32`。
- PowerShell 单引号内不能含 `\"`：`.Replace('"_multi_piece"','multi_piece')` 直接 ParserError。
  用 `$t.Replace('_multi_piece','multi_piece')`。
- **`[System.Drawing.Color]::R` 是 `Byte`，`Byte -shl 16` 会把结果掩回 8 位。**
  把 RGB 打包成一个 int 做集合比对时（`$c.R -shl 16 -bor $c.G -shl 8 -bor $c.B`），
  25 种颜色会全部塌进各自的**蓝通道**，集合里全是 `0x0000xx`，于是 `Contains(0x79756F)` 永远为假。
  必须先转 `[int]`：`([int]$c.R -shl 16) -bor ([int]$c.G -shl 8) -bor [int]$c.B`。
  症状极具误导性 —— 看起来像「调色板里没这个色」，实际是打包写错了。
- 一次性诊断脚本统一命名 `tools/_probe-*.ps1`，用完移进 `tools/.ignore/`
  （`tools/quarantine-oneoffs.ps1` 负责搬运，默认干跑，`-Apply` 才落盘）。**只移不删**：
  这些脚本里存着当初量出来的坐标、色调数与帧索引，是「某张纹理为什么长这样」的唯一记录。

## 运行时：PATH 上的 `python` 是不可用的存根

PATH 里的 `python` 是 WindowsApps 存根，退出码 **9009**。本机可用解释器：

```powershell
$py = "C:\Users\XOS\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe"  # 3.12.14，带 numpy/pandas/docx/pptx/openpyxl/Pillow/lxml/XlsxWriter
# 或 C:\Users\XOS\AppData\Local\Programs\Python\Python39\python.exe（3.9.10）
& $py script.py
```

多行 python 用 here-string `& $py -c @"…"@`（`@"` 必须在行首）；
含 `\n` 的单行 `-c "…"` 会踩引号/转义错误。

## MI mixin 注入清单

MI 的方块大多没有本项目需要的 `BlockStateProperties`，所以用 mixin 补。**改任何一个之前先确认
目标方法在哪个类**（MI 把状态定义建在 `Block` 构造器里）：

| mixin | 目标 | 干什么 |
|---|---|---|
| `MIBlockCoilMixin` | `MIBlock#block`（构造器路径） | 把以 `_coil` 结尾的 MI id 的 block 换成 `ActiveCasingBlock`。**必须**在构造器里做，因为后面 `createBlockStateDefinition` 就要用到 |
| `CraftingMultiblockActiveMembersMixin` | 多元块控制器 | 控制器处理期间给每个成员翻 `active`（热排风口、线圈共用） |
| `TankFacingMixin` | `Block#createBlockStateDefinition` + `Block#getStateForPlacement`（**不是** `TankBlock`） | 给 8 个 MI 储罐加 `HORIZONTAL_FACING`。状态定义在 `Block` 构造器里建，MI 用各自捕获的 block-entity factory 构造每个罐，替换构造器（像线圈那样）会把工厂丢掉。白名单 `instanceof TankBlock`：MI 恰好对这 8 个罐实例化那个类，`large_tank` / `configurable_tank` 是机器 |
| `BarrelIconOffsetMixin` / `BarrelTextOffsetMixin` | `BarrelRenderer#render` / `DeferredBarrelTextRenderer#render` 里的 `PoseStack.translate(double,double,double)` | `@Redirect` 改偏移。放进 `smfcore.mixins.json` 的 `client` 块（两个目标都是 client-only MI 类）。ordinal 是按方法体算的，用 `javap -p -c` 对着编译后的 MI jar 核过：`BarrelRenderer#render` 里 icon 是第二个 `(DDD)V` 调用（第一个是居中 translate）；`DeferredBarrelTextRenderer#render` 里 name base / name offset / amount base / amount offset 是第二到第五个，因为按方块的那个 `translate(int,int,int)` 解析到 `float` 重载、不占 ordinal |
| `GtBloomStaleHaloMixin` | 格雷 `BloomRenderer$SafeMode#bakeBloomChunkBuffers`（`@Pseudo`） | 修陈旧光晕，详见 skill `smf-gt-machine-faces` |

## 储罐：格雷容器几何 + facing 属性（`tools/build-tanks.ps1`）

重建 8 个 MI 储罐（`iron` / `bronze` / `steel` / `aluminum` / `stainless_steel` / `titanium` /
`quantum` / `creative`）到格雷创造储罐的容器几何：`gtceu:block/machine/template/quantum/
quantum_container` 的十二个 element，`parent: minecraft:block/block`、
`render_type: cutout_mipped`。格雷的 `side` 是 16×160 十帧条带、`top` 是静态 16×16 板，
所以正面是动画面、其余各面都采样 `top`。

上色把格雷的板当**亮度模板**：不透明像素的亮度区间拉伸到材料色的 40%..100% 再乘进去。
正面玻璃（`overlay_screen_glass`）与动画覆盖（`overlay_creativecontainer_emissive`）逐字节复制、
永不上色。`quantum_tank` 用 **iridium** 色（`0x99FEDE`），因为 MI 把那台罐注册在它的 Iridium
材料下 —— 格雷没有「quantum」材料。

`TankFacingMixin` 加的那些变体由 smfcore 作为
`assets/modern_industrialization/blockstates/<tank>.json` 出货（`build-tanks.ps1` 写），
所以没有资源包时罐子也能转。模型 `y` 旋转跟随原版熔炉映射：north 0 / east 90 / south 180 /
west 270，玻璃在模型北面，`FACING = context.getHorizontalDirection().getOpposite()`
让正面朝向玩家。

## 桶内容图标与文字偏移

MI 用自己的两个 renderer 画桶内容，偏移是给 MI 自己的侧面美术调的：`BarrelRenderer` 把物品图标
贴到每个可见水平面，`DeferredBarrelTextRenderer`（延迟的 `AFTER_BLOCK_ENTITIES` pass）把物品名
与存量贴上去。MI 的侧贴图中间有一块平板正是为此；格雷的鼓形贴图是「边圈 + 箍 + 六像素板条场 +
第二道箍」，所以一个中心在方块 y 0.5625、八像素的图标会越到上箍，两行文字都落在箍上。

现在的结果按 flexbox `space-between` 等距排：面顶 → 0.08 间距 → 物品名（0.09 高）→ 0.08 空隙 →
八像素图标（0.25..0.75）→ 0.08 空隙 → 存量（0.09 高）→ 0.08 间距 → 面底，
四个间隙都是 0.08 方块。两个 mixin 顶部的 `_DY` 常量是唯一旋钮 —— 1.0 等于一格，
图标的那个常量在 `scale(0.5)` 之后生效，所以它数的是半格。
