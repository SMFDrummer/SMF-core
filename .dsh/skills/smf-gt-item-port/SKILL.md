---
name: smf-gt-item-port
description: 改或新增 tools/port-*.ps1、把格雷物品贴图移植进资源包、处理桶/流体/电池/散件或 smfcore 自家物品贴图时使用。覆盖三种移植模式（gt/tint/keep）与四种 Mode（Down/Ore/Block/Raw/White/Blend/Bit）、参数契约、[post] 重建链路、色阶钉死与幂等验收口径。
---

# 物品批量移植线（`tools/port-*.ps1`）

2026-11-11 起，MI 的**物品**贴图改为从格雷的渲染图批量移植，与「方块」那半条线并行。
现在共 **27 个 `tools/port-*.ps1`**（2026-11-14 加入 `port-buckets.ps1` 与 `port-fluids.ps1`；
11-15 加入 `port-smfcore-cobalt.ps1`、`port-smfcore-annealed-copper.ps1` 与 `port-smfcore-items.ps1`）。

不认识这一段就没法改任何一个 port 脚本。

**末尾三个是例外（第 25、26、27 个）**：`port-smfcore-cobalt.ps1`、
`port-smfcore-annealed-copper.ps1` 与 `port-smfcore-items.ps1` 写的是**模组自己**的
`src/main/resources/assets/smfcore/textures/item`（cobalt 还写 `block`），不是资源包。
它们因此**不在** `[post]` 数组里 —— `build-gt-pack.ps1 -Clean` 只删 `$PackRoot/assets`
（`tools/gt-pack-port.ps1:36-40`），碰不到 `src/`，所以产物不需要在重建链路里重跑。

## 三种移植模式

每个 port 脚本对每个物品独立判定，只可能出现三种结果：

- **`gt`** —— 格雷有这张渲染图。读 `.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/`
  下的 128×128 图，**先逐块证明每个 8×8 方块内部同色，否则 throw**（`Test-CleanUpscale`，
  防止把用户手绘的图当放大图降采样），再用 `(x*8, y*8)` 采样回 16×16。这是唯一无损路径。
- **`tint`** —— 格雷没这张图但有材料。取图标集（icon set）的遮罩图，按 tintindex 分层上色：
  layer0 乘主色、layer1 乘副色、layer2 原样（`getLayerARGB` 越界返回 -1，即白色）。
- **`keep`** —— 格雷连材料都没有。保留 MI 原画，**不写盘**。`modern_industrialization` 的
  `blastproof_alloy` 等几个就是这样，它们不在移植范围内。

三个 `port-smfcore-*` 不按这三种判定：它们管的是模组自己那几个 id，用
`Down` / `Ore` / `Block` / `Raw` / `White` / `Blend` / `Bit` 七种 **Mode**。
cobalt 用 `Down` / `Ore` / `Block` / `Raw` / `White` 五种；annealed copper 只用到 `Down` 与
`White`；`port-smfcore-items.ps1` 用 `Down` / `Blend` / `White` / `Bit` 四种。

## `tools/material-alias.ps1` 是共享模块

16 个 `port-*.ps1` dot-source 它（ore / raw-block / storage-block 三个批量脚本是它的原始用户）。
它只有四件事，**改这里等于改全部 16 个脚本**：

- `$MaterialAliases` —— MI 名 → 格雷名，只允许三条：
  `aluminum → aluminium`（美/英拼写同一金属）、`superconductor → niobium_titanium`
  （格雷的超导线圈就用铌钛合金）、`plutonium → plutonium_239`（格雷只存分离同位素，MI 配方按
  239 建模）。**绝不折叠其它**：`lignite_coal` vs `lignite`、`uranium` vs `uranium_238`
  是不同东西的不同名字。要加条目就一条一条加，并写清理由。
- `ConvertTo-GtColour` —— `[Convert]::ToInt64($Hex,16) -band 0xFFFFFF`。格雷的 aluminium 写成
  7 位字面量 `0x756ac9c`，Java 用 `| 0xFF000000` 打包，真正生效的是低 24 位 `0x56AC9C`。
  不 mask 就会静默读成前六位，颜色全错。
- `$IconSetParents` —— `MaterialIconSet.java:13-36` 的继承树。不带的 set 沿父链走到第一个
  真有该遮罩的 set，父链的图才是游戏真正画的（monazite 是 `DIAMOND`，diamond 没有
  `block.png`，实际取 `shiny`）。
- `Get-MaterialIconSet` / `Resolve-IconSet` —— 正则
  `'\.iconSet\(\s*(?:MaterialIconSet\.)?([A-Z0-9_]+)\s*\)'`。**前缀可选是硬要求**：常量是静态
  导入的，只匹配带前缀的写法会把 653 个材料全判成 `dull`，于是每个都烘错白色模型。

## 参数契约（27 个脚本，主契约一致）

```powershell
[string[]] $Name, [switch] $WhatIf, [switch] $List      # 单物品脚本
[string[]] $Name, [switch] $WhatIf, [switch] $Discover, [switch] $All   # 三个批量脚本
[ValidateSet('dust','tiny','crushed')] [string] $Kind   # port-dusts
[ValidateSet('plain','hot')] [string] $Kind             # port-ingots
[ValidateSet('wire','fine')] [string] $Kind             # port-wires
[ValidateRange(0.0,1.0)] [double] $SecondaryAlpha = 1.0  # port-raw-blocks
[switch] $Strict                                        # port-storage-blocks
[switch] $Restore                                       # port-buckets / port-fluids / 三个 port-smfcore-*
[switch] $UseGtBody                                     # port-buckets（仅供比较，非默认）
```

- **没有 `-All` 的脚本一次都不写盘**，只打印发现结果。批量脚本不加 `-All` 等于干跑。
- `-WhatIf` 走完整计算与校验、只跳过落盘，所以它是安全的验收姿势。
- `-List` 是**纯报告**：`Save-Png` / `Backup-File` 在 `$WhatIf` 或 `$List` 时直接 return
  （早期 `port-buckets` 的 `-List` 会落盘，踩过一次）。
- `-Restore` 有三种语义：
  - `port-buckets` 从 **MI jar 原字节**写回原画（jar 是唯一真相）；
  - `port-fluids` 是**删掉 `textures/fluid/*.png`**（该目录本来不存在，包里没有 MI 原画可还原）；
  - 三个 `port-smfcore-*` 从备份根**还原自己产出的那几个原件**
    （`%TEMP%\port-smfcore-cobalt-before\src\main\resources\...` 12 个 /
    `...-annealed-copper-before\...` 2 个 / `...-items-before\...` 1 个），不删任何东西。
- 备份统一进 `%TEMP%\<任务名>-before\`，**路径必须带来源根**（`<mod>/` vs `<pack>/`）。

## `build-gt-pack.ps1` 的 `[post]` 数组

`-Clean` 会用 `CTMI.zip` 重建 `assets/`，所有 port 产物随之消失，所以每个 port 脚本都必须在
`[post]` 里重跑一遍。该数组共 **55 条**（实测正则 `'([^']+\.ps1[^']*)'`）：
**25 条 `build-*` + 2 条其它 builder（`tint-casings.ps1`、`recolor-replicator.ps1`）
+ 28 条 `port-*`（24 个脚本，dust/ingot/wire 各多跑一个变体）**，顺序有意义：

> **三个 `port-smfcore-*.ps1` 不在这个数组里，这是对的。** 它们只写
> `src/main/resources/assets/smfcore/`，而 `-Clean` 只 `Remove-Item` 掉 `$PackRoot/assets`，
> 从不碰 `src/`。把它们塞进 `[post]` 只会让每次重建都无谓重写模组文件。将来若有别的脚本开始写
> `src/`，判定标准是同一条：看 `-Clean` 会不会抹掉它的产物。

- `port-ores` / `port-raw-blocks` / `port-storage-blocks` 必须带 `-All`，否则只打印。
- `port-dusts` 跑三次：默认、`-Kind tiny`、`-Kind crushed`（三者用不同的遮罩对）。
- `port-ingots` 跑两次：`-All`、`-Kind hot -All`。
- `port-wires` 跑两次：默认（借电压线圈）、`-Kind fine`。
- `port-doped-silicon` 依赖 `port-plates` 已经写出 `silicon_plate.png`，那是它的画布。
- `port-buckets` 读 MI jar 自己的桶原画取液体色相，与前面任何一条都无依赖。
- `port-fluids` 是最后一条：它也只读 MI jar（取帧数与 `<id>` 表）与 `.refer` 的格雷白模 /
  custom still，与前面任何一条都无依赖；它写 `textures/fluid/`，与桶写 `textures/item/` 互不重叠。
- 条目格式是字符串 + `-split '\s+'` 解析，**命名参数必须装进 hashtable 再 splat**：
  直接 splat 数组是按位置绑定的，`-All` 会落进第一个 `string` 形参而静默失效。

## 电池：`port-batteries.ps1`（2026-11-13 口径）

格雷的电池是**八帧充能动画**：
`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item/mv_cadmium_battery/1.png`
~ `8.png`。八帧之间**恰好 13 个像素变化**，位置固定：

```
(7,7) (8,7) (6,8) (7,8) (8,8) (5,9) (6,9) (7,9) (4,10) (5,10) (6,10) (4,11) (5,11)
```

1.png 这 13 px 全是暗栗色 `18,1,10`，逐帧被点亮成 `174,151,140`(6px) / `199,172,168`(5px) /
`227,215,213`(2px)，**8.png 是点满的那一帧**。壳 57 px 灰、机体 32 px 紫、暗栗边 10 px，
八帧完全不动。

用户定稿口径：**只取第 8 帧，不做动画**，只把这 13 px 换成对应材料粉的配色。
依据是 MI 的 `models/item/cadmium_battery.json` 是纯 `minecraft:item/generated` + 单个 `layer0`，
没有充能谓词，画什么玩家就一直看到什么。

上色方式是**亮度模板**（与 `build-tanks.ps1` 同法）：粉调色板最亮色 = 缺口最亮档的颜色，
另两档按各自亮度比例缩放。**不能把缺口拉伸到整条粉调色板** —— 镉的最暗档 `34,13,27`
亮度只有 21，比它身处的紫色机体（亮度 81.7..128.4）还暗，缺口会变成一个「洞」。

脚本内三条硬校验：缺口必须恰好 13 px、保留像素必须恰好 99 px（57+32+10）、缺口重绘后对源亮度
单调。收尾还检查这五个 id 没有 `.png.mcmeta` —— 那是动画唯一的回魂路径。

## 桶：`port-buckets.ps1`（2026-11-14 口径）

MI 有 72 张流体桶，包内原本一张都没有。格雷画了 434 张，**平铺在
`.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/` 根目录**（不是 `textures/item/`，
早先按 `textures/item/` 找会得出「格雷没有桶」的错误结论）。434 张全是 128×128 且**都是干净的
8× 整数放大**，可无损降到 16×16。

- **alpha 掩码两侧逐格相同**：格雷 83 件 low band（气体）/ 351 件 high band（液体），
  MI 18 件 / 54 件分别对上，一格不差。所以掩码不是移植内容，移植的是**液体**。
- 每桶都是 146 opaque = **118 桶身 + 28 液体**。格雷的 118 桶身在整组内完全不变（每掩码一套
  固定桶身，tone ladder `52,113,148,166,213,252`）；**MI 的桶身与它逐格 RGB 全不同**
  （4152 个 body 格 0 命中，steam 也只对上 2/146），是同一 luminance skeleton 的另一种画法。
  所以**桶身保留 MI 原画不移植**，只换液体。
- **MI 只画 24 个液体格**，格雷多 4 格（沿内壁下滴）：GAS 多的 `5,6 5,8 5,9 6,9`、
  FLUID 多的 `9,6 10,6 10,7 10,9`。这就是「移植」真正多出来的信息量。
- 格雷液体的 28 格**不是固定亮度秩**：low 组 83 件有 10 种排序（最常见覆盖 64 件），
  high 组 351 件有 61 种（最常见 107 件）—— 按秩映射会画错，必须用**白模**
  （每格相对亮度，各自除以本桶最亮液体格后取组均值），脚本里 `$LowModel` / `$HighModel`
  两组常量就是它，**不要手改数值**。
- 色相取 **MI 自己该桶的最亮彩色像素**，不抄格雷。同名同掩码 34 对里 14 对色相冲突
  （argon 格雷绿 / MI 品红、deuterium 格雷黄 / MI 紫…），照搬会丢掉 MI 的材料色彩家族。
  `steam` / `high_pressure_steam` / `synthetic_oil` / `synthetic_rubber` 四件全灰（nCol=0），
  回落到最亮液体格，保持灰白液体的观感。

脚本硬校验：jar 里必须恰好 72 张桶、每桶 opaque 必须 146、掩码必须命中两个模板之一、
模板必须逐像素证明是干净 8× 放大、模板 MD5 不符即 throw；写出后复核 opaque=146 / liquid=28 /
body 未变=118 / 彩色液体不得变灰。`-Restore` 从 **jar 原字节**写回 MI 原画
（jar 是唯一真相，不依赖备份目录），往返已验证：`port → restore → re-port` MD5 完全还原。

模板 MD5：`steam_bucket.png` `88A28975C2E212721164BA5E0E4B6315`（1071 B）、
`sulfuric_acid_bucket.png` `0A85CE51D9977875645891C921F8E423`（1141 B）、
`argon_bucket.png` `50C1B000A058D1025B83D5B44A1C2465`（1095 B）、
`diesel_bucket.png` `E25753C3665C642E77B1D195DCB82754`（1145 B）。

## 流体 still：`port-fluids.ps1`（2026-11-14 口径）

MI 的流体**没有**运行期着色。`MITextures.registerFluidTextures` 在 datagen 时就把
`textures/fluid/template/<family>.png` 用 `TabulatedColoramp` 上色、`setAlpha(opacity)` 拍平，
成品直接进 jar；`MIFluidType.initializeClient` 只覆写 `getStillTexture()`（懒算
`fluid/<id>_still`）和 `getFlowingTexture()`（永远返回水的 flowing），**不覆写 `getTintColor`
⇒ tint 恒白，颜色必须在 PNG 里**。所以这活只能在资源包里把成品像素画出来，不能像格雷那样靠
顶点色相乘。

格雷反过来：`FluidBuilder.determineTextures` 沿 `MaterialIconSet` 父链找
`textures/block/material_sets/<set>/<liquid|gas|plasma|molten>.png` 当白模，
`determineColor` 把 `material.getMaterialRGB()` 写进 tint。**`.customStill()` 是双重的例外**：
`textures(true)` 会顺手 `isColorEnabled = false`，于是 tint 恒 `INFER_COLOR`（0xFFFFFFFF，等于
不着色），纹理按原样画。⇒ 判一条 GT 流体走哪条路，只看它的 `FluidBuilder` 里有没有
`customStill()`；有就逐字节复制 `textures/block/fluids/fluid.<name>.png`，没有就 `白模 × 材料色`。

- **白模只有 5 个**：`dull/{liquid,gas,plasma,molten}.png` + `fluid/liquid.png`。`fluid/` 下只有
  `liquid.png`，所以 FLUID 链上**只有 liquid 能命中，gas/plasma/molten 全回落到 dull**。
  `MaterialIconSet` 的父链已整份抄进脚本常量 `$IconSetParent`（注意单参构造器是
  `this(id, DULL)`，`FLUID` 和 `FINE` 的父都是 DULL，「root」注释只对 DULL 成立）。
- **iconSet 默认值**（`Material.verifyInfo`）：有 DUST/INGOT/POLYMER → DULL；否则有流体 → FLUID；
  否则 DULL。所以有粉尘又有流体的材料走 dull 白模。
- **材料色默认 `0xFFFFFF`**（`verifyInfo`：`colors.getInt(0) == -1` 且没 `colorAverage()` 就置白）
  ⇒ 没写 `.color()` 的材料 tint 等于不着色，白模原样输出。
- **FluidBuilder 里的 `.color()` 不是材料色**：`liquid_oxygen` 是 `0x6688DD`，而 oxygen 的材料色是
  `0x4CC3FF`。脚本用 `Remove-FluidBuilderChains` 先把 `new FluidBuilder()…` 整条链抹成 `<FB>`
  再找 `.color(0x…)`，否则会拿错色相。
- **帧数沿用 MI 自己的**（多数 32 帧、steam 家族 16 帧、soldering_alloy 20 帧），这样包内已有的
  `<id>_still.png.mcmeta`（70 个 `frametime:2`、helium_plasma 是 `frametime:1`、
  soldering_alloy 是 426 B 的 40 帧 ping-pong）继续匹配；格雷源帧数不同时按
  `sf = floor(f * src / mi)` 重采样。**脚本绝不写 `.mcmeta`**。
- **只写一个目录**：`assets/modern_industrialization/textures/fluid/*.png`。不碰 item / block /
  models，也不碰 `textures/fluid/template/`（那是 MI 的，留着给 datagen 兜底）。
- 匹配三条：同名 exact（37）、`$Alias` 6 条同物异名（`crude_oil→oil`、`biodiesel→bio_diesel`、
  `boosted_diesel→cetane_boosted_diesel`、`plant_oil→seed_oil`、`nylon→polycaprolactam`、
  `molten_redstone→redstone`）、以及存储键（`<x>_plasma` / `liquid_<x>` 反查材料，实测只命中
  `helium_plasma`）。**实跑 44 PORT / 28 SKIP**（23 张逐字节复制 + 21 张白模 × 材料色）。
- 28 条 SKIP 全部保留 MI 原纹：26 条格雷材料表里**确实没有**这个材料（`acetylene` `acrylic_acid`
  `acrylic_glue` `chromium_hydrochloric_solution` `cryofluid` `diethyl_ether` `heavy_water`
  `heavy_water_steam` `high_pressure_*` 四条 `manganese_sulfuric_solution`
  `platinum_sulfuric_solution` `purified_platinum_sulfuric_solution` `raw_biodiesel`
  `raw_synthetic_oil` `shale_oil` `steam_cracked_*` 三条 `styrene_butadiene` `sugar_solution`
  `sulfuric_crude_oil` `synthetic_oil` `synthetic_rubber`），另加 2 条有材料无流体
  （`caprolactam`、`sodium_hydroxide` 在格雷只有粉尘）。**`molten_redstone` 是 PORT**：
  redstone 是 ROUGH→FINE→DULL 链，DULL 上确实有 `liquid.png`，所以它拿到 dull/liquid × `FF0000`。
  早先「ROUGH 链没有 liquid 白模」的判断是错的 —— 父链终点 DULL 有。
- `-Restore` 删掉该目录下全部 `*.png`（目录本身留着）。备份走
  `%TEMP%\port-fluids-before\modern_industrialization\textures\fluid\`，重名加 `.prevN`。

硬校验：输出必须 `16 × miFrames*16`、帧数必须等于 MI 的、逐像素与「tint(白模) 重采样」比对
mismatch 必须为 0、不透明像素不得为 0；任一条不符就 `FLUID PORT FAILED` 并 `exit 1`。
实测 44 张合计 213 969 B，幂等复跑 `same=44 changed=0`，`-Restore → 重跑` 逐文件 MD5 还原。

## smfcore 自家物品（三个 `port-smfcore-*`）

### cobalt（2026-11-15 口径）

**唯一写模组、不写资源包的一个**。管 12 个 smfcore 纹理：`raw_cobalt` `cobalt_dust`
`cobalt_tiny_dust` `cobalt_ingot` `cobalt_nugget` `cobalt_plate` `cobalt_ore`
`deepslate_cobalt_ore` `cobalt_block` `raw_cobalt_block` `cobalt_double_ingot`
`cobalt_large_plate`。产物全部落在 `src/main/resources/assets/smfcore/textures/{item,block}`；
blockstate 与 item model 本来就齐全（4 个 `{ "variants": { "": { "model": "smfcore:block/<id>" } } }`
+ 8 个 `minecraft:item/generated` 单 `layer0`），**一个 JSON 都不用改**。

**`.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/` 根目录的 9210 张 128×128 平铺不是 sprite。**
三条铁证：① 所有 block/ore 图共用同一张圆形 alpha 掩码（`cobalt_block` / `cobalt_ore` /
`almandine_ore` / `raw_cobalt_block` 逐字符相同）；② `cobalt_block.png` 沿 y=64 的 R 值先升后降，
球形明暗；③ 格雷源码里 `MaterialBlockModelGenerator` + `GTDynamicResourcePack` 在**运行时**按
`MaterialIconType` 造 blockstate/model，纹理只有 `material_sets/<set>/` 下的灰阶掩码，
**没有任何每材料的 ore/block PNG**。早先拿它当 sprite 切 tile 3,3 的做法（`Tile` 模式）已被删除。

五种 Mode 归成三类源：

- **`Down`**（6 件 item）—— 那张预览图对 item 恰好是**干净的 8× 最近邻放大**，`Test-Clean8x`
  逐像素证明每个 8×8 方块内部同色后，按 `(x*8, y*8)` 采样即无损复原 16×16。
- **`Ore` / `Block` / `Raw`**（4 件 block）—— 按格雷运行期的合成公式重放：
  `ore = 原版石底 + tint(dull/ore, P) → Blend-Over(tint(dull/ore_layer2, S))`；
  `storage block = tint(dull/block, P) → Blend-Over(tint(dull/block_secondary, S))`；
  `raw ore block = tint(metallic/raw_ore_block, P) → Blend-Over(tint(..._secondary, S))`。
  这正是 `port-ores` / `port-storage-blocks` / `port-raw-blocks` 已烘进包里的配方，且已逐像素验证。
  石底取 `tools/_vanilla/{stone,deepslate}.png`，所以 smfcore 的钴矿不会成为全项目唯一用格雷
  深灰石底的矿石。
- **`White`**（2 件）—— `cobalt_double_ingot` / `cobalt_large_plate`。格雷没有双锭，大板是
  dense plate 遮罩，两者都没有 16×16 成品，所以走**白模 × 色阶**，与包内其它 MI 材料同一套配方。
  - 白模 = **包自己的** `modern_industrialization:aluminum_double_ingot` / `aluminum_large_plate`，
    即玩家实际看到的那张。它同时提供 alpha 掩码（形状）与亮度场（明暗）。
    这两个文件**只读不写** —— 归 `port-double-ingots` / `port-large-plates` 管。
  - 色阶 = `gtceu:cobalt_ingot.png`（8 色 `0B0B1E 15153C 19194A 232368 2E2E8C 3A3AB4 4747DF 8F8FF9`）
    / `gtceu:cobalt_plate.png`（7 色，少 `19194A`），从 128×128 预览每 8 像素采样读出。
  - 合成 = 每个不透明像素的亮度在白模内归一化后**线性插值**进色阶（`Get-WhiteModelled`）。
    **必须是插值而不是取秩**：白模有 22 / 8 个色阶而钴色阶只有 8 / 7 档，取秩会把明暗量化成几个
    平档、把白模的光抹掉。实测秩索引得 7 色（双锭）/ 7 色（大板），插值得 19 色 / 8 色。
  - 大板的白模为什么不用掩码重放：重放格雷 `dull/plate_dense{,_secondary,_overlay}` × aluminium
    两色能**逐字节复现**包内 `aluminum_large_plate.png`（260 B，
    MD5 `0A33C66FED0C1BCF89D3DB07C79685A9`），所以直接读包图等价，且只留一个真源。

材料色每次运行都从
`.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials/ElementMaterials.java`
重读（`cobalt` 是 `.color(0x5050FA).secondaryColor(0x2d2d7a).iconSet(METALLIC)`），与脚本里硬编码的
`$ExpectPrimary = 0x5050FA` / `$ExpectSecondary = 0x2D2D7A` 比对，漂移就 throw，不静默重画。

**`METALLIC` 的父是 `DULL`，不是 `null`**：`MaterialIconSet.java:16` 是
`METALLIC = new MaterialIconSet(GTCEu.id("metallic"))`，而单参构造器是 `this(id, DULL)`。
metallic 只带 `raw_ore_block{,_secondary}.png`，所以它的 ore 与 storage block 走父链落到 dull。

实跑 12 件 0 problems（合计 3 792 B）。**幂等 `same=12 changed=0`**。
备份根 `%TEMP%\port-smfcore-cobalt-before\`，`-Restore` 可回滚。
**这 12 个 id 在 `tools/` 里没有第二个脚本碰**（已逐 id grep 确认）。

### annealed copper（2026-11-15 口径）

与 cobalt 同性质（写模组 `src/main/resources/assets/smfcore/textures/item`，不进 `[post]`），
但**只管 2 个文件**：`annealed_copper_rod` 与 `annealed_copper_large_plate`。
两个 id 在 `tools/` 里除本脚本外零命中，与 cobalt 那 12 个也**没有任何交集**。

- **`Down`（rod）** —— `annealed_copper_rod.png` 是 128×128 的**干净 8× 最近邻放大**
  （942 B，8 色 `732B1A 8C4329 A6613D BF8453 DBAD6D EFBE78 F3D1A1 F7E5CB`）。
  **轮廓会变**：smfcore 原画 52 个不透明像素，格雷 44 —— 这是映射的本意。
- **`White`（large plate）** —— 白模 = 包自己的 `modern_industrialization:aluminum_large_plate.png`
  （只读，归 `port-large-plates.ps1` 管，97 px 菱形 + 8 档亮度）；色阶 =
  `modern_industrialization:annealed_copper_plate.png` 的 8 色
  `692718 823F27 8F5435 9C6C44 C29A61 EFBE78 F3D1A1 F7E5CB`。
  合成同样必须是**插值不是取秩**（实测秩索引 7 色 / 插值 8 色）。轮廓也变：142 px 矩形 → 97 px 菱形。
- **两个见证互相校验**：`annealed_copper_plate` 在包内和格雷 `gtceu` 源里是两份独立文件，
  但调色板**逐色相同**。脚本每轮对这两份都跑 `Test-Palette` 并与硬编码的 `$ExpectPalette` 比对。

实跑 2 件 0 problems（合计 453 B）。`annealed_copper_rod` 193 B / 44 px / MD5
`90FC980A9A7700F182ED0921376D1CD5`；`annealed_copper_large_plate` 260 B / 97 px / MD5
`FB8B1E8502FCC803FBFCBDDF189C78D3`。幂等 `same=2 changed=0`。

### 散件收口点：`port-smfcore-items.ps1`（2026-11-15 口径）

cobalt 12 件、annealed copper 2 件各自成家之后，**剩下的散件不再各开一支** ——
每加一件就复制一份 500 行脚本是纯粹的重复。这个脚本就是那个收口点：`$Table` 一行一件，
显式列表无通配，目前八行：

| id | Mode | 来源 |
|---|---|---|
| `tungsten_carbide_dust` | `Down` | `gtceu:tungsten_carbide_dust.png`（128×128 干净 8× 放大） |
| `silicon_carbide_dust` | `Blend` | `mi:carbon_dust.png` + `mi:silicon_dust.png` 各 1/2 |
| `silicon_carbide_plate` | `White` | 白模 `mi:cadmium_plate.png`（包内）+ 色阶 `mod:silicon_carbide_dust.png` |
| `silicon_carbide_slab` | `White` | 白模 `mi:aluminum_plate.png`（包内）+ 色阶 `mod:silicon_carbide_plate.png` |
| `talonite_dust` | `Blend` | `mod:tungsten_carbide_dust.png` + `mod:cobalt_dust.png` + `mi:nickel_dust.png` 各 1/3 |
| `talonite_plate` | `White` | 白模 `mod:cobalt_plate.png` + 色阶 `mod:talonite_dust.png` |
| `talonite_drill_head` | `White` | 白模 `mi:aluminum_drill_head.png`（包内）+ 色阶 `mod:talonite_dust.png` |
| `talonite_drill` | `Bit` | 白模 `mi:aluminum_drill.png`（包内，杆身原样）+ 刀头色阶 `mod:talonite_drill_head.png` |

`Blend` 与 `White` 的所有输入都写 `root:file`：`mi` = 包内 `modern_industrialization/textures/item`、
`mod` = 模组自己的 `src/main/resources/assets/smfcore/textures/item`，由 `Resolve-SourcePath` /
`ConvertTo-SourceLabel` 解析。`talonite_plate` 是**第一个两头都在模组自己树里的 `White`**。

`White` 现在是一条**色阶链**：dust（`Blend` 产出）→ plate 的色阶 → slab 的色阶，以及
talonite_dust（`Blend` 产出）→ talonite_plate 与 talonite_drill_head 的色阶。每一环都硬编码钉住
（`$ExpectRamps` 九张表），任何一环漂了下一环立刻 abort。

- **`Down` 的唯一入口**：`Test-Clean8x` 逐像素证明每个 8×8 方块同色，否则 throw。
- **`Blend` 的唯一入口**：`Assert-SameMask` 要求**所有**源的不透明像素**逐一对应**，不同意即 throw。
  没有这道闸，等份平均会把一张图的边缘混进另一张图的形状里，产出第三种轮廓。
- **`Blend` 的每个输入都过 `Test-Palette`**：`talonite_dust` 三个源里有两个是别人脚本的产物
  （`cobalt_dust` 归 cobalt 脚本、`nickel_dust` 归 `port-dusts.ps1`），所以 `$ExpectRamps`
  从两张表扩到九张。上游被重绘要在这里炸掉，而不是悄悄挪色。
  `Test-Palette` 的报错按 key 拼（「the 'nickel_dust' ramp drifted」）。
- **1:1 融合没有口径歧义**：碳粉与硅粉把 88 个不透明像素排成**完全相同的亮度序**、8 个色阶
  **一一配对**，所以「逐像素平均」与「色阶逐档平均」在这里是同一个运算。
- **1:1:1 同理无歧义**：三源亮度秩 `mismatches=0/88`、各 8 档一一配对、每档像素数相同
  （`17/14/19/3/9/18/5/3`）。
- **`White` 的唯一入口**：白模供 alpha 与明暗，色阶只换色相 —— 逐像素亮度在白模内归一化后
  **线性插值**进色阶。`Test-Palette` 逐档比对 `$ExpectRamps`。
- **白模自己也钉色阶，不只是掩码**：白模同时供明暗，所以它被重绘（形状一像素不变、只换色阶）
  会悄悄重排每个下游 item 的明暗，掩码检查看不出来。`$ExpectWhite` 的每一条因此还带 `Ramp`：
  `mi:aluminum_plate` 8 档 `19332E … 8CB4C9`、`mi:cadmium_plate` 8 档 `220D1B … C5C5CC`、
  `mi:aluminum_drill_head` 8 档 `19332E … 6FA4C0`、`mod:cobalt_plate` 7 档 `0B0B1E … 8F8FF9`、
  `mi:aluminum_drill` **77 档**（铝合金刀头 48 色 + 杆身 28 个灰）。
  这张表的 key 是**带 `root:` 前缀的完整 spec**。
- **同一个材料、不同轮廓就要分开钉**：`mi:aluminum_drill_head` 与 `mi:aluminum_plate` 都是铝合金、
  都是 8 档，色阶前 7 档逐档相同，但**末档不同**（钻头 `6FA4C0`、板 `8CB4C9`），轮廓也不同
  （钻头 88 px 斜楔 / 掩码 `AF9EFD36…`，板 86 px / `9C75C736…`）。借了就会把板的末档明暗和轮廓
  一起带错。
- **`White` 的白模优先取包内那张**：`cadmium_plate` 四个版本并存 —— 包内 86 px / 8 色、
  `.refer` 源 97 px / 7 色（MI 自己的菱形）、MI jar 124 px / 66 色（另一套手绘）、
  GT `shiny` 掩码 86 px。玩家看到的是包内那张，所以白模取它。
- **`$ExpectWhite` 钉的是掩码 md5，不只是像素数**：`aluminum_plate`（格雷 `dull` 板形，
  md5 `9C75C736…`）与 `cadmium_plate`（格雷 `shiny` 板形，md5 `464F36C1…`）**都是 86 px / 8 色**
  —— 只比计数根本分不出谁是谁。两者实差 `6 / 256` 格：只有 aluminum 有的 `(8,12) (9,12) (11,11)`、
  只有 cadmium 有的 `(5,5) (6,5) (8,4)`，全在右上尖和左上肩。
- **`mod:cobalt_plate` 与包内板形不同**：87 px / 7 色，掩码 `D066D5EF…`，与包内 `iron_plate`
  的掩码**逐字符相同**（同属一组 87 px 板形），但与 aluminum/cadmium 的 86 px 差 6–7 格。
  所以 `talonite_plate` 的轮廓是 87 px。
- **plate 与 slab 不同形**：plate 用 `shiny`（86 px）、slab 用 `dull`（86 px），两者差 6 格。
  这是两次请求各自点名白模的结果，不是笔误。
- **`Bit` 是 `White` 的局部版：只重绘刀头，杆身逐字节照抄**。整张 `White` 会把 32 px 钢制杆身
  也一起染成紫，而钻头的杆身本来就该是 MI 自己的灰。做法：
  1. **刀头掩码现算**：`Get-BitMask` 取白模里 `chroma = max - min > 25` 的像素
     （`$ExpectBit` 的 `Threshold = 25`），得 **69 px / mask md5
     `138411783855192AF43D0D0D27E025E9`**。这个口径复刻 `tools/port-drills.ps1` 的并集口径
     （那只脚本对 7 张 jar 源取 chroma 并集建 lobe 掩码），但**单张图不能照抄并集数字，只能现算**。
  2. **lobe 内**：亮度在白模的 **lobe 区间内**归一化（`$ExpectBit.LumLo/LumHi` 钉
     `45.1114 .. 154.7538`），再线性插值进 `mod:talonite_drill_head.png` 的 8 档。
     alpha **用白模自己的 `$c.A`，不是 255** —— lobe 里有一个 alpha=27 的软边像素 `(0,2)`。
  3. **lobe 外**：`$White.GetPixel` 原样写回，连 alpha 一起（杆身那 32 px 里有 alpha=253 的）。
  4. 白模本身已被 `port-drills.ps1` 镜像成朝左上（首行 `##..............`），**这里不再额外镜像**。
- **`$ExpectWhite` 对 `mi:aluminum_drill.png` 要写 77 档全表**：铝合金刀头 48 色 + 杆身 28 个灰，
  77 个色阶亮度**无并列**（min gap 0.0066），所以整张表就是一份指纹。`Opaque=101` / `Colours=77` /
  `Mask=76404F5CE0AFEC4B23DDD9315AC9C26B`。它与 `mi:aluminum_plate`（8 档）虽同属铝色系也绝不能互借。
- **归属互斥是强制检查，不是注释**：`$FamilyScripts` 列出 cobalt / annealed copper 两支，
  运行前 `Assert-NoSharedOwnership` 把 `$Table` 每个 id 到那两份脚本正文里搜一遍，命中即 throw。
- 备份根 `%TEMP%\port-smfcore-items-before\`（带 `src\main\resources\...` 来源根）。

实跑 8 件 0 problems（合计 2190 B）。幂等 `changed=0`。五件 `White`/`Bit` 都用 Pillow 独立复算：
`differing=0/256`、`maxDelta=0`、alpha 对各自白模 `mismatch=0/256`、亮度序 `inversions=0`。
`talonite_drill_head` 的 8 档输出每档像素数与白模**逐档相同（9/13/17/15/14/11/7/2）**；
`talonite_drill` 的 59 色 = 69 px lobe 插值出的紫（27 个新档）+ 32 px 杆身原封不动的 28 个铝灰
—— 两批色相不重叠，所以 `lobe px still carrying alu colour: 0` 是有效的独立证据。
slab 的输出色阶只有首尾两档等于 plate 的端点，中间 6 档是 aluminum 白模自己的明暗插值出来的，
这就是「插值而不是取秩」的直接证据。

**新增散件请在这里加一行，不要新建脚本。**
