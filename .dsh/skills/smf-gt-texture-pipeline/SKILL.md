---
name: smf-gt-texture-pipeline
description: 改 SMF-core 的资源包、方块连接纹理（smfcore:gt_ctm）、MI 机壳模型或跑 tools/build-*.ps1 之前使用。覆盖模型 JSON 契约、render_type 与上下盖/active/emissive 键、大图格子语义、gtceu 命名空间的 CTM 陷阱、athena 槽位、备份与隔离区规则、validate-gt-pack.ps1 的验收口径。
---

# 纹理与资源包流水线

本项目有**两条并行的纹理线**，不要混：
**方块线**（连接纹理 + 机壳，本文）与**物品线**（`tools/port-*.ps1`，见 skill `smf-gt-item-port`）。
机器前面板是第三条（见 skill `smf-gt-machine-faces`）。

## 资源包在哪

- 资源包根：`run/resourcepacks/GregTech-Refreshed-SMF/`，覆盖四个命名空间：
  `modern_industrialization` / `smfcore` / `extended_industrialization` / `industrialization_overdrive`。
- 同目录还有 `run/resourcepacks/CTMI.zip`（14 006 395 B），与 `.refer/CTMI` 是同一套东西的两份。
  `.refer/CTMI` 是**解包参考**（`assets` + `pack.mcmeta` 131 B + `pack.png` 2 255 203 B，
  3 个命名空间、1327 个 png、31 个 athena blockstate），**没有 `smfcore` 命名空间**。
- **一个脚本只管理它自己产出的文件。** 历史上把多个物品塞进同一张映射表，跑一次就覆盖了别人
  （含用户手改）的产物。不要把某工具的条目并进另一个工具的表。
- 动手前把目标备份到 `%TEMP%\<任务名>-before\`，**备份路径必须带来源根**
  （`<mod>/` vs `<pack>/`，脚本类还要带 `tools/`），否则同名相对路径会互相吞掉，回滚点失效。
  历史上就是这样**永久丢失了用户手绘的两块 CTM tile**。

## `smfcore:gt_ctm` 模型契约

`src/main/java/com/smf/core/client/model/gtctm/` 下的几何加载器让本模组直接渲染格雷的 32×32
连接纹理大图，资源包放原图即可，不再需要切成 athena 的五张碎图。模型 JSON：

```json
{
  "parent": "minecraft:block/block",
  "loader": "smfcore:gt_ctm",
  "textures": {
    "all":      "<namespace>:block/<id>",
    "particle": "<namespace>:block/<id>",
    "ctm":      "<namespace>:block/<id>_ctm"
  }
}
```

- 可选键：`render_type`（`minecraft:solid|cutout|cutout_mipped|translucent`，其余值会 throw）、
  `top` / `top_ctm` / `bottom` / `bottom_ctm`（上下盖单独一套图）、`active` / `active_ctm`
  （`active=true` 变体的第二层）、`emissive` / `emissive_ctm`（满亮发光层）。
  未声明的键一律当「没有这一层」，不会有隐性默认图。
- **`parent` 必须写**，否则拿不到 display 变换，手持时显示成一个巨大方块。
- **用了 `loader` 的模型不能当物品模型用，也不能让物品模型继承它。** NeoForge 烘焙物品模型时取
  父模型的 `BlockModel#getElements()`，带自定义几何的模型返回空列表
  （`BlockModel: if (customData.hasCustomGeometry()) return Collections.emptyList();`），
  于是物品烘出 0 个 quad，手上和物品栏里彻底看不见。每个改用 `smfcore:gt_ctm` 的方块都必须在
  资源包里额外放一个纯方块 `models/item/<id>.json`：

  ```json
  { "parent": "minecraft:block/cube_all",
    "textures": { "all": "<namespace>:block/<id>" } }
  ```

  漏了这个，物品会回退到模组自己的模型（例如 MI 线圈的 `cube_column`，看起来像「没换过」）。

## `gtceu:` 命名空间的 CTM 陷阱（最容易踩）

**`textures` 里绝对不能出现 `gtceu:` 命名空间的贴图。** 格雷会对任何采样了带
`{"gtceu":{"connection_texture":…}}` mcmeta 贴图的模型执行 `ModelEventHelper.onModifyBakingResult`，
把整个烘焙模型替换成它自己的 `CTMBakedModel`；该包装器不保留传入的 `ModelData`，MI 于是拿不到
`MachineModelClientData`，`frontDirection` 回落到 NORTH，机器正面 overlay 被贴到北面
（玩家站南面就看到背面）。

正确做法：把格雷的基础贴图与大图**逐字节复制**进资源包，用本包命名空间引用。
同理，**不要给 smfcore 自己的纹理加 `connection_texture`** —— 一旦声明，`CTM_SPRITE_CACHE`
就会收它，`shouldWrap` 变真，又会走到上面那条路。

## 大图格子语义（已由 `CTMMeshBuilder` 源码定案）

`h` = 该象限水平侧邻居连通、`v` = 竖直侧、`d` = 对角。

| 条件 | 取哪格 |
|---|---|
| `!h && !v` | 普通图对应象限 |
| `h && v && d` | 大图 `(row, col)` |
| `h && v && !d` | `(row + 2, col + 2)` |
| `h && !v` | `(row, col + 2)` |
| `!h && v` | `(row + 2, col)` |

格子像素矩形 `x = 8 * col`、`y = 8 * row`。**`row` 是竖直象限、`col` 是水平象限**，
写反就会出现「边框跑到墙中央」。

- 连通判定走 `GtCtmSurface.keyOf(...)` 的**表面键**而不是方块身份：机器方块回报自己的 casing，
  普通方块回报模型 casing 或方块 id，因此机壳墙能穿过机器继续连接。
- 半透明方块（`tempered_glass`）：`CONNECTIONS` 的 bit 48..53 记录「该面正后方的方块是否同一表面」，
  `getQuads` 命中就返回空表 —— 不剔除的话玻璃墙每条缝都会把边框画两遍。渲染层仍由
  `ItemBlockRenderTypes.setRenderLayer(..., RenderType.translucent())` 决定（`SMFCore.kt`），
  `IBakedModelExtension#getRenderTypes` 默认就查它，不用另写。
- MI 的机器外壳取自 `models/machine_casing/<casing key>.json`（`MachineBakedModel.getCasingModel`），
  想让机器也带连接纹理就写这个文件，**不要改 `blockstates/`**。不是机壳的方块（线圈、玻璃）
  绝不能写这个文件 —— MI 永远不会去加载它。

## `tools/build-gt-ctm-casing.ps1`

表驱动，支持 `-Name` / `-WhatIf` / `-MachineShell plain|ctm`。
`-MachineShell plain` 是应急回退，把机器外壳钉回纯 `cube_all`。

新增一个方块只需在 `$Table` 加一行（`Ns` 命名空间 + 格雷源路径 + 两个 MD5）。
**`Ns` 必须是方块自己的命名空间**：MI 机壳写 `modern_industrialization`，`smfcore` 的方块
（如 `tempered_glass`）写 `smfcore`。

`IsMachineCasing` 这个标志只决定**本脚本**是否写/期望 `models/machine_casing/<id>.json` ——
别的脚本（如 `build-fritting-face.ps1`）可以自己拥有那个文件。

## 旧的 athena 五块方案

`athena:loader` + `athena:ctm` + `ctm/0..4.png`。**槽位语义容易写错**：athena 按
`particle=0, empty=1, center=2, vertical=3, horizontal=4` 取图；若按
`empty, vertical, horizontal, center, particle` 的顺序写盘，墙内部方块（取 `empty`）拿到的
其实是「左右边框」那张，于是墙体内部出现竖线。**能用 `smfcore:gt_ctm` 的方块优先迁移。**

`.refer/CTMI` 里那 31 个 athena blockstate 是格式参考，不直接拷进本包。

### 遗留：EI 的 8 个 athena blockstate

`assets/extended_industrialization/blockstates/` 下仍走 athena 的恰好 8 个：
`aluminum_tesla_winding`、`annealed_copper_tesla_winding`、`copper_tesla_winding`、
`electrum_tesla_winding`、`superconductor_tesla_winding`、`large_configurable_chest`、
`polished_silver_machine_casing`、`steel_plated_bricks`。
**等用户逐个点名再迁，绝不批量**（用户明确要求过）。能迁的优先迁到 `smfcore:gt_ctm`。

## 验收与隔离区

- 收尾必跑：
  ```powershell
  .\tools\validate-gt-pack.ps1
  ```
  期望以 `VALIDATION PASSED` 结束；恒有 1 条良性警告（`gravichestplate` 不在包内）。
  **PowerShell 7 与 5.1 都能跑。** 7 下早先会崩在 `Read-Json`：
  `Could not load type 'System.Web.UI.WebResourceAttribute' from assembly 'System.Web, Version=4.0.0.0'`。
  根因是脚本原本靠 `System.Web.Extensions` 的 `JavaScriptSerializer` 读 JSON（5.1 的 `ConvertFrom-Json`
  不接受 `"athena:loader"` 这种含冒号的键），而该程序集的类型转发在 .NET Core 上断了。
  现在 `$PSVersionTable.PSVersion.Major -ge 6` 走 `ConvertFrom-Json -AsHashtable -Depth 128`，
  低版本仍走老序列化器；两条分支都返回带 `ContainsKey` 的字典，调用点无需区分。
  **改 `Read-Json` 时别只保留一条分支** —— 两条都留才是跨版本可跑的原因。
- **`tools/.ignore/` 是隔离区，不是删除区。** 一次性探针（`_probe-*` / `_diag*` / `_read-*` /
  `_check-*` / `_analyze-*` / `_verify-*`）用 `tools/quarantine-oneoffs.ps1` 搬进去：默认干跑，
  `-Apply` 才落盘，`-List` 只打印两份名单。每个文件先备份到
  `%TEMP%\quarantine-oneoffs-before\tools\`（带 `tools` 这一层来源根）再做 SHA256 双向比对，
  最后才移动。脚本只认 `$OneOffs` 名单，不做通配扫描，所以任何 `build-*` / `port-*` 都不会被
  顺手带走；移动前还会 grep 其它脚本，被引用的直接跳过并报出引用者，并且逐个判定脚本是怎么找
  输入的：`$PSScriptRoot` 会随移动失效（标 BROKEN）、带必填参数的要重新给参数、绝对路径不受影响、
  裸相对路径只依赖 cwd（从仓库根跑即可）。`tools/.ignore/README.md` 只写一次，之后人工改的内容
  不会被覆盖。
  **两波已搬**：11-14 04:13 的 12 个（11 探针 + 被取代的 `_cleanup-oneoffs.ps1`）、
  11-14 04:50 的 17 个桶取证脚本（`_probe-bucket-*.ps1` 与 `_probe-buckets-2.ps1`，
  它们量出的每个数都已进 `port-buckets.ps1` 与 skill `smf-gt-item-port` 的桶小节）。
  再建新探针时**顺手就把名字加进 `$OneOffs`**，否则它会一直留在 `tools/` 根。
  **绝不能搬**：`_vanilla/`（六脚本的源图）、`_palette_*.png` 与 `_analog_circuit_palette.png`
  （电路脚本自己 seed 的调色板缓存）、`_ref_*_gate_frame0.png`（`build-not-gate.ps1` 缺了就 throw）、
  `_src_qubit.png`（`build-qubit-ripple.ps1` 的源缓存）、`_jetpack_gt16.png`
  （`gtceu:advanced_electric_jetpack` 的 128→16 无损降采样，是量过的证据，重建要重新推）。
  `_mi_ShapeSelection.java` / `_mi_LargeTank.java` / `_mi_renderer.txt` 是 javap 转储，
  既不是构建输入也不在任何脚本里出现，也不在名单内 —— 保持原地不动，只在报告里列出。
- **MC Asset MCP（`mc-asset` 那套工具）是「专用纹理工具」，不属于构建流水线。**
  不要把它接进 `tools/build-*.ps1`，也不要在一次调用里连带影响其他纹理：它只能针对**单张**文件
  按需使用（`preview_asset` 看 ASCII、`compare_assets` 做像素级比对、`tile_asset` 看接缝、
  `palette_asset` / `analyze_asset` 看色阶与 alpha），且写盘类操作（`transform` / `recolor` /
  `quantize` / `generate` / `mcmeta` / `pack init`）一律只在显式给出的**单个** `outputPath` 落盘，
  永不指回资源包目录。它与代码无关，不能替代 `validate-gt-pack.ps1` —— 它看不到模组与 athena 的
  `ctm_textures`，会把叠加式资源包里的正常引用报成 `PACK_BROKEN_REFERENCE`。

## 重建链路

`tools/build-gt-pack.ps1 -Clean` 会用 `CTMI.zip` 重建 `$PackRoot/assets`
（`tools/gt-pack-port.ps1:36-40` 只删 `$PackRoot/assets`，从不碰 `src/`），
所有产物随之消失，所以每个产出包内文件的脚本都必须在它的 `[post]` 数组里重跑一遍。
数组细节见 skill `smf-gt-item-port`。
