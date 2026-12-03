# 历史归档：session-3bff05fe 的 183 个压缩块（2026-11-05 20:45 → 2026-11-13 11:49）

来源：billion-context 中旧会话 session-3bff05fe-ee13-4c4a-bdda-46eec0ee1cd4 的 blocks 表（183 块，tier 1）。
覆盖区间：`AGENT.md` 最后一次真实更新（2026-11-05 20:45:52）之后，到 2026-11-13 11:49。
这一整段历史从未进过 `AGENT.md`，是「物品批量移植」整条线的原始记录。

用途：**查证**。想确认某个脚本为什么是现在这个样子、某个口径是谁在哪一轮定的，
在下面按 `## bNNN  时间  (seq 区间)` 搜关键词。规则看 `AGENT.md`，流水账看 `docs/worklog.md`，
本文件是这两者之间的取证底本。

---

## b110  2026-11-05 13:54  (tier 1, seq 6376-6419)

**主题**：冷冻机边框：改成抄格雷两条暗线

【用户原文（m08060）】`边框不要是纯色，带点颜色阶梯，你参考gtceu:frostproof_machine_casing连接纹理的边界深色边框，可不是单一颜色`
【第一版（被否）】把 `machine_casing_frost_proof_ctm.png` 第 23 行整行当调色板、绕边框环走一遍 → 4 个色调，但左右不对称且出现孤亮点 `131,169,186`（行 23 里位置 24 的 '4'）。
【用户纠正（m08109 原文）】`不行，我告诉你抄哪个，抄gtceu:frostproof_machine_casing的horizontal部分中间那根横暗线和vertical中间偏左部分那根纵暗线即可，太长了自己裁一节，不够自己靠色加`
## 实测（决定性）
- **横暗线 = 大图第 23 行**：horizontal 拼接格区域（行 16..31）的行均值只有 16（205.4，分隔亮线）、23（**108.3**）、24（204.2）、31（109.5）异常；31 是最外缘，故取 **23**。序列 `2112221110010112 2112221240010112`（32 个采样）。
- **纵暗线 = 大图第 21 列**：vertical 拼接格区域（列 16..31、行 0..15）的列均值里只有 21 是 **105.9**（16 是 207.7 分隔亮线、26 是 205.3、31 是 107.1 最外缘）。21 相对该 16 宽区域是偏移 5 → **中间偏左** ✓。行 0..15 序列 `2112221110010112`（16 个采样，与横暗线前 16 个完全相同）。
- 调色板 8 阶：`68,98,101`(0) / `82,110,115`(1) / `99,130,139`(2) / `114,148,162`(3) / `131,169,186`(4) / `143,183,204`(5) / `165,198,214`(6) / `190,215,227`(7)。
## 最终实现（`tools/build-freezer-overlays.ps1`）
```powershell
$CtmRowH = 23
$CtmColV = 21
$CtmColVSpan = 16
...
$seamH = @(); for ($bx = 0; $bx -lt $bmpCtm.Width; $bx++) { $seamH += $bmpCtm.GetPixel($bx, $CtmRowH) }
$seamV = @(); for ($by = 0; $by -lt $CtmColVSpan; $by++) { $seamV += $bmpCtm.GetPixel($CtmColV, $by) }
$edgeLen = $SquareLast - $SquareFirst + 1
function Select-SeamWindow { param([System.Object[]]$Seam, [int]$Len)
    if ($Seam.Count -lt $Len) { throw "seam has $($Seam.Count) sample(s), need $Len" }
    $start = [int][math]::Floor(($Seam.Count - $Len) / 2)
    return @($Seam[$start..($start + $Len - 1)]) }
```
上/下边都读 `$bandH`（左→右），左/右边都读 `$bandV`（上→下），**像素 k 对应第 k 个采样**（1:1，不重采样）。
实际取到的两段（各 10 个，均 3 个色调）：
```
H（上/下）：82,110,115  68,98,101  82  82  99,130,139  99  82  82  99  99
V（左/右）：99  99  99  82  82  82  68  68  82  68
```
## 结果
`bezel band : 3 tone(s) - H from row 23, V from col 21`；`vacuum_freezer` idle 187 B / running 3696 B；`large_vacuum_freezer` idle 187 B / running 3716 B；`outside 0 holes 0 bezel drift 0`；`round 49.1 -> 242.1`（蓝）/ `230.4`（钛）、`breathing 64.5 -> 242.1` / `63.7 -> 230.4`。`VALIDATION PASSED`，`Files 1604 / PNGs 1325 / JSONs 144`。
`AGENT.md` 第 199–206 行改成「row 23 / col 21 取中段逐像素复制」的描述（文件 17422 B）。删掉临时探针 `%TEMP%\show-freezer2.ps1`、`probe-frostproof-lines.ps1`、`probe-frostproof-ctm.ps1`。
## PowerShell 坑
- `[ref]$errs` 传给 `Parser::ParseFile` 前必须先 `$errs = $null`，否则 `无法将 [ref] 应用于不存在的变量`。
- 函数内读脚本级变量（如 `$screenTone`）靠脚本作用域即可，但显式传参更安全。
- ASCII 预览函数**不要**用默认参数 `-1` 当「无帧」哨兵：位置参数传负数会被拼成 `"-1-1-1..."`，`GetPixel` 抛 `InvalidCastFromStringToInteger`，整张图全是 `@`。


---

## b111  2026-11-05 13:54  (tier 1, seq 6423-6467)

**主题**：MC Asset MCP 试用与用户约束

【用户原文（m08152）】`你看一下你能不能用MC Asset这个mcp工具`
## 实测可用的 7 个（全部成功）
| 工具 | 结果 |
|---|---|
| `material_asset list` | 9 个内置材质：iron / copper / oxidized_copper / gold / diamond / netherite / wood / stone / crystal |
| `analyze_asset` | frostproof 32×32 大图：8 色、全不透明、主色 `#8FB7CC` 43.6%，附像素画指标 |
| `preview_asset ascii` | 带调色板图例的字符网格（比我手写的脚本干净） |
| `tile_asset` | frostproof 底图接缝：横向 0.110 / 纵向 0.074，检出 8×8 周期 |
| `palette_asset inspect` | 冷冻机面板：156 透明 + 100 不透明、4 色调 |
| `compare_assets` | 两棵 `.refer` 树的 frostproof 底图：`rawChangedPixels 0` |
| `model_asset validate` | gt_ctm 模型 JSON：`verdict: pass` |
## `validate_pack_asset` 的局限（重要）
它把整包判 `fail`，报 1 个 error：
`model "extended_industrialization:block/steel_plated_bricks" ... has no model at "assets/extended_industrialization/models/block/steel_plated_bricks.json"`
**这是误报**——该模型在 EI jar 里确实存在（`assets/extended_industrialization/models/block/steel_plated_bricks.json` 129 B）。游戏内资源包是**叠加**在模组上的，MC Asset 只看资源包本身，所以 parent/贴图/模型全被列为 `unresolved external`；它也不认识 athena 的 `ctm_textures` 与我们的 `smfcore:gt_ctm`（报 `model-unknown-field`），于是把 athena 切片全报成 `PACK_ORPHAN_TEXTURE`（几百条）。
⇒ 结论：**逐张纹理/单个模型的活用它；整包验收仍用 `tools/validate-gt-pack.ps1`。**
## 用户约束（m08181 原文）
`其实是比较不希望运行某个工具时间接连带影响其他的纹理，这个就是个专用纹理的mcp，与代码无关`
⇒ 不把 MC Asset 接进任何 `tools/build-*.ps1` 或 `[post]` 列表；只在需要看**某一张**纹理时临时调用；写盘类操作（`transform`/`recolor`/`quantize`/`generate`/`mcmeta`/`pack init`）一律只给显式单个 `outputPath`，绝不指回资源包目录。
已写入 `AGENT.md` 的「资源包工具约定」一节（新增一条，文件 17422 → 18237 B）。本轮只改 `AGENT.md`，`tools/build-*.ps1` 与资源包目录无任何改动。


---

## b112  2026-11-05 13:54  (tier 1, seq 6471-6520)

**主题**：`distillation_tower` 机器特化面只留中框

【用户原文（m08192）】`modern_industrialization:distillation_tower的机器特化面应只保留中框部分`
## 素材
- MI 与包内两份**逐字节相同**：`overlay_front.png` **28801 B** MD5 `5FBAE5D28941788D2556CC8606A9355C`、`overlay_front_active.png` **29027 B** MD5 `1C11B086AF6414C7F755BA043BC98C22`（`textures/block/machines/distillation_tower/`）。
- 引用者：MI generated `models/block/distillation_tower.json` = `{"casing":"clean_stainless_steel_machine_casing", "default_overlays":{fluid_auto, front, front_active, item_auto, output}, "loader":"modern_industrialization:machine"}`。
- 16×16 的原图几乎铺满整面，只有第 15 行整行透明、四角与第 0 行两侧透明；面板轮廓实测为 **x 2..13 / y 2..14**（上沿第 2 行 `99BBBBBBBB99`、下沿第 14 行 `111111111111`，左右各 2px 边带）。
## 新脚本 `tools/trim-machine-face.ps1`（表驱动、`-Name` / `-WhatIf` / 源 MD5 钉死 / 备份 `%TEMP%\machine-face-trim-before\pack\`）
```powershell
$Table = [ordered]@{
    'distillation_tower' = @{
        Ns    = 'modern_industrialization'
        Dir   = 'textures/block/machines/distillation_tower'
        Files = @(
            @{ Name = 'overlay_front.png';        Md5 = '5FBAE5D28941788D2556CC8606A9355C' }
            @{ Name = 'overlay_front_active.png'; Md5 = '1C11B086AF6414C7F755BA043BC98C22' }
        )
        X0 = 2; Y0 = 2; X1 = 13; Y1 = 14
    }
}
```
只做「矩形内逐像素原样、矩形外写 `FromArgb(0,0,0,0)`」，不重绘不改色。写盘走「先存 %TEMP% 再 `Move-Item`」避开 GDI+ 句柄。
三条校验：矩形外不透明像素必须 0、矩形内 `ToArgb()` 必须与原图完全一致、**idle 与 active 的 alpha 掩码必须相同**（否则开跑时面会跳）。
## 结果
`panel pixels : 156 kept, 72 dropped to alpha 0`；`overlay_front.png` 28801 → **313 B**、`overlay_front_active.png` 29027 → **329 B**；`MACHINE FACE TRIM DONE: 1 machine(s)`；`VALIDATION PASSED`，`Files 1604 / PNGs 1325 / JSONs 144`。
管线：`tools/build-gt-pack.ps1:252` 的 `[post]` 列表在 `'build-barrels.ps1'` 之后插入 `'trim-machine-face.ps1'`（因为 `[3/4]` 步会从 CTMI 重新复制机器贴图，不补这一步裁切会丢）。
用 MC Asset 的 `preview_asset ascii` 复核裁后形状（合规的单张用法）。

Open objectives: `modern_industrialization:steel_machine_casing - gtceu:solid_machine_casing`（有连接纹理）（m08218）——尚未完成。


---

## b113  2026-11-05 14:48  (tier 1, seq 6468-6543)

**主题**：MC Asset MCP 试用与用户约束（结论已并入 b111/b112）

【用户原文（m08152）】`你看一下你能不能用MC Asset这个mcp工具`
【实测可用 7 个】`material_asset list`（9 个内置材质 iron/copper/oxidized_copper/gold/diamond/netherite/wood/stone/crystal）、`analyze_asset`、`preview_asset ascii`（带调色板图例，比自写脚本干净）、`tile_asset`（接缝度量 + 周期检出）、`palette_asset inspect`、`compare_assets`（`rawChangedPixels` 计数）、`model_asset validate`（`verdict: pass`）。
【`validate_pack_asset` 不可用于整包验收】它把包判 `fail`，报
`model "extended_industrialization:block/steel_plated_bricks" ... has no model at "assets/extended_industrialization/models/block/steel_plated_bricks.json"`
—— 该模型在 EI jar 里确实存在（129 B）。游戏内资源包是**叠加**在模组上的，MC Asset 只看包本身，所以 parent/贴图/模型全列 `unresolved external`；它也不认 athena 的 `ctm_textures` 与 `smfcore:gt_ctm`（报 `model-unknown-field`），把 athena 切片全报成 `PACK_ORPHAN_TEXTURE`（几百条）。⇒ **单张纹理/单个模型可用，整包仍用 `tools/validate-gt-pack.ps1`。**
【用户约束（m08181 原文）】`其实是比较不希望运行某个工具时间接连带影响其他的纹理，这个就是个专用纹理的mcp，与代码无关`
⇒ 不接进任何 `tools/build-*.ps1` 或 `[post]`；只在看某一张纹理时临时调用；写盘类操作一律显式单个 `outputPath`，绝不指回资源包目录。已写入 `AGENT.md`「资源包工具约定」。
【同期】`distillation_tower` 机器特化面裁到 x2..13/y2..14（`tools/trim-machine-face.ps1` 首版，28801→313 B、29027→329 B）。详见 b112。


---

## b114  2026-11-05 14:48  (tier 1, seq 6547-6678)

**主题**：钢机壳 CTM、机壳上色、钻油井连通修复、钻油井裁边、钛机壳 CTM

## A. `modern_industrialization:steel_machine_casing - gtceu:solid_machine_casing`（有连接纹理，已完成）
```
GT block gtceu:solid_machine_casing  模型 cube_all
  block/casings/solid/machine_casing_solid_steel.png       813 B  MD5 BBD1EACC5C43AE6A7DEC3C9F2B578D6F
  block/casings/solid/machine_casing_solid_steel_ctm.png  2590 B  MD5 B6D752BD1CD3B0C3BA06CFA997B3E349
```
两棵 `.refer` 树同 MD5。
- **MI 的 casing key 不是方块 id**：`MachineCasings.java:68` `STEEL = createBlockImitation(MI.id("steel"), () -> MIMaterials.STEEL.getPart(MIParts.MACHINE_CASING).asBlock())`；MI generated `models/machine_casing/steel.json` = `{"block":"modern_industrialization:steel_machine_casing","loader":"modern_industrialization:use_block_model"}` → 机器外壳自动跟随方块模型，故 `IsMachineCasing = $false`。
- 旧 athena 切片在 `casings/steel`（**15 片** 0..14），不在 `casings/steel_machine_casing` → 给 `tools/build-gt-ctm-casing.ps1` 新增可选字段 `CtmDir`：
  ```powershell
  $ctmRel = if ($spec.ContainsKey('CtmDir')) { $spec.CtmDir } else { "casings/$id" }
  $ctmDir = Join-Path $Assets "textures/block/$ctmRel"
  $mCtmDir = Join-Path $modAssets "textures/block/$ctmRel"   # 模组侧同步
  ```
- 产物：blockstate 1302→**104 B**、`models/block` **306 B**（gt_ctm）、`models/item` **135 B**（cube_all）、base 813 B、sheet 2590 B；删 21 文件 + 目录。`gt-mapping.ps1:68` 删条目（留注释）。

## B. 「配色色调变成格雷的钢色」（m08270）
先算并列出三种方案（A 乘 0xA7A7A7：87,84,81…；B 去色保亮度：129,129,129…；C 亮度映射 40%–100%：167,167,167…），并用 `ask_user_question` 请用户选。**用户自定义回答原文**：`完全按照格雷的路线走白模上色（计算）的方式` ⇒ 选 **A：`out = 贴图 × 0xA7A7A7 / 255`**（格雷 MaterialBlock 的染色语义）。
- 新建 `tools/tint-casings.ps1`（表驱动 6 项、`-Name`/`-WhatIf`、源 MD5 钉死、**永远读格雷原件**所以幂等、备份 `%TEMP%\casing-tint-before\pack\`）：
  ```
  blastproof_casing / _ctm / _cap / _cap_ctm   #947C93   (钨+钛+不锈钢 50/25/25)
  steel_machine_casing / _ctm                 #A7A7A7   (FirstDegreeMaterials.java:626)
  ```
  删除 `tools/tint-blastproof-casing.ps1`；`tools/build-gt-pack.ps1:252` 的 `[post]` 末项改为 `'tint-casings.ps1'`。
- 结果：`steel_machine_casing` 372 B md5 `7743C131855017837B847A4547047656` 亮度 86.5→**56.7**；`_ctm` 776 B md5 `787A920E0AEEADB4FE6CA6739BA56950` 76.9→**50.4**。blastproof 四项 MD5 与上轮完全相同（幂等证明）。主色调 `87,84,81 / 79,77,73 / 71,69,65 / 40,37,34`。

## C. 钻油井机壳不连通（m08299）→ 已修
【用户原文（m08299）】`modern_industrialization:oil_drilling_rig底层纹理应该是modern_industrialization:steel_machine_casing，但貌似没有正确与其他modern_industrialization:steel_machine_casing连接在一起`
【根因】`GtCtmSurface.keyOf` 对机器返回 `data.casing.key`，对普通方块返回注册 id。而 MI 有一半机壳的 key **不是方块 id**：
```
HEATPROOF/FROSTPROOF/CLEAN_STAINLESS/BRONZE_PLATED_BRICKS/SOLID_TITANIUM/NUCLEAR/... → key == 方块 id ✓
STEEL  → MI.id("steel")    ✗（没有 steel 这个方块）
BRONZE → MI.id("bronze")   ✗
TITANIUM → MI.id("titanium") ✗
```
`oil_drilling_rig` 的模型是 `{"casing":"steel", ...}`，于是机器报 `modern_industrialization:steel`、旁边方块报 `modern_industrialization:steel_machine_casing`，永远不相等。
【修法】`src/main/java/com/smf/core/client/model/gtctm/GtCtmSurface.java` 新增
```java
private static ResourceLocation surfaceOf(MachineCasing casing) {
    if (BuiltInRegistries.BLOCK.containsKey(casing.key)) { return casing.key; }
    if (casing.imitatedBlock != null) {
        Block imitated = casing.imitatedBlock.get();
        if (imitated != null) {
            ResourceLocation id = BuiltInRegistries.BLOCK.getKey(imitated);
            if (id != null) { return id; }
        }
    }
    return casing.key;
}
```
`keyOf` 与 `computeByBlock` 都改调 `surfaceOf(...)`。**必须先判 key 是否为已注册方块**，否则 heatproof（`imitatedBlock` 指向 INVAR 的 special casing，不是自己）会被改坏。
【验证】`gradlew build` BUILD SUCCESSFUL in 15s；`GtCtmSurface.class` 5123 B 进 jar；`VALIDATION PASSED` Files 1585 / PNGs 1305 / JSONs 145。**动了 Java，必须重启游戏。**

## D. 钻油井特化面去掉最外圈（m08319）→ 已完成
【用户原文（m08319）】`将modern_industrialization:oil_drilling_rig的机器特化面去掉最外圈的轮廓`
```
MI textures/block/machines/oil_drilling_rig/
  overlay_front.png          28931 B  MD5 32759DBF8ED0475A6A9910F2093F20DE   1 帧
  overlay_front_active.png   29229 B  MD5 46E90ED0285454560054A64215C85D5B   16x64 = 4 帧
  overlay_front_active.png.mcmeta  45 B  MD5 9B7B6EA116CF10B2A8F7AC3EFA7FD841
```
不透明 bbox `x 1..14 / y 1..14`；最外圈四阶灰：`62,58,63`x23 / `72,69,73`x14 / `48,44,49`x12 / `86,84,87`x1（与内部 `30,40,39`/`22,30,32`/`37,74,71`/`143,140,144` 完全不是一套）。保留区取 **x 2..13 / y 2..13**：每帧 144 留、50 删，共 5 帧。
【`tools/trim-machine-face.ps1` 重写为**按帧**处理】宽度必须 16、高度必须是 16 的整数倍（`16 x (16*frames)`），矩形对每一帧分别套用，竖排高度原样保留（`.mcmeta` 不动）；新增更严守卫：**所有文件的所有帧的 alpha 掩码必须完全一致**，否则 `throw "... frame $fr has a different alpha mask ($diff px); trimming would make the face jump"`。表里现有两项（`distillation_tower` x2..13/y2..14；`oil_drilling_rig` x2..13/y2..13）。
产物：`overlay_front.png` 28931→**295 B**、`overlay_front_active.png` 29229→**546 B**，mcmeta 未动；`VALIDATION PASSED` Files 1585 / PNGs 1305 / JSONs 145。

## E. `modern_industrialization:solid_titanium_machine_casing - gtceu:stable_machine_casing`（有连接纹理，已完成）
```
GT block gtceu:stable_machine_casing  模型 cube_all
  block/casings/solid/machine_casing_stable_titanium.png       854 B  MD5 6C0A593F23513FB4F6F783DE6917B674
  block/casings/solid/machine_casing_stable_titanium_ctm.png  2391 B  MD5 123ACA340A08D16EC998A2CC9157D2FF
```
方块名 `stable_machine_casing`、贴图名 `machine_casing_stable_titanium`（三个词都不同）。MI `MachineCasings.java:74` `SOLID_TITANIUM = createBlockImitation(MI.id("solid_titanium_machine_casing"), ...)` → **key == 方块 id**，故 `IsMachineCasing = $true`（`models/machine_casing/<id>.json` 是机器真正加载的那份）。
产物：blockstate 1666→**113 B**、`models/block` **333 B**、`models/item` **144 B**、`models/machine_casing` **333 B**、base 854 B、sheet 2391 B；删 16 文件 + 目录。`gt-mapping.ps1:72` 删条目（留注释）。
**踩坑**：编辑表时 `old_string` 用「钢条目 + 收尾 `}`」做锚点，一次替换把钢条目整段删掉了 → 读回 133-162 行确认后重新补齐（现表 10 项：heatproof / frostproof / blastproof / tempered_glass / nonconducting / high_temperature_smelting / bronze_plated_bricks / clean_stainless / steel / solid_titanium）。
`VALIDATION PASSED`，Files **1572 / PNGs 1290 / JSONs 147**。

## 当前工具表（`tools/build-gt-ctm-casing.ps1` 的 `$Table`，10 项）
```
heatproof_machine_casing                  Ns=modern_industrialization  IsMachineCasing=$true
frostproof_machine_casing                 Ns=modern_industrialization  IsMachineCasing=$true
blastproof_casing                         Ns=modern_industrialization  IsMachineCasing=$false  Src='modern'  GtCap=…computer_casing/top
tempered_glass                            Ns=smfcore  MirrorMod=$true
nonconducting_casing                      Ns=smfcore  MirrorMod=$true
high_temperature_smelting_machine_casing  Ns=smfcore  MirrorMod=$true
bronze_plated_bricks                      Ns=modern_industrialization  IsMachineCasing=$true
clean_stainless_steel_machine_casing      Ns=modern_industrialization  IsMachineCasing=$true
steel_machine_casing                      Ns=modern_industrialization  CtmDir='casings/steel'  IsMachineCasing=$false
solid_titanium_machine_casing             Ns=modern_industrialization  IsMachineCasing=$true
```

Open objectives: 用户 m08370 提问 —— `格雷的机器特化面是不是用的同一套啊`（正在用数据回答）。其余仍走 athena 的 blockstate：`modern_industrialization` 9 个、`extended_industrialization` 8 个，等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `gradlew build`，绝不 runClient；收尾恒跑 `validate-gt-pack.ps1`。


---

## b115  2026-11-05 15:16  (tier 2, seq 71-2275)

**主题**：早期物品（项目起步）

Source: b1+b2+b3+b4+b5+b6+b7 (≈431K→distilled). [基础物品、电路板、动画元件、逻辑门、计算机部件]
- 总目标：`run/resourcepacks/GregTech-Refreshed-SMF/` 用格雷纹理覆盖 MI 全套，热重载生效；四命名空间 `extended_industrialization` / `industrialization_overdrive` / `modern_industrialization` / `smfcore`。
- 工作模式：用户一次给一个物品 `"mi物品 - gt来源"`，只动被点名的；「格雷样式MI配色」= GT 形状 + MI 调色板。
- 资产根：GT 原生 16×16 `.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item/`；GT 128×128 根导出同树 `assets/gtceu/`；MI 原画 `.refer/Modern-Industrialization-1.21.x/src/main/resources/assets/modern_industrialization/textures/`；CTMI `.refer/CTMI/`。
- 128×128 源必须先验「干净 8× 最近邻放大」（256 个 8×8 块全均匀）才能取样降回 16×16，绝不重采样。
- 教训：不要比单调映射更聪明（电路板早期做两族分类导致明暗倒置）；共享映射表跑一次会波及别人 → **一个工具只管理它自己产出的物品**。
- athena 语义（从 CTMI 实测）：索引 `particle=0, empty=1, center=2, vertical=3, horizontal=4`；内部方块取 `empty`，边框只在外围。


---

## b116  2026-11-05 15:16  (tier 2, seq 2276-12200)

**主题**：呼吸动画、config_card、转向 CTM

Source: b8+b11+b12+b13+b14+b15+b17+b18+b19+b20+b22+b24+b25+b27+b28+b30+b31+b32+b33. [26 件呼吸、config_card、athena 字节码、GT 大图机制]
- `tools/build-breathing.ps1` + `verify-breathing.ps1`：26 件（量子剑/甲、21 根燃料棒）在自身调色板呼吸，12 帧 × frametime 4，强度 0.45（剑 0.35）→ 用户嫌亮，砍半到 0.225/0.175；剑只做剑身（`x-y >= -4`，排除护手与柄）。
- `config_card`：GT machine_memory_card 四带 1/3/3/3 循环，16 帧 × frametime 3，峰值帧 2/6/10/14，环形距离算相位。
- **athena 字节码定案**（javap）：`CtmUtils.getTexture(first,second,diagonal)`：两边连→`diagonal ? empty : center`；只 first→`vertical`；只 second→`horizontal`；否则 `particle`。`parseCtmMaterials` 按**键名**分配，所以文件名 N ≠ 语义 N。
- 旧 athena 五块的正确语义：`empty`=内部无框、`vertical`=只左右框、`horizontal`=只上下框、`center`=无框+四角小缺口、`particle`=整圈框。
- GT 大图机制：`*_ctm.png` 均 32×32（例外 32×256 动画竖排）；`.mcmeta` 用 `{"gtceu":{"connection_texture":…}}` 指向大图；每面切 4 象限各自选格；20 个象限块 = athena 五张 ×4，完全等价。
- GT 的 ctm 代码头注释是 Chisel CTM GPL-2.0-or-later，SMF Core 是 All Rights Reserved → 只能依行为独立实现，不能抄。
- 用户方向转变（m05228 原文）：`"不，我想smfcore对齐格雷，让纹理直接支持格雷大图32*32格式，这样我就可以直接使用格雷的纹理了"`。


---

## b117  2026-11-05 15:16  (tier 2, seq 3471-3986)

**主题**：smfcore:gt_ctm 落地

Source: b35+b36+b38+b39+b40+b42+b43+b45+b46+b48+b49+b50+b51+b52. [几何加载器、逐象限选格、heat_vent]
- 实现 `smfcore:gt_ctm`：`GtCtmModelLoader`（`IGeometryLoader`，`ModelEvent.RegisterGeometryLoaders` 注册）+ `GtCtmGeometry`（`IUnbakedGeometry`）+ `GtCtmBakedModel`（`IDynamicBakedModel`）；在 `src/main/kotlin/com/smf/core/SMFCore.kt` 的 `if (FMLEnvironment.dist == Dist.CLIENT)` 块内注册。
- JSON 契约：`textures.all`（16×16）、`textures.ctm`（32×32，缺省 `all+"_ctm"`）、`textures.particle`；后期扩展 `top`/`top_ctm`/`bottom`/`bottom_ctm` 覆盖端面。必须写 `"parent": "minecraft:block/block"`，否则手持变成巨大方块。
- 修过的两个真 bug：① `TextureAtlasSprite.getU(u)` 参数是 0..1 比例不是像素，要除 `contents().width()`；② 行列编码写反——正确是 `行 = 竖直象限 + 2h`、`列 = 水平象限 + 2v`（由 `CTMMeshBuilder` 的 `subsect(X2[xQuadrant][yQuadrant])` 三处一致证据定案）。
- 选格：`!h&&!v`→普通图(row,col)；`h&&v&&d`→大图(row,col)；`h&&v&&!d`→(row+2,col+2)；`h&&v`→(row+2,col+2) 的角缺口；`h&&!v`→((col)*8,(row+2)*8)；`!h&&v`→((col+2)*8,row*8)。
- 教训：**模型绝不能引用 `gtceu:` 贴图** —— 带 `gtceu.connection_texture` 的 mcmeta 会让格雷 `ModelEventHelper.onModifyBakingResult` 把整个烘焙模型换成它的 `CTMBakedModel`，该包装器不保留 `ModelData`，MI 的 `MachineModelClientData` 丢失 → `frontDirection` 回落 NORTH → 正面 overlay 跑到背面。pack 必须自带副本并用 `modern_industrialization:` 命名空间。
- `tools/build-gt-ctm-casing.ps1` 表驱动（`-Name`/`-WhatIf`），管：写 blockstate（纯 variants）+ `models/block`（gt_ctm）+ `models/item`（纯 cube_all）+ 复制 base/_ctm + 删旧 athena 切片与死图；`IsMachineCasing=$true` 时另写 `models/machine_casing/<id>.json`（机器真正加载的那份）；`MirrorMod=$true` 时同步写模组侧（否则世界方块落回 jar 旧美术）。
- `heat_vent` 撤 athena 改双层 bloom（`neoforge_data` 光照 15 + 第二层 `shade:false`），`_active` 的 `.mcmeta` 一律复制原件。


---

## b118  2026-11-05 15:16  (tier 2, seq 3987-4825)

**主题**：机器渲染、表面键、线圈 active

Source: b55+b56+b57+b58+b59+b61+b62+b64+b65+b66+b68+b69+b70+b71+b72. [多方块外壳、mixin、崩溃]
- `GtCtmSurface`：机器取 `getMachineModelData().casing.key`，普通方块取注册 id，相等即连通（墙可以穿过机器连）。
- **关键修正**：MI 有一半机壳的 casing key 不是方块 id（`steel`/`bronze`/`titanium`）。`surfaceOf` 先判 `BuiltInRegistries.BLOCK.containsKey(casing.key)`，否则用 `casing.imitatedBlock.get()` 的注册 id，最后才回退 key。顺序不能反，否则 heatproof（imitaredBlock 指向 INVAR special casing）会被改坏。
- 混入：`TankFacingMixin`（给 `TankBlock` 实例补 `facing` 属性 + 放置时 `getOpposite()`，8 个储罐四变体 blockstate 由模组提供）；`MIBlockCoilMixin`（`id.endsWith("_coil")` 时把 `params.ctor` 换成 `ActiveCasingBlock::new`）；`BarrelIconOffsetMixin`/`BarrelTextOffsetMixin`（`@Redirect` ordinal 1/2/4，四个间隙 0.08 格的 space-between 版面）。
- **崩溃教训**：`MIBlockCoilMixin` 第一版先调 `original.apply(properties)` 探一次，NeoForge 每个 Block 构造时登记 intrusive holder → `java.lang.IllegalStateException: Some intrusive holders were not registered` 直接拒绝启动。**绝不能为「看一眼」而构造 Block**。
- `ActiveCasingBlock`（原 CoilBlock 提升）供线圈/电解槽共用，`BooleanProperty ACTIVE = create("active")`。
- 物品模型陷阱：带 `loader` 的模型 `BlockModel.getElements()` 返回空列表 → 物品模型不能继承它，必须另写纯 `cube_all`/`cube_column` 的 `models/item/<id>.json`，否则手上看不见或回退到模组原图。


---

## b119  2026-11-05 15:16  (tier 2, seq 6290-6678)

**主题**：冷冻机面板与最近几件机壳

Source: b107+b108+b110+b111+b113+b114. [面板几何、钢/钛机壳、钻油井]
- 冷冻机面板：**16 px 面中心是 7.5，奇数宽永远对不齐** → 必须偶数宽且 `$SquareFirst + $SquareLast -eq 15`；定 `10×10 at 3..12`、1px 边框、内框 8×8、`$GlowRadius = 4.0`（内切圆四角权重归零）。呼吸 `48 帧 × frametime 1`。
- 边框抄格雷 frostproof 连接大图的**第 23 行**（横暗线）与**第 21 列**（纵暗线，中间偏左），取中段 1:1 复制，实测 3 个色调，不重采样。
- 钢机壳 ← `gtceu:solid_machine_casing`（813 B / 2590 B）；钛机壳 ← `gtceu:stable_machine_casing`（854 B / 2391 B，注意贴图名是 `machine_casing_stable_titanium`）；两者都进 `tools/build-gt-ctm-casing.ps1` 的 10 项表，并从 `tools/gt-mapping.ps1` 删条目。
- 钻油井特化面去掉最外圈（保留 x2..13/y2..13），`overlay_front_active.png` 是 16×64 四帧。
- `tools/build-gt-pack.ps1:252` 的 `[post]` 列表（重建时必须重跑，因为 `[3/4]` 会从 CTMI 重新复制）：`build-gt-ctm-casing / build-gt-ctm-coil / build-plain-casing / build-vent-pipe-casing / build-tanks / build-barrels / trim-machine-face / build-freezer-overlays / tint-casings`。

b115 当前任务与全局状态（TASK AS OF THIS BLOCK）
- 硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；收尾恒跑 `tools/validate-gt-pack.ps1`（当前基线 `Files 1572 / PNGs 1290 / JSONs 147`，恒有 1 条良性警告 `modern_industrialization:item/gravichestplate`）；`$env:GRADLE_USER_HOME = 'D:\.env\.gradle'`；PowerShell 报 `[exit code: 1]` 多为 gradle 写 stderr 的假象。
- PowerShell 5.1 陷阱（反复踩）：变量名大小写不敏感（`$B`/`$b` 互相覆盖，位图一律 `$bmpX` 命名）；`@(0,1,$Size-2)` 里的减法会先算成数组运算；二维索引不能当方法实参（改一维扁平）；`ConvertFrom-Json` 不认带 `:` 的键；无 BOM UTF-8 中文注释会破坏脚本；GDI+ 先存 %TEMP% 再 Move-Item；`if` 不能当表达式放进 `-f` 参数；函数名 `R` 与别名冲突。
- 备份约定：`Backup-File` 必须带来源根（`...-before\mod\` 与 `\pack\`），且只在备份不存在时写——曾因同名相对路径互相吞掉，**用户手绘的两块 CTM tile 永久丢失**。
- 剩余仍挂 athena 的 blockstate 19 个（`modern_industrialization` 11、`extended_industrialization` 8），等用户逐个点名，绝不批量。
- **进行中（m08422 原文）**：`modern_industrialization:iridium_machine_casing_pipe`、`nuclear_alloy_machine_casing_pipe`、`stainless_steel_machine_casing_pipe`、`steel_machine_casing_pipe`、`titanium_machine_casing_pipe` —— `"保留配色，纹理重绘，白模变更为gtceu:robust_machine_casing的白模"`。**bronze_machine_casing_pipe 不在名单内，保持 computer_heat_vent 白模**。

Open objectives: 把上述 5 个 CTM 管道口的白模从 `gtceu:computer_heat_vent` 换成 `gtceu:robust_machine_casing`（`block/casings/solid/machine_casing_robust_tungstensteel.png` 871 B MD5 `3F2B2CBF10EE163AD63DBA3B9984B27A` + `_ctm.png` 2559 B MD5 `4C560712FD43F0CA44281784C55678CA`，两树同 MD5；base 16×16 / 9 色调 / 亮度 47..176；大图是**完整 16 格**，行 2/3 与 0/1 差 124/128 px，无需补格，可删掉 `Patch-HSheet`），保留各材料现有配色（bronze (149,113,59) / steel (60,59,56) / stainless (65,72,80) / titanium (98,85,101) / iridium (102,169,148) / nuclear_alloy (85,68,80)），输出改成 `_all` + `_all_ctm`、模型只留 `all`/`particle`/`ctm`、物品模型改 `cube_all`；bronze 继续走 vent 白模（`_side`/`_top` + `cube_column`）（m08422）。


---

## b120  2026-11-05 15:22  (tier 1, seq 6679-6693)

**主题**：钢机壳收尾 + 格雷「机器特化面」体系取证

【用户原文（m08370）】`格雷的机器特化面是不是用的同一套啊`
【取证结论（用于回答，已答）】
- 格雷每台**机器类型**一套：`textures/block/machines/<machine>/`，**62 个目录、478 张 png、平均 7.7 张**。
- 但**同一台机器的所有电压等级共用那一套**：`lv_assembler` / `hv_assembler` / `ev_assembler` / `uv_assembler` 的 `overlay_front` 全指向 `gtceu:block/machines/assembler/overlay_front`；等级只换 `parent: gtceu:block/casings/voltage/<tier>`（该 casing 模型往下是 `gtceu:block/machine/template/sided/sided`，各面 `tintindex: 1`）。
- 机器模型形态：`{"parent":"minecraft:block/block","loader":"gtceu:machine","machine":"gtceu:ev_assembler","variants":{...}}`，四个变体键 `recipe_logic_status=idle|suspend|waiting|working`，每个变体自带 `overlay_front` / `overlay_front_paused` / `overlay_front_active` 与对应 `_emissive`（另有 `overlay_top` 系列）。
- 另有一层**共享 overlay 模型**（`models/block/overlay/` 共 19 个）：`front.json`（967 B）= `parent: gtceu:block/cube/tinted/bottom_top` + 一个 `from [0,0,-0.096] to [16,16,-0.096]` 的 north 面片采样 `#overlay`；`2_layer/tinted/front.json`（1213 B）在其上再加一层 `z=-0.128` 的 `#overlay_tinted`（`tintindex: 2`）；还有 `only/front.json`、`front_emissive.json`、`front_color_ring.json` 等。这些主要被发电机/仓室/特殊方块用，普通加工机器不用。
- MI 侧形状其实一样（每台一个 `textures/block/machines/<id>/overlay_front*.png`，41 个目录，每台 4 张：front/front_active/top/top_active）。差别：MI 两态（`MachineModelClientData.isActive`）、无独立 emissive 层、贴图整面画满（28 KB，格雷多为中间面板+四周留空，200–600 B）。


---

## b121  2026-11-05 15:22  (tier 1, seq 6697-6767)

**主题**：格雷多方块特化面 + 新任务下达（5 个管道口换白模）

【用户原文（m08407）】`格雷的大型多方块机器用的是不是都是一个特化面`
【取证结论（用于回答，已答）】**不是，大体上每台一张，只有 7 台共用一张。**
- `textures/block/multiblock/` **34 个目录**，29 个带 `overlay_front.png`，但只有 **23 种不同 MD5**。
- **7 台共用同一张 5718 B**：`assembly_line`、`bedrock_ore_miner`、`cracking_unit`、`distillation_tower`、`evaporation_plant`、`large_miner`、`multiblock_workable`。ASCII 看是一块大屏幕（行 2..13、列 2..13 满面板）。
- 其余各自唯一，尺寸 161–2249 B（`tank_valve` 1863、`vacuum_freezer` 2077、`multi_furnace` 2166、`pyrolyse_oven` 2249、`implosion_compressor` 2064、`electric_blast_furnace` 570 …）。
- 每台的文件集固定：`overlay_front` / `_paused` / `_active` + 各自 `_emissive`；模型 `parent: gtceu:block/machine/template/cube_all/sided` + `texture_overrides.all` 指定机身机壳。
- 各多方块的机身机壳（正是我们在迁的那批）：`electric_blast_furnace` = `casings/solid/machine_casing_heatproof`；`vacuum_freezer` = `machine_casing_frost_proof`；`distillation_tower` = `machine_casing_clean_stainless_steel`；`assembly_line` / `implosion_compressor` = `machine_casing_solid_steel`；`large_chemical_reactor` = `machine_casing_inert_ptfe`；`pyrolyse_oven` = `casings/voltage/ulv/side`。

【新任务（用户 m08422 原文）】`将modern_industrialization:iridium_machine_casing_pipe、modern_industrialization:nuclear_alloy_machine_casing_pipe、modern_industrialization:stainless_steel_machine_casing_pipe、modern_industrialization:steel_machine_casing_pipe、modern_industrialization:titanium_machine_casing_pipe保留配色，纹理重绘，白模变更为gtceu:robust_machine_casing的白模`
⇒ **只这 5 个**；`bronze_machine_casing_pipe` 不在名单内，**继续用 `gtceu:computer_heat_vent` 白模**。
【robust 白模取证】`gtceu:robust_machine_casing` blockstate 纯 variants → 模型 `cube_all`，`all = gtceu:block/casings/solid/machine_casing_robust_tungstensteel`：
```
machine_casing_robust_tungstensteel.png       871 B  MD5 3F2B2CBF10EE163AD63DBA3B9984B27A  16x16，9 色调，亮度 47..176
machine_casing_robust_tungstensteel_ctm.png  2559 B  MD5 4C560712FD43F0CA44281784C55678CA  32x32
```
Refreshed 与 GregTech-Modern 两树同 MD5。该大图是**完整 16 格**（行 2 vs 0 = 124/256 px 差、行 3 vs 1 = 128/256，16 格两两不同）⇒ **不需要 `Patch-HSheet` 补格**。


---

## b122  2026-11-05 15:22  (tier 1, seq 6777-6820)

**主题**：管道口改造落地（已完成，待汇报）

## 改法：`tools/build-vent-pipe-casing.ps1` 改成支持两套白模（脚本名保持不变，`tools/build-gt-pack.ps1:252` 的 `[post]` 无需改动）
- 常量改名并新增：`$VentBase/$VentBaseMd5/$VentSheet/$VentSheetMd5/$VentTop/$VentTopMd5/$VentTopSheet/$VentTopSheetMd5`；`$RobustBase='textures/block/casings/solid/machine_casing_robust_tungstensteel.png'`、`$RobustBaseMd5='3F2B2CBF10EE163AD63DBA3B9984B27A'`、`$RobustSheet='…_ctm.png'`、`$RobustSheetMd5='4C560712FD43F0CA44281784C55678CA'`；新增 `$TexRel='textures/block/pipe_casing'`、`$OldTexRel='textures/block/vent_pipe'`、`$BackupRoot=%TEMP%\pipe-casing-ctm-before/pack`。
- `$Table` 每项加 `WhiteModel`：`bronze_machine_casing_pipe` = `'vent'`，其余 5 项 = `'robust'`。配色字段（`Palette`/`PaletteMd5`/`PaletteIn`/`PaletteTint`/`Colour`）**一字未改**。
- `function New-PipeModel { param([string]$Id, [string]$Short, [string]$WhiteModel) }`：vent 写 7 个槽（`all/particle/ctm/top/top_ctm/bottom/bottom_ctm`），robust 只写 `all`/`particle`/`ctm`。
- `function New-ItemModel { param([string]$Short, [string]$WhiteModel) }`：vent = `cube_column`（end=`_top`、side=`_side`）；robust = `cube_all`（`all`=`_all`）。
- 懒加载拆成两套（`$bmpVentBase/$bmpVentTop/$bmpVentSheet/$bmpVentTopSheet` 与 `$bmpRobustBase/$bmpRobustSheet`），`$range = Get-LumRange` 按白模取各自 base。
- 输出：vent → `<short>_side{,_ctm}` + `<short>_top{,_ctm}`；robust → `<short>_all{,_ctm}`。切换白模时把另一套的旧文件当 `$stale` 删掉。
- 校验分支：vent 保留原「格雷原图 0 像素被改 + 8 格补了 ≥32 px」断言；robust 改成「输出 ≥400 B、无非 `all/particle/ctm` 的 cap 槽、无 `gtceu:`」；物品模型 vent 必须 `cube_column` 且采样 `_top`/`_side`，robust 必须 `cube_all` 且采样 `_all`。

## 实跑结果（`PIPE CASING CTM DONE: five pipes on the robust casing whitemodel, bronze still on the louvre panel`）
```
bronze_machine_casing_pipe           blockstate 132 B  model 647 B  item 217 B   side 341+505  top 336+633   (70 px 补格)
steel_machine_casing_pipe            131 B            327 B        139 B         all 332+682
stainless_steel_machine_casing_pipe  141 B            357 B        149 B         all 335+686
titanium_machine_casing_pipe         134 B            336 B        142 B         all 337+687
iridium_machine_casing_pipe          133 B            333 B        141 B         all 339+691
nuclear_alloy_machine_casing_pipe    139 B            351 B        147 B         all 336+689
```
物品模型：bronze = `cube_column`，其余 5 个 = `cube_all`。模型槽位：bronze 7 个，其余 `all/ctm`（+`particle`）。
## 清理与验证
- 新目录 `assets/modern_industrialization/textures/block/pipe_casing/` 共 **14 个文件**；确认包内 JSON 对 `vent_pipe` 的引用为 **0** 后删除旧目录 `textures/block/vent_pipe/`（**24 个文件**）。
- `tools/validate-gt-pack.ps1` → **VALIDATION PASSED**，`Files 1562 / PNGs 1280 / JSONs 147`，仅 gravichestplate 警告。
- 亮度因白模直方图改变而整体微升（色相由同一色阶保证不变）：steel (60,59,56)→**(69,66,63)**；stainless (65,72,80)→**(75,85,97)**；titanium (98,85,101)→**(111,96,116)**；iridium (102,169,148)→**(108,179,157)**；nuclear_alloy (85,68,80)→**(95,77,90)**。

Open objectives:
1. 向用户汇报这 5 个管道口已换成 robust 白模、配色保留（并说明亮度因白模改变整体微升）、bronze 仍是 vent 白模、验证数字（m08422）。
2. 用户进游戏确认 5 条管道在直线/转角处的 CTM 接缝与配色。
3. 其余仍走 athena 的 blockstate 19 个（`modern_industrialization` 11 / `extended_industrialization` 8）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`。本轮只改资源包与脚本，**未动 Java，F3+T 即可生效**。


---

## b123  2026-11-05 15:57  (tier 1, seq 6774-6837)

**主题**：管道口换 robust 白模（已完成）+ 边框过黑

【已完成】5 个管道口（steel / stainless_steel / titanium / iridium / nuclear_alloy `_machine_casing_pipe`）从 `gtceu:computer_heat_vent` 白模换成 `gtceu:robust_machine_casing` 白模，配色色阶不变；`bronze_machine_casing_pipe` 仍用 louvre（百叶板）白模。`tools/build-vent-pipe-casing.ps1` 每项加 `WhiteModel` 字段（`'vent'` / `'robust'`），robust 输出 `_all` + `_all_ctm`、模型只留 `all`/`particle`/`ctm`、物品模型 `cube_all`；vent 仍 7 槽 + `cube_column`。产物在 `assets/modern_industrialization/textures/block/pipe_casing/` 共 14 个文件；旧 `vent_pipe/` 目录（24 文件）确认 0 引用后删除。`VALIDATION PASSED`，`Files 1562 / PNGs 1280 / JSONs 147`。
【用户反馈（m08517 原文）】`白模的边框太黑了浅一点`
【修法】`tools/build-vent-pipe-casing.ps1` 新增 `$RobustDarkLift = 0.34` 与 `Convert-ToPalette` 的 `-DarkLift` 参数：
```powershell
if ($DarkLift -gt 0) { $t = $DarkLift + (1.0 - $DarkLift) * $t }
```
只作用于 robust 分支（vent 的青铜白模暗端 `108,83,32` 本来不黑，不动）。理由写进脚本注释：参考色阶最低档就是格雷自己描边用的 `16,16,16` / `28,28,28` / `41,41,41`，robust 白模边框又厚，不抬暗部会整圈发黑。
【实测】steel 暗端 `16,16,16`(x3) / `40,40,40`(x32) / `46,44,41`(x52) → `51,50,49` / `52,52,52` / `59,56,51`，最亮仍 `133,128,123`；stainless 暗端 50.1、titanium 52、nuclear_alloy 63.3。`VALIDATION PASSED` 不变。


---

## b124  2026-11-05 15:57  (tier 1, seq 6841-6907)

**主题**：`plasma_handling_iridium_machine_casing` ← `gtceu:high_power_casing`（照抄，已完成）

【用户原文（m08582 之前的指令）】`modern_industrialization:plasma_handling_iridium_machine_casing - gtceu:high_power_casing 有连接纹理，先照抄不用变更配色，我有其他打算`
【GT 侧】方块名 `high_power_casing`，贴图在 `casings/hpca/` 下：
```
high_power_casing.png       480 B  MD5 AFA3EB94DE7ECA2B5B63565796D1EE37
high_power_casing_ctm.png  1054 B  MD5 6DE189C268875E2C4AFBD086D733C486
```
大图 **16/16 格全部互不相同**（无需补格）。GT 的 `.mcmeta` 是 `{"ldlib":{"connection":…}}` / `{"gtceu":{"connection_texture":…}}` 两种，我们不复制（用自己的模型）。
【MI 注册】`MachineCasings.java:78` `PLASMA_HANDLING_IRIDIUM = createBlockImitation(MI.id("plasma_handling_iridium_machine_casing"), …)` → **casing key == 方块 id**，故 `IsMachineCasing = $true`（另写 `models/machine_casing/<id>.json`）。
【旧状态】包内 blockstate 1810 B（嵌套 `default`/`up`/`down` 三组 15 槽，指向 `casings/plasma_handling_iridium_machine_casing/ctm/0..14`），但目录里只有 10 张切片 → 5 个悬空引用。
【做法】`tools/build-gt-ctm-casing.ps1` 的 `$Table` 追加（现共 11 项）：
```powershell
'plasma_handling_iridium_machine_casing' = @{
    Ns = 'modern_industrialization'
    GtBase = 'block/casings/hpca/high_power_casing'
    BaseMd5 = 'AFA3EB94DE7ECA2B5B63565796D1EE37'
    SheetMd5 = '6DE189C268875E2C4AFBD086D733C486'
    IsMachineCasing = $true
}
```
【产物】blockstate 122 B 纯 variants、`models/block` 360 B（gt_ctm，`all`/`particle`/`ctm`）、`models/item` 153 B（cube_all）、`models/machine_casing` 360 B、base 480 B、sheet 1054 B；两张图与 GT **MD5 完全一致**；删 16 个旧文件 + athena 目录。`VALIDATION PASSED`，`Files 1550 / PNGs 1265 / JSONs 150`。
【备注】未进 `tools/tint-casings.ps1`（用户说"先照抄，我有其他打算"），将来上色只需在 tint 表加两行。


---

## b125  2026-11-05 15:57  (tier 1, seq 6909-6972)

**主题**：quantum_tank / quantum_barrel 跟随 hull 的 RGB 变色（**tank 已完成，barrel 改到一半**）

【用户原文（m08582）】`modern_industrialization:quantum_tank与modern_industrialization:quantum_barrel的配色不再跟随格雷的铱色，而是尊重modern_industrialization:quantum_machine_hull的rgb变色`
## 素材实测（决定性）
```
MI quantum_machine_hull.png            16x80 = 5 帧   29421 B  MD5 9A227C68437B9D9F15181B74FC031D17
MI quantum_machine_hull.png.mcmeta      69 B  MD5 7BBAFECCADA276B15635ABABE9BB92B9
   = { "animation": { "interpolate": true, "frametime": 20 } }
每帧主色：f0 147,74,122 | f1 180,116,102 | f2 70,123,127 | f3 76,105,178 | f4 106,86,179
（品红 → 珊瑚 → 青 → 蓝 → 紫，5 秒一轮）
MI 自己原画亮度：quantum_machine_hull lum 148.1 / _top 173.7 / quantum_tank 159.7 / quantum_barrel_top 191.9
```
## 两个决策（写进脚本注释）
1. **tint 归一化**：每帧取主色后**把最亮通道拉到 255**再当 tint。原始帧亮度只有 95–130，直接用会让 tank 比旁边六个材料储罐暗一大截。归一化后得到
   `(255,128,212) (255,164,144) (141,247,255) (109,150,255) (151,123,255)`。
2. **mcmeta 逐字节复制 hull 的**，不手写 frames —— 这样 tank 与 hull 的 `interpolate`/`frametime` 永远同步。

## `tools/build-tanks.ps1`（已完成）
- 新增 `$SrcHull` 常量 + `$SourceMd5` 两条（hull 9A227C68… / mcmeta 7BBAFECC…）。
- 表项 `'quantum_tank' = @{ Material = 'quantum_hull'; Palette = 'hull' }`（**不再有 `Colour`**）。
- 新增 `function Get-PaletteTints { param([string]$Path) }`：逐帧取最常见色 → `$k = 255.0 / max(R,G,B)` → 返回 `,$tints`（每项 `@{R;G;B}`）。
- 新增 `function New-ColourisedFrames { param([System.Drawing.Bitmap]$Source, [int[]]$SourceFrames, $Tints, [double]$Lo, [double]$Hi) }`：与 `New-Colourised` 相同的 `0.40 + 0.60 * t` 映射，但每帧换一个 tint，堆成 16×(16×N) 竖条。
- 主循环新增 `if ($spec.ContainsKey('Palette')) { … continue }` 分支：top 用 `$SrcTop` 帧 0、side 按 `[int][math]::Floor($i * $sideFrames / $tints.Count)` 抽样（10 → 5 帧取 0,2,4,6,8），两份 mcmeta 都 `Copy-Item "$SrcHull.mcmeta"`。
- 校验分支：animated 时 top 期望 `16x80`、side 期望 `16x80`、`<id>_side.png.mcmeta` 与 `<id>_top.png.mcmeta` 的 MD5 必须等于 hull 的。
- **产物**：`quantum_tank_top.png` 16×80 1032 B、`quantum_tank_side.png` 16×80 1068 B、model 3507 B，两份 mcmeta MD5 均为 `7BBAFECCADA276B15635ABABE9BB92B9`。
- **实测帧均色**：`(169,85,141) (169,109,96) (94,164,169) (73,100,169) (100,82,169)`（top）；side 基本一致。之前是铱色 `(102,169,148)`。

## 两个 PowerShell 5.1 坑（本轮踩到）
1. **`New-Object System.Drawing.Bitmap(16, 16 * $n, $fmt)` 会炸**：报 `Cannot convert the "System.Object[]" value of type "System.Object[]" to type "System.UInt32"`。原因是**参数列表里逗号比乘号结合更紧**，`16 * $n` 被读成数组运算。必须先算 `$stripHeight = 16 * $n`，再 `New-Object System.Drawing.Bitmap(16, $stripHeight, $fmt)`。
2. **StrictMode 下 `$spec.Colour` 对无该键的表项会抛 `The property 'Colour' cannot be found on this object`**。改成
```powershell
$verbatim = ($spec.ContainsKey('Colour') -and $spec.Colour -eq '')
```
`tools/build-tanks.ps1` 第 466 行与第 633 行两处都已改。
【注意】`Set-Content -Encoding UTF8` 在 PS 5.1 会写 BOM，对脚本无害（反而避免中文注释乱码）。

## `tools/build-barrels.ps1`（**改到一半，未运行**）
已完成：
- 常量 `$HullTex = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/resources/assets/modern_industrialization/textures/block/quantum_machine_hull.png'`。
- `$Sources` 追加两条：`'hull'`（Path `$HullTex`，Md5 `9A227C68437B9D9F15181B74FC031D17`，Width 16，Height 80）、`'hull.mcmeta'`（Path `"$HullTex.mcmeta"`，Md5 `7BBAFECCADA276B15635ABABE9BB92B9`）。
- 表项 `'quantum_barrel' = @{ Material = 'quantum_hull'; Palette = 'hull' }`（**已删掉原来的 `Colour = 0x99FEDE`**）。

**仍需完成**（否则脚本一跑就抛 StrictMode 错）：
1. 第 ~229 行 `$isCreative = ($spec.Colour -eq '')` → 改成 `$spec.ContainsKey('Colour') -and $spec.Colour -eq ''`；校验段（~307 行）同类写法一起改。
2. 把 `Get-PaletteTints` 与 `New-ColourisedFrames` 两个函数照抄进 `build-barrels.ps1`（**务必带上 `$stripHeight = 16 * $n` 的修法**）。
3. 主循环加 animated 分支：`$drumTopBmp` / `$drumBottomBmp` / `$drumSideBmp` 三个都只有 1 帧，`SourceFrames` 给全 0；输出 `<short>_top.png` / `<short>_bottom.png` / `<short>_side.png` 各 16×80，三份 mcmeta 都 `Copy-Item` hull 的（`<short>` = id 去掉 `_barrel`，即 `quantum`）；模型不变（`cube_bottom_top`）。
4. 跑 `powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-barrels.ps1 -Name quantum_barrel`，核对帧均色是否与 tank 那五个一致，再 `tools/validate-gt-pack.ps1`。

Open objectives:
1. 完成 `quantum_barrel` 的 hull 调色板改造（m08582），并让 tank/barrel 的五个帧色一致。
2. 收尾向用户汇报：tank 已从铱色 `(102,169,148)` 改为品红/珊瑚/青/蓝/紫五帧循环，与 `quantum_machine_hull` 同 mcmeta（`interpolate:true, frametime:20`），并说明 tint 做了「最亮通道拉到 255」的归一化，否则会比旁边六个储罐暗。
3. 其余仍走 athena 的 blockstate 19 个（`modern_industrialization` 11 / `extended_industrialization` 8）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`。本轮全部是资源包 + 脚本，**没动 Java，F3+T 即可生效**。


---

## b126  2026-11-05 16:24  (tier 1, seq 6908-7001)

**主题**：quantum_tank / quantum_barrel 跟随量子机壳 RGB（已完成并汇报）

【用户原文（m08582）】`modern_industrialization:quantum_tank与modern_industrialization:quantum_barrel的配色不再跟随格雷的铱色，而是尊重modern_industrialization:quantum_machine_hull的rgb变色`
【素材】`quantum_machine_hull.png` 16×80 = 5 帧 29421 B MD5 `9A227C68437B9D9F15181B74FC031D17`；`.mcmeta` 69 B MD5 `7BBAFECCADA276B15635ABABE9BB92B9` = `{"animation":{"interpolate":true,"frametime":20}}`。原始帧主色 147,74,122 / 180,116,102 / 70,123,127 / 76,105,178 / 106,86,179。
【决策】tint 归一化（最亮通道拉到 255）→ `(255,128,212) (255,164,144) (141,247,255) (109,150,255) (151,123,255)`，否则成品比旁边六个材料储罐暗；mcmeta 逐字节复制 hull 的，保证与 hull 同相位同缓动。
【产物】`build-tanks.ps1` 表项 `'quantum_tank' = @{ Material='quantum_hull'; Palette='hull' }`，新增 `Get-PaletteTints` / `New-ColourisedFrames`；`quantum_tank_top.png` / `_side.png` 各 16×80（1032 / 1068 B），模型 3507 B，两份 mcmeta MD5 = hull 的。实测帧均色 `(169,85,141) (169,109,96) (94,164,169) (73,100,169) (100,82,169)`。
`build-barrels.ps1` 同步：`$HullTex` 常量、`$Sources` 加 `'hull'` / `'hull.mcmeta'`、表项 `'quantum_barrel' = @{ Material='quantum_hull'; Palette='hull' }`、`$isCreative = ($spec.ContainsKey('Colour') -and $spec.Colour -eq '')`、新增 palette 分支（三个 DrumBitmap 都是单帧，`New-Object 'int[]' $tints.Count` 全 0）、校验加 `elseif` palette 分支（三面高 16×N、三份 mcmeta MD5 = hull、5 帧均色必须互不相同）。产物 `quantum_top.png` 16×80 1034 B / `quantum_bottom.png` 873 B / `quantum_side.png` 1193 B，帧均色 `(179,90,148) (179,115,101) (99,173,179) (76,105,179) (106,86,179)`。
【PS 5.1 坑】`New-Object System.Drawing.Bitmap(16, 16 * $n, $fmt)` 报 `Cannot convert the "System.Object[]" value of type "System.Object[]" to type "System.UInt32"` —— **参数列表里逗号比乘号结合更紧**，必须先 `$stripHeight = 16 * $n` 再传。StrictMode 下 `$spec.Colour` 对无该键项抛 `The property 'Colour' cannot be found on this object`。
【验证】`VALIDATION PASSED`，`Files 1554 / PNGs 1265 / JSONs 150`。


---

## b127  2026-11-05 16:24  (tier 1, seq 7005-7056)

**主题**：汇报 + `plasma_handling_iridium_machine_casing` 现状确认

- 向用户汇报了 tank/barrel 的五帧色表与产物字节、mcmeta 同源、验证数字。
- 复查该机壳当前状态：`blockstates/plasma_handling_iridium_machine_casing.json` 122 B 只有一个 `""` 变体；`models/block` 360 B = `smfcore:gt_ctm`（`all`/`particle`/`ctm` 三键）；`models/item` 153 B `cube_all`；`models/machine_casing` 360 B 与 block 模型相同（机器渲染用的那份）。
- 素材：`casings/hpca/high_power_casing.png` 480 B MD5 `AFA3EB94DE7ECA2B5B63565796D1EE37`，`_ctm.png` 1054 B MD5 `6DE189C268875E2C4AFBD086D733C486`。


---

## b128  2026-11-05 16:24  (tier 1, seq 7058-7129)

**主题**：plasma_handling_iridium_machine_casing：铱色重绘 + active 动画（**实现已完成、构建与验证通过，待汇报**）

【用户原文（m08729）】`做一个非常复杂的改动，为新移植的modern_industrialization:plasma_handling_iridium_machine_casing除中间的纹路（蓝、青色等）外配色改为格雷铱色，并添加active纹理，当active时中间的纹路需要跟随rgb循环`
## 素材与分类（决定性）
```
casings/hpca/high_power_casing.png       16x16   480 B  MD5 AFA3EB94DE7ECA2B5B63565796D1EE37   12 个色调
casings/hpca/high_power_casing_ctm.png   32x32  1054 B  MD5 6DE189C268875E2C4AFBD086D733C486   12 个色调（同 12 个）
机身 9 个中性/暖灰：199,193,190 x38 / 175,168,166 x30 / 238,233,228 x29 / 222,217,212 x25 /
                    128,119,121 x23 / 103,94,96 x22 / 151,143,143 x19 / 79,69,73 x19 / 254,251,244 x7
中间纹路 3 个青蓝：175,233,255 x16 / 173,213,255 x16 / 177,253,255 x12          <- base 共 44 px
```
分类规则：`(B - R) >= 40` 才算纹路。机身最大 `B-R` 只有约 +4，纹路是 78–82 ⇒ **逐像素精确、不依赖位置**。
格雷铱色：`ElementMaterials.java` `Iridium = ... .color(0x99fede).secondaryColor(0x6cd1cf)` ⇒ `0x99FEDE = (153,254,222)`。
## 新脚本 `tools/build-plasma-casing.ps1`（`-WhatIf`、源 MD5 全钉死、备份 `%TEMP%\plasma-casing-before\pack\`）
- `Get-ShellRange` / `Get-PatternRange` 分别统计机身与纹路的亮度窗口（机身 71.4..251.1、纹路 207.5..237.0）。
- `New-Face`：机身 `out = iridium * (0.40 + 0.60 * t)`；纹路在 `$Tint -eq $null` 时**逐字节保留格雷原色**，否则 `out = tint * (0.80 + 0.20 * t)`（取 0.80 起是刻意的：更低会让纹路比机身亮部还暗，读起来像个洞）。
- `New-Strip` 把 5 帧竖排；`Get-PaletteTints` 与 barrel 同算法（最亮通道归一化到 255）。
- **踩坑**：第一版校验用 `Test-Pattern` 判输出像素 → 报 `the casing body changes across frames (176 pixel(s))` + `the conduit pattern does not animate (0 pixel(s))`，因为**铱色机身本身也是蓝偏（B-R=69）**。改成先用格雷源图算出 `$patMask`（44 个键），校验只查这个掩码。
- 产物（`assets/modern_industrialization/`）：
```
blockstates/plasma_handling_iridium_machine_casing.json   2 变体 active=false / active=true
models/block/plasma_handling_iridium_machine_casing.json        gt_ctm → <id> + <id>_ctm
models/block/plasma_handling_iridium_machine_casing_active.json gt_ctm → <id>_active + <id>_active_ctm
models/item/plasma_handling_iridium_machine_casing.json         cube_all（静态图）
textures/block/plasma_handling_iridium_machine_casing.png       361 B  16x16
textures/block/plasma_handling_iridium_machine_casing_ctm.png   775 B  32x32
textures/block/plasma_handling_iridium_machine_casing_active.png      933 B  16x80
textures/block/plasma_handling_iridium_machine_casing_active_ctm.png 2981 B  32x160
上述两张 _active 各配 .mcmeta = hull 的 69 B 原件（MD5 7BBAFECC…，5 帧自动推导）
```
实测 active 五帧均色 `(130,171,165) (130,177,154) (113,189,171) (108,174,171) (114,170,171)`；校验「机身 0 px 变化 / 纹路 ≥20 px 变化 / mcmeta = hull」全部通过，输出 `PLASMA CASING DONE: body in GregTech iridium, 5 conduit frame(s)`。
## Java 侧（三处）
1. `src/main/java/com/smf/core/mixin/MIBlockCoilMixin.java` 条件扩成：
```java
if (!id.endsWith("_coil") && !id.equals("plasma_handling_iridium_machine_casing")) { return; }
Function<BlockBehaviour.Properties, Block> replacement = ActiveCasingBlock::new;
params.ctor = (Function) replacement;
```
（该机壳是 `MachineCasings.java:78` `createBlockImitation(...)` 的材质部件方块，走 `MIBlock.block(...)`，与线圈同一路径，所以给了 `active` 属性。）
2. 新建 `src/main/java/com/smf/core/mixin/GeneratorMultiblockActiveMembersMixin.java`：`@Mixin(GeneratorMultiblockBlockEntity.class)`、`@Shadow @Final private IsActiveComponent isActiveComponent;`、`@Inject(method = "tick", at = @At("TAIL"))`；状态变化时遍历 `shape.simpleMembers` 的**包围盒**（不是只遍历成员，因为等离子涡轮只有 16 个成员格，其余是同一方块的主机壳），`ShapeMatcher.toWorldPos(controller, facing, new BlockPos(x,y,z))` 转世界坐标，只给 `instanceof ActiveBlock` 的方块写 `level.setBlock(pos, state.setValue(property, active), Block.UPDATE_CLIENTS)`，点亮的坐标记在 `smfcore$litMembers` 里，关掉时逐个清。
3. `src/main/java/com/smf/core/client/model/gtctm/GtCtmBakedModel.java` 里 UV 归一化改为两轴都用**帧宽**，否则动画竖条（32×160）会把 `contents().height()` 当成 160 而算错格子：
```java
int spriteWidth = sprite.contents().width();
int spriteHeight = spriteWidth;
```
4. `src/main/resources/smfcore.mixins.json` 在 `"CraftingMultiblockActiveMembersMixin",` 之后插入 `"GeneratorMultiblockActiveMembersMixin",`。
## 已核对过的 MI 事实（防 mixin 运行期报错）
```
GeneratorMultiblockBlockEntity.java:71   private final IsActiveComponent isActiveComponent;
IsActiveComponent.java:33                public boolean isActive = false;
ShapeMatcher.java:71                     public static BlockPos toWorldPos(BlockPos controllerPos, Direction controllerDirection, BlockPos templatePos)
MultiblockMachineBlockEntity.java:106    public abstract ShapeTemplate getActiveShape();
MultiblockMachineBlockEntity.java:115    public OrientationComponent getOrientation();
MultiblockMachines.java:318              largeTurbineShape(MachineCasing mainCasing, SimpleMember casing, SimpleMember pipe)  (z=0 与 z=3 的环 = casing 成员，其余 = 主机壳)
```
## 构建与验证
`$env:GRADLE_USER_HOME='D:\.env\.gradle'; .\gradlew.bat build --console=plain` → **BUILD SUCCESSFUL in 4s**（PowerShell 的 `[exit code: 1]` 是 gradle 写 stderr 的假象）。`tools/validate-gt-pack.ps1` → **VALIDATION PASSED**，`Files 1559 / PNGs 1267 / JSONs 151`，仅 gravichestplate 警告。

Open objectives:
1. 确认 jar 内已打进 `com/smf/core/mixin/GeneratorMultiblockActiveMembersMixin.class`（尚未核对）。
2. 向用户汇报 m08729 的结果：机身改格雷铱色、纹路静态保持原色、active 时纹路走 5 帧 hull 色循环并带 .mcmeta、驱动是等离子涡轮运行状态、**必须重启游戏**（改了 Java）。
3. 若游戏内 active 不亮，排查顺序：`MIBlockCoilMixin` 是否真的给该 id 换上了 `ActiveCasingBlock`（可看 `active` 属性是否存在）→ `GeneratorMultiblockActiveMembersMixin` 的 `tick` 注入是否命中。
4. 其余仍走 athena 的 blockstate 19 个（`modern_industrialization` 11 / `extended_industrialization` 8）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b129  2026-11-05 16:42  (tier 1, seq 7057-7155)

**主题**：等离子机壳实现（已并入 b128，勿重做）

【内容】`modern_industrialization:plasma_handling_iridium_machine_casing` 的铱色重绘 + active 动画：`tools/build-plasma-casing.ps1`（纹路判据 `(B−R) >= 40` 圈出 44 px；机身走格雷铱色 40%–100% 亮度映射；静止时纹路逐字节保留原色；active 时纹路走 `quantum_machine_hull` 的 5 帧、mcmeta 逐字节复制）、`MIBlockCoilMixin` 条件扩到该 id、新建 `GeneratorMultiblockActiveMembersMixin`、`GtCtmBakedModel` 的 UV 改用帧宽。产物与验证数字见 b128。


---

## b130  2026-11-05 16:42  (tier 1, seq 7159-7229)

**主题**：用户报告仓室不激活 + 我加诊断日志（**诊断代码已删除，结论见 b129**）

【用户原文（m08857）】`有一个问题，仓室的变化后纹理虽然正确连接但不会在机器运行时变成active使纹理发生rgb动画`
## 当时的排查与结论
- 确认游戏在 00:28:55 重启过、jar 是 00:23:43 构建的、日志里**没有 mixin 报错**（`run/logs/latest.log` 92046 B）⇒ 两个 mixin 都成功应用了，`tick` 注入没失败。
- 日志尾部线索：00:32:01 `[Server thread/INFO] 已将1个[超高压能量输出仓]给予Dev`（用户在给等离子涡轮接能量输出仓），00:33:06 存档暂停。
- 当时误判为「机壳方块本身没点亮」，于是给两处加临时诊断（`[plasma] MIBlock.block() …` / `[plasma] diag controller=… shapeFound=… members=… bboxActiveCapable=… plasmaBlocks=… plasmaHasActiveProp=…` / `[plasma] active=… lit=…`，`smfcore$logBudget` 限 6 条），构建通过（BUILD SUCCESSFUL in 2s）。
- **用户随后澄清（m08901）这不是同一个问题**，诊断代码已全部删除，`MIBlockCoilMixin`/`GeneratorMultiblockActiveMembersMixin` 恢复成干净版本。教训：机壳方块本身的 active 是好的，用户说的是**仓室**。


---

## b131  2026-11-05 16:42  (tier 1, seq 7231-7243)

**主题**：真相：仓室（hatch）的 `MachineModelClientData` 从不带 `isActive`

【用户原文（m08901）】`我说的是仓室，物品输入输出仓，流体输入输出仓，能量输入输出仓，这些仓室纹理会在多方块成型时跟随多方块核心发生改变，我现在说的就是这些仓室没有active属性所以导致多方块确实在执行配方，纹理也正确连接但纹理显示的仍然是非active纹理而不是active纹理能不能理解`
## MI 仓室模型的实际形态（决定性证据）
生成树 `src/generated/resources/assets/modern_industrialization/models/block/advanced_fluid_input_hatch.json`（318 B）：
```json
{ "casing": "mv",
  "default_overlays": { "fluid_auto": "modern_industrialization:block/overlays/fluid_auto",
                        "output": "modern_industrialization:block/overlays/output_fluid",
                        "side": "modern_industrialization:block/machines/hatch_fluid/overlay_side" },
  "loader": "modern_industrialization:machine" }
```
blockstate 是单一 `""` 变体。
## 根因（`HatchBlockEntity.java:108-114`）
```java
    @Override
    public MachineModelClientData getMachineModelData() {
        MachineCasing casing = isMatched() ? MachineCasings.get(matchedCasing) : null;
        MachineModelClientData data = new MachineModelClientData(casing);
        orientation.writeModelData(data);
        return data;          // ← 从不调用 .active(...)，isActive 永远是 false
    }
```
对比 `GeneratorMultiblockBlockEntity.java:97-98`：`return new MachineModelClientData(null, orientation.facingDirection).active(isActiveComponent.isActive);` —— 所以核心方块会变、仓室不会。这与用户描述完全吻合。
- `HatchBlockEntity.link(MachineCasing casing)`（`:95-97`）只记 `matchedCasing = casing.key`，**没有指向控制器的引用**，所以仓室无法自己查询多方块是否在运行。
- `HatchBlockEntity.tick()`（`:124-137`）只在 `lastSyncedMachineCasing != matchedCasing` 时 `sync()`。
## MI 机壳渲染管线（这是能不能修的关键）
`src/client/java/aztech/modern_industrialization/client/machines/models/MachineBakedModel.java`（8156 B）：
```java
public static final String CASING_FOLDER = "machine_casing";
public static ModelResourceLocation getCasingModelId(MachineCasing casing) {
    return ModelResourceLocation.standalone(casing.key.withPath(p -> CASING_FOLDER + "/" + p)); }

@Override
public ModelData getModelData(BlockAndTintGetter level, BlockPos pos, BlockState state, ModelData modelData) {
    var machineData = modelData.get(MachineModelClientData.KEY);
    if (machineData == null) { return modelData; }
    MachineCasing casing = Objects.requireNonNullElse(machineData.casing, baseCasing);
    return getCasingModel(casing).getModelData(level, pos, state, modelData); }

@Override
public List<BakedQuad> getQuads(@Nullable BlockState state, @Nullable Direction side, RandomSource rand,
                                ModelData extraData, @Nullable RenderType renderType) {
    var data = extraData.get(MachineModelClientData.KEY);
    if (data == null) { data = defaultData; }
    MachineCasing casing = Objects.requireNonNullElse(data.casing, baseCasing);
    ...
    if (side != null) {
        quads.addAll(getCasingModel(casing).getQuads(state, side, rand, extraData, renderType));   // ← 关键
        ... overlay 用 getSprite(sprites, side, facingDirection, false) ...
    }
```
⇒ **我们的 `smfcore:gt_ctm` 机壳模型作为 machine casing 被调用时，`getModelData` 与 `getQuads` 都能拿到完整的 `ModelData`（其中含 `MachineModelClientData.KEY`）**。所以只要 gt_ctm 认识 `isActive`，仓室就会自动跟着核心一起切 active —— 不需要给仓室加任何方块状态属性。
`MachineModelClientData`（`machines/models/MachineModelClientData.java`）字段：`@Nullable public final MachineCasing casing;`、`@Nullable public Direction frontDirection;`、`public boolean isActive = false;`、`@Nullable public Direction outputDirection;`、`public boolean itemAutoExtract;`、`public boolean fluidAutoExtract;`，以及 `public MachineModelClientData active(boolean isActive)`。
`MachineBlockEntity.java:185-189`：`public final ModelData getModelData() { return ModelData.builder().with(MachineModelClientData.KEY, getMachineModelData()).build(); }`；`:192-199` `sync()` → `sync(true)` → `syncCausesRemesh` + `super.sync()`。
`MachineCasing` 从 `MachineCasings.get(matchedCasing)` 取，`casing.key.withPath(p -> "machine_casing/" + p)` → 即包内 `models/machine_casing/plasma_handling_iridium_machine_casing.json`。

## 已拟定的修法（**尚未实现**）
**Part A（Java，模型侧）**：给 `smfcore:gt_ctm` 增加可选的 active 贴图对：
- `GtCtmGeometry.fromJson` 读 `textures.active` / `textures.active_ctm`（缺省无 → 行为不变）；
- `GtCtmBakedModel.getModelData` 里读 `modelData.get(MachineModelClientData.KEY)`，若 `!= null && data.isActive` 就把「active」标记塞进自己返回的 ModelData（**必须保留 MI 的 KEY，否则 MachineBakedModel 的 overlay/casing 逻辑会退化**）；
- `getQuads` 按标记选 active 那套 sprite；bake 时两套 quad 都预先算好。
**Part B（Java，仓室侧）**：让 `HatchBlockEntity.getMachineModelData()` 带上 `.active(...)` —— Mixin `@Inject(method="getMachineModelData", at=@At("RETURN"), cancellable=true)` 后对 `data.active(smfcore$active)`。难点是 `smfcore$active` 必须同步到客户端（MI 的 `sync()` 走 `writeClientNbt`/`readClientNbt`，`MachineBlockEntity.java:213` `component.writeClientNbt(tag, registries)`、`:238` `component.readClientNbt(tag, registries)`），而且仓室没有控制器引用 —— 需要在我们的多方块驱动（`CraftingMultiblockActiveMembersMixin` / `GeneratorMultiblockActiveMembersMixin`）里顺便给仓室 BE 打标记并 `sync()`。

Open objectives:
1. 实现 Part A + Part B，让仓室在多方块运行时显示 active 机壳贴图（m08901）。
2. 若 Part B 的客户端同步代价过高，备选：让 `HatchBlockEntity` 在客户端通过「matchedCasing + 邻近控制器查询」推导 active（未验证可行性）。
3. 其余仍走 athena 的 blockstate 19 个（`modern_industrialization` 11 / `extended_industrialization` 8）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b132  2026-11-05 16:42  (tier 1, seq 7244-7246)

**主题**：仓室 active：可行性分析（Part A / Part B）

【问题重述（用户 m08901）】仓室（item/fluid/energy 输入输出仓）在多方块成型后会拿核心的机壳纹理，但**永远显示非 active 那张**。
【已核实的三条链路（细节见 b131）】
1. `HatchBlockEntity.getMachineModelData()`（`:108-114`）只 `new MachineModelClientData(casing)`，**从不 `.active(...)`** → `isActive` 恒为 false。
2. `MachineBakedModel.getModelData(...)` 会把 `modelData` **原样**转交给机壳模型：`return getCasingModel(casing).getModelData(level, pos, state, modelData);`；`getQuads(...)` 也把 `extraData` 原样传给 `getCasingModel(casing).getQuads(state, side, rand, extraData, renderType)`。⇒ **我们的 `smfcore:gt_ctm` 机壳模型能读到 `MachineModelClientData`**。
3. `MachineBlockEntity.getModelData()`（`:185-189`）= `ModelData.builder().with(MachineModelClientData.KEY, getMachineModelData()).build()`，`sync()` → `sync(true)` 打 remesh 标记。
【结论】**不需要给仓室加方块状态属性**，只要（Part A）gt_ctm 认识 `isActive`、（Part B）仓室把 active 报出去。
【Part A 设计】`GtCtmGeometry.fromJson` 读可选 `textures.active` / `textures.active_ctm`；`GtCtmBakedModel.getModelData` 读 `modelData.get(MachineModelClientData.KEY)`，`isActive` 时往返回的 ModelData 里塞我们的标记（**必须保留 MI 的 KEY**，否则 overlay/casing 逻辑退化）；`getQuads` 按标记选 active 那套预烘焙 quad。缺省没有 active 贴图的模型行为完全不变。
【Part B 设计】mixin `HatchBlockEntity.getMachineModelData` 的 RETURN 处 `.active(...)`；active 值由我们的多方块驱动（`CraftingMultiblockActiveMembersMixin` / `GeneratorMultiblockActiveMembersMixin`）在翻状态时同步给仓室 BE 并 `sync()`，客户端靠 `writeClientNbt`/`readClientNbt`（`MachineBlockEntity.java:213` / `:238`）带过去。
【风险】仓室没有控制器引用（`link()` 只记 `matchedCasing`），必须由驱动侧主动打标记。


---

## b133  2026-11-05 16:50  (tier 1, seq 7247-7251)

**主题**：仓室 active：可行性分析（Part A / Part B）

【问题重述（用户 m08901）】仓室（item/fluid/energy 输入输出仓）在多方块成型后会拿核心的机壳纹理，但**永远显示非 active 那张**。
【已核实的三条链路（细节见 b131）】
1. `HatchBlockEntity.getMachineModelData()`（`:108-114`）只 `new MachineModelClientData(casing)`，**从不 `.active(...)`** → `isActive` 恒为 false。
2. `MachineBakedModel.getModelData(...)` 会把 `modelData` **原样**转交给机壳模型：`return getCasingModel(casing).getModelData(level, pos, state, modelData);`；`getQuads(...)` 也把 `extraData` 原样传给 `getCasingModel(casing).getQuads(state, side, rand, extraData, renderType)`。⇒ **我们的 `smfcore:gt_ctm` 机壳模型能读到 `MachineModelClientData`**。
3. `MachineBlockEntity.getModelData()`（`:185-189`）= `ModelData.builder().with(MachineModelClientData.KEY, getMachineModelData()).build()`，`sync()` → `sync(true)` 打 remesh 标记。
【结论】**不需要给仓室加方块状态属性**，只要（Part A）gt_ctm 认识 `isActive`、（Part B）仓室把 active 报出去。
【Part A 设计】`GtCtmGeometry.fromJson` 读可选 `textures.active` / `textures.active_ctm`；`GtCtmBakedModel.getModelData` 读 `modelData.get(MachineModelClientData.KEY)`，`isActive` 时往返回的 ModelData 里塞我们的标记（**必须保留 MI 的 KEY**，否则 overlay/casing 逻辑退化）；`getQuads` 按标记选 active 那套预烘焙 quad。缺省没有 active 贴图的模型行为完全不变。
【Part B 设计】mixin `HatchBlockEntity.getMachineModelData` 的 RETURN 处 `.active(...)`；active 值由我们的多方块驱动（`CraftingMultiblockActiveMembersMixin` / `GeneratorMultiblockActiveMembersMixin`）在翻状态时同步给仓室 BE 并 `sync()`，客户端靠 `writeClientNbt`/`readClientNbt`（`MachineBlockEntity.java:213` / `:238`）带过去。
【风险】仓室没有控制器引用（`link()` 只记 `matchedCasing`），必须由驱动侧主动打标记。


---

## b134  2026-11-05 16:50  (tier 1, seq 7261-7404)

**主题**：仓室 active：Part A + Part B 已实现并通过构建（TASK AS OF THIS BLOCK）

## 已确认的 MI 事实（javap 对 `D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar` 核对）
```
MBE: public net.minecraft.nbt.CompoundTag getUpdateTag(net.minecraft.core.HolderLookup$Provider);
MBE: public final void load(net.minecraft.nbt.CompoundTag, net.minecraft.core.HolderLookup$Provider, boolean);
MBE: public void sync();  public void sync(boolean);
HBE: public abstract class HatchBlockEntity extends MachineBlockEntity implements Tickable
HBE: public MachineModelClientData getMachineModelData();
MMCD: public MachineModelClientData active(boolean isActive) { this.isActive = isActive; return this; }
FastBlockEntity.sync() → serverWorld.getChunkSource().blockChanged(this.getBlockPos())   // 会触发 getUpdatePacket→getUpdateTag
```
MI 里 `getMachineModelData` 的 18 处声明/覆写：
`MachineBlockEntity:163`(abstract)、`AbstractStorageMachineBlockEntity:106`、`BoilerMachineBlockEntity:106`、`ConfigurableChestMachineBlockEntity:66`、`ConfigurableTankMachineBlockEntity:67`、`ElectricCraftingMachineBlockEntity:89`、`ElectricWaterPumpBlockEntity:101`、`GeneratorMachineBlockEntity:171`、`ReplicatorMachineBlockEntity:115`、`SteamCraftingMachineBlockEntity:65`、`SteamWaterPumpBlockEntity:73`、**`NuclearHatch:120`**、`AbstractCraftingMultiblockBlockEntity:93`(final)、`GeneratorMultiblockBlockEntity:97`(final)、`LargeTankMultiblockBlockEntity:221`、`NuclearReactorMultiblockBlockEntity:109`(final)、`SteamBoilerMultiblockBlockEntity:104`、`HatchBlockEntity:109`。

## Part A：`smfcore:gt_ctm` 支持 active 贴图对
`src/main/java/com/smf/core/client/model/gtctm/GtCtmGeometry.java`：
- 新增字段 `private final Material activeMaterial; private final Material activeCtmMaterial;`，构造器从 7 参变 9 参。
- `fromJson` 新增 `ResourceLocation activeId = resolve(textures, "active");`，传给构造器 `material(activeId), material(withSheet(textures, activeId, "active_ctm"))`。
- `bake` 新增：
```java
BakedQuad[][][] activeQuads = null;
if (this.activeMaterial != null) {
    TextureAtlasSprite activeBase = spriteGetter.apply(this.activeMaterial);
    TextureAtlasSprite activeSheet = spriteGetter.apply(this.activeCtmMaterial);
    TextureAtlasSprite[] activeBases = new TextureAtlasSprite[6];
    TextureAtlasSprite[] activeSheets = new TextureAtlasSprite[6];
    java.util.Arrays.fill(activeBases, activeBase);
    java.util.Arrays.fill(activeSheets, activeSheet);
    if (this.topMaterial != null) {
        activeBases[Direction.UP.ordinal()] = bases[Direction.UP.ordinal()];
        activeSheets[Direction.UP.ordinal()] = sheets[Direction.UP.ordinal()];
    }
    // DOWN 同理：cap 是另一种材质，不随 active 变
    activeQuads = GtCtmBakedModel.buildQuads(activeBases, activeSheets);
}
return new GtCtmBakedModel(GtCtmBakedModel.buildQuads(bases, sheets), activeQuads, particle,
        context.useAmbientOcclusion(), context.isGui3d(), context.useBlockLight(), context.getTransforms());
```
- 补 `import net.minecraft.client.renderer.block.model.BakedQuad;`（漏了会报 `错误: 找不到符号` 于 GtCtmGeometry.java:153）。
`src/main/java/com/smf/core/client/model/gtctm/GtCtmBakedModel.java`：
- 新增 `public static final ModelProperty<Boolean> ACTIVE = new ModelProperty<>();`、字段 `private final BakedQuad[][][] activeQuads;`，构造器签名 `GtCtmBakedModel(BakedQuad[][][] quads, BakedQuad[][][] activeQuads, TextureAtlasSprite particle, boolean ambientOcclusion, boolean gui3d, boolean blockLight, ItemTransforms transforms)`。
- `getQuads` 开头选表：
```java
BakedQuad[][][] table = this.quads;
if (this.activeQuads != null && Boolean.TRUE.equals(data.get(ACTIVE))) { table = this.activeQuads; }
BakedQuad[][] perFace = table[f];
```
- `getModelData` 尾部（原来的一行简化成）：
```java
MachineModelClientData machine = data.get(MachineModelClientData.KEY);
boolean active = machine != null && machine.isActive && this.activeQuads != null;
if (bits == 0L && !active) { return data; }
ModelData.Builder builder = data.derive();
if (bits != 0L) { builder.with(CONNECTIONS, bits); }
if (active) { builder.with(ACTIVE, Boolean.TRUE); }
return builder.build();
```
（`derive()` 保留 MI 的 KEY；`active` 只有在模型真的带 active 贴图时才置位，所以 heatproof 等老机壳行为不变。）
- 补 `import aztech.modern_industrialization.machines.models.MachineModelClientData;`。

## Part B：仓室把 active 报出去
- 新建 `src/main/java/com/smf/core/machines/multiblock/MachineActiveFlag.java`：
```java
public interface MachineActiveFlag {
    boolean smfcore$isActive();
    void smfcore$setActive(boolean active);
}
```
- 新建 `src/main/java/com/smf/core/mixin/HatchActiveFlagMixin.java`：`@Mixin(HatchBlockEntity.class) public abstract class HatchActiveFlagMixin implements MachineActiveFlag`，`@Unique private boolean smfcore$active = false;`，两方法直通；注入
```java
@Inject(method = "getMachineModelData", at = @At("RETURN"), cancellable = true)
private void smfcore$reportActive(CallbackInfoReturnable<MachineModelClientData> cir) {
    if (this.smfcore$active) {
        MachineModelClientData data = cir.getReturnValue();
        if (data != null) { cir.setReturnValue(data.active(true)); }
    }
}
```
- 新建 `src/main/java/com/smf/core/mixin/MachineBlockEntityActiveFlagMixin.java`：`@Mixin(MachineBlockEntity.class)`，`@Inject(method = "getUpdateTag(Lnet/minecraft/core/HolderLookup$Provider;)Lnet/minecraft/nbt/CompoundTag;", at = @At("TAIL"))` → `if ((Object) this instanceof MachineActiveFlag flag) cir.getReturnValue().putBoolean("smfcore_active", flag.smfcore$isActive());`；`@Inject(method = "load(Lnet/minecraft/nbt/CompoundTag;Lnet/minecraft/core/HolderLookup$Provider;Z)V", at = @At("TAIL"))` → 有该键时 `flag.smfcore$setActive(tag.getBoolean("smfcore_active"))`。
- `src/main/resources/smfcore.mixins.json` 的 `mixins` 数组在 `"GeneratorMultiblockActiveMembersMixin",` 之后插入 `"HatchActiveFlagMixin",` 与 `"MachineBlockEntityActiveFlagMixin",`（现 17 项，文件 806 B）。
- 两个驱动都加 `smfcore$applyToHatches`（`unique`），在 `smfcore$applyToMembers` 末尾与「关灯」分支各调一次：
```java
private void smfcore$applyToHatches(<controller>(self), Level level, ShapeTemplate shape, boolean active) {
    if (shape == null || shape.hatchFlags.isEmpty()) { return; }
    Direction facing = self.getOrientation().facingDirection;
    BlockPos controller = self.getBlockPos();
    for (BlockPos templatePos : shape.hatchFlags.keySet()) {
        BlockPos pos = ShapeMatcher.toWorldPos(controller, facing, templatePos);
        if (!level.isLoaded(pos)) { continue; }
        if (level.getBlockEntity(pos) instanceof MachineActiveFlag flag && flag.smfcore$isActive() != active) {
            flag.smfcore$setActive(active);
            if (level.getBlockEntity(pos) instanceof MachineBlockEntity machine) { machine.sync(true); }
        }
    }
}
```
- `CraftingMultiblockActiveMembersMixin.java` 新增 import `MachineBlockEntity`、`MachineActiveFlag`。
- `GeneratorMultiblockActiveMembersMixin.java`：**顺手删掉了全部 `[plasma]` 临时诊断**（`SMFCORE_LOGGER` 字段、`smfcore$diagnosed`、`smfcore$logBudget`、整个 `smfcore$diagnose` 方法、两处 `SMFCORE_LOGGER.info`），并去掉不再使用的 `import com.smf.core.blocks.ActiveCasingBlock;`；新增 `MachineBlockEntity`、`MachineActiveFlag` import。

## 构建与产物
- `$env:GRADLE_USER_HOME='D:\.env\.gradle'; .\gradlew.bat build --console=plain` → **BUILD SUCCESSFUL in 1s**（第一次失败于缺 `BakedQuad` import）。
- jar `build/libs/smfcore-1.0.0.jar`（11/06/2026 00:49:00）内已含 `com/smf/core/mixin/HatchActiveFlagMixin.class` 2184 B、`com/smf/core/mixin/MachineBlockEntityActiveFlagMixin.class` 2744 B、`com/smf/core/machines/multiblock/MachineActiveFlag.class` 216 B、`com/smf/core/client/model/gtctm/GtCtmBakedModel.class` 16478 B、`smfcore.mixins.json` 806 B。

## 资源包侧：让机壳模型带上 active 对
`tools/build-plasma-casing.ps1`：
- `New-CtmModel` 加 `[switch]$WithActive`；真时额外写 `"active"` 与 `"active_ctm"` 两个键（指向 `<id>_active` / `<id>_active_ctm`）。
- `$paths` 新增 `Mc = Join-Path $McDir "$Id.json"`（`models/machine_casing/<id>.json`，**机器与仓室真正加载的那份**）。
- 写盘新增 `[System.IO.File]::WriteAllText($paths.Mc, (New-CtmModel $Id "${Id}_ctm" -WithActive), $Utf8)`。
- 校验新增三条：`$mc` 必须含 `'"active"'`、含 `'"active_ctm"'`、不得含 `gtceu:`。
- 实跑：`base 361 B 16x16 / ctm 775 B 32x32 / active 940 B 16x80 / ctm a 2981 B 32x160`，tints `(255,128,212) (255,164,144) (141,247,255) (109,150,255) (151,123,255)`，输出 `PLASMA CASING DONE: body in GregTech iridium, 5 conduit frame(s)`。
- `models/machine_casing/plasma_handling_iridium_machine_casing.json` 现 **558 B**，五个键 `all` / `particle` / `ctm` / `active` / `active_ctm` 全部指向 `modern_industrialization:block/plasma_handling_iridium_machine_casing*`。
- `tools/build-gt-pack.ps1:252` 的 `[post]` 列表插入 `'build-plasma-casing.ps1'`（在 `'build-freezer-overlays.ps1'` 与 `'tint-casings.ps1'` 之间，现 10 项）。
- `tools/validate-gt-pack.ps1` → **VALIDATION PASSED**，`Files 1559 / PNGs 1267 / JSONs 151`，仅 gravichestplate 警告。

Open objectives:
1. **核对 `NuclearHatch.java:120` 是否 `extends HatchBlockEntity`**：若继承且自己覆写了 `getMachineModelData`，我们的 `HatchActiveFlagMixin` 注入（打在 `HatchBlockEntity#getMachineModelData`）对核反应堆仓不会生效，需要给 `NuclearHatch` 单独加一条注入。
2. 向用户汇报（m08901）：仓室现在会跟随多方块运行切换 active 机壳贴图；机制是 gt_ctm 读 `MachineModelClientData.isActive` + 仓室 mixin 上报 + 驱动按 `shape.hatchFlags` 打标记；**改了 Java，必须重启游戏**。
3. 游戏内确认：等离子涡轮运行时，所有仓室外壳显示 active（RGB 循环）贴图；停止后回到静态；EBF 等无 active 贴图的机壳不受影响。
4. 其余仍走 athena 的 blockstate 19 个（`modern_industrialization` 11 / `extended_industrialization` 8）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b135  2026-11-06 05:08  (tier 1, seq 7405-7421)

**主题**：汇报仓室 active 修复 + 新任务：三块电压机壳

【已向用户汇报（m09098）】仓室跟着多方块运行切 active 的机制：`HatchBlockEntity` 从不上报 `isActive` → 加 `HatchActiveFlagMixin` + `MachineBlockEntityActiveFlagMixin` + 驱动按 `shape.hatchFlags` 打标记；`smfcore:gt_ctm` 通过 `MachineModelClientData.isActive` 选 active 贴图对。核反应堆仓 `NuclearHatch extends HatchBlockEntity` 且覆写里第一句是 `super.getMachineModelData()`，故也覆盖。构建 SUCCESSFUL、jar 内四个新类均在、校验 `Files 1559 / PNGs 1267 / JSONs 151`，需重启游戏。
【新任务（m09134）】三块无连接纹理的机壳：
```
modern_industrialization:turbo_machine_casing            - gtceu:hv_machine_casing
modern_industrialization:highly_advanced_machine_casing  - gtceu:ev_machine_casing
modern_industrialization:quantum_machine_casing          - gtceu:uev_machine_casing
```


---

## b136  2026-11-06 05:08  (tier 1, seq 7425-7510)

**主题**：四块机壳落地（nuclear_casing + 三块电压机壳）

## A. `nuclear_casing` ← `gtceu:corrosion_proof_casing`（有连接纹理，照抄，已完成）
```
GT base  block/casings/gcym/corrosion_proof_casing.png       2271 B  MD5 D34EB11AD53F0940B6BA63409EDDBFF6
GT sheet ..._ctm.png                                          749 B  MD5 9C0930144A5177834B2280F2CA54DD96
```
大图 **16 格全部互不相同**（行 0↔2、1↔3 相差 36–52 px），无需补格。MI 注册 `MachineCasings.java:76` `NUCLEAR = createBlockImitation(MI.id("nuclear_casing"), …)` → key == 方块 id → `IsMachineCasing = $true`。
产物：blockstate 98 B 纯 variants、`models/block` 288 B（gt_ctm 三键）、`models/item` 129 B（cube_all）、`models/machine_casing` 288 B、base 2271 B、sheet 749 B；删 11 个旧文件（`casings/nuclear_casing/ctm/0..4.png` 五块 + 同目录 top/side/bottom 三张 28207 B + 包根 `nuclear_casing_{top,side,bottom}.png` 各 871 B；后三张已用 grep 确认包内与 MI 全树 0 引用）。
`VALIDATION PASSED`，`Files 1552 / PNGs 1257 / JSONs 154`。

## B. 三块电压机壳（无连接纹理，`tools/build-plain-casing.ps1`，已完成）
`tools/build-plain-casing.ps1` 的 `$Table` 现 5 项（advanced_machine_casing / bronze_machine_casing / turbo / highly_advanced / quantum）。新增三项用逐面字段 `GtTop/TopMd5/TopSize`、`GtBottom/BottomMd5/BottomSize`：
```powershell
'turbo_machine_casing'           = @{ GtBase='block/casings/voltage/hv/side';  BaseMd5='036454E927AC0D931447FB278607FF8E'; Size=483
    GtTop='block/casings/voltage/hv/top';    TopMd5='036454E927AC0D931447FB278607FF8E'; TopSize=483
    GtBottom='block/casings/voltage/hv/bottom'; BottomMd5='4EA8B54FBC10C5CDB70A1D41E03FE64F'; BottomSize=411 }
'highly_advanced_machine_casing' = @{ GtBase='block/casings/voltage/ev/side';  BaseMd5='7509866089554466BC548BBA927F6601'; Size=485
    GtTop='block/casings/voltage/ev/top';    TopMd5='32CDF6B7265B5E2C796F2F34F39E9978'; TopSize=473
    GtBottom='block/casings/voltage/ev/bottom'; BottomMd5='32CDF6B7265B5E2C796F2F34F39E9978'; BottomSize=473 }
'quantum_machine_casing'         = @{ GtBase='block/casings/voltage/uev/side'; BaseMd5='57E30D41D404B1DB49C59156E825B0D1'; Size=2286
    GtTop='block/casings/voltage/uev/top';   TopMd5='9EC01A8CBD475C05A270CB81EF9F2B30'; TopSize=2464
    GtBottom='block/casings/voltage/uev/bottom'; BottomMd5='5A61D9DF7F9E55430002AA181493DE14'; BottomSize=2209 }
```
关键规律：**hv 是 side==top、ev 是 top==bottom、uev 三面全不同**（所以不能像 mv 那样一张图喂三面）。格雷这三块的 `casings/voltage/<tier>/` 下**只有 bottom/side/top 三张，没有 `_ctm`**。
产物（`assets/modern_industrialization/`）：blockstate 116 / 126 / 118 B 纯 variants；`textures/block/<id>{,_top,_bottom}.png` 分别为 483/483/411、485/473/473、2286/2464/2209 B。三张小图的 block 模型本来就是 MI 自己的 `cube_bottom_top`（采样 `<id>` / `_top` / `_bottom`），**模型未改**。
MI 这三块都没注册进 `MachineCasings`，也没有 `models/machine_casing/<id>.json`，所以不写机器外壳模型。
`VALIDATION PASSED`，`Files 1555 / PNGs 1257 / JSONs 157`。
**剩余仍挂 athena 的 blockstate 14 个**：`extended_industrialization` 8（6 根 tesla winding、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`）、`modern_industrialization` 6（5 个 `*_machine_hull`、`configurable_tank`）。


---

## b137  2026-11-06 05:08  (tier 1, seq 7513-7566)

**主题**：五块 machine_hull：勘察结论（**实现尚未开始**）

【用户原文（m09176）】
```
modern_industrialization:basic_machine_hull - gtceu:lv_machine_hull
modern_industrialization:turbo_machine_hull - gtceu:hv_machine_hull
modern_industrialization:advanced_machine_hull - gtceu:mv_machine_hull
modern_industrialization:highly_advanced_machine_hull - gtceu:ev_machine_hull
modern_industrialization:quantum_machine_hull - gtceu:uev_machine_hull

你需要先查看以下几点
1、modern_industrialization:*_machine_hull有无方向性，gtceu:*_machine_hull是有方向性的（就和之前改的那个储罐一样），如果MI的modern_industrialization:*_machine_hull无方向性则需要像储罐一样添加方向性（使得玩家放置在地上时正面的红色方圈会正对玩家、与储罐逻辑相同，见下）
2、gtceu:*_machine_hull的正面红色方圈是纹理的一部分还是机器特异化面，如果是机器特异化面（不在机器底层纹理上）则需要将其变成正面纹理的居中部分（融合）
3、每个hull正面的红色方圈部分在正确移植后要添加一个高亮循环动画（看起来像在加载一样）
```
## 三个问题的答案（已查明）
1. **MI 的 hull 无方向性**：包内 blockstate 1255–1437 B，只有单个 `""` 变体 + athena CTM（`default`/`up`/`down` 三组 15 槽）。
2. **GT 的红色方圈是机器特异化面，不在底层纹理上**：
   - `gtceu:block/machine/part/hull.json`（238 B）= `parent: gtceu:block/overlay/2_layer/tinted/front`，textures `overlay = gtceu:block/overlay/machine/overlay_energy_1a_out`、`overlay_tinted = gtceu:block/overlay/machine/overlay_energy_1a_tinted`。
   - `gtceu:block/overlay/2_layer/tinted/front.json`（1213 B）：element0 = `[0,0,0]..[16,16,16]` 六面（`tintindex: 1`、各带 cullface）；element1 = `[0,0,-0.096]..[16,16,-0.096]` 的 north 面片用 `#overlay`；element2 = `[0,0,-0.128]..[16,16,-0.128]` 的 north 面片用 `#overlay_tinted`、`tintindex: 2`。
   - 因此要把两层面片烘进正面纹理。
3. **正面 overlay 的精确几何（ASCII 实测 16×16）**：
```
overlay_energy_1a_out.png (212 B)          overlay_energy_1a_tinted.png (126 B)
rows 4..11  cols 4..11  的 8x8 方环         rows 6..9  cols 6..9  的 4x4 亮块
row4  --====--     row5  -rrrrrr-           ......+++#......
row6  =r....r=     rows6..9 同上            ......+###......
row10 -rrrrrr-     row11 --====--           ......####......  (共 4 行)
环厚 1px，环内 x=6..9 / y=6..9 为透明窗（4x4），正好被 tinted 填满
```
`overlay_energy_1a_out.png` MD5 `19CFB059432391175FCC243A62FC207A`、`_out_emissive.png` 186 B `FFAD34FD7923672EB031CEED1D018EFD`、`_tinted.png` `3407D4E3F6C5F85D4B172596741514C3`、`_in.png` 214 B `47238D8B774FFAA9A4343EC2A51344A5`。这些**只在 GregTech-Modern 树的 `textures/block/overlay/machine/`**（Refreshed 树没有）。

## 关键结论：GT 的 hull 根本不连接
`casings/voltage/{lv,mv,hv,ev,uev}/` 下**只有 bottom.png / side.png / top.png，没有任何 `_ctm` 大图** ⇒ GT 的 machine hull 是不连通的普通立方体。所以五块 hull **不该继续走 `smfcore:gt_ctm`**，而应改成普通模型 + 正面动画贴图。

## 素材（每 tier 都是 16×16、9 个色调、**已经按 tier 上好色**，不需 tint）
```
lv  side==top 371 B FEAD2E5A7580535D24075CB0907F604C   bottom 334 B BDC2AD597F69860C5A6A1D9724C20343   mean 99,95,90
mv  side==top==bottom 439 B 95C53BB69FD438930D7365AF99927AEC                                         mean 130,165,179
hv  side==top 483 B 036454E927AC0D931447FB278607FF8E   bottom 411 B 4EA8B54FBC10C5CDB70A1D41E03FE64F   mean 178,178,194
ev  side 485 B 7509866089554466BC548BBA927F6601  top==bottom 473 B 32CDF6B7265B5E2C796F2F34F39E9978   mean 157,130,165
uev side 2286 B 57E30D41D404B1DB49C59156E825B0D1  top 2464 B 9EC01A8CBD475C05A270CB81EF9F2B30
    bottom 2209 B 5A61D9DF7F9E55430002AA181493DE14                                                    mean 48,134,105
```
（`turbo_machine_hull` 的 hv 与 `turbo_machine_casing` 同源同 MD5；`highly_advanced_machine_hull` 的 ev side 与 `highly_advanced_machine_casing` 的 side 同 MD5 —— 两者贴图共用一套。）
MI → GT tier 映射：basic→lv、advanced→mv、turbo→hv、highly_advanced→ev、quantum→uev。

## MI 侧现状（包内）
```
models/block/<id>.json 均为 cube_bottom_top，textures side=<id>、top=<id>_top、bottom=<id>_bottom
包内只有 <id>.png（28671–29789 B 的 MI 原画），没有 _top/_bottom（回落到 MI jar）
athena 切片目录：basic→textures/block/casings/lv、advanced→casings/mv、turbo→casings/hv、
                highly_advanced→casings/ev（各 18 文件）、quantum→casings/superconductor（36 文件）
每个 casings/<tier> 只被对应那一个 hull blockstate 引用（已 grep 确认），故替换后即可删除
```
MI 注册：`MIBlock.java:91-95`
```java
public static final BlockDefinition<Block> BASIC_MACHINE_HULL = nonConductorBlock("Basic Machine Hull", MIBlockKeys.BASIC_MACHINE_HULL.location().getPath());
... ADVANCED / TURBO / HIGHLY_ADVANCED 同样 nonConductorBlock(...)
public static final BlockDefinition<Block> QUANTUM_MACHINE_HULL = block("Quantum Machine Hull", ..., BlockDefinitionParams.defaultStone().explosionResistance(6000f).dontConductRedstone());
```
`MIBlockKeys.java:35-39` 五个 `block("..._machine_hull")`；`CableTier.java:52-53` `MV = new CableTier("mv", ... MIBlockKeys.ADVANCED_MACHINE_HULL)`、`HV = … TURBO_MACHINE_HULL`。
**待确认**：`nonConductorBlock(...)` 是否最终走 `MIBlock.block(String, String, BlockDefinitionParams)`（我们的 mixin 注入点）——`MIBlock.java` 的真实路径不是 `.refer\...\blocks\blockentity\MIBlock.java`，要用 `Get-ChildItem -Recurse -Filter MIBlock.java` 重新定位后再看。

## 我们的 `MIBlockCoilMixin` 现状（`src/main/java/com/smf/core/mixin/MIBlockCoilMixin.java`）
```java
@Mixin(MIBlock.class)
public class MIBlockCoilMixin {
    @SuppressWarnings({"unchecked", "rawtypes"})
    @Inject(method = "block(Ljava/lang/String;Ljava/lang/String;Laztech/modern_industrialization/MIBlock$BlockDefinitionParams;)Laztech/modern_industrialization/definition/BlockDefinition;",
            at = @At("HEAD"))
    private static void smfcore$giveCoilsAnActiveState(String englishName, String id,
            MIBlock.BlockDefinitionParams params, CallbackInfoReturnable<?> cir) {
        if (id == null) { return; }
        if (!id.endsWith("_coil") && !id.equals("plasma_handling_iridium_machine_casing")) { return; }
        if (id.equals("plasma_handling_iridium_machine_casing")) {
            org.slf4j.LoggerFactory.getLogger("smfcore")
                    .info("[plasma] MIBlock.block() is creating '{}' with ActiveCasingBlock", id);
        }
        Function<BlockBehaviour.Properties, Block> replacement = ActiveCasingBlock::new;
        params.ctor = (Function) replacement;
    }
}
```
（里面那条 `[plasma]` info 日志是遗留的临时诊断，应删。）

## 拟定实现方案（**尚未动手**）
1. **Java**：新建 `com.smf.core.blocks.FacingCasingBlock extends Block`（`BlockStateProperties.HORIZONTAL_FACING`，`createBlockStateDefinition` 加属性，`getStateForPlacement` 返回 `state.setValue(FACING, ctx.getHorizontalDirection().getOpposite())`，与 `TankFacingMixin` 的语义一致：正面朝玩家）；在 `MIBlockCoilMixin` 里加分支 `id.endsWith("_machine_hull")` → `params.ctor = (Function) FacingCasingBlock::new`（不要用 `instanceof`，因为 `Block` 构造期还没注册、拿不到 registry id）。顺手删掉 `[plasma]` 日志。
2. **方块状态**：写 4 个朝向变体（`facing=north` y0 / `east` y90 / `south` y180 / `west` y270），pack 与 mod 两侧都写（否则包内残留的 athena blockstate 会赢）。删掉 `textures/block/casings/{lv,mv,hv,ev,superconductor}/` 这些 athena 切片目录。
3. **模型**：`minecraft:block/cube`（六面可分别指定）+ `north = <id>_front`、`down = <id>_bottom`、`up = <id>_top`、`south/east/west = <id>`、`particle = <id>`；物品模型同形（格雷的物品模型就是方块模型）。
4. **正面贴图**：`<id>_front.png` = 16×(16×N) 竖排动画。第 0 帧构图：以 GT tier side 贴图为底，把 `overlay_energy_1a_out` 的 8×8 方形环合成到 x=4..11 / y=4..11（alpha 混合），再把 `overlay_energy_1a_tinted` 的 4×4 块合成到 x=6..9 / y=6..9（**用该 tier 主色调提亮后的颜色上色**，因为 GT 用 `tintindex: 2` 染色）。配色参考各 tier 的均值：lv 99,95,90 / mv 130,165,179 / hv 178,178,194 / ev 157,130,165 / uev 48,134,105。
5. **动画**：只让环形像素动——按 `atan2(y-7.5, x-7.5)` 算环上相位，亮度乘 `1 + k * max(0, cos(angle - phase))^2`（旋转高亮，像加载圈）；帧数 N 取 16 左右、`frametime` 1–2，并写 `.mcmeta`。窗口内 4×4 与外壳保持静态。
6. 另写 `tools/build-machine-hulls.ps1`（表驱动 5 项、`-Name`/`-WhatIf`、源 MD5+尺寸钉死、备份 `%TEMP%\machine-hulls-before\`），并加入 `tools/build-gt-pack.ps1` 的 `[post]` 列表（当前 10 项，末项 `tint-casings.ps1`）。
7. 收尾 `./gradlew.bat build` + `tools/validate-gt-pack.ps1`，删掉临时探针 `tools/_probe-hull.ps1`。

Open objectives:
1. 按上面 7 步实现五块 machine_hull（m09176 的三条要求）。
2. 确认 `nonConductorBlock(...)` 是否经过 `MIBlock.block(String,String,BlockDefinitionParams)`（决定 mixin 能否覆盖全部 5 块；quantum 明确走 `block(...)`，其余四块走 `nonConductorBlock(...)`）。
3. 剩余仍走 athena 的 blockstate 14 个（EI 8 / MI 6，MI 那 6 个正是本次要处理掉 5 个 hull + `configurable_tank`）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`（当前基线 `Files 1555 / PNGs 1257 / JSONs 157`）。


---

## b138  2026-11-06 05:09  (tier 1, seq 7558-7571)

**主题**：五块 machine_hull：实现前的最后确认（**代码仍未写**）

## 已确认：`nonConductorBlock` 确实经过我们的注入点
`.refer/Modern-Industrialization-1.21.x/src/main/java/aztech/modern_industrialization/MIBlock.java`（真实路径在 `modern_industrialization/MIBlock.java`，**不在** `blocks/blockentity/` 子包）：
```java
:91-94  BASIC / ADVANCED / TURBO / HIGHLY_ADVANCED = nonConductorBlock("... Machine Hull", MIBlockKeys.…_MACHINE_HULL.location().getPath());
:95     QUANTUM_MACHINE_HULL = block("Quantum Machine Hull", MIBlockKeys.QUANTUM_MACHINE_HULL.location().getPath(),
                                    BlockDefinitionParams.defaultStone().explosionResistance(6000f).dontConductRedstone());
:161-162 public static BlockDefinition<Block> nonConductorBlock(String englishName, String id) {
             return MIBlock.block(englishName, id, BlockDefinitionParams.defaultStone().dontConductRedstone()); }
:141-142 public static <T extends Block> BlockDefinition<T> block(String englishName, String id, BlockDefinitionParams<T> params)
:157-158 public static BlockDefinition<Block> block(String englishName, String id) { return MIBlock.block(englishName, id, BlockDefinitionParams.defaultStone()); }
:176     public static class BlockDefinitionParams<T extends Block>
:206     public static BlockDefinitionParams<Block> of(BlockBehaviour.Properties properties)
             { return new BlockDefinitionParams<>(properties, Block::new, BlockItem::new, ...); }
:217     public <U extends Block> BlockDefinitionParams<U> withBlockConstructor(Function<BlockBehaviour.Properties, U> ctor)
```
⇒ **五块 hull 全部走 `block(String,String,BlockDefinitionParams)`，我们的 `MIBlockCoilMixin`（注入该三参方法 HEAD）能覆盖全部 5 块**，只要把条件扩成 `id.endsWith("_machine_hull")`。这一点原来标为"待确认"，现已确认可行。

## 磁盘现状（本轮为止，**尚未写任何 hull 代码或产物**）
- `src/main/java/com/smf/core/blocks/FacingCasingBlock.java` —— 不存在。
- `tools/build-machine-hulls.ps1` —— 不存在。
- `tools/_probe-hull.ps1`（1045 B，临时只读探针，测各 tier `side.png` 的色调与均值）—— **用完需删**。
- 包内 `textures/block/` 下 hull 贴图仍是 MI 原画：`basic_machine_hull{,_top,_bottom}.png` 29776/29702/29716 B、`advanced_…` 29789/29792/29749 B、`turbo_…` 28671/28893/28892 B、`highly_advanced_…` 28883/28899/28912 B、`quantum_…` 29421/29797/29886 B（quantum 三张各带 69 B `.mcmeta`，是 MI 自己的 5 帧动画）。
- 探针实测各 tier `side.png` 都是 **16×16、9 个色调、已按 tier 上好色**（lv mean 99,95,90；mv 130,165,179；hv 178,178,194；ev 157,130,165；uev 48,134,105），所以 **移植时直接逐字节复制、不做 tint**。

## 实现清单（照 b137 的方案，未开始）
1. 新建 `com.smf.core.blocks.FacingCasingBlock extends Block`：`HORIZONTAL_FACING` + `createBlockStateDefinition` + `getStateForPlacement` 返回 `getOpposite()`（正面朝玩家，与 `TankFacingMixin` 同语义）。
2. `MIBlockCoilMixin` 加分支：`id.endsWith("_machine_hull")` → `params.ctor = FacingCasingBlock::new`；同时删掉遗留的 `[plasma]` info 日志。
3. 正反面模型与方块状态：4 个朝向变体（north y0 / east y90 / south y180 / west y270），pack 与 mod 两侧都写；模型 `minecraft:block/cube`，`north = <id>_front`、`up = <id>_top`、`down = <id>_bottom`、其余三面与 particle = `<id>`；物品模型同形。
4. 正面贴图 `<id>_front.png` = 16×(16×N) 竖排：底 = GT tier `side.png`，叠 `overlay_energy_1a_out`（8×8 环在 x4..11/y4..11）+ `overlay_energy_1a_tinted`（4×4 在 x6..9/y6..9，按该 tier 主色上色），环像素做旋转高亮动画（`atan2(y-7.5, x-7.5)` 相位 + `cos^2` 衰减），配 `.mcmeta`。
5. 新脚本 `tools/build-machine-hulls.ps1`（表驱动 5 项、`-Name`/`-WhatIf`、源 MD5+尺寸钉死、备份 `%TEMP%\machine-hulls-before\`），加入 `tools/build-gt-pack.ps1` 的 `[post]` 列表（现 10 项）。
6. 删 `textures/block/casings/{lv,mv,hv,ev,superconductor}/`（各 18 文件；superconductor 36 文件，已确认只被 `quantum_machine_hull.json` 引用）。
7. `./gradlew.bat build` + `tools/validate-gt-pack.ps1`；删 `tools/_probe-hull.ps1`。

Open objectives:
1. 按上面 7 步实现五块 machine_hull（m09176 的三条要求：加方向性、红圈融进正面纹理、红圈高亮循环动画）。
2. 剩余仍走 athena 的 blockstate 14 个（EI 8 / MI 6，其中 MI 的 6 个正是本次要处理的 5 块 hull + `configurable_tank`）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`（当前基线 `Files 1555 / PNGs 1257 / JSONs 157`）。


---

## b139  2026-11-06 09:21  (tier 1, seq 7511-7577)

**主题**：五块 machine_hull：勘察（结论见 b137/b138）

【用户原文（m09176）】要求把 `basic/advanced/turbo/highly_advanced/quantum_machine_hull` 依次迁到 `gtceu:{lv,mv,hv,ev,uev}_machine_hull`，并先回答三点：① MI 的 hull 有无方向性；② 格雷正面的红圈是纹理还是特异化面；③ 红圈要加高亮循环动画。
【答案】① MI 无方向性（blockstate 单个 `""` 变体 + athena）；② 红圈是特异化面（`gtceu:block/machine/part/hull` → `overlay/2_layer/tinted/front`，两块 z=−0.096 / −0.128 的 north 面片）；③ 待实现。
【已查明】GT 的 `casings/voltage/{lv,mv,hv,ev,uev}/` 只有 bottom/side/top，**没有 `_ctm`** ⇒ hull 不连通。素材 MD5/尺寸：lv side=top 371 B `FEAD2E5A7580535D24075CB0907F604C`、bottom 334 B `BDC2AD597F69860C5A6A1D9724C20343`；mv 三面全 439 B `95C53BB69FD438930D7365AF99927AEC`；hv side=top 483 B `036454E927AC0D931447FB278607FF8E`、bottom 411 B `4EA8B54FBC10C5CDB70A1D41E03FE64F`；ev side 485 B `7509866089554466BC548BBA927F6601`、top=bottom 473 B `32CDF6B7265B5E2C796F2F34F39E9978`；uev side 2286 B `57E30D41D404B1DB49C59156E825B0D1`、top 2464 B `9EC01A8CBD475C05A270CB81EF9F2B30`、bottom 2209 B `5A61D9DF7F9E55430002AA181493DE14`。overlay `overlay_energy_1a_out.png` 212 B `19CFB059432391175FCC243A62FC207A`、`overlay_energy_1a_tinted.png` 126 B `3407D4E3F6C5F85D4B172596741514C3`（只在 GregTech-Modern 树）。
【MI 注册】`MIBlock.java:91-94` 四块走 `nonConductorBlock(...)`，`:95` quantum 走 `block(...)`；`nonConductorBlock` 定义在 `:161-162` `return MIBlock.block(englishName, id, BlockDefinitionParams.defaultStone().dontConductRedstone());` ⇒ **五块全部经过 `block(String,String,BlockDefinitionParams)`**，我们的 `MIBlockCoilMixin` 能全覆盖。


---

## b140  2026-11-06 09:21  (tier 1, seq 7581-7586)

**主题**：五块 machine_hull：动手前的最后核对

- 磁盘确认：`FacingCasingBlock.java`、`tools/build-machine-hulls.ps1` 均不存在；`tools/_probe-hull.ps1`（1045 B 临时探针）待删。
- 包内 hull 贴图仍是 MI 原画（28671–29886 B；quantum 三张各带 69 B `.mcmeta`，是 MI 自己的 5 帧动画）。
- 各 tier `side.png` 实测 16×16、9 个色调、**已按 tier 上好色**（lv mean 99,95,90 / mv 130,165,179 / hv 178,178,194 / ev 157,130,165 / uev 48,134,105）⇒ 直接逐字节复制，不做 tint。
- `minecraft:block/cube`（从 `build\moddev\artifacts\neoforge-21.1.244-client-extra-aka-minecraft-resources.jar` 核对）：六面引用 `#down/#up/#north/#south/#west/#east`，所以正反面模型用 `parent: minecraft:block/cube` 即可指定六面。


---

## b141  2026-11-06 09:21  (tier 1, seq 7590-7750)

**主题**：五块 machine_hull：实现完成（TASK AS OF THIS BLOCK）

## A. Java
新建 `src/main/java/com/smf/core/blocks/FacingCasingBlock.java`：
```java
public class FacingCasingBlock extends Block {
    public static final DirectionProperty FACING = BlockStateProperties.HORIZONTAL_FACING;
    public FacingCasingBlock(BlockBehaviour.Properties properties) {
        super(properties);
        this.registerDefaultState(this.stateDefinition.any().setValue(FACING, Direction.NORTH)); }
    @Override protected void createBlockStateDefinition(StateDefinition.Builder<Block, BlockState> builder) { builder.add(FACING); }
    @Override public BlockState getStateForPlacement(BlockPlaceContext context) {
        return this.defaultBlockState().setValue(FACING, context.getHorizontalDirection().getOpposite()); }
    @Override protected BlockState rotate(BlockState state, Rotation rotation) { return state.setValue(FACING, rotation.rotate(state.getValue(FACING))); }
    @Override protected BlockState mirror(BlockState state, Mirror mirror) { return state.rotate(mirror.getRotation(state.getValue(FACING))); }
}
```
`src/main/java/com/smf/core/mixin/MIBlockCoilMixin.java` 改成两段（并删掉了遗留的 `[plasma]` info 日志）：
```java
        if (id.endsWith("_coil") || id.equals("plasma_handling_iridium_machine_casing")) {
            Function<BlockBehaviour.Properties, Block> replacement = ActiveCasingBlock::new;
            params.ctor = (Function) replacement;
            return;
        }
        // Machine hulls carry GregTech's red energy ring on one face, so they need to remember
        // which way they were placed. MI never gives them a facing property.
        if (id.endsWith("_machine_hull")) {
            Function<BlockBehaviour.Properties, Block> replacement = FacingCasingBlock::new;
            params.ctor = (Function) replacement;
        }
```
`./gradlew.bat build` **BUILD SUCCESSFUL in 12s**；jar 内 `FacingCasingBlock.class` 4129 B、`MIBlockCoilMixin.class` 3282 B。

## B. `tools/build-machine-hulls.ps1`（表驱动 5 项、`-Name`/`-WhatIf`、源 MD5+尺寸钉死、备份 `%TEMP%\machine-hulls-before\{pack,mod}\`）
关键参数：`$FrameCount = 20`、`$FrameTime = 2`、`$RingWindow = 0.18`。**为什么是 20 帧**：红环正好 20 个格子，20 帧让高亮每帧前进恰好一格，扫动完全均匀（16 帧时步长 1.25 格、肉眼可见抖动，实测过）。
- `Get-RingPixels`：先按 `$px.A -gt 0 -and ($px.R - $px.G) -ge 40` 找出红色格子并取包围盒，再按**周长顺序**（上边左→右、右边上→下、下边右→左、左边下→上）输出 20 格；灰色 2px 描边不动。
- `New-FrontStrip`：每帧头部位置 `$frame / $Frames`，环形距离 `$offset`（>0.5 取 1−offset），`amount = (1 - offset / $RingWindow)^2 * 0.92`，颜色**混向固定亮红 (255,120,80)** —— 因为环上原像素明暗不一（180,0,0 / 200,34,12 / 222,58,29），直接乘系数会让扫动忽明忽暗，实测峰值在 129–196 之间乱跳；改成混色后每格亮度一致。
- `New-FrontFace`：底 = GT tier side；把 `overlay_energy_1a_out` 按 alpha 合成（红环 + 深灰描边）；中央 4×4 窗 `overlay_energy_1a_tinted` 用该 tier 最亮像素色**向白提亮 45%**（`$lift = 0.55 * $Tone + 0.45 * 255`）后上色 —— 格雷原版这层是 `tintindex: 2`，普通 hull 染成白色，照搬只有一片灰、看不出是窗。
- `Write-Face`：`frames -le 1` 时**逐字节 `Copy-Item` 格雷原件**（不重编码，MD5 保持一致）；多帧时 `New-Repeated` 竖向重复。`Get-MiAnimation` 读 MI 源贴图高度 /16 得帧数，并把 MI 的 `.mcmeta` 原样复制 —— 必须这么做：Minecraft 独立解析 png 与 mcmeta，包里只覆盖 png 会让 MI 的 5 帧定义套到 16×16 图上（验证器就是这么报的：`animation metadata missing: …quantum_machine_hull.png.mcmeta`）。
- 模型 `parent: minecraft:block/cube`：`north = <id>_front`、`up = <id>_top`、`down = <id>_bottom`、`south/east/west` 与 `particle` = `<id>`；物品模型 `{"parent": "modern_industrialization:block/<id>"}`；blockstate 4 变体（north y0 / east y90 / south y180 / west y270）**pack 与 mod 两侧都写**。
- 删除旧 athena 目录 `textures/block/casings/{lv,mv,hv,ev,superconductor}`（各 18 / superconductor 36 文件，备份到 `machine-hulls-before\pack\`）。
- 校验：前 16×320、帧 0 与帧 19 不同、(0,0) 跨帧不变、模型含 `north`/`_front`/`down`/`up` 且不含 `gtceu:` 与 `gt_ctm`、两份 blockstate 都有四朝向且不含 `athena`、旧目录必须消失。

## C. 结果
```
basic_machine_hull            lv   side 371 B(=GT)   front 2244 B 16x320
advanced_machine_hull         mv   439 B             front 1947 B
turbo_machine_hull            hv   483 B             front 1938 B
highly_advanced_machine_hull  ev   485 B             front 1576 B
quantum_machine_hull          uev  807 B(16x80 重复5帧) front 1973 B
```
- 静态四块的三张贴图 MD5 与格雷源**逐字节相同**（抽查 7 项全 MATCH）；quantum 三张为 16×80（MI 是 5 帧动画），带 MI 原 `.mcmeta`（`{"animation":{"interpolate":true,"frametime":20}}`），front 的 mcmeta 是 `{"animation":{"frametime":2}}`。
- 扫描验证：20 帧峰值位置依次为 index 0,1,2,…,19（每帧 +1 格，完美循环）。
- `tools/build-gt-pack.ps1:252` 的 `[post]` 列表插入 `'build-machine-hulls.ps1'`（在 `build-barrels.ps1` 与 `trim-machine-face.ps1` 之间，现 11 项）。
- `tools/validate-gt-pack.ps1` → **VALIDATION PASSED**，`Files 1462 / PNGs 1172 / JSONs 162`，仅 gravichestplate 警告。仍挂 athena 的 blockstate：MI **1**（`configurable_tank`）、EI **8**、smfcore 0。
- 已向用户汇报（m09399）：方向性、红圈烘入正面、20 帧环形扫描、素材逐字节、验证数字，并提醒**改了 Java 必须重启游戏**，且旧存档里已放置的 hull 会读成默认 north、需重放。

## D. 本轮踩到的 PowerShell 5.1 坑
- `function Get-Tone { param(...) { return ... } }` 里多一层花括号 → 函数返回的是**字符串**，下游 `$tone -gt $bestTone` 报 `Cannot compare " return 0.299 * ... " because it is not IComparable`。
- `$strip.Width = $strip.Width` 这类自赋值是无意义行，已删。
- `[System.IO.File]::ReadAllText`+`Replace` 改脚本时，如果文件是 `\n` 换行而我按 `\r\n` 匹配，会**静默不替换**（`$FrameCount = 20` 一度没生效），必须改用 edit 工具或先确认换行。
- `Get-ChildItem` 找不到 GT jar（Gradle 缓存路径与预期不同）时 `$jar` 为空 → `OpenRead` 报 `使用"1"个参数调用"OpenRead"时发生异常:"空路径名是非法的。"`；需要先用 `Get-ChildItem -Recurse -Filter '*.jar'` 定位真实文件名。

Open objectives:
1. `modern_industrialization:assembler - gtceu:lv_assembler` —— `"完全照搬，包括所有面的面纹理设定"`（m09400），尚未开始动手。
2. 其余仍走 athena 的 blockstate 9 个（MI 1 个 `configurable_tank` / EI 8 个）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`（当前基线 `Files 1462 / PNGs 1172 / JSONs 162`）。


---

## b142  2026-11-06 09:40  (tier 1, seq 7751-7768)

**主题**：hull 汇报 + 新任务：assembler

【已完成并汇报】五块 machine_hull（详见 b141）。用户确认方向：`facing` 新属性、存档旧 hull 会读成 north 需重放、改 Java 必须重启。
【新任务（m09400 原文）】`modern_industrialization:assembler - gtceu:lv_assembler 完全照搬，包括所有面的面纹理设定`


---

## b143  2026-11-06 09:40  (tier 1, seq 7772-7831)

**主题**：assembler 移植（已完成并汇报）

## GT 侧结构（从 `run/mods/gtceu-1.21.1-8.0.0-SNAPSHOT+20261028-203457-a373c6e.jar` 解出）
`assets/gtceu/models/block/machine/lv_assembler.json`（2110 B）= `{"parent":"minecraft:block/block","loader":"gtceu:machine","machine":"gtceu:lv_assembler","variants":{4 个 recipe_logic_status}}`，每个变体是 `{"parent":"gtceu:block/casings/voltage/lv","textures":{overlay_front, overlay_front_emissive, overlay_top, overlay_top_emissive}}`（suspend 用 `overlay_front_paused*`，working/waiting 用 `overlay_front_active*`）。
`assets/gtceu/models/block/machine/template/sided/sided.json`（3530 B）= `parent: gtceu:block/cube/tinted/bottom_top` + **7 个 element**：body 立方体（六面 `#bottom/#top/#side`，全 `tintindex:1`）、side 面片（东西）、top 面片（上下）、front 面片（南北）、以及 3 层 emissive（`neoforge_data {block_light:15,sky_light:15}`、`shade:false`、`tintindex:-101`）。`casings/voltage/lv.json`（233 B）只把 bottom/side/top 指向 `casings/voltage/lv/*`。
⇒ **装配机的「所有面设定」= 六面 LV 机壳 + 只有正面和顶面挂 overlay，背面/侧面/底面是 `gtceu:block/void`（全透明）**。
## MI 侧
`models/block/assembler.json`（MI generated，642 B）= `{"casing":"lv","default_overlays":{front, front_active, top, top_active, fluid_auto, item_auto, output},"loader":"modern_industrialization:machine"}`；blockstate 单个 `""` 变体；item model = `{"parent":"modern_industrialization:block/assembler"}`。
`MachineBakedModel.getSprite(sprites, side, facingDirection, isActive)`：水平面 `spriteId = (facing.get2DDataValue() - side.get2DDataValue() + 4) % 4 * 2`，垂直面 `(facing + 4) * 2`（DOWN 再 +8），active 时 +1；sprites[24]=output、[25]=item_auto、[26]=fluid_auto。**只设 front/top 时其余面为 null（不画）**，与 GT 的 void 等价。
## 做法与产物（`tools/build-machine-skins.ps1`，表驱动 `-Name`/`-WhatIf`，源 MD5 钉死，备份 `%TEMP%\machine-skins-before\pack\`）
- 直接覆盖 MI 模型已引用的 4 个槽（无需改 JSON，loader/朝向/idle↔active 全部不动）：
```
assets/modern_industrialization/textures/block/machines/assembler/
  overlay_front.png          16x16   180 B  36F123D6281D6B3F4315848147757A4E   ← gtceu overlay_front (198 B, DC1B540F1C2549E29D60A919FBE9E922)
  overlay_front_active.png   16x304  1616 B 9136F09120EE6739194265BE0F0A444F   ← gtceu overlay_front_active (1462 B, 8908BD046F94C59821910CEAEA4817B9) 19 帧
  overlay_front_active.png.mcmeta  43 B BB803E645E3793A75B91724AB18A340D（与格雷逐字节相同，frametime 2）
  overlay_top.png            16x16   240 B  C39F675EF6220F149236D3FE4A4A4187   ← gtceu overlay_top (302 B, 3ECA153C2E1058B13EFB0F2F77920F51)
  overlay_top_active.png     16x16   238 B  8403776DBA63A60ACFE5BF2F7218CA56   ← gtceu overlay_top_active (312 B, 991DACA5CE060F32083DD6A1F0C58C43)
```
- 逐像素比对 GT 原件：`overlay_front` 256 格 0 差异、`overlay_top` 256 格 0 差异、`overlay_front_active` 4864 格 0 差异（emissive 合成后仍完全一致，因为格雷的 emissive 像素与基础图重合）。
- **顺手修掉 hull 遗留问题**：MI 的 `lv` 机壳走 `models/machine_casing/lv.json` → `use_block_model` → `basic_machine_hull` 的**方块模型**，而 hull 现在北面是红环动画 → 所有 LV 机器机身会冒红环。新建 pack `models/machine_casing/lv.json`：
```json
{ "parent": "minecraft:block/cube",
  "textures": { "particle": "modern_industrialization:block/basic_machine_hull",
    "down": "...basic_machine_hull_bottom", "up": "...basic_machine_hull_top",
    "north"/"south"/"west"/"east": "...basic_machine_hull" } }
```
（`use_block_model` 用的是方块模型的几何，不只是贴图；这条对**所有 LV 机器**生效，等于把不该有的红环去掉。）
- 刻意未做：`overlay_front_paused`（MI 无 pause 态）、MI 的 `output`/`item_auto`/`fluid_auto` 三个 IO 圆点（功能性提示，格雷无对应物，已问用户是否也要去掉）。
- `tools/build-gt-pack.ps1` 的 `[post]` 列表插入 `'build-machine-skins.ps1'`（现 12 项，已重排为多行数组）。
- `tools/validate-gt-pack.ps1` → **VALIDATION PASSED**，`PNGs 1172 / JSONs 163`（+1 = 新机壳模型），仅 gravichestplate 警告。没改 Java → F3+T 即可。


---

## b144  2026-11-06 09:40  (tier 1, seq 7833-7865)

**主题**：新任务：两台锅炉（勘察完成，脚本改造到一半）

【用户原文（m09469）】
```
modern_industrialization:bronze_boiler - gtceu:lp_steam_solid_boiler
modern_industrialization:steel_boiler - gtceu:hp_steam_solid_boiler

因为下面要移植的基本上开始大量涉及机器了，所以一定注意仔细机器每个面的动画、纹理设定等
```
## GT 侧（同一个 jar）
`assets/gtceu/models/block/machine/lp_steam_solid_boiler.json`（**1806 B**）= `{"parent":"minecraft:block/block","loader":"gtceu:machine","machine":"gtceu:lp_steam_solid_boiler","multipart":[4 个 recipe_logic_status]}`，每个 part 是 `{"parent":"gtceu:block/casings/steam/bricked_bronze","textures":{overlay_front, overlay_front_emissive}}`；idle/suspend → `overlay_front`，working/waiting → `overlay_front_active`。
`hp_steam_solid_boiler.json`（1802 B）结构完全相同，只有 parent 换成 `gtceu:block/casings/steam/bricked_steel`。
⇒ **两台锅炉都只有正面一个 overlay**（顶面/侧面/底面/背面全是 void），机身分别是 **bricked_bronze / bricked_steel**（不是普通 bronze/steel 机壳）。
blockstate 是 6 个 facing 变体（含 up/down + `x:90/270`、`gtceu:z:180`）。
## GT 贴图（`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/`）
```
generators/boiler/coal/overlay_front.png                 184 B  F79BD802F1B423189132C04F93B6FA54  16x16  48 不透明
generators/boiler/coal/overlay_front_emissive.png        149 B  A43D838BB1B3FD63FFD1EB4D89C65CF9  16x16   0 不透明（空）
generators/boiler/coal/overlay_front_active.png         1880 B  D047830CC13A74C782483BD8AFB2CAE3  16x16  48 不透明（**单帧**，1880 B 是 iTXt 膨胀）
generators/boiler/coal/overlay_front_active_emissive.png 2414 B 7F4854E47FF2FC1674717E0B819E67C5  16x16  36 不透明
overlay_front_active.png.mcmeta  45 B = {"animation":{"frametime":3}}   ← 图只有 16 高，**这条动画元数据是死的**
casings/steam/bricked_bronze/side.png    446 B  B4CC0A0EA8F6D7658F59674D8D650178
casings/steam/bricked_bronze/top.png     433 B  C684D95FA03F8A90E7B43F133CCCCF02
casings/steam/bricked_bronze/bottom.png  352 B  596AC6B2CEA99B220DB6D9B54C786571
casings/steam/bricked_steel/side.png     444 B  DCEAE6901BDD1FA05405C0682D8F53E4
casings/steam/bricked_steel/top.png      379 B  E949854319876E7C730A9CC10952E116
casings/steam/bricked_steel/bottom.png   349 B  EFE2F63CFCC031E54E557829151479F0
```
【正面像素形态】idle = 行 11–15、列 3–12 的深色炉栅（48 px）；active = 同一区域换成橙红火焰（48 px）；emissive = 那 36 个火焰像素。
【已排除】`BoilerMultiPartRender`（13 KB）只服务**多方块大锅炉**（用 `fireboxIdle`/`fireboxActive` 模型）；`machine_casing_firebox_bloom.png` 16×512 = 32 帧动画也是大锅炉用的。小型固体锅炉正面**没有逐帧动画**，只有 idle/active 两态。
## MI 侧
```
models/block/bronze_boiler.json  482 B  {"casing":"bricked_bronze","default_overlays":{front,front_active,fluid_auto,item_auto,output},"loader":"modern_industrialization:machine"}
models/block/steel_boiler.json   481 B  同上，casing = bricked_steel
blockstates 各 100/101 B，单个 "" 变体
models/machine_casing/bricked_bronze.json = {"parent":"minecraft:block/cube_bottom_top","textures":{bottom:"…casings/bricked_bronze_bottom", side:"…casings/bricked_bronze", top:"…casings/bricked_bronze_top"}}
（bricked_steel 同形）
```
**casing 键正好等于 GT 的选择**，不用改模型；`casings/bricked_{bronze,steel}*` 这 6 张贴图的引用者经 grep 只有这两个 machine_casing 模型 → 换掉只影响两台锅炉。
MI 原 `textures/block/machines/boiler/`：`overlay_front.png` 27179 B（16×16）、`overlay_front_active.png` 27352 B（**16×64 = 4 帧**）+ mcmeta `{"animation":{"frametime":1}}` → **MI 的炉火是 4 帧闪动，格雷是单帧静态**，移植后火焰不再闪烁（需向用户说明）。
包内现在就有这三个文件（MI 原画，备份后覆盖即可）；包内**没有** `casings/bricked_*`。

## 进行中：`tools/build-machine-skins.ps1` 改造（**未完成**）
计划把它泛化成两段式表项：`Files`（`Src` 相对 `textures/block/` 全路径 + `Out` 槽名 + `Md5` + 可选 `Emissive`/`Mcmeta`）与 `Textures`（任意目标路径的逐字节复制，用于机壳）+ 可选 `CasingModel`（assembler 用）。新增表项 `'boiler'`（覆盖两台锅炉，因为 MI 只有一个 `machines/boiler` 槽 + 两组 bricked 机壳）。
**注意**：上一版脚本是先用 write 创建、再用 PowerShell 字符串替换打补丁改了 4 个 MD5，所以磁盘版本与我手里的旧文本不一致 —— 直接 write 会报 `file changed since it was read`，**必须先 read 再 write**。

Open objectives:
1. 改完 `tools/build-machine-skins.ps1`（先 read 再 write），加 `'boiler'` 表项（覆盖 `bronze_boiler` + `steel_boiler`），跑 `-WhatIf` 再实跑。
2. 向用户汇报两台锅炉：机身换成格雷 bricked_bronze / bricked_steel、正面 idle 炉栅 / active 火焰（emissive 已烘进基础图）、**格雷的炉火是静态单帧（它的 mcmeta 对 16 高图无效），MI 原来的 4 帧闪动会消失**，并询问是否要我给格雷火焰的像素加循环闪烁动画。
3. `validate-gt-pack.ps1` 复验；本轮不改 Java → F3+T 即可。
4. 其余仍走 athena 的 blockstate 9 个（MI 1 个 `configurable_tank` / EI 8 个）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient。


---

## b145  2026-11-06 10:28  (tier 1, seq 7832-7868)

**主题**：新任务：两台锅炉（勘察结论）

【用户原文（m09469）】
```
modern_industrialization:bronze_boiler - gtceu:lp_steam_solid_boiler
modern_industrialization:steel_boiler - gtceu:hp_steam_solid_boiler

因为下面要移植的基本上开始大量涉及机器了，所以一定注意仔细机器每个面的动画、纹理设定等
```
## GT 侧（`run/mods/gtceu-1.21.1-8.0.0-SNAPSHOT+20261028-203457-a373c6e.jar`）
- `models/block/machine/lp_steam_solid_boiler.json`（1806 B）= `{"parent":"minecraft:block/block","loader":"gtceu:machine","machine":"gtceu:lp_steam_solid_boiler","multipart":[4 个 recipe_logic_status]}`，每个 part 是 `{"parent":"gtceu:block/casings/steam/bricked_bronze","textures":{overlay_front, overlay_front_emissive}}`；`hp_steam_solid_boiler.json`（1802 B）只把 parent 换成 `bricked_steel`。
- ⇒ **两台锅炉只有正面一个 overlay**，顶/侧/底/背全是 void；机身是 bricked_bronze / bricked_steel。
## GT 贴图（`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/generators/boiler/coal/`）
```
overlay_front.png                 184 B  F79BD802F1B423189132C04F93B6FA54  16x16  48 不透明
overlay_front_emissive.png        149 B  A43D838BB1B3FD63FFD1EB4D89C65CF9  16x16   0 不透明（空）
overlay_front_active.png         1880 B  D047830CC13A74C782483BD8AFB2CAE3  16x16  48 不透明（单帧，iTXt 膨胀）
overlay_front_active_emissive.png 2414 B 7F4854E47FF2FC1674717E0B819E67C5  16x16  36 不透明
overlay_front_active.png.mcmeta    45 B  = {"animation":{"frametime":3}}   ← 对 16px 高的图无效
casings/steam/bricked_bronze/{side 446 B B4CC0A0EA8F6D7658F59674D8D650178, top 433 B C684D95FA03F8A90E7B43F133CCCCF02, bottom 352 B 596AC6B2CEA99B220DB6D9B54C786571}
casings/steam/bricked_steel/{side 444 B DCEAE6901BDD1FA05405C0682D8F53E4, top 379 B E949854319876E7C730A9CC10952E116, bottom 349 B EFE2F63CFCC031E54E557829151479F0}
```
idle = 行 11–15、列 3–12 的深色炉栅（48 px）；active = 同区换成橙红火焰；emissive = 那 36 个火焰像素。
【已排除】`BoilerMultiPartRender` 只服务多方块大锅炉；`machine_casing_firebox_bloom.png`（16×512，32 帧）也是大锅炉用的。小型固体锅炉正面**只有 idle/active 两态**。
## MI 侧
```
models/block/bronze_boiler.json 482 B {"casing":"bricked_bronze","default_overlays":{front,front_active,fluid_auto,item_auto,output},"loader":"modern_industrialization:machine"}
models/block/steel_boiler.json  481 B 同上，casing = bricked_steel
models/machine_casing/bricked_{bronze,steel}.json = cube_bottom_top，采样 casings/bricked_*{,_top,_bottom}
```
casing 键正好等于 GT 的选择，不用改模型；这 6 张 `casings/bricked_*` 只被这两个 machine_casing 模型引用。
MI 原 `machines/boiler/overlay_front_active.png` 是 **16×64 = 4 帧**（mcmeta frametime 1）→ 移植后 MI 的闪动会消失（待处理）。


---

## b146  2026-11-06 10:28  (tier 1, seq 7872-7956)

**主题**：锅炉移植 + 火焰循环跳动（已完成并汇报）

## A. 工具泛化
`tools/build-machine-skins.ps1` 重写成表驱动三段式：`Files`（`Out` 槽名 + `Src` 相对 `$GtRoot` + `Md5` + 可选 `Emissive`/`Mcmeta`/`Flicker`）、`Copies`（`Out` 相对 `assets/<ns>/` + `Src` 相对 `textures/block/` + `Md5`，逐字节复制，用于机壳）、可选 `CasingModel`（assembler 用）。条目：`assembler`（`GtRoot='machines/assembler'`）与新增 `boiler`（`GtRoot='generators/boiler/coal'`）。
- `Merge-Emissive -Base -Top`：单 16×16 emissive 会在动画基底上按帧重复；带 `Get-Flare` 之外的 `Mix-Pixel`。
- 顺带发现并修正：`New-Object System.Drawing.Bitmap($Face.Width, $Face.Height * $frames, ...)` 报 `Cannot convert the "System.Object[]" value ... to type "System.UInt32"` —— **New-Object 参数列表里逗号比乘号结合更紧**，必须先 `$stripHeight = $Face.Height * $frames`。
## B. 火焰循环（用户 m09531 原文：`功能性提示仍然保留暂不去掉，锅炉的火焰可以加一个循环跳动`）
- `Flicker = @{ Frames = 8; FrameTime = 2; Amount = 0.35 }`（0.8 秒一轮），只动那 36 个自发光格子，炉栅与描边逐帧不变。
- `New-FlickerStrip -Face -Emissive -Spec`：mask 由 emissive 的 alpha 收集；每帧 `$t = $f / $frames`；
```powershell
$phaseA = ($i * 0.37) % 1.0
$phaseB = ($i * 0.61 + 0.5) % 1.0
$factor = 1.0 + $amount * (0.38 * [Math]::Sin(2 * [Math]::PI * (2 * $t + $phaseA)) + 0.24 * [Math]::Sin(2 * [Math]::PI * (3 * $t + $phaseB)) + 0.38 * [Math]::Cos(2 * [Math]::PI * $t))
```
- **三条教训**：① 两个谐波都不带相位时，t=0.5 处所有像素回到 frame 0 的值 → 中间出现完全重复的帧（实测 f4 与 f0 差 0 px），必须给第二谐波加半个周期偏移；② 只用逐像素相位会让整面均值几乎不动（实测 134–138），必须再加一层**共享余弦呼吸**；③ 直接乘系数会把本来就接近饱和的红（R=255）压平在 255 上失去闪动，改用 `Get-Flare`：`if delta>=0 { c + (255-c)*delta*1.6 } else { c*(1+delta) }`（向白热推）。
- mcmeta 由脚本自己写（`frametime`），**不再复制格雷那条**（因为帧是我们生成的）。
## C. 产物（`run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/`）
```
textures/block/machines/boiler/overlay_front.png            156 B  16x16   格雷 idle 炉栅（逐像素 0 偏差）
textures/block/machines/boiler/overlay_front_active.png    1137 B  16x128  8 帧
textures/block/machines/boiler/overlay_front_active.png.mcmeta 44 B { "animation": { "frametime": 2 } }
textures/block/casings/bricked_{bronze,steel}{,_top,_bottom}.png  6 张全部 MATCH 格雷源（446/433/352、444/379/349 B）
```
实测：帧均值 `150.7 146.9 136.7 125.3 121.3 125.8 136.3 146.6`；36 个火焰格平均摆幅 52 级亮度（最大 90），12 个炉栅格摆幅 0；循环接缝 step 4.1 与相邻步长 3.8–11.4 同量级；无重复帧；透明像素改动 0。
装配机条目回归 dry-run 输出与之前逐项一致。`VALIDATION PASSED`，`Files 1464 / PNGs 1172 / JSONs 163`。本轮未动 Java → F3+T 生效。
【已答复用户】IO 功能性提示（`item_auto`/`fluid_auto`/`output`）按 m09531 保持 MI 原样，不去掉。


---

## b147  2026-11-06 10:28  (tier 1, seq 7958-7984)

**主题**：新任务：MI 的 item/fluid/energy IO 特化面比对（**只定位，不落地**）

【用户原文（m09592）】`我想重做MI的item IO、fluid IO、energy IO的特化面，你能根据格雷来移植吗（格雷本身貌似没有这么多素材），先定位比对，不要落地`
## MI 侧素材清单
```
textures/block/overlays/
  item_auto.png      27711 B      fluid_auto.png    27699 B      output.png        26936 B
  output_item.png      383 B      output_fluid.png    371 B      output_energy.png   398 B
  output_iridium.png 28724 B
textures/block/machines/hatch_item/   overlay_front.png 27169 B   overlay_side.png 27169 B
textures/block/machines/hatch_fluid/  overlay_front.png 27166 B   overlay_side.png 27166 B
textures/block/machines/hatch_energy/ overlay_front.png 27171 B   overlay_side.png 27171 B
textures/block/machines/hatch_nuclear/overlay_top.png 28294 B
textures/block/pipes/  fluid_in 346 B  fluid_in_out 4723 B  fluid_out 4661 B
                       item_in 6257 B  item_in_out 6237 B  item_out 6250 B
```
（27 K 那批是 MI 手绘 16×16 + iTXt 膨胀；383/371/398 B 那三个 output_* 是小箭头图标。）
**`machines/hatch_item/overlay_front.png` 没有任何模型引用**（main + generated 全树 grep 无命中）→ 死贴图。
## MI 模型实际用到的槽（generated）
```json
// advanced_item_input_hatch.json / advanced_item_output_hatch.json（两者逐字节相同，314 B）
{ "casing": "mv",
  "default_overlays": { "item_auto": "modern_industrialization:block/overlays/item_auto",
                        "output":    "modern_industrialization:block/overlays/output_item",
                        "side":      "modern_industrialization:block/machines/hatch_item/overlay_side" },
  "loader": "modern_industrialization:machine" }
// advanced_fluid_input_hatch.json：fluid_auto + output_fluid + machines/hatch_fluid/overlay_side
// lv_energy_input_hatch.json（177 B）：只有 "side": machines/hatch_energy/overlay_side
// lv_energy_output_hatch.json（248 B）：加 "output": overlays/output_energy
// nuclear_item_hatch.json：casing nuclear_casing，item_auto + "top": overlays/output_item
// large_tank_hatch.json：casing steel，fluid_auto + item_auto + "output": overlays/output + side hatch_fluid
```
⇒ MI 的 IO 面 = 「机壳 + `side` 通用面板 + `output` 箭头 + `item_auto`/`fluid_auto` 自动图标」，**能量仓连 output 都只在 output 版上加**。
## MI 槽位语义（`src/client/java/aztech/modern_industrialization/client/machines/models/MachineUnbakedModel.java` 的 `toSpriteIds()`）
27 个槽，顺序是 front/left/back/right（各 2）+ top 四象限（各 2）+ bottom 四象限（各 2）+ output + item_auto + fluid_auto：
```
 0 select(front, side)              1 select(front_active, front, side_active, side)
 2 select(left, side)               3 select(left_active, …)
 4 select(back, side)               5 …
 6 select(right, side)              7 …
 8 select(top_s, top)               9 select(top_s_active, top_s, top_active, top)
10 top_w 11  12 top_n 13  14 top_e 15
16 bottom_s 17  18 bottom_w 19  20 bottom_n 21  22 bottom_e 23
24 select(output)   25 select(item_auto)   26 select(fluid_auto)
```
`MachineBakedModel.java:100-114` `getSprite(sprites, side, facingDirection, isActive)`：
```java
spriteId = (facingDirection.get2DDataValue() - side.get2DDataValue() + 4) % 4 * 2;   // 水平四面
spriteId = (facingDirection.get2DDataValue() + 4) * 2;                              // UP
if (向下) spriteId += 8;    if (isActive) spriteId++;    return sprites[spriteId];
```
⇒ 设 `side` 一处即铺满四个水平面；`top`/`bottom` 会按朝向落到四象限槽，所以只有 `top` 时四面都回落同一张。`output`/`item_auto`/`fluid_auto` 在 `:157-164` 用 `ModelHelper.bakeSprite(vc, data.outputDirection, sprites[24/25/26], -3 * Z_OFFSET)` 画在输出面。
## GT 侧素材（`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/overlay/`，共 184 个文件）
```
-- energy（每档 1a/2a/4a/8a/16a/64a 各一套，in/out 对称）--
machine/overlay_energy_1a_in.png      214 B   _in_emissive.png  182 B   _1a_tinted.png 126 B
machine/overlay_energy_1a_out.png     212 B   _out_emissive.png 186 B
machine/overlay_energy_2a_in/out 229/277 + emissive 202/269 + tinted 161
machine/overlay_energy_4a_in/out 206/201 + emissive 183/177 + tinted 131
machine/overlay_energy_8a_in/out 374/329 + emissive 343/311 + tinted 174
machine/overlay_energy_16a_in/out 307/286 + emissive 296/265 + tinted 191
machine/overlay_energy_64a_in/out 285/289 + emissive 289/282 + tinted 194
-- item --
machine/overlay_item_hatch.png         152 B   （通用底）
machine/overlay_item_hatch_input.png   675 B
machine/overlay_item_hatch_output.png  668 B
machine/overlay_item_output.png       2421 B + .mcmeta 45 B（动画）
-- fluid --
machine/overlay_fluid_hatch.png         154 B
machine/overlay_fluid_hatch_input.png   679 B
machine/overlay_fluid_hatch_output.png  680 B
machine/overlay_fluid_hatch_half_px_out.png 238 B
machine/overlay_fluid_output.png       2295 B + .mcmeta 45 B（动画）
-- 通用/其它 --
machine/overlay_hatch.png 1861 B    overlay_dual_hatch.png 164 B  _input 209 B  _output 195 B
machine/overlay_pipe_in/out + _emissive + mcmeta
appeng/me_{input,output}_{bus,hatch}.png 各 154 B
```
GT 侧模板（jar 内 `assets/gtceu/models/block/machine/`）：
```
template/part/hatch_machine.json 1397 B           template/part/hatch_machine_emissive.json 1686 B
template/part/hatch_machine_color_ring.json 1778 B template/part/hatch_machine_emissive_color_ring.json 2054 B
part/energy_input_hatch.json 1586 B  part/energy_output_hatch.json 1589 B  part/energy_{input,output}_hatch_{4a,16a,64a}.json
part/item_passthrough_hatch.json 344 B   part/fluid_passthrough_hatch.json 346 B
part/dual_input_hatch.json 259 B   part/dual_output_hatch.json 261 B   part/muffler_hatch.json 135 B
part/reservoir_hatch.json 133 B    part/maintenance_hatch.json 188 B   part/steam_hatch.json 114 B
part/data_access_hatch.json 242 B  part/laser_{source,target}_hatch.json 1638 B  part/pump_hatch.json 397 B
part/coke_oven_hatch.json 1053 B   part/auto_maintenance_hatch.json 264 B  part/computation_data_hatch.json 258 B
机器模型：lv_input_bus.json 1348 B  lv_output_bus.json 1353 B  lv_input_hatch.json 1212 B
          lv_output_hatch.json 1217 B  lv_energy_input_hatch.json 512 B  lv_energy_output_hatch.json 514 B
```

Open objectives:
1. **完成 IO 特化面的「定位比对」报告（m09592，只定位不落地）**：还需 ① 读 GT 的 `part/energy_input_hatch.json`、`lv_input_hatch.json`、`lv_energy_output_hatch.json`、`template/part/hatch_machine*.json` 弄清 GT 仓室每一面用哪张 overlay / 哪层 tintindex；② 渲染 MI 与 GT 候选贴图的 ASCII/尺寸/alpha 对比（MI `hatch_item/overlay_side` vs GT `overlay_item_hatch_input/output`；MI `overlays/output_*` 三张小箭头 vs GT 的 in/out 环；MI `item_auto`/`fluid_auto` vs GT 无对应物）；③ 给出槽位映射建议与缺口清单（GT 没有 auto 图标、GT 的 output 是整面环而非小箭头、GT 的 energy 有档位 1a..64a 而 MI 只有单一级别）。
2. 其余仍走 athena 的 blockstate 9 个（MI 1 个 `configurable_tank` / EI 8 个）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1464 / PNGs 1172 / JSONs 163`）。


---

## b148  2026-11-06 13:48  (tier 1, seq 7957-7987)

**主题**：IO 特化面比对：MI 侧槽位机制（结论已并入 b147）

【用户原文（m09592）】`我想重做MI的item IO、fluid IO、energy IO的特化面，你能根据格雷来移植吗（格雷本身貌似没有这么多素材），先定位比对，不要落地`
## MI 的 27 槽与仓室实际用到的槽（`src/client/java/aztech/modern_industrialization/client/machines/models/MachineUnbakedModel.java` / `MachineBakedModel.java`）
```
 0 front | side            1 front_active | front | side_active | side
 2 left  | side            3 left_active  | …
 4 back  | side            5 back_active  | …
 6 right | side            7 right_active | …
 8..15  top 四象限（top_s/top_w/top_n/top_e，各 2）
16..23  bottom 四象限
24 output     25 item_auto     26 fluid_auto
```
- `getSprite(sprites, side, facingDirection, isActive)`：水平面 `spriteId = (facingDirection.get2DDataValue() - side.get2DDataValue() + 4) % 4 * 2`；UP `(facingDirection.get2DDataValue() + 4) * 2`；DOWN 再 `+8`；active 再 `+1`。⇒ 写一个 `side` 铺满四个水平面；竖直面回落到 `top`/`bottom`（不设则不画）。
- `MachineBakedModel.java:145` `if (!noOverlayOnOutputSide || side != data.outputDirection)` 决定是否画面 overlay；`:156-166` 输出面另叠三层：
```java
if (data.outputDirection != null && side == data.outputDirection) {
    if (sprites[24] != null) quads.add(ModelHelper.bakeSprite(vc, data.outputDirection, sprites[24], -3 * Z_OFFSET));
    if (data.itemAutoExtract)  quads.add(ModelHelper.bakeSprite(vc, data.outputDirection, sprites[25], -3 * Z_OFFSET));
    if (data.fluidAutoExtract) quads.add(ModelHelper.bakeSprite(vc, data.outputDirection, sprites[26], -3 * Z_OFFSET));
}
```
⇒ **`output`（24）无条件画在输出面**；`item_auto`/`fluid_auto` 只在 GUI 开了自动抽取时才画。
## MI 30 个仓室模型（generated 树）
6 个 tier（bronze/steel/mv=advanced/hv=turbo/ev=highly_advanced/superconductor）× {item,fluid,energy} × {input,output}，但实际只有 30 个：
- item：bronze / steel / advanced(mv) / turbo(hv) / highly_advanced(ev) 各 in+out = 10
- fluid：同上 10
- energy：lv / mv / hv / ev / superconductor 各 in+out = 10（**没有 bronze/steel 能量仓**）
模型内容：item/fluid 的 in 与 out **逐字节相同**（314/318 B），`side`=`machines/hatch_{item,fluid}/overlay_side`、`output`=`overlays/output_{item,fluid}`、`item_auto`/`fluid_auto`=`overlays/{item,fluid}_auto`；energy input 只有 `side`（177–189 B），energy output 多一个 `output=overlays/output_energy`（248–260 B）。
`machines/hatch_{item,fluid,energy}/overlay_front.png` 全树无引用（死贴图）。


---

## b149  2026-11-06 13:48  (tier 1, seq 7994-8010)

**主题**：IO 特化面比对：GT 侧结构取证

【内容】解 GT jar 的 `assets/gtceu/models/block/machine/{template/part/hatch_machine.json, template/part/hatch_machine_emissive.json, part/energy_input_hatch.json, lv_input_hatch.json, lv_energy_output_hatch.json, lv_input_bus.json, lv_output_bus.json, lv_output_hatch.json}`，并逐张量 MI 与 GT 候选贴图的尺寸/alpha/ASCII。结论见以下要点与 b147/b148。
```
hatch_machine.json（1397 B）parent = gtceu:block/overlay/front，textures 只有 overlay_pipe = overlay/machine/overlay_pipe
element0 立方体：#bottom/#top/#side，tintindex 1
element1 [0,0,0]-[16,16,0] north 片：#overlay_pipe，gtceu:face_layer = machine_face
element2 同尺寸 north 片：#overlay，neoforge_data{block_light:15, sky_light:15}，shade:false，face_layer = machine_face
hatch_machine_emissive.json（1686 B）= 上一个 + element3：#overlay_emissive，全亮，tintindex -101，face_layer = emissive
part/energy_input_hatch.json（1586 B）parent = gtceu:block/overlay/2_layer/tinted/front，4 层同一 north 面：
  element0 立方体 tintindex 1 / element1 #overlay_tint(energy_1a_tinted) tintindex 2 / element2 #overlay_in(energy_1a_in) / element3 #overlay_in_emissive 全亮
lv_input_bus.json / lv_output_bus.json：parent hatch_machine_emissive，overlay = overlay_item_hatch_input / _output，
  overlay_emissive = overlay_pipe_in_emissive / overlay_pipe_out_emissive，overlay_pipe = overlay_pipe，side/top/bottom = casings/voltage/lv/*
lv_input_hatch.json / lv_output_hatch.json：同上但 overlay = overlay_fluid_hatch_input / _output，且不显式写 overlay_pipe
lv_energy_output_hatch.json（514 B）：parent = part/energy_output_hatch，textures 只有 casing，overlay 由父模板给
```
【GT 源贴图实测】`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/overlay/machine/`
```
overlay_pipe.png                     1770 B  16x16  DA106BA66AAB8FCEDCC43A1AF4AD27A9   10x10 管口，位于 x3..12 y3..12，内区 x5..10 y5..10 是 6x6
overlay_pipe_in_emissive.png          996 B  16x96 = 6 帧  29BEBE916FD571ED68B3FA5B985D1F44  +mcmeta frametime 2
overlay_pipe_out_emissive.png         953 B  16x96 = 6 帧  A1496D721857E539034832217AD2060E  +mcmeta frametime 2
overlay_item_hatch_input.png          675 B  16x16 3F2EA01C24B24682FA4C828AC43B5CBF  24 px，四角小三角，尖朝内
overlay_item_hatch_output.png         668 B  16x16 54966C1F81F2415588843E24E749FE16  24 px，四角小三角，尖朝外
overlay_fluid_hatch_input.png         679 B  16x16 46DEF024691DBF758615A4FE3EA22033
overlay_fluid_hatch_output.png        680 B  16x16 F5BCA67CA7AAB87DD0C8D6ACF5F7468B
overlay_energy_1a_in.png              214 B  16x16 47238D8B774FFAA9A4343EC2A51344A5  8x8 空心环 x4..11
overlay_energy_1a_out.png             212 B  16x16 19CFB059432391175FCC243A62FC207A
overlay_energy_1a_in_emissive.png     182 B  16x16 E03870B3A6FA19F8B68D2E79420C55D6  环内 2px 厚 glow
overlay_energy_1a_out_emissive.png    186 B  16x16 FFAD34FD7923672EB031CEED1D018EFD
overlay_energy_1a_tinted.png          126 B  16x16 3407D4E3F6C5F85D4B172596741514C3  4x4 核心 x6..9 y6..9
overlay_hatch.png                    1861 B  16x16  10x10 带内凹的通用仓室底座（x3..12 y3..12）
```
【颜色取证】`overlay_pipe_in_emissive` 帧 0 的方框像素 = 绿 `120,198,108` / `131,205,119` / `129,203,118`；`overlay_pipe_out_emissive` = 红 `215,69,69` / `217,80,80` / `217,77,77`；两者的 `(10,10)` 都是 `45,45,45` 灰。
【GT 电压色表（`api/GTValues.java` 的 `public static final int[] VC`，索引 0 = ULV）】
```
0xC80000 ULV | 0xDCDCDC LV | 0xFF6400 MV | 0xFFFF1E HV | 0x808080 EV | 0xF0F0F5 IV | 0xE99797 LuV
0x7EC3C4 ZPM | 0x7EB07E UV | 0xBF74C0 UHV | 0x0B5CFE UEV | 0x914E91 UIV | 0x488748 UXV | 0x8C0000 OpV | 0x2828F5 MAX
```
染色规则（`api/registry/registrate/MachineBuilder.java`）：`tintIndex == 2 ? GTValues.VC[tier == -1 ? 0 : tier] : tintIndex == 1 ? paintingColor : -1` ⇒ **能量仓核心用该 tier 的电压色**，机身用喷漆色（默认白）。
【MI jar 里 `overlays/` 的真实尺寸（与 `.refer` 源码树的 27 KB iTXt 膨胀不同）】
```
item_auto.png 108 B | fluid_auto.png 109 B | output.png 334 B | output_item.png 383 B
output_fluid.png 371 B | output_energy.png 398 B | output_iridium.png(?) 
```


---

## b150  2026-11-06 14:11  (tier 1, seq 8011-8046)

**主题**：用户给出 IO 特化面改造的完整规格 + 两个决策

【用户原文（m09642，完整保留）】
```
我在游戏中看到的MI是这样的：1、**物品输入仓/**物品输出仓：可被扳手定向旋转，被扳手定向的目标面（或由玩家自由放置时朝向玩家的面）会成为IO面，此时显示为一种纹理，且当从GUI中设置自动吸入与弹出时，此面会增加一圈橙色外框，此外4个side面显示为另一种特异纹理，当侧面成为IO面时会被替换为上述IO面的纹理。
2、**流体输入仓/**流体输出仓：同上，只不过IO面在从GUI中设置自动吸入与弹出时，此面会增加一圈蓝色外框
3、**能量输入仓：不能为扳手面指定，虽然这不影响任意面都可以向此方块输电供给给成型的多方块机器，此仓室仅有4side相同纹理
4、**能量输出仓：可被扳手定向旋转，被扳手定向的目标面（或由玩家自由放置时朝向玩家的面）会成为Output面主动输出能量，此时显示为一种纹理，无法从GUI中设置其他，此外4个side面显示为另一种特异纹理，当侧面成为IO面时会被替换为上述IO面的纹理。

你需要做的是：1、对于**物品输入仓/**物品输出仓：IO面的纹理为格雷物品IO面的输入输出总线（gtceu:*_output_bus、gtceu:*_input_bus）特异面，当未设置自动吸入与弹出时，上下左右四个三角形不显示（也就是从橙色外框变更为这四个三角形），此外4side面为格雷物品IO特异面去除红/绿色方框及其以外部分（只留中间6*6），动画部分对照为输出为红输入为绿
2、对于**流体输入仓/**流体输出仓：IO面的纹理为格雷流体IO面的输入输出仓（gtceu:*_output_hatch、gtceu:*_input_hatch）特异面，当未设置自动吸入与弹出时，上下左右四个三角形不显示（也就是从蓝色外框变更为这四个三角形），此外4side面为格雷物品IO特异面去除红/绿色方框及其以外部分（只留中间6*6），动画部分对照为输出为红输入为绿
3、对于**能量输入仓：4side面为格雷能源仓（gtceu:*_energy_input_hatch）特异面
4、对于**能量输出仓：IO面的纹理为格雷动力仓（gtceu:*_energy_output_hatch）特异面，4side面为特异面去除外部两圈的部分（只留中间4*4）
5、格雷在红/绿色方框外自带的边框你不能去除，应保留
6、有任何问题请向我提出，无问题请落地
```
【我提问的两个决策 + 用户自定义回答（m09669）】
1. 能量仓核心 4×4 的颜色（格雷 `tintindex: 2` = `GTValues.VC[tier]`）→ 用户：**按 MI→GT 映射烘焙**：基础=LV、中压=MV、高压=HV、超高压=EV、超导压=UEV。即 lv `0xDCDCDC` / mv `0xFF6400` / hv `0xFFFF1E` / ev `0x808080` / superconductor `0x0B5CFE`。
2. MI 的 `output` 小箭头要不要去掉 → 用户：`我并没有看到你说的output_item在哪，请指出具体路径，稍后处理`。
【我给出的 output_item 路径（m09673 附近）】在 MI 模组 jar 内：`D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar` 里的
`assets/modern_industrialization/textures/block/overlays/output_item.png`（383 B）、`output_fluid.png`（371 B）、`output_energy.png`（398 B）；引用处为 `models/block/bronze_item_input_hatch.json` 的 `"output": "modern_industrialization:block/overlays/output_item"`；绘制在 `MachineBakedModel.java:156-158`（`sprites[24]`，`-3 * Z_OFFSET`，与自动抽取开关无关，只要 `outputDirection != null` 就画）。


---

## b151  2026-11-06 17:34  (tier 1, seq 8057-8132)

**主题**：IO 仓室特化面落地（第一版）

## 新建 `tools/build-io-hatches.ps1`（`-Name` / `-WhatIf`、源 MD5+尺寸全钉死、备份 `%TEMP%\io-hatch-before\pack\`）
- 源表 `$SrcFiles`（相对 `.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/overlay/machine`）：
```
pipe          overlay_pipe.png                  1770  DA106BA66AAB8FCEDCC43A1AF4AD27A9
frame_in      overlay_pipe_in_emissive.png       996  29BEBE916FD571ED68B3FA5B985D1F44   16x96 = 6 帧
frame_out     overlay_pipe_out_emissive.png      953  A1496D721857E539034832217AD2060E   16x96 = 6 帧
item_in       overlay_item_hatch_input.png       675  3F2EA01C24B24682FA4C828AC43B5CBF
item_out      overlay_item_hatch_output.png      668  54966C1F81F2415588843E24E749FE16
fluid_in      overlay_fluid_hatch_input.png       679  46DEF024691DBF758615A4FE3EA22033
fluid_out     overlay_fluid_hatch_output.png      680  F5BCA67CA7AAB87DD0C8D6ACF5F7468B
energy_in     overlay_energy_1a_in.png           214  47238D8B774FFAA9A4343EC2A51344A5
energy_out    overlay_energy_1a_out.png          212  19CFB059432391175FCC243A62FC207A
energy_in_em  overlay_energy_1a_in_emissive.png  182  E03870B3A6FA19F8B68D2E79420C55D6
energy_out_em overlay_energy_1a_out_emissive.png 186  FFAD34FD7923672EB031CEED1D018EFD
energy_tint   overlay_energy_1a_tinted.png       126  3407D4E3F6C5F85D4B172596741514C3
```
- `$EnergyTiers` = lv `0xDCDCDC` / mv `0xFF6400` / hv `0xFFFF1E` / ev `0x808080` / superconductor `0x0B5CFE`（= GTValues.VC 0/1/2/3/4/10，按 m09669 用户指定的 MI→GT 映射烘焙）；`$SolidTiers` = bronze→bronze / steel→steel / advanced→mv / turbo→hv / highly_advanced→ev。`$FrameCount = 6`、`$FrameTime = 2`。
- 合成规则：IO 面 = `overlay_pipe`（10×10，x3..12）+ 红/绿边框逐帧叠上，输出成 16×96；4 侧面 = 管口内区 6×6（x5..10）；四箭头放 `item_auto`/`fluid_auto` 槽 → 只在 GUI 开了自动抽取时才出现；能量输入仓 = 环+核心+内发光，四面同图；能量输出仓 = 同样的完整面 + 侧面板只留 4×4 核心。
- 能量核心按 `out = 核心像素 × VC / 255` 烘焙（`Set-Tint`）。

## 两个真 bug（都修了）
1. **PowerShell 变量名大小写不敏感**：局部 `$outModel = New-HatchModel ...` 覆盖了脚本级的 `$OutModel`（模型目录），`Join-Path $OutModel '...json'` 把整段 JSON 当成了盘符 → `Join-Path : Cannot find drive. A drive with the name '{'`。改名 `$json`。
2. **GDI+ `DrawImage` 会按 DPI 缩放**：格雷 16×16 图片带非 96 DPI 头，`DrawImage($src,0,0)` 把管口整体偏移约 1.5 像素（第一次产物能明显看出错位）。改成逐像素 source-over：
```powershell
function Copy-PixelOver { param($Destination, [int]$X, [int]$Y, $Src) ... }
function Copy-Over { param($Destination, $Source)
    for ($y = 0; $y -lt $Source.Height; $y++) { for ($x = 0; $x -lt $Source.Width; $x++) {
        Copy-PixelOver $Destination $x $y $Source.GetPixel($x, $y) } } }
```
- 另注意 `New-Object System.Drawing.Bitmap(16, (16 * $Frames), ...)` 里括号要包住乘法（PS 里逗号结合更紧）。

## 产物（`assets/modern_industrialization/`）
```
textures/block/hatch_io/   25 张：item_face_input/output.png 16x96(775/730 B)+mcmeta(44 B)
  item_side.png / fluid_side.png 217 B（只含 6x6=36 px）
  item_auto_input/output.png、fluid_auto_input/output.png（629–641 B，四箭头）
  energy_{in,out}_face_<tier>.png（375–392 B）、energy_out_core_<tier>.png（162–164 B）
models/block/   30 个仓室模型重写
```
`VALIDATION PASSED`，`Files 1523 / PNGs 1197 / JSONs 193`。已把 `'build-io-hatches.ps1'` 插进 `tools/build-gt-pack.ps1:252` 的 `[post]` 列表（现 14 项，在 `'build-machine-skins.ps1'` 之后）。

## MI 仓室的实际朝向参数（关键，之前没查）
```
ItemHatch.java:43    OrientationComponent.Params.noFacing(true, false)
FluidHatch.java:44   OrientationComponent.Params.noFacing(false, true)
EnergyHatch.java:48  input ? noFacingNoOutput() : noFacing(false, false)
```
⇒ 仓室全部 `hasFacing = false`、`hasOutput = true`（能量输入仓 `hasOutput = false`）。而 `OrientationComponent.writeModelData` 只在 `params.hasFacing` 时写 `frontDirection`，在 `params.hasOutput` 时写 `outputDirection` + `itemAutoExtract` + `fluidAutoExtract`。


---

## b152  2026-11-06 17:35  (tier 1, seq 8136-8168)

**主题**：仓室 IO 面不显示 → 根因是仓室没有 facing，改走 output 槽

【用户原文（m09761）】`仓室的io面没有显示，你看看是不是模型里键名用错了`
## 根因（MI 源码）
```
ItemHatch.java:43    super(bep, guiParams, OrientationComponent.Params.noFacing(true, false));
FluidHatch.java:44   super(bep, guiParams, OrientationComponent.Params.noFacing(false, true));
EnergyHatch.java:48  input ? OrientationComponent.Params.noFacingNoOutput() : OrientationComponent.Params.noFacing(false, false);
```
`OrientationComponent.writeModelData(data)` 只在 `params.hasFacing` 时写 `data.frontDirection`，在 `params.hasOutput` 时写 `data.outputDirection` / `itemAutoExtract` / `fluidAutoExtract`。
⇒ 仓室 `hasFacing = false` → `frontDirection` 恒为 null → `MachineBakedModel.getSprite()` 回落到 NORTH → 我写的 `"front": IO面` **只会在北面出现**。扳手选中的面只以 `outputDirection` 到达模型，对应 `sprites[24]`（`output` 槽，MI 原来放小箭头的位置）。
## 修法
把 IO 面从 `front` 挪到 `output` 槽，30 个仓室模型全部重写（`build-io-hatches.ps1` 的 `New-HatchModel` 调用改参数位置），实跑 `IO HATCH DONE: 3 family/families rebuilt`，并确认：`*_hatch.json` 里 **0 个残留 `"front"`**、30 个模型全部指向 `modern_industrialization:block/hatch_io/...`。样例：
```json
// bronze_item_input_hatch
{ "casing": "bronze",
  "default_overlays": { "side": ".../hatch_io/item_side",
                        "item_auto": ".../hatch_io/item_auto_input",
                        "output": ".../hatch_io/item_face_input" },
  "loader": "modern_industrialization:machine" }
// lv_energy_output_hatch
{ "casing": "lv",
  "default_overlays": { "side": ".../hatch_io/energy_out_core_lv",
                        "output": ".../hatch_io/energy_out_face_lv" },
  "loader": "modern_industrialization:machine" }
```
【副作用（正好清掉待办）】`output` 槽原来是 MI 的小箭头 `overlays/output_{item,fluid,energy}.png`，现被 IO 面取代 → 那三个箭头自然消失，无需再单独处理。
`VALIDATION PASSED`，`Files 1523 / PNGs 1197 / JSONs 193`。只改模型与贴图 → F3+T 生效。

## 机器侧扩展（同一 turn 的后半，已完成第一版）
【用户原文（m09775）】`以modern_industrialization:assembler为例，MI装配机是支持扳手指定自动输出面的，这个纹理你定位一下，也改成上面的特异化输出面，还有其他小机器也能，注意是物品还是流体，自动抽入还是自动输出（应该大多数都是输出），需要注意的是，有一部分机器支持物品流体同时自动输出，这时需要新增一种上下左右四箭头（左右为橙色（物品），上下为蓝色（流体）），动画（红/绿循环）也要记得移植`
【定位结论】103 个机器模型里 57 个指向同一组共享槽：
```
overlays/output.png      334 B  8x8 灰阶方环     ← 输出面永远画在 outputDirection 上
overlays/item_auto.png   108 B  10x10 橙环 255,106,0
overlays/fluid_auto.png  109 B  12x12 蓝环 0,136,255
```
（其余：`overlays/output_energy` 20 个 / `output_fluid` 10 / `output_item` 10 / `machines/transformer/overlay_side` 4 / 无 2。）
【做法】不改 57 个模型，直接覆盖这三张共享贴图（`build-io-hatches.ps1` 新增 `-Name machine` 分支，`$wanted` 加 `'machine'`，`$mcmeta` 提到顶层）：
- `overlays/output.png` → 16×96、6 帧（配 `output.png.mcmeta` frametime 2）= 管口 10×10 + 红色输出框动画，`809 B`；
- `overlays/item_auto.png` → 格雷四箭头里的**左右两枚**，`150 B`；
- `overlays/fluid_auto.png` → **上下两枚**，`143 B`。
格雷四箭头天然是四块独立像素（每边 6 px、中间无其它），所以左右归 `item_auto`、上下归 `fluid_auto`；MI 两个开关独立烘焙 ⇒ 只开物品=左右橙、只开流体=上下蓝、**两个都开=上下左右四箭头**，正合要求。
`VALIDATION PASSED`（`Files 1524 / PNGs 1197 / JSONs 193`）。
【已向用户说明的两点待确认】① 机器 57 个模型都用同一张 `overlays/output`，且模型里不写「物品/流体」，所以面本身分不了橙/蓝，当前所有机器 IO 面都是「管口+红框」，区别只在箭头；② `overlays/output_energy` 那 10 台（storage_unit / diesel_generator / steam_turbine / transformer）未动。


---

## b153  2026-11-06 18:36  (tier 1, seq 8169-8181)

**主题**：机器 IO 箭头的渐变修正 + 用户提示 dual hatch 总成

【用户原文（m09799）】`1、物品 / 流体的面本身不用区分，但是我发现一个问题，你重绘的左右橙色上下蓝色的这四个箭头是纯色，而格雷IO面上的箭头是有渐变的，建议从原有的格雷IO纹理上直接取用 2、慢慢一项一项来，先不用操作其他`
【修正】`tools/build-io-hatches.ps1` 的 machine 分支改为**逐像素复制格雷原像素**（不再 `FromArgb(255, 255,106,0)` 平涂）：
```powershell
$px = $chevItem.GetPixel($x, $y)   # 或 $chevFluid
if ($px.A -gt 0) { $itemChevrons.SetPixel($x, $y, $px) }
```
实测格雷箭头本身就是带渐变的：物品 `254,106,0` → `242,101,0` → `230,95,0` → `214,88,0` → `188,77,0` → `168,69,0`（左/右各 6 px）；流体 `0,135,255` → `0,130,244` → `0,122,228` → `0,113,214` → `0,100,190` → `0,89,168`（上/下各 6 px）。两者本来就是橙/蓝，与 MI 的纯色环 `255,106,0` / `0,136,255` 几乎同色，所以直接取用既不丢颜色又保住明暗层次。
产物：`textures/block/overlays/item_auto.png` 183 B、`fluid_auto.png` 175 B。`VALIDATION PASSED`（`Files 1524 / PNGs 1197 / JSONs 193`）。
【用户原文（m09816）】`诶我突然发现你是不是可以直接用总成的（gtceu:*_dual_input_hatch、gtceu:*_dual_output_hatch）箭头，这样你就不用重绘了直接复用`
【核实】`overlay_dual_hatch_output.png` **195 B、24 个不透明像素、20 种颜色**，本身就是完整四箭头（左/右橙、上/下蓝）。逐像素比对：
```
dual 的左/右半边 vs overlay_item_hatch_output 的左/右半边 : 0 px 差
dual 的上/下半边 vs overlay_fluid_hatch_output 的上/下半边 : 0 px 差
```
⇒ 我之前的产物与之完全相同，但走了两个源。改为只读 `dual_out` 一个源（`$SrcFiles` 新增 `'dual_out' = @{ File='overlay_dual_hatch_output.png'; Md5='3535C34D1B3A92B93D87BF099CD87F13'; Size=195 }`），按位置切左右/上下两半，脚本少一个源。实跑后 `item_auto.png` 与 `fluid_auto.png` 对 `dual_hatch_output` 逐像素 **0 差**。
【另外两个 dual 素材（未用）】`overlay_dual_hatch.png` 164 B 只有 16 px 纯色（占位/极简版，无渐变）；`overlay_dual_hatch_input.png` 209 B 四箭头指向内侧（自动吸入），`_output` 才是抽取语义，MI 的 `itemAutoExtract`/`fluidAutoExtract` 都是抽取。


---

## b154  2026-11-06 18:36  (tier 1, seq 8188-8331)

**主题**：大锅炉（copy GT bronze_large_boiler）+ 火焰动画（橙/蓝）

## A. 任务与素材（用户 m09841：`modern_industrialization:large_steam_boiler与modern_industrialization:advanced_large_steam_boiler的机器特化面抄gtceu:bronze_large_boiler`）
- **两台 MI 机器的 block 模型逐字节相同**（MD5 `CE3DA433F08E3D3EA9D3967F84884821`，各 500 B），都指向 `textures/block/machines/large_boiler/overlay_front` 与 `overlay_front_active`；casing 都是 `bronze_plated_bricks`。另两对 `overlay_front_advanced` / `overlay_front_active_advanced` 属于 `high_pressure_large_steam_boiler` / `high_pressure_advanced_large_steam_boiler`（钢级），**不在本次范围**。
- MI 那 8 张是 16×16 单帧（`.refer` 里 28–29 KB 是 iTXt 膨胀，jar 内 296/336 B）。
- GT `bronze_large_boiler` 模型 2554 B：`loader: gtceu:machine` + 4 个 `recipe_logic_status` 变体，每个 `parent: gtceu:block/machine/template/cube_all/sided`，`all = machine_casing_bronze_plated_bricks`，`overlay_front(_emissive)` 指向 `gtceu:block/multiblock/generator/large_bronze_boiler/overlay_front{,_paused,_active}{,_emissive}`；另有 `dynamic_renders: [gtceu:boiler_multi_parts]`（炉膛由结构里的 firebox 方块渲染，MI 没有这个方块）。
```
overlay_front.png                    2059 B  MD5 75AE1194C9A78108C3DADA95E689C5AC
overlay_front_emissive.png            134 B  288A50A8C9CCD37D671FAB270C65C047   2 px
overlay_front_active.png             2100 B  A2627D3605A54EEC624C67F16EB45274   16x48 = 3 帧
overlay_front_active.png.mcmeta        87 B  07B653A97921BD9B2022618D01889510   frametime 16 frames[0,1,2]
overlay_front_active_emissive.png     181 B  442DBD1ACE4E5A99B1BDB6CB6C584256   34 px/帧
overlay_front_paused.png              421 B、overlay_front_paused_emissive.png 160 B（MI 无 pause 态，未用）
```
## B. 关键发现（已告知用户，用户选 C）
- **格雷的 `overlay_front_active.png` 三帧完全相同**（f0/f1/f2 两两 0 px 差）→ 它的 `.mcmeta` 动画是死的。
- 它自带的「火焰」共 34 px：`25,25,25` ×32（行 4..7、列 4..11 的暗窗）+ `0,255,33` ×2（列 6、行 10~11 小绿指示灯）。**真炉火在结构里的 firebox 方块上**（`machine_casing_firebox_bronze.png.mcmeta`），不在控制器正面。
- 所以照抄后运行态只是「黑窗变成 25,25,25」，几乎没有运行感。给用户的三个选项：A 原样、B 窗口明暗循环、C B+炉火。**用户选 C（m09889 原文：`C`）**。
## C. 实现（全部在 `tools/build-machine-skins.ps1`）
新增 `Fire` 模式（与既有 `Flicker` 并列）：
```powershell
function New-FireStrip { param([System.Drawing.Bitmap]$Face, [hashtable]$Spec) ... }
```
- 窗口由 `$Spec.X0/X1/Y0/Y1` 给出；输出恒为 `16 × (16 * frames)`（**注意**：格雷源是 16×48 三帧同图，必须只取第一帧做底，`$stripHeight = 16 * $frames`，否则会得到 16×576 的错条）。
- 每列独立火焰高度：`$h = 2.1 + 1.0*sin(2π(t + 0.19x)) + 0.5*sin(2π(2t + 0.47x))`，`lit = round(h)` 夹到 1..rows，从窗口底往上点亮；未点亮处保持格雷原像素。
- 色阶按「距底距离 d」取（d=0 最热）：`orange` = `255,232,138` / `255,168,52` / `232,108,30` / `168,62,20`；`blue` = `214,246,255` / `130,198,255` / `74,132,255` / `38,64,198`。`$Spec.Palette` 选表，缺省 orange。
- 每像素微光：`0.86 + 0.14 * sin(2π(2t + 0.31x + 0.11d))`，用 `Get-Flare` 施加。
- 主循环新增分支（先 Fire 后 Flicker），mcmeta 由脚本自写：`if ($f.ContainsKey('Flicker') -or $f.ContainsKey('Fire')) { $timing = ... }`。
- 表项 `'large_boiler'`：`GtRoot='multiblock/generator/large_bronze_boiler'`、`OutDir='textures/block/machines/large_boiler'`，`Files` 四项 —— `overlay_front.png`（Emissive=`overlay_front_emissive.png`）、`overlay_front_active.png`（Fire 12 帧 frametime 2 窗 4..11/4..7）、`overlay_front_active_blue.png`（同参数 + `Palette='blue'`），外加 **`ModelFile`**。
## D. 用户追加要求（m09929：`给modern_industrialization:advanced_large_steam_boiler的火动画改成蓝火`）
两台共用一张贴图，故做拆分：
- 蓝火存为同目录 `overlay_front_active_blue.png`（+ `.png.mcmeta`）。
- 新增 `function New-MachineOverlayModel { param([string]$Ns, [string]$Casing, [string]$Front, [string]$FrontActive) }`，输出与 MI generated 同形的机器模型（`casing` + `default_overlays`{fluid_auto, front, front_active, item_auto, output} + `loader: modern_industrialization:machine`）。
- 循环里新增 `ModelFile` 分支：写 `assets/<ns>/<mf.Out>`。
- MI 的 blockstate 是 `{"variants":{"":{"model":"modern_industrialization:block/advanced_large_steam_boiler"}}}`，所以**只覆盖这个模型路径即可，不必写 blockstate**。
## E. 产物与验证
```
textures/block/machines/large_boiler/overlay_front.png                 679 B  16x16
textures/block/machines/large_boiler/overlay_front_active.png         1528 B  16x192  橙火 12 帧
textures/block/machines/large_boiler/overlay_front_active.png.mcmeta    44 B  {"animation":{"frametime":2}}
textures/block/machines/large_boiler/overlay_front_active_blue.png    1533 B  16x192  蓝火 12 帧
textures/block/machines/large_boiler/overlay_front_active_blue.png.mcmeta 44 B
models/block/advanced_large_steam_boiler.json                                front_active 指向 _blue
```
自检：橙火 `f0↔f11` 19 px 差异（与相邻帧 20 px 同量级 → 无缝）、**窗口外跨帧变化 0 px**、帧均亮度 116.8–119.5；蓝火同帧同像素对比 `(7,6)` 橙 `228,150,47` vs 蓝 `116,177,228`、`(7,7)` 橙 `204,186,110` vs 蓝 `171,197,204`。`VALIDATION PASSED`（`Files 1528 / PNGs 1198 / JSONs 194`）。只改贴图与模型 → F3+T 生效。`overlay_front_advanced` 那对仍未动。

Open objectives:
1. `modern_industrialization:bronze_compressor - gtceu:lp_steam_compressor`（m09961）——勘察已完成、**尚未落地**。要点见下一条。
2. 其余仍走 athena 的 blockstate 9 个（`modern_industrialization` 1 个 `configurable_tank` / `extended_industrialization` 8 个）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`（当前基线 `Files 1528 / PNGs 1198 / JSONs 194`）。


---

## b155  2026-11-07 07:26  (tier 1, seq 8332-8346)

**主题**：大锅炉汇报 + 压缩机任务下达

【已完成并汇报】大锅炉橙/蓝火（详见 b154）：`large_steam_boiler` 橙火、`advanced_large_steam_boiler` 蓝火（新增 `overlay_front_active_blue.png` 16×192 + 只覆盖 `models/block/advanced_large_steam_boiler.json`），12 帧 `frametime 2`，窗口外跨帧 0 px 变化。
【用户指令（m09961）】`modern_industrialization:bronze_compressor - gtceu:lp_steam_compressor`


---

## b156  2026-11-07 07:26  (tier 1, seq 8350-8506)

**主题**：压缩机 → 切割机 → 耐火砖 → 三台炉子

## A. `tools/build-machine-skins.ps1` 的能力扩展（本段共三次改动，现约 730 行）
1. 新增 `$MiGenerated = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/modern_industrialization'`。
2. `ModelFile` 支持**数组**（一次重写多份模型），循环体改成 `foreach ($mf in @($spec.ModelFile))`。
3. `ModelFile.Replace` 支持**列表**（一次做多处字符串替换）：`foreach ($rule in @($mf.Replace)) { $before = $json; $json = $json.Replace($rule.From, $rule.To); if ($json -eq $before) { Add-Error ... } }`；日志按条打印（`To` 含换行则记 `extra keys inserted`，否则记 `To.Trim()`）。
4. 顶部新增变量供「插入键」用：
```powershell
$cutFrontActive = '"front_active": "modern_industrialization:block/machines/cutting_machine/overlay_front_active",'
$cutFrontActiveWithSides = $cutFrontActive + "`n" +
    '    "side": "modern_industrialization:block/machines/cutting_machine/overlay_side",' + "`n" +
    '    "side_active": "modern_industrialization:block/machines/cutting_machine/overlay_side_active",'
```

## B. 压缩机三台（`'compressor'` 表项）
- 格雷**16 台**压缩机（`lp_steam` / `hp_steam` / `lv`…`uxv` / `opv`）**全部**用 `gtceu:block/machines/compressor` 一套面板 → 一份重绘即可服务三台 MI 机器；`implosion_compressor` 有自己一套，未动。
- MI 的 `bronze_compressor` / `steel_compressor` / `electric_compressor` 原共享 `machines/compressor/`，故新目录 **`machines/compressor_gt/`** 放重绘面板，三个模型各重指：
```
bronze_compressor   840 B  casing "bronze"   → compressor_gt/ 命中 6 处
steel_compressor    839 B  casing "steel"
electric_compressor 836 B  casing "lv"
```
- 六个槽：`overlay_front`（247 B `545B04B4131D882DC7665BACF98FDD38`）、`overlay_front_active`（613 B `9D7C748D460711BBC5B47A62FD3E79AA`，**16×144 = 9 帧** + mcmeta 186 B）、`overlay_side`（273 B `0D316647790A41C211D42B31ED9A6C46`）、`overlay_side_active`（369 B `54FB563BA7411B8A80168B6F235B568F`，**16×32 = 2 帧** + mcmeta 43 B）、`overlay_top` 与 `overlay_top_active`（**都是 126 B、MD5 相同 `7C0BA03E961C7A7481E8F330971BEEFD`、完全透明 = 格雷这台没有顶面板**）。
- 产物：`overlay_front` 206 B、`overlay_front_active` 703 B + mcmeta 186 B、`overlay_side` 224 B、`overlay_side_active` 298 B + mcmeta 43 B、两个 top 各 113 B。emissive 层实测 **0 个不透明像素**，合并不改任何像素。
- 已删除改名前的 `machines/bronze_compressor/`（确认 0 引用）。`VALIDATION PASSED`（`Files 1539 / PNGs 1204 / JSONs 197`）。

## C. 切割机三台（`'cutting_machine'` 表项，用户 m10034）
```
modern_industrialization:bronze_cutting_machine / steel_ / electric_  →  gtceu:*_cutter
```
- GT **14 台**切割机（`lv`…`uxv` + `opv`）全用 `machines/cutter`；GT 没有蒸汽切割机。`large_cutter` 是多方块。
- MI 三台的模型**都指向同一个 `machines/cutting_machine`**，包内无其他引用 → **直接覆盖原目录**，不需要拆分。
- GT `machines/cutter/`：`overlay_front.png` 255 B `6E605012DDF769B4F078A1258CF66BCE`（16×16，78 px）、`overlay_front_active.png` 1009 B `9333CC2FF2B6217E3C58A00D3AD52817`（**16×224 = 14 帧**，1092 px）+ mcmeta 43 B `BB803E645E3793A75B91724AB18A340D`、`overlay_side.png` 209 B `CBBB3AB3A792E44008F6051F3F27C20D`（72 px）、`overlay_side_active.png` 244 B `76109519B5DE7CCABDD5787A360EDFD6`（**16×32 = 2 帧**）+ 同名 mcmeta。该目录**没有 `_emissive`**。
- **额外改动**：MI 模型只声明 `front`/`front_active`，而格雷切割机还有侧面面板 → 用 `$cutFrontActiveWithSides` 在 `front_active` 后插入 `side`/`side_active` 两行（三份模型各插一次，`casing` 与 `fluid_auto`/`item_auto`/`output` 不动）。
```
bronze_cutting_machine    674 B  casing "bronze"
steel_cutting_machine     673 B  casing "steel"
electric_cutting_machine  670 B  casing "lv"
```
- 产物：`overlay_front` 201 B / `overlay_front_active` 871 B + mcmeta 43 B / `overlay_side` 177 B / `overlay_side_active` 219 B + mcmeta 43 B。`VALIDATION PASSED`（`Files 1545 / PNGs 1206 / JSONs 200`）。

## D. `modern_industrialization:fire_clay_bricks - gtceu:firebricks`（用户 m10061，普通方块）
- 格雷这张图**不在 `firebricks.png`** 里：`gtceu:block/firebricks` 的模型是 `cube_all`，`all = gtceu:block/casings/solid/machine_primitive_bricks`（**2647 B，MD5 `CC5B38F8C86F26D935A404B442FBB6D9`**，16×16 全不透明；两棵 `.refer` 树同 MD5）。
- 只覆盖一张：`modern_industrialization/textures/block/fire_clay_bricks.png` 27736 B `A5D33D1154AC70E91D565AE28480BC0E` → **2647 B `CC5B38F8...`**，逐字节复制。备份 `%TEMP%\fire-clay-bricks-before\pack\`。**没改任何 JSON**（MI 的 blockstate / `cube_all` 模型 / 物品模型本来就对）。
- **连带影响（已告知用户）**：`MachineCasings.java:63` `FIREBRICKS = createBlockImitation(MI.id("firebricks"), () -> MIBlock.BLOCK_FIRE_CLAY_BRICKS.asBlock())`，其 `models/machine_casing/firebricks.json` 是 `use_block_model` 指回方块模型 → 全模组只有 **`steam_blast_furnace`（蒸汽高炉）** 用 `"casing": "firebricks"`，高炉机身砖纹也会一起变。

## E. 三台炉子（用户 m10084：bronze/steel「注意要变外壳」、electric「无需变外壳」）
```
modern_industrialization:bronze_furnace   - gtceu:lp_steam_furnace
modern_industrialization:steel_furnace    - gtceu:hp_steam_furnace
modern_industrialization:electric_furnace - gtceu:*_electric_furnace
```
- MI 三台都共享 `machines/furnace/`，只有 casing 不同（bronze/steel/lv）。
- GT：`lp_steam_furnace` casing `casings/steam/bricked_bronze`、`hp_steam_furnace` casing `casings/steam/bricked_steel`，两者都用 `gtceu:block/machines/furnace`；`lv_electric_furnace` casing `casings/voltage/lv`，用 `gtceu:block/machines/electric_furnace`。
- **关键发现**：两个目录的 `overlay_front.png`（248 B `A5DF2D55180B42B5B6016CD0D19AF2CF`）与 `overlay_front_active.png`（292 B `2C7FF0AD0FF6EDFD46361332A1340E6B`）**逐字节相同**，只有 `_active_emissive` 不同（各 241 B、38 个发光像素：furnace 版 `B5FEA653E3A69541706F33082B77058D`，electric_furnace 版 `4D4DA6F8...` 见下）。
- 两个表项：
  - `'furnace'`：`OutDir='textures/block/machines/furnace'`（原地覆盖），`Files` 两项带 `Emissive`；`ModelFile` 两份，`Replace` 只改 casing 字符串：`'"casing": "bronze",'` → `'"casing": "bricked_bronze",'`、`'"casing": "steel",'` → `'"casing": "bricked_steel",'`。
  - `'electric_furnace'`：`OutDir='textures/block/machines/electric_furnace'`（新目录），`ModelFile` 一份把 `block/machines/furnace/` 换成 `block/machines/electric_furnace/`，casing 保持 `lv`。
- 结果：`bronze_furnace` 484 B casing `bricked_bronze`、`steel_furnace` 483 B casing `bricked_steel`、`electric_furnace` 490 B casing `lv`；四个贴图各 209 B（front）/ 236 B（active，合成 38 px 发光）。炉子正面**无动画**（GT 的 idle/active 都是单帧），脚本自动清掉了 MI 残留的 `.mcmeta`。
- 外壳不需要新贴图：MI 本来就有 `bricked_bronze` / `bricked_steel` 两个 casing 键（大锅炉用的），那 6 张砖纹贴图在锅炉那一轮已换成格雷 `casings/steam/bricked_*`（bronze 446/433/352 B，steel 444/379/349 B），`models/machine_casing/bricked_*.json` 是 `cube_bottom_top` 采样它们。
- 顺手清理：`textures/block/casings/bricked_bronze/` 与 `bricked_steel/` 两个**无人引用**的子目录（各 bottom/side/top 三张 MI 原画，共 6 个文件约 160 KB，包内 JSON 引用数 0），备份到 `%TEMP%\bricked-dirs-before\` 后删除。
- `VALIDATION PASSED`（`Files 1544 / PNGs 1202 / JSONs 203`）。

Open objectives:
1. `modern_industrialization:bronze_macerator - gtceu:lp_steam_macerator`（+外壳）、`steel_macerator - gtceu:hp_steam_macerator`（+外壳）、`electric_macerator - gtceu:*_macerator`（无外壳）—— 用户 m10128，**已勘察、未落地**：MI 三台共享 `machines/macerator/`，槽位是 `front`/`front_active`/`top`/`top_active`（4 个，比炉子多两个顶面）；GT **15 台**研磨机全部用 `gtceu:block/machines/macerator`，蒸汽两台 casing 分别是 `steam/bricked_bronze`（lp）与 `steam/bricked_steel`（hp），电动的用 `voltage/<tier>` ⇒ 三台可共用同一套面板，只需给 bronze/steel 换 casing（与炉子同一套 `Replace` 写法）。
2. 其余仍走 athena 的 blockstate 9 个（`modern_industrialization` 1 个 `configurable_tank` / `extended_industrialization` 8 个）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b157  2026-11-07 08:23  (tier 1, seq 8507-8529)

**主题**：搅拌机三台（已完成并汇报）

【用户原文（m10172 之后的指令）】`modern_industrialization:bronze_mixer` / `steel_mixer` / `electric_mixer`，`"这个就没有太多参考了统一这个gtceu:*_mixer"`
- GT **13 台**搅拌机（`lv`…`opv`）全部用 `gtceu:block/machines/mixer`；**GT 没有蒸汽搅拌机**。
- MI 三台共享 `machines/water…` 更正：共享 `machines/mixer/`，模型槽位 6 个 `front`/`front_active`/`side`/`side_active`/`top`/`top_active`（+ 共享的 `item_auto`/`fluid_auto`/`output`），且包内只有这三份 JSON 引用该目录 → 原地覆盖。
- GT `machines/mixer/`（`textures/block/machines/mixer/`）：
```
overlay_front.png         341 B  4351B9AD927F9D3C8CABE9B488694D22  16x16  116 px
overlay_front_active.png  683 B  B796E4DCB18C8DB7F926D3BE609560C0  16x96   6 帧
overlay_side.png          334 B  E0C29CE5D438DC868520DDC6F054ACBC  16x16  116 px
overlay_side_active.png   683 B  79F875525B1BC31DBAD8756289ABA8A0  16x96   6 帧
overlay_top.png           348 B  B5A1DB133F78C85EA72EEDA1263EF577  16x16  132 px
overlay_top_active.png    542 B  6204E6265AFE88781B481DC217475537  16x48   3 帧
三份 mcmeta 均 46 B A3757D2C7C96DDE124A863F9BA2C0CD7 = {"animation":{"frametime":2}}
overlay_back.png / overlay_back_active.png  各 75 B  D353F72D0295D202FB441D3C68D58752  0 个不透明像素
```
- 该目录**没有 `_emissive`**；`back` 两张是空图，所以 MI 不声明 `back` 槽没有视觉差异 → 不重写模型，三台外壳保持 `bronze`/`steel`/`lv`。
- 产物（`textures/block/machines/mixer/`）：front 240 B、front_active 492 B、side 237 B、side_active 492 B、top 255 B、top_active 445 B，**六张与格雷均 0 px 差异**，三份 mcmeta 逐字节复制。`VALIDATION PASSED`（`Files 1545 / PNGs 1202 / JSONs 203`）。


---

## b158  2026-11-07 08:23  (tier 1, seq 8533-8664)

**主题**：三台水泵（bronze/steel 完成；electric 首版已出，正按用户要求补 active 动画）

【用户原文（m10195）】`modern_industrialization:bronze_water_pump与modern_industrialization:steel_water_pump：纹理组成应该是4side加1top，这里的4side移植gtceu:primitive_pump有动画的那个特异化面，额外的要求是做成active响应，机器不工作时动画静止（或就停在第一帧），然后1top用那个输入输出仓未指定IO面时那个6*6即可 / modern_industrialization:electric_water_pump - gtceu:lv_pump`
## 素材取证
- MI 三台水泵共享 `machines/water_pump/`，槽位与搅拌机相同（6 个），包内只有这三份 JSON 引用。
- GT `primitive_pump`（模型 1959 B，4 个 `recipe_logic_status` 变体）：机身 `casings/pump_deck/{bottom,side,top}`，**只有一个 `overlay_front`** = `gtceu:block/multiblock/primitive_pump/overlay_front`。
```
multiblock/primitive_pump/overlay_front.png        679 B  ED3A8BBE78B6C9A352BE0E6B4CF721F7  16x64 = 4 帧  400 px（100/帧）
multiblock/primitive_pump/overlay_front.png.mcmeta  46 B  {"animation":{"frametime":1}}   帧0 vs 帧1 差 36 px
```
- GT `lv_pump`（模型 427 B）= `parent: gtceu:block/machine/template/pump_machine`，机身 `casings/voltage/lv`；`template/pump_machine.json`（2271 B）把 `overlay_adv_pump` 画在 west/east/south、`overlay_screen` 画在 up、`overlay_hatch` 画在 down、`overlay_screen_emissive` 画在 up（emissive 层）。
```
overlay/machine/overlay_adv_pump.png           1917 B  51946EDAA399026783720DEB0BFC3B00  16x16  144 px
overlay/machine/overlay_screen.png              225 B  C98C092F4ED08B1129F2456BFCE4A2A2  16x16  144 px
overlay/machine/overlay_screen_emissive.png     254 B  （无 MD5 记录）16x64 = 4 帧，共 57 px，帧0 vs 帧1 差 14 px
overlay/machine/overlay_screen_emissive.png.mcmeta 45 B
overlay/machine/overlay_hatch.png              1861 B  506DA889293F04913A30E6AC35747775  16x16  100 px
overlay/machine/overlay_pipe.png               1770 B  DA106BA66AAB8FCEDCC43A1AF4AD27A9  16x16  100 px（10x10 在 x3..12，内区 x5..10/y5..10 是 6x6）
包内 hatch_io/item_side.png 16x16 只有 36 px，bbox x5..10 / y5..10（就是那枚 6x6）
```
## `tools/build-machine-skins.ps1` 本轮新增的通用能力
1. `GtSrc`：源路径相对 `$GtTextures`（`textures/block/` 根）而不是 `$GtRoot`，用于跨目录取材：
```powershell
$srcPath = if ($f.ContainsKey('GtSrc')) { Join-Path $GtTextures $f.GtSrc } else { Join-Path $gtDir $f.Src }
$srcLabel = if ($f.ContainsKey('GtSrc')) { $f.GtSrc } else { "$($spec.GtRoot)/$($f.Src)" }
```
2. `Frame0 = $true`：动画图只取第一帧（16×16），用于「机器空闲时定格」的槽。
3. `Crop = @{ X; Y; W; H }`：从格雷图上裁一块并保持原位放进 16×16。
4. `ModelFile` 新增 `Literal` 分支（手写整份模型），插在 `From` 分支之前：
```powershell
            if ($mf.ContainsKey('Literal')) {
                # A hand-authored model, used when the slot set itself differs from MI's (the water
                # pumps drop MI's front/front_active and keep side + top only).
                $json = $mf.Literal
                Write-Host ("   model {0} -> literal overlay set" -f $mf.Out.Split('/')[-1])
            } elseif ($mf.ContainsKey('From')) {
```
5. 表定义前新增三个 here-string 变量（`@'…'@` 结束符必须在行首）：`$pumpModel`（含占位符 `"casing": "CASING"`，六键 fluid_auto/item_auto/output/side/side_active/top、`textures/block/machines/water_pump/*`）、`$pumpModelBronze = $pumpModel.Replace('CASING','bronze')`、`$pumpModelSteel = …'steel'`、`$pumpModelElectric`（casing `lv`、五键、`electric_water_pump/*`）。

## 两个表项与产物
```
'water_pump'          GtRoot='multiblock/primitive_pump'  OutDir='textures/block/machines/water_pump'
  overlay_side.png           Src=overlay_front.png  Frame0=$true            → 247 B  16x16  与格雷帧0 差异 0 px
  overlay_side_active.png    Src=overlay_front.png  Mcmeta=同名 .mcmeta     → 480 B  16x64  4 帧，与格雷整条差异 0 px，frametime 1
  overlay_top.png            GtSrc='overlay/machine/overlay_pipe.png'  Crop 5,5,6,6 → 217 B  36 px bbox x5..10/y5..10
  ModelFile = bronze_water_pump.json(555 B) / steel_water_pump.json(554 B) 均为 Literal
'electric_water_pump'  GtRoot='overlay/machine'  OutDir='textures/block/machines/electric_water_pump'
  overlay_side.png  Src=overlay_adv_pump.png  → 624 B（与源 0 px 差异）
  overlay_top.png   Src=overlay_screen.png    → 187 B（与源 0 px 差异）
  ModelFile = electric_water_pump.json(476 B, Literal, 五键：fluid_auto/item_auto/output/side/top)
```
- 清掉 `water_pump/` 下已无引用的 MI 旧图 `overlay_front.png`、`overlay_front_active.png(.mcmeta)`、`overlay_top_active.png`（共约 82 KB），备份到 `%TEMP%\water-pump-orphans\pack\`。
- 当时验证：`VALIDATION PASSED`（`Files 1546 / PNGs 1201 / JSONs 206`）。电泵刻意没做：底面 `overlay_hatch`（MI 无 `bottom` 槽）、顶面 `overlay_screen_emissive` 的四帧发光。

## 用户指出电泵顶面应该有动画（m10275 原文）
`格雷这个gtceu:lv_pump上面top应该是有动画的，移植过来怎么modern_industrialization:electric_water_pump的top没动画了，应该在泵工作的时候有动画`
⇒ 决定：`overlay_top.png` = 静态第 0 帧（screen + emissive 帧 0），`overlay_top_active.png` = 四帧（screen 每帧都合上对应帧的 emissive）+ 格雷的 `.mcmeta`；模型加 `"top_active"` 键。
【已改完的部分】`Merge-Emissive` 只支持「同高逐像素」与「单帧 emissive 铺到动画基底」两种，缺「静态基底 + 多帧 emissive」。已在 `foreach ($f in $spec.Files)` 的 Emissive 分支里先做基底扩展：
```powershell
        if ($f.ContainsKey('Emissive')) {
            $emiPath = Join-Path $gtDir $f.Emissive
            if (Test-Path -LiteralPath $emiPath) {
                $emi = [System.Drawing.Bitmap]::FromFile($emiPath)
                if ($base.Height -eq 16 -and $emi.Height -gt 16) {
                    # GregTech sometimes animates only the emissive layer (lv_pump's lid screen is
                    # a static plate under a four-frame glow). Repeat the base frame first so the
                    # merged sheet ends up with as many frames as the glow has.
                    $stripFramesTmp = [int]($emi.Height / 16)
                    $stripH = 16 * $stripFramesTmp
                    $expanded = New-Object System.Drawing.Bitmap(16, $stripH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                    for ($fr = 0; $fr -lt $stripFramesTmp; $fr++) { … $expanded.SetPixel($x, $fr * 16 + $y, $base.GetPixel($x, $y)) … }
                    $base.Dispose()
                    $base = $expanded
                }
                $merged = Merge-Emissive -Base $base -Top $emi
            } else { Add-Error "missing emissive layer: $($spec.GtRoot)/$($f.Emissive)" }
        }
```
**注意**：这次 `edit` 的 new_string 里 `$f.Emissive` 有被写成别的名字的风险，改完必须复核这一行。

Open objectives:
1. 改 `'electric_water_pump'` 表项：`overlay_top.png` 加 `Emissive = 'overlay_screen_emissive.png'` + `Frame0 = $true`；新增 `overlay_top_active.png`（同 Src/Emissive + `Mcmeta = 'overlay_screen_emissive.png.mcmeta'`）。
2. 改 `$pumpModelElectric` here-string：在 `"top"` 之后加 `"top_active": "modern_industrialization:block/machines/electric_water_pump/overlay_top_active"`。
3. 跑 `-Name electric_water_pump`（先 `-WhatIf`），确认 `overlay_top_active.png` 是 16×64 4 帧、mcmeta 存在、模型含 `top_active`；`tools/validate-gt-pack.ps1` 复验后向用户汇报（m10275）。
4. 其余仍走 athena 的 blockstate 9 个（`modern_industrialization` 1 个 `configurable_tank` / `extended_industrialization` 8 个）等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient。


---

## b159  2026-11-07 09:35  (tier 1, seq 8665-8681)

**主题**：电泵顶面补 active 动画（已完成并汇报）

【用户原文（m10275）】`格雷这个gtceu:lv_pump上面top应该是有动画的，移植过来怎么modern_industrialization:electric_water_pump的top没动画了，应该在泵工作的时候有动画`
【根因】格雷顶盖是**两层**：`overlay_screen.png` 16×16 静态板（144 px）+ `overlay_screen_emissive.png` 16×64 = 4 帧（每帧 14–18 px 在变）。叠在一起时才看到"板不动、辉光在动"。
【新能力】`tools/build-machine-skins.ps1` 里 emissive 合并原先只支持「同高」与「单帧 emissive 铺到动画基底」；新增第三种「静态基底 + 多帧 emissive」——合并前先按辉光帧数把基底帧重复展开：
```powershell
if ($base.Height -eq 16 -and $emi.Height -gt 16) {
    $stripFramesTmp = [int]($emi.Height / 16)
    $stripH = 16 * $stripFramesTmp
    $expanded = New-Object System.Drawing.Bitmap(16, $stripH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($fr = 0; $fr -lt $stripFramesTmp; $fr++) { … $expanded.SetPixel($x, $fr * 16 + $y, $base.GetPixel($x, $y)) … }
    $base.Dispose(); $base = $expanded
}
```
【表项改法】`overlay_top.png` 加 `Emissive = 'overlay_screen_emissive.png'` + `Frame0 = $true`；新增 `overlay_top_active.png`（同 Src/Emissive + `Mcmeta = 'overlay_screen_emissive.png.mcmeta'`）；`$pumpModelElectric` here-string 增加 `"top_active"` 键。
【结果】`overlay_top.png` 231 B 16×16、`overlay_top_active.png` 408 B 16×64 + mcmeta 45 B（`frametime 8`，4 帧约 1.6 秒）。静态顶面与 active 帧 0 **差异 0 px**；四帧各 144 不透明像素，相邻帧差 14 / 18 / 16 px ⇒ 板子一像素未动，只有辉光在走。`VALIDATION PASSED`（`Files 1548 / PNGs 1202 / JSONs 206`）。


---

## b160  2026-11-07 09:35  (tier 1, seq 8685-8838)

**主题**：离心机 / 化学反应器 / 焦炉（含 GreyMask 蒙版）

## A. `centrifuge`（已完成）
- MI 模型已声明 6 槽（front/front_active/side/side_active/top/top_active），且只有 `centrifuge.json` 引用 `machines/centrifuge/` → 原地覆盖。
- GT `lv_centrifuge`（4 变体）：`front` 与 `side` **同图**（MD5 `1E79EE0966980A32FE2383F758C314BE`，active 都是 `6AA40810BB1C6D19321B8487C02AA34E` 16×64 4 帧）；`overlay_back` 是 **75 B、0 不透明像素**的透明占位（`_active` 还是同一个 75 B 文件挂 `frametime 1`）⇒ MI 没 back 槽毫无损失。`overlay_top` 353 B `370010E8B6120DBBAEF91C8166518F21`，`top_active` 819 B `02A0B2A095E7BA33DA37BC9B8BA15AF0` 16×64 4 帧。三份 mcmeta 均 `frametime 1`。
- 六张逐像素与格雷 **0 px 差异**；相邻帧差 front/side 35/34/38、top 48/47/56 px。`VALIDATION PASSED`（`Files 1548`）。

## B. `chemical_reactor`（已完成）
- MI 模型只有 `front` / `front_active`（无 side/top），格雷 `lv_chemical_reactor` 同样只有正面 ⇒ 槽位一一对应。
- GT 四张：`overlay_front.png` 296 B 132 px；`overlay_front_emissive.png` 149 B **0 px（空）**；`overlay_front_active.png` 637 B **16×96 = 6 帧**（792 px = 132×6）；`overlay_front_active_emissive.png` 475 B 16×96（234 px = **39/帧**）+ mcmeta `frametime 2`。MI 没有独立 emissive 层，那 39 px 必须烘进基础图。
- 产物：`overlay_front` 235 B（0 px 差异）、`overlay_front_active` 550 B、mcmeta 46 B。六帧各 132 不透明像素，相邻帧差 12/15/14/10/10 px ⇒ 底板不动、气泡与液面在变。
- 【顺手修复】上一轮编辑 `water_pump` 前的注释时误把该段注释首行（`# GregTech has exactly one steam pump. Its whole face set is a single four-frame sheet`）吃掉，已补回。表项顺序现为 mixer → centrifuge → chemical_reactor → coke_oven → water_pump → electric_water_pump。

## C. `coke_oven`（第一版被否 → GreyMask 重做）
【用户原文（m10364，首条要求）】`modern_industrialization:coke_oven - gtceu:coke_oven 需要注意的是这里只换机器特化面，因为MI和格雷使用的多方块结构组成方块不一样，MI用的是原版的红砖块`
- MI `coke_oven` 是多方块控制器，模型 `casing: "bricks"`，只有 `front` / `front_active`；贴图目录只被这一份模型引用。GT 的正面美术在 **`multiblock/coke_oven/`**（不是 `machines/`）：`overlay_front.png` 478 B **16×16 256 px 全不透明**（整面砖墙 + 中间暗炉门）、`overlay_front_emissive.png` 126 B 0 px（空）、`overlay_front_active.png` 400 B 114 px（只剩 14×10 炉口+火焰）、`overlay_front_active_emissive.png` 189 B 34 px。两侧都是单帧，无 mcmeta。
- 第一版直接整张复制 → 用户否决：`看了一下效果不好`（m10387 原文见下）。
【用户原文（m10387）】`看了一下效果不好，你需要给格雷那个正面的中间炉口部分扣下来，注意不要带上格雷gtceu:coke_oven_bricks的底色，部分灰色适当保留为透明灰蒙版`
- 像素取证：idle 面 256 px 拆开是 **砖纹 174 px（暖色，chroma 30–83，`106,61,45`×39 / `128,81,55`×29 / `117,71,48`×26 / `140,91,63`×21 / `153,105,74`×20 / `149,98,70`×16 / `163,112,80`×11 / `71,45,36`×6 / `65,43,35`×4 / `85,52,40`×2）** + **中性灰 82 px（`25,25,25`×38 / `51,51,51`×14 / `127,127,127`×12 / `76,76,76`×10 / `38,38,38`×6 / `102,102,102`×2，chroma 全 0）**。active 面 114 px = 灰 32 px + 火 82 px。
- 实现（`build-machine-skins.ps1` 新增 `GreyMask`）：
```powershell
GreyMask = @{ ChromaMax = 25; LumCavity = 45; AlphaCavity = 190; AlphaFrame = 140 }
# active 那张再加 KeepColoured = $true
```
  `chroma > ChromaMax` 的像素：idle 面直接 alpha=0（砖底抠掉），active 面**保留不透明**（那是火焰不是砖）。中性灰按亮度分两档转半透明：`lum < LumCavity` → `AlphaCavity`（炉膛内部），否则 `AlphaFrame`（边框/门槛）。
- **顺序很重要**：先做蒙版再合自发光，且 `Merge-Emissive` 新增 `-Opaque` 开关（`Merge-Emissive -Base $base -Top $emi -Opaque:($f.ContainsKey('GreyMask'))`，命中的发光像素直接写 `FromArgb(255,r,g,b)`），否则火焰会被彩度规则当成砖抠掉。
- 结果：idle **82 px 半透明 / 0 不透明**（8 行炉门，`o` 暗 + `g/G` 边框）；active **28 半透明 / 86 不透明**（82 火 + 4 白热核）。`VALIDATION PASSED`（`Files 1549`）。
- 【PowerShell 坑】StrictMode 下 `$gm.KeepColoured` 对没有该键的表项抛 `The property 'KeepColoured' cannot be found on this object` → 必须写成 `$gm.ContainsKey('KeepColoured') -and [bool]$gm.KeepColoured`。
- 【教训】`edit` 的 `old_string` 若包含下一段注释的首行，替换后那行会被吃掉 —— 改完要回读确认。

Open objectives:
1. `modern_industrialization:configurable_chest` ← `gtceu:zpm_machine_casing`、`configurable_tank` ← `gtceu:mv_hermetic_casing`（m10438）：勘察完成、脚本刚写完（见下一条），**待跑**。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（`tesla_winding` ×6、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1549 / PNGs 1202 / JSONs 206`）。


---

## b161  2026-11-07 09:36  (tier 1, seq 8840-8855)

**主题**：configurable_chest / configurable_tank：勘察 + 新脚本

【用户原文（m10438）】
```
modern_industrialization:configurable_chest - gtceu:zpm_machine_casing
modern_industrialization:configurable_tank - gtceu:mv_hermetic_casing
```
## 两台机器的模型（MI generated，blockstate 都是单 `""` 变体）
```json
// configurable_chest.json
{ "casing": "steel_crate",
  "default_overlays": { "fluid_auto": "…/overlays/fluid_auto", "item_auto": "…/overlays/item_auto",
                        "output": "…/overlays/output" },
  "loader": "modern_industrialization:machine" }
// configurable_tank.json   （除 casing 外完全相同）
{ "casing": "configurable_tank", "default_overlays": { …同上三项… }, "loader": "modern_industrialization:machine" }
```
⇒ 两者的「外观」**完全来自 casing 模型**，没有自己的 overlay 槽；`models/machine_casing/<key>.json` 都是
```json
{ "parent": "minecraft:block/cube_bottom_top",
  "textures": { "bottom": "modern_industrialization:block/casings/<key>_bottom",
                "side":   "modern_industrialization:block/casings/<key>",
                "top":    "modern_industrialization:block/casings/<key>_top" } }
```
`MachineCasings.java:60` `CONFIGURABLE_TANK = create(MI.id("configurable_tank"), "Configurable Tank")`、`:69` `STEEL_CRATE = create(MI.id("steel_crate"), "Steel Crate")`。grep 全树：这两组 `casings/<key>*` 贴图**只被各自的 machine_casing 模型引用**，无其它使用者（`block/steel_crate.png` 是箱子方块自己的贴图，不同路径，不受影响）。
## 包内现状
```
textures/block/casings/steel_crate{,_top,_bottom}.png        27939 / 27927 / 27911 B   （MI 原画）
textures/block/casings/configurable_tank{,_top,_bottom}.png  28517 / 28516 / 28525 B
textures/block/casings/configurable_tank/{bottom,side,top}.png + ctm/0..4.png   ← athena 切片 + 3 张死图
blockstates/configurable_tank.json  585 B  ← 仍挂 athena:ctm 五键（MI 自己那份是纯 variants）
blockstates/configurable_chest.json         ← 包内没有（走 MI 自己的）
```
## GT 侧结构
`gtceu:zpm_machine_casing`（230 B）= `parent: gtceu:block/cube/tinted/bottom_top`，三面各一张：
```
casings/voltage/zpm/side.png     465 B  CA798E967DD2F1F45B0A87E517870094
casings/voltage/zpm/top.png      473 B  F0ECB59C344AE923CC2A54E5BB5175AF
casings/voltage/zpm/bottom.png   420 B  03DC75D5604E653A4F06FB7E1F54629A
```
`gtceu:mv_hermetic_casing`（232 B）= `parent: gtceu:block/hermetic_casing`，`bot_bottom/bot_side/bot_top` 全指向 `casings/voltage/mv/*`（三张都是 **439 B、同一个 MD5 `95C53BB69FD438930D7365AF99927AEC`**）。
**关键**：格雷没有 `casings/hermetic/` 目录 —— hermetic casing 就是「MV 电压机壳 + 一层侧面板」。`hermetic_casing.json`（1140 B）：
```json
{ "parent": "block/block",
  "textures": { "particle": "#bot_side",
                "top_side": "gtceu:block/casings/hermetic_casing/hermetic_casing_overlay" },
  "elements": [
    { "from": [0,0,0], "to": [16,16,16],
      "faces": { 六面各指向 #bot_*，全部 tintindex: 1 } },
    { "from": [0,0,0], "to": [16,16,16],
      "faces": { "north"/"south"/"west"/"east": { "texture": "#top_side", "cullface": … } } } ] }
```
`casings/hermetic_casing/hermetic_casing_overlay.png` **1759 B，MD5 `366BD4AA59022A57A628481851248203`**，16×16、**96 个不透明像素、alpha 只有 0 与 255**，形状是列 4..13 / 行 2..13 的一枚 12×12 徽章（中间一列缺口）。
## 做法（新脚本 `tools/build-configurable-casings.ps1`）
因为 MI 的 casing 模型只有三个槽、没有第二层，所以**把徽章烘进侧面贴图**而不是建两层模型：
- `configurable_chest`：`casings/steel_crate{,_top,_bottom}.png` 三张逐像素复制格雷 zpm 的 side/top/bottom。
- `configurable_tank`：side = 格雷 mv side + 逐像素叠上 12×12 徽章（`Copy-Casing -Overlay`），top/bottom = 格雷 mv top/bottom。
- `configurable_tank` 的 blockstate 重置成 MI 自己那份纯 variants（去掉 athena），并删掉 `textures/block/casings/configurable_tank/`（5 张 athena 切片 + 3 张死图）。
- 脚本支持 `-Name` / `-WhatIf`、源 MD5+尺寸全钉死、`Backup-File`/`Backup-Tree` → `%TEMP%\configurable-casings-before\pack\`、收尾逐像素复核（重算期望图并比对）、断言 blockstate 不再含 `athena`、断言死目录已消失。

Open objectives:
1. 跑 `tools/build-configurable-casings.ps1 -WhatIf`，再实跑；`tools/validate-gt-pack.ps1` 复验；把 `'build-configurable-casings.ps1'` 加进 `tools/build-gt-pack.ps1` 的 `[post]` 列表。
2. 向用户汇报（m10438）并说明：`configurable_tank` 的 athena CTM 已去掉（格雷 hermetic 机壳本来就不连通），MI 命名空间下已无 athena blockstate。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（`tesla_winding` ×6、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1549 / PNGs 1202 / JSONs 206`）。


---

## b162  2026-11-07 10:09  (tier 1, seq 8839-8861)

**主题**：configurable_chest / configurable_tank（已完成并汇报）

【用户原文（m10438）】
```
modern_industrialization:configurable_chest - gtceu:zpm_machine_casing
modern_industrialization:configurable_tank - gtceu:mv_hermetic_casing
```
【关键发现】两台机器**没有自己的 overlay 槽**，外观完全来自 `models/machine_casing/<casing>.json` 采样的三张 `casings/<casing>{,_top,_bottom}.png`（`MachineCasings.java:60` CONFIGURABLE_TANK `create(MI.id("configurable_tank"), …)`、`:69` STEEL_CRATE `create(MI.id("steel_crate"), …)`）。grep 全树确认这两组贴图只被各自的 machine_casing 引用（`block/steel_crate.png` 是箱子方块自己的，不同路径，不受影响）。
```
GT zpm_machine_casing = cube/tinted/bottom_top → casings/voltage/zpm/{side 465 B CA798E96…, top 473 B F0ECB59C…, bottom 420 B 03DC75D5…}
GT mv_hermetic_casing = parent gtceu:block/hermetic_casing，bot_* 全指 casings/voltage/mv/*（三张都是 439 B 95C53BB6…）
  第二层 hermetic_casing_overlay.png 1759 B 366BD4AA…，96 个不透明像素、alpha 仅 0/255，bbox x 4..11 / y 2..13（8 宽 12 高，横纵中心都是 7.5）
```
【做法】新建 `tools/build-configurable-casings.ps1`（`-Name`/`-WhatIf`、源 MD5+尺寸钉死、`Backup-File`/`Backup-Tree` → `%TEMP%\configurable-casings-before\pack\`、逐像素复核、断言 blockstate 不含 `athena`、断言死目录已消失）。因为 MI 的机壳模型只有三个槽、没有第二层，**把 hermetic 徽章逐像素烘进侧面贴图**（`Copy-Casing -Overlay`，source-over），而不是建两层模型。
【产物】`casings/steel_crate{,_top,_bottom}.png` 349/345/322 B（= zpm side/top/bottom 像素级一致）；`casings/configurable_tank.png` 351 B（mv side + 徽章，96 px 叠加）、`_top`/`_bottom` 各 331 B；`blockstates/configurable_tank.json` 585 B athena → **105 B 纯 variants**；删除 `textures/block/casings/configurable_tank/`（5 张 athena 切片 + 3 张死图）。
`VALIDATION PASSED`，`Files 1541 / PNGs 1194 / JSONs 206`。`'build-configurable-casings.ps1'` 已加入 `tools/build-gt-pack.ps1` 的 `[post]` 列表。
【进度】`modern_industrialization` 命名空间**已无任何 athena blockstate**；只剩 `extended_industrialization` 8 个（6 根 tesla_winding、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`）。
【小坑】日志里 `"($slot).ToLower()"` 这种写法在双引号里无效，输出成空 → 改成固定文案 `"layered on the badge"`。


---

## b163  2026-11-07 10:09  (tier 1, seq 8868-8933)

**主题**：creative_storage_unit ← gtceu:creative_energy（第一版：漏了 render_type）

【用户原文（m10462）】`modern_industrialization:creative_storage_unit - gtceu:creative_energy 完全移植`
【GT 结构（解 jar 实测）】
```
blockstates/creative_energy.json     92 B   纯 variants
models/block/machine/creative_energy.json  632 B
  loader gtceu:machine，machine gtceu:creative_energy，replaceable_textures [bottom, top, side]
  variant "" → parent gtceu:block/machine/template/sided/single
    bottom/top/side = gtceu:block/casings/voltage/max/{bottom,top,side}
    overlay         = gtceu:block/void            ← 没有任何面 overlay
    overlay_emissive= gtceu:block/overlay/machine/overlay_energy_emitter
template/sided/single.json 把**六个面**的 overlay 槽全指 #overlay（= void），把六个面的 emissive 槽全指 #overlay_emissive
  → 发射器徽标出现在全部 6 个面上，且全亮（sided.json 的 emissive element 带 neoforge_data{block_light:15, sky_light:15} + shade:false + tintindex:-101）
```
实测贴图：`casings/voltage/max/side.png` 1286 B 16×160 = **10 帧** MD5 `9E2E7A97D1B9B1C210E8F9EC81250DC5` + `.mcmeta` 587 B `49E402ACEC33DC65789781D17A97D2FA`（frametime 2、50 条时间线、一轮 684 tick ≈ 34.2 s）；`top.png` = `bottom.png` 445 B `4F3679D9BEAC90CDB4E7B3B4719EEFE2`；`overlay_energy_emitter.png` 255 B `2DC94043FC26528B35921E64068EEE53`，8×8 共 64 px，**其余 192 px 是 RGB(0,0,0) 且 alpha=0**。
【MI 侧】`creative_storage_unit` 是普通方块（`CreativeStorageUnitBlock implements TickableBlock` + BE，客户端无 BER），模型 282 B = `cube_bottom_top`（`side` = `<id>`、`top` 与 `bottom` 都 = `<id>_top`）；item 模型 70 B = parent 方块模型；blockstate 单 `""` 变体。
【做法】新建 `tools/build-creative-storage-unit.ps1`（`-WhatIf`、源 MD5+尺寸钉死、备份 `%TEMP%\creative-storage-unit-before\pack\`）：
- 三张贴图 + 侧面的 `.mcmeta` 逐字节复制（`creative_storage_unit.png` 1286 B、`…_top.png` 445 B、`…_emitter.png` 255 B、mcmeta 587 B）。
- 模型改成**两层**（`parent: minecraft:block/block`）：element0 机壳立方体（`down`/`up` → `#top`，四面 → `#side`），element1 六面 → `#emitter`，带 `neoforge_data {block_light:15, sky_light:15}` + `shade:false`。因为没有 `loader`，**物品模型继承它照样能烘焙**，手持也能看到发光徽标（与格雷物品模型就是机器模型一致）。
- 校验：四张源图尺寸/MD5、侧贴图必须 16×160、`.mcmeta` 必须存在、模型必须两层且含全亮覆盖、不得出现 `gtceu:`、item 模型不得有 `loader`。
【第一版产物】贴图 1286/445/255/587 B、模型 1643 B；`VALIDATION PASSED`（`Files 1543 / PNGs 1195 / JSONs 206`）。脚本已加进 `[post]` 列表。
【埋下的 bug（下一轮回修）】漏了 `render_type`，模型走默认 solid 层，而发射器那 192 个 alpha=0 的像素是纯黑 —— solid 层不做 alpha 测试，于是第二层整面被画成黑板，把机壳与动画全盖住。


---

## b164  2026-11-07 10:09  (tier 1, seq 8936-9000)

**主题**：creative_storage_unit 修 cutout + distillery / distillation_tower 移植

## A. creative_storage_unit 的黑面 bug（用户 m10529 原文：`有问题，目前只有特异面正常，其他面是完全纯黑，也没有动画`）
- **根因确认**：发射器贴图 192 个透明像素 `rgb=(0,0,0), a=0`；MI 这块方块**从未注册自定义渲染层**（客户端全树 grep `setRenderLayer` 零命中），所以走 solid；solid 不做 alpha 测试 → 第二层立方体整面涂黑，只剩 64 个全亮像素可见，机壳（含 10 帧动画）被压住。
- 修法：模型根加 `"render_type": "minecraft:cutout"`（cutout 按 alpha 丢弃，透明处不画），并在脚本里加断言「模型必须是 cutout」。模型 1643 → 1680 B。`VALIDATION PASSED`（`Files 1543 / PNGs 1195 / JSONs 206`）。
- 未采用：把发射器烘进贴图（会丢掉全亮，且侧面 10 帧要逐帧合 10 次）。

## B. `distillery` ← `gtceu:lv_distillery`、`distillation_tower` ← `gtceu:distillation_tower`（用户 m10561 原文：`不动底层，底层照常走MI继承`）
【GT lv_distillery 模型】`loader gtceu:machine` + 4 个 `recipe_logic_status` 变体，每变体 parent `gtceu:block/casings/voltage/lv`，textures 覆盖：
- idle：`overlay_front` + `overlay_front_emissive`、`overlay_side` + `overlay_side_emissive`、`overlay_top`（无 top_emissive）
- suspend：`overlay_front_paused(_emissive)` 同上侧面、顶面不变
- waiting/working：`overlay_front_active(_emissive)`、`overlay_side_active(_emissive)`、`overlay_top_active(_emissive)`
【GT distillation_tower 模型】parent `gtceu:block/machine/template/cube_all/sided`，`all = casings/solid/machine_casing_clean_stainless_steel`，只有 `overlay_front(_emissive)`（idle/suspend/active 三套）。
【素材实测】
```
textures/block/machines/distillery/
  overlay_front.png                 325 B 16x16 opaque 127  63111D81520C5D6846BE149E5FBC7810
  overlay_front_emissive.png        144 B 16x16 opaque   6  09379CDA96A091065DB5F6323BCD47F9
  overlay_front_active.png          403 B 16x48 opaque 381  A257F39A99E52A5046A34621CA8C005F + mcmeta 87 B 07B653A9…
  overlay_front_active_emissive.png 275 B 16x48 opaque  87  60B803990677D5A7BC8F4BFF4F6D961B + 同名 mcmeta
  overlay_side.png                  232 B 16x16 opaque  96  8609AAEDAD35AA03DA2AED605206C96E
  overlay_side_emissive.png         149 B 16x16 opaque   0  013DFED8F091D39CC79829D9F9ECE441
  overlay_side_active.png           263 B 16x16 opaque  96  71E36C0295168E5EB43DB2B7BB9D34D4
  overlay_side_active_emissive.png  185 B 16x16 opaque  28  0C699B2F8942D7E672EEE333F943FA18
  overlay_top.png                   215 B 16x16 opaque  64  4DC64EE21B9A9AA0BCE5B48109455DBF
  overlay_top_active.png            249 B 16x16 opaque  64  44DA170B74386A47579DC6AC67D3196D
  overlay_top_active_emissive.png   159 B 16x16 opaque  18  D5E5A82E1F03D73F51B434563BFEBBAD
textures/block/multiblock/distillation_tower/
  overlay_front.png                 5718 B 16x16 opaque 134  5BA676BE123E0013C65C10C01B160879
  overlay_front_emissive.png         219 B 16x16 opaque  18  74613D1AA8751C3DDF393EC619DB53F8
  overlay_front_active.png         10058 B 16x48 opaque 402  457B96DB54982121C51F2B8456E297D6 + mcmeta 87 B
  overlay_front_active_emissive.png  312 B 16x48 opaque  69  B4F324B094FACF56C2BA6829ADD2D6D9 + 同名 mcmeta
```
【MI 侧】`distillery.json` 478 B：casing `lv`，只声明 `front`/`front_active`（+ 共享 fluid_auto/item_auto/output）；`machines/distillery/` 里的 `overlay_side*` 两张 MI 贴图**没有任何模型引用**（死图）。`distillation_tower.json` 528 B：casing `clean_stainless_steel_machine_casing`，只声明 `front`/`front_active`；包内那两张是上一轮 `trim-machine-face.ps1` 裁过的 313/329 B。
【做法】在 `tools/build-machine-skins.ps1` 顶部加两个变量并新增两个表项（都只用 `Files` + 必要的 `ModelFile`，**不动 casing**）：
```powershell
$distFrontActive = '"front_active": "modern_industrialization:block/machines/distillery/overlay_front_active",'
$distFrontActiveFull = $distFrontActive + "`n" +
    '    "side": "…/machines/distillery/overlay_side",' + "`n" +
    '    "side_active": "…/overlay_side_active",' + "`n" +
    '    "top": "…/overlay_top",' + "`n" +
    '    "top_active": "…/overlay_top_active",'
```
- `'distillery'`：`GtRoot='machines/distillery'`、`OutDir='textures/block/machines/distillery'`，六个 `Files`（`front` 带 `Emissive=overlay_front_emissive.png`；`front_active` 带 `Emissive` + `Mcmeta`；`side` 不带；`side_active` 带 `Emissive`；`top` 不带；`top_active` 带 `Emissive`），`ModelFile` 用 `Replace` 在 `front_active` 后插入 `side`/`side_active`/`top`/`top_active` 四键。
- `'distillation_tower'`：`GtRoot='multiblock/distillation_tower'`、`OutDir='textures/block/machines/distillation_tower'`，两个 `Files`（都带 `Emissive`，active 带 `Mcmeta`），无 `ModelFile`。
- **同时删掉 `tools/trim-machine-face.ps1` 里的 `'distillation_tower'` 表项**（它钉着 MI 原画的 MD5 `5FBAE5D2…`/`1C11B086…`，而面板现在是格雷美术，既不该再裁、留着还会让重建直接报 MD5 不符）；脚本里留了注释说明原因。
【产物】`machines/distillery/`：`overlay_front` 255 B、`overlay_front_active` 387 B + mcmeta 87 B、`overlay_side` 186 B、`overlay_side_active` 225 B、`overlay_top` 185 B、`overlay_top_active` 199 B；`models/block/distillery.json` 现含 9 个键（casing `lv` + fluid_auto/item_auto/output + front/front_active/side/side_active/top/top_active）。`machines/distillation_tower/`：`overlay_front` 837 B、`overlay_front_active` 1055 B + mcmeta 87 B。
【实测】distillery 的 `overlay_side`/`overlay_top` 与格雷**逐像素 0 差异**；格雷这台机器的 active 动画本来就极微弱 —— 三帧之间只差 **2 个像素**（`(3,11)` 绿灯 `0,255,0`↔`0,127,0`；`(5,11)` 黄灯 `127,106,0`↔`255,216,0`），`frametime 16`（每帧 0.8 s）；塔的 active 三帧差 27–31 px，能明显看出动效。
`VALIDATION PASSED`，`Files 1548 / PNGs 1197 / JSONs 207`。没动 Java → F3+T 生效。

## C. `electric_blast_furnace`（用户 m10607，**刚勘察完，尚未落地**）
【用户原文（m10607）】`modern_industrialization:electric_blast_furnace - gtceu:electric_blast_furnace`
【MI 侧】`models/block/electric_blast_furnace.json` 524 B = casing `heatproof_machine_casing`，overlays 只有 `fluid_auto`/`front`/`front_active`/`item_auto`/`output`；贴图目录 `textures/block/machines/electric_blast_furnace/` 三张 MI 原画（`overlay_front.png` 28406 B `1A02C4A2…`、`overlay_front_active.png` 28503 B `59FCAB85…`、`…png.mcmeta` 70 B `585E2C9E…`），引用者只有 `electric_blast_furnace.json` 一份。
【待查】GT `electric_blast_furnace` 的模型（多方块，`multiblock/electric_blast_furnace/` 下的 overlay 文件与 MD5/尺寸）、它的机身机壳是否就是 `casings/solid/machine_casing_heatproof`（我们已迁过，因此 casing 可能不用改）。

Open objectives:
1. `modern_industrialization:electric_blast_furnace - gtceu:electric_blast_furnace`（m10607）—— 已勘察 MI 侧，待查 GT 侧并加表项落地。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`（当前基线 `Files 1548 / PNGs 1197 / JSONs 207`）。


---

## b165  2026-11-07 12:43  (tier 1, seq 8934-9011)

**主题**：creative_storage_unit 修 cutout + distillery / distillation_tower 移植

## A. creative_storage_unit 的黑面 bug（用户 m10529 原文：`有问题，目前只有特异面正常，其他面是完全纯黑，也没有动画`）
- **根因**：发射器贴图 192 个透明像素是 `rgb=(0,0,0), a=0`；MI 这块方块**从未注册自定义渲染层**（客户端全树 grep `setRenderLayer` 零命中）→ 走 solid；solid 不做 alpha 测试 → 第二层立方体整面涂黑，只剩 64 个全亮像素可见，机壳（含 10 帧动画）被压住。
- 修法：模型根加 `"render_type": "minecraft:cutout"`，并在 `tools/build-creative-storage-unit.ps1` 里加断言「模型必须是 cutout」。模型 1643 → 1680 B。`VALIDATION PASSED`（`Files 1543 / PNGs 1195 / JSONs 206`）。
- 未采用：把发射器烘进贴图（会丢掉全亮，且侧面 10 帧要逐帧合 10 次）。

## B. `distillery` ← `gtceu:lv_distillery`、`distillation_tower` ← `gtceu:distillation_tower`（用户 m10561：`不动底层，底层照常走MI继承`）
【GT lv_distillery】`loader gtceu:machine` + 4 变体，每变体 parent `gtceu:block/casings/voltage/lv`：idle 用 `overlay_front(_emissive)`+`overlay_side(_emissive)`+`overlay_top`；suspend 用 `overlay_front_paused(_emissive)`；waiting/working 用 `overlay_front_active(_emissive)`+`overlay_side_active(_emissive)`+`overlay_top_active(_emissive)`。
【GT distillation_tower】parent `template/cube_all/sided`，`all = casings/solid/machine_casing_clean_stainless_steel`，只有 `overlay_front(_emissive)`（三态）。
【素材】
```
textures/block/machines/distillery/
  overlay_front.png                 325 B 16x16 opq 127  63111D81520C5D6846BE149E5FBC7810
  overlay_front_emissive.png        144 B opq   6  09379CDA96A091065DB5F6323BCD47F9
  overlay_front_active.png          403 B 16x48 opq 381  A257F39A99E52A5046A34621CA8C005F + mcmeta 87 B
  overlay_front_active_emissive.png 275 B 16x48 opq  87  60B803990677D5A7BC8F4BFF4F6D961B + mcmeta 87 B
  overlay_side.png                  232 B opq  96  8609AAEDAD35AA03DA2AED605206C96E
  overlay_side_emissive.png         149 B opq   0（空）013DFED8F091D39CC79829D9F9ECE441
  overlay_side_active.png           263 B opq  96  71E36C0295168E5EB43DB2B7BB9D34D4
  overlay_side_active_emissive.png  185 B opq  28  0C699B2F8942D7E672EEE333F943FA18
  overlay_top.png                   215 B opq  64  4DC64EE21B9A9AA0BCE5B48109455DBF
  overlay_top_active.png            249 B opq  64  44DA170B74386A47579DC6AC67D3196D
  overlay_top_active_emissive.png   159 B opq  18  D5E5A82E1F03D73F51B434563BFEBBAD
textures/block/multiblock/distillation_tower/
  overlay_front.png        5718 B opq 134  5BA676BE123E0013C65C10C01B160879
  overlay_front_emissive.png 219 B opq  18  74613D1AA8751C3DDF393EC619DB53F8
  overlay_front_active.png 10058 B 16x48 opq 402  457B96DB54982121C51F2B8456E297D6 + mcmeta
  overlay_front_active_emissive.png 312 B 16x48 opq 69  B4F324B094FACF56C2BA6829ADD2D6D9 + mcmeta
```
【MI】`distillery.json` 478 B casing `lv`，只声明 front/front_active；`machines/distillery/` 的 `overlay_side*` 两张 MI 图**无任何模型引用**（死图）。`distillation_tower.json` 528 B casing `clean_stainless_steel_machine_casing`，只声明 front/front_active（包内那两张是 `trim-machine-face.ps1` 裁过的 313/329 B）。
【做法】在 `tools/build-machine-skins.ps1` 顶部定义 `$distFrontActive` / `$distFrontActiveFull`（在 front_active 后插 side/side_active/top/top_active 四键），新增 `'distillery'`（六个 Files，front/front_active/side_active/top_active 带 Emissive，front_active 带 Mcmeta，ModelFile 用 Replace 插四键）与 `'distillation_tower'`（两个 Files 都带 Emissive，active 带 Mcmeta，无 ModelFile）。**同时删掉 `tools/trim-machine-face.ps1` 里的 `'distillation_tower'` 表项**（它钉着 MI 原画 MD5，面板已换成格雷美术，留着会报 MD5 不符），脚本里留注释说明。
【产物】`machines/distillery/`：front 255 B、front_active 387 B + mcmeta 87 B、side 186 B、side_active 225 B、top 185 B、top_active 199 B；`models/block/distillery.json` 9 个键。`machines/distillation_tower/`：front 837 B、front_active 1055 B + mcmeta 87 B。
【实测】distillery 的 side/top 与格雷**逐像素 0 差异**；格雷这台 active 动画极微弱 —— 三帧只差 **2 个像素**（`(3,11)` 绿灯 `0,255,0`↔`0,127,0`；`(5,11)` 黄灯 `127,106,0`↔`255,216,0`），`frametime 16`；塔的 active 三帧差 27–31 px。
`VALIDATION PASSED`，`Files 1548 / PNGs 1197 / JSONs 207`。没动 Java → F3+T 生效。


---

## b166  2026-11-07 12:43  (tier 1, seq 9020-9160)

**主题**：五台机器：EBF / packer / 两台采石场 / unpacker / wiremill（全部完成）

## A. `electric_blast_furnace` ← `gtceu:electric_blast_furnace`（m10607）
- GT 模型 2002 B：`template/cube_all/sided`，`all = casings/solid/machine_casing_heatproof`（**这个机身我们已迁过**），只有 `overlay_front(_emissive)`。MI 的 `electric_blast_furnace.json` 524 B casing `heatproof_machine_casing`，槽位正好也是 front/front_active → **模型与机身都不用改**。
- 素材：`multiblock/electric_blast_furnace/overlay_front.png` 570 B `DC859DE68552435841C21D12095D6CD5`、`overlay_front_emissive.png` 174 B `6DD48058F42FDC98248B32D1C009EC35`（14 px）、`overlay_front_active.png` 603 B `8C72937D7DF07390168ADED43620BA76`、`overlay_front_active_emissive.png` 257 B `9FF718A73B34C78D49ACEDAECDE5D909`（38 px）。**两张都是单帧、GT 无 mcmeta**。
- 产物：`overlay_front` 395 B、`overlay_front_active` 449 B；非发光像素与 GT base **0 处差异**、发光 **14/14 与 38/38** 命中；MI 残留的 70 B `.mcmeta` 被删掉（GT 是静态，idle→active 只换图，ASCII 里炉膛三排线圈由 `@@@@@` 变 `@+++@`）。
- **验证器改动（重要）**：`tools/validate-gt-pack.ps1` 第 4f 节原先「CTMI 里有 .png.mcmeta、本包有同名 png 却没 mcmeta」直接 Fail；现在加了判定——只有**本包那张 png 高度 > 16（多帧竖条）**时才报错，允许故意替换成静态单帧：
```powershell
                $shippedHeight = 16
                try { $img = [System.Drawing.Image]::FromFile($png); $shippedHeight = $img.Height; $img.Dispose() } catch { $shippedHeight = 16 }
                if ($shippedHeight -gt 16) { $metaMissing++; Fail "animation metadata missing: $afterAssets (texture is shipped without its .mcmeta)" }
```

## B. `steel_packer` / `electric_packer` ← `gtceu:*_packer`（m10670，`不用换底壳`）
- GT 14 台打包机全用 `machines/packer/overlay_front` + `_active`（单帧、无 emissive、无 mcmeta）；MI 的两个模型是 `machines/packer/` 的唯一引用者 → 原地覆盖。
- 产物：`overlay_front` 217 B、`overlay_front_active` 221 B，与格雷**逐像素 0 差异**；各 120 不透明像素，idle↔active 差 75 px。表项 `'packer'`。

## C. `steam_quarry` ← `gtceu:mv_bedrock_ore_miner`、`electric_quarry` ← `gtceu:ev_large_miner`（m10691）
- **用户猜想正确**：`multiblock/bedrock_ore_miner/` 与 `multiblock/large_miner/` 里 **8 个文件全部 MD5 相同**；这张 5718 B「大屏幕」还被另外 5 台多方块共用（assembly_line / cracking_unit / distillation_tower / evaporation_plant / multiblock_workable，共 7 台）。
- **MI 自己两台采石场本来就是同一套图**（`machines/steam_quarry/` 与 `machines/electric_quarry/` 的 MD5 都是 `159DE090…` / `270BC05D…`），所以移植后一样属于原样。
- GT 机身 `casings/solid/machine_casing_solid_steel` = 已迁过的 `steel_machine_casing`，MI 两台 casing 都是 `steel` → 底壳不动；模型只声明 front/front_active → 不动模型。
- 产物（两个目录各 3 文件、互相逐字节相同）：`overlay_front` 837 B（18 px 烘入）、`overlay_front_active` 1055 B（16×48 = 3 帧，69 px 烘入）、mcmeta 87 B（`frametime 16`、`frames [0,1,2]`，一轮约 2.4 s）；三帧差 27/31/27 px。表项 `'steam_quarry'` / `'electric_quarry'`。

## D. `steel_unpacker` / `electric_unpacker` ← `gtceu:lv_forming_press`（m10718，`只移植正面及其动画（若有），其他面不移植`）
- GT 成型压机正面**没有动画**：front/active 都是 16×16 单帧、无 mcmeta；idle emissive **空**（0 px），active emissive 64 px。侧/顶各有板（217/200 B）**按要求未移植**；MI 的 unpacker 模型本来也只有 front/front_active。
- 产物：`overlay_front` 238 B（非发光 0 差异、发光 0/0）、`overlay_front_active` 302 B（0 差异、64/64 命中）；idle↔active 差 72 px。表项 `'unpacker'`。

## E. `steel_wiremill` / `electric_wiremill` ← `gtceu:*_wiremill`（m10736，`完全参考`）
- GT 线材轧机画 front + side + top（14 等级共用一套）；MI 模型有 front/front_active + top/top_active 但**缺 side** → 在顶部新增 `$wmFrontActive` / `$wmFrontActiveFull`，ModelFile 的 Replace 在 front_active 后插 `side`/`side_active`。
- 素材：front 248 B `B50503F4…`（emissive 空）、front_active 420 B `FE01AE71…` 16×48 = 3 帧 + mcmeta 46 B `frametime 2`（emissive 156 px）、side 194 B `34F494FB…`（无 emissive）、side_active 208 B `85A09783…`（10 px）、top 334 B `5353F0CD…`（14 px）、top_active 385 B `A199D3AD…`（18 px）。
- 产物：front 211 B、front_active 363 B + mcmeta 46 B、side 163 B、side_active 176 B、top 261 B、top_active 277 B；非发光全部 0 差异，发光 156/156、10/10、14/14、18/18 命中。三帧各差 20 px（轧辊逐帧错位）。
- 模型：`steel_wiremill.json` 809 B、`electric_wiremill.json` 806 B，overlays 九个键 `fluid_auto, front, front_active, side, side_active, item_auto, output, top, top_active`。
`VALIDATION PASSED`，最终 `Files 1552 / PNGs 1199 / JSONs 209`，唯一警告恒为 `modern_industrialization:item/gravichestplate`。

Open objectives:
1. `modern_industrialization:electrolyzer - gtceu:lv_electrolyzer` 与 `smfcore:large_electrolyzer - gtceu:large_electrolyzer`（m10768）—— **尚未开始**。注意 `smfcore:large_electrolyzer` 在 `smfcore` 命名空间，且它的内壁机壳是 `nonconducting_casing`（已迁过）；`LargeElectrolyzerBlockEntity` 用 `SimpleMember.forBlockId(SMFCore.id("nonconducting_casing"))`。MI 侧 electrolyzer 的 casing 待查。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b167  2026-11-07 13:17  (tier 1, seq 9014-9171)

**主题**：五台机器落地：EBF / packer / 采石场 / unpacker / wiremill

## A. `electric_blast_furnace` ← `gtceu:electric_blast_furnace`
- GT 模型 2002 B：`template/cube_all/sided`，`all = casings/solid/machine_casing_heatproof`（**机体已迁过**），只有 `overlay_front(_emissive)`。MI 的 `electric_blast_furnace.json` 524 B casing `heatproof_machine_casing`，槽位正好 front/front_active → **模型与机体都不用改**。
- 素材：`multiblock/electric_blast_furnace/overlay_front.png` 570 B `DC859DE6…`（opq 122）、`_emissive` 174 B `6DD48058…`（14 px）、`overlay_front_active.png` 603 B `8C72937D…`、`_active_emissive` 257 B `9FF718A7…`（38 px）。**两张单帧、GT 无 mcmeta**。
- 产物：front 395 B、active 449 B；非发光 0 差异、发光 14/14 与 38/38 命中；MI 残留的 70 B `.mcmeta` 被删（GT 是静态，idle→active 只换图；ASCII 里炉膛三排线圈 `@@@@@`→`@+++@`）。
- **验证器改动**：`tools/validate-gt-pack.ps1` 第 4f 节原「CTMI 有 .mcmeta、本包同名 png 却没 mcmeta」直接 Fail；现加判定——只有本包 png 高度 > 16（多帧竖条）才报错，允许故意替换成静态单帧：
```powershell
                $shippedHeight = 16
                try { $img = [System.Drawing.Image]::FromFile($png); $shippedHeight = $img.Height; $img.Dispose() } catch { $shippedHeight = 16 }
                if ($shippedHeight -gt 16) { $metaMissing++; Fail "animation metadata missing: $afterAssets (texture is shipped without its .mcmeta)" }
```

## B. `steel_packer` / `electric_packer` ← `gtceu:*_packer`（`不用换底壳`）
GT 14 台打包机全用 `machines/packer/overlay_front` + `_active`（单帧、无 emissive、无 mcmeta）；MI 两个模型是该目录唯一引用者 → 原地覆盖。产物 front 217 B、active 221 B，与格雷逐像素 0 差异，各 120 px，idle↔active 差 75 px。表项 `'packer'`。

## C. `steam_quarry` ← `gtceu:mv_bedrock_ore_miner`、`electric_quarry` ← `gtceu:ev_large_miner`
- `multiblock/bedrock_ore_miner/` 与 `multiblock/large_miner/` 里 **8 个文件 MD5 全同**；这张 5718 B 大屏幕共 7 台多方块共用（+ assembly_line / cracking_unit / distillation_tower / evaporation_plant / multiblock_workable）。
- MI 两台采石场本来就同图（MD5 `159DE090…` / `270BC05D…`）。GT 机体 `machine_casing_solid_steel` = 已迁的 `steel_machine_casing`，MI casing 都是 `steel` → 机体与模型不动。
- 产物（两目录各 3 文件、互相同）：front 837 B（18 px 烘入）、active 1055 B（16×48 3 帧，69 px）、mcmeta 87 B（frametime 16、frames[0,1,2]）；三帧差 27/31/27。

## D. `steel_unpacker` / `electric_unpacker` ← `gtceu:lv_forming_press`（`只移植正面及其动画（若有）`）
GT 成型压机正面无动画（单帧、无 mcmeta），idle emissive 空、active emissive 64 px；侧/顶各有板（217/200 B）**按要求未移植**，MI 的 unpacker 模型本来也只有 front/front_active。产物 front 238 B（发光 0/0）、active 302 B（64/64 命中），idle↔active 差 72 px。

## E. `steel_wiremill` / `electric_wiremill` ← `gtceu:*_wiremill`（`完全参考`）
- GT 画 front + side + top；MI 有 front/front_active + top/top_active 但**缺 side** → 新增 `$wmFrontActive`/`$wmFrontActiveFull`，`Replace` 在 front_active 后插 `side`/`side_active`。
- 素材：front 248 B `B50503F4…`（emissive 空）、front_active 420 B `FE01AE71…` 16×48 3 帧 + mcmeta 46 B（emissive 156 px）、side 194 B `34F494FB…`、side_active 208 B `85A09783…`（10 px）、top 334 B `5353F0CD…`（14 px）、top_active 385 B `A199D3AD…`（18 px）。
- 产物 front 211 B、front_active 363 B + mcmeta、side 163 B、side_active 176 B、top 261 B、top_active 277 B；非发光全 0 差异，发光 156/156、10/10、14/14、18/18。三帧各差 20 px（轧辊错位）。
- 模型 `steel_wiremill.json` 809 B / `electric_wiremill.json` 806 B，九键 `fluid_auto, front, front_active, side, side_active, item_auto, output, top, top_active`。
`VALIDATION PASSED`，`Files 1552 / PNGs 1199 / JSONs 209`，唯一警告恒为 `modern_industrialization:item/gravichestplate`。


---

## b168  2026-11-07 13:53  (tier 1, seq 9180-9215)

**主题**：两台电解机（已完成并汇报）

## `modern_industrialization:electrolyzer` ← `gtceu:lv_electrolyzer`
- GT 模型有 `overlay_front(_emissive)`、`overlay_side(_emissive)`、`overlay_back(_emissive)`；back 两张是 **75 B、0 不透明像素**的透明占位（`D353F72D0295D202FB441D3C68D58752`），MI 也没有 back 槽 → 跳过。
- MI 的 `electrolyzer.json` 已声明 front/front_active/side/side_active → **模型不动**，只换四张图：
```
overlay_front.png         195 B 16x16  1 帧  发光 0   (GT base 374 B opq 122, MD5 F05618D67EF5F6DEA65F061B96D2968F)
overlay_front_active.png  349 B 16x32  2 帧  发光 78  (GT 461 B, 39A91DD1C9C3EF42C66CBBF982533239 + mcmeta BB803E64…)
overlay_side.png          158 B 16x16  1 帧  发光 0   (GT 236 B opq 59, EFEE1F304D9360A37A4B150805370911)
overlay_side_active.png   253 B 16x32  2 帧  发光 40  (GT 328 B, D54906B4B696E9A1B389AC8E0AE13CBE + mcmeta)
```
- 复核：非发光像素与 GT base **0 处差异**，发光 78/78 与 40/40 全命中；帧差各 6 px。表项 `'electrolyzer'`。

## `smfcore:large_electrolyzer` ← `gtceu:large_electrolyzer`
- GT 模型 `template/cube_all/sided`，`all = casings/gcym/nonconducting_casing`（**已迁过**），只有 `overlay_front(_emissive)` 三态（idle / paused / active）。
- **关键**：它的正面就是那张 **5718 B「大屏幕」**（MD5 `5BA676BE123E0013C65C10C01B160879`），与蒸馏塔、两台采石场、装配线、裂化机、蒸发塔共 7 台多方块同一张图；active 是 10058 B 16×48 三帧（`457B96DB54982121C51F2B8456E297D6`），emissive 18/69 px。
- MI 的 `smfcore:large_electrolyzer` 原来有 front/front_active/side/side_active（side 两张与 MI 电解机的侧面板逐字节相同）→ **把 side/side_active 从模型里删掉**，让 `nonconducting_casing`（已是格雷连接纹理）透出来，与格雷一致。模型写成 `assets/smfcore/models/block/large_electrolyzer.json`（`casing: smfcore:nonconducting_casing` + fluid_auto/item_auto/output + front/front_active，`loader modern_industrialization:machine`）。
- 产物：`assets/smfcore/textures/block/machines/large_electrolyzer/overlay_front.png` 837 B（发光 18/18）、`overlay_front_active.png` 1055 B + mcmeta 87 B（发光 69/69）；旧 side 贴图脚本自动清掉（0 引用）。
- 脚本用法：`Ns='smfcore'` 的 `ModelFile` 用 **`Literal`**（因为 `$ModelFile.From` 固定从 `$MiGenerated` 取源模型，smfcore 的模型不在那里）。
`VALIDATION PASSED`，`Files 1558 / PNGs 1201 / JSONs 210`。没动 Java → F3+T 生效。


---

## b169  2026-11-07 13:53  (tier 1, seq 9224-9296)

**主题**：八台变压器（已完成并汇报）

【用户原文（m10807）】`接下来要处理变压器，MI一共有八个变压器（modern_industrialization:*_*_transformer），需要你自主根据名字和对应关系对照格雷进行面移植，其中对应关系为 低压-LV 中压-MV 高压-HV 超高压-EV 超导压（superconductor）-UEV，MI应该是4side+1top+1IO，格雷是6side+1IO，对齐格雷`
## MI 侧现状（`src/generated/.../models/block/`）
八个模型两种写法，casing 一律取**较高级**那一档（`lv_mv`→mv、`mv_hv`→hv、`hv_ev`→ev、`ev_superconductor`→superconductor；反向的 `mv_lv`/`hv_mv`/`ev_hv`/`superconductor_ev` 也是同名 casing）：
- 降压型（`ev_hv`/`hv_mv`/`mv_lv`/`superconductor_ev`，362/374 B）：`output = machines/transformer/overlay_side`、`side = overlays/output_energy`、`top = …/overlay_top`、**`no_overlay_on_output_side: true`**。
- 升压型（`lv_mv`/`mv_hv`/`hv_ev`/`ev_superconductor`，325/337 B）：`output = overlays/output_energy`、`side = …/overlay_side`、`top = …/overlay_top`，无该标志。
MI 的 transformer 贴图只有 `overlay_front/overlay_side/overlay_top` 三张 26 KB 手绘（`overlay_front` 无人引用）。
## GT 模板 `gtceu:block/machine/template/transformer_like_machine.json`（4775 B）
9 个 element：机身立方体 + 六面**全是能量环** —— `north` 用输入环 `#overlay_in_io`，`south` 与 **up/down/east/west** 用输出环 `#overlay_out_io`；再各自叠 emissive 层（全亮）与 tinted 小核心（`west/east/up/down` 用 `#overlay_out_tinted` tintindex 3，`north` 用 `#overlay_in_tinted` tintindex 2，`south` 用 out_tinted）。
`lv_transformer_1a.json`（1706 B）两个变体 `transform_up=false/true`：in 用 `overlay_energy_1a_in/out`（随升/降压互换），out 恒用 `overlay_energy_4a_out_emissive` + `overlay_energy_4a_tinted`。
## GT 素材（`.refer/GregTech-Modern-1.21/.../textures/block/overlay/machine/`）
```
overlay_energy_1a_in.png              214 B  MD5 47238D8B774FFAA9A4343EC2A51344A5  8x8 环 x4..11，外框灰 51,51,51/76,76,76，内圈绿 52,133,42 / 75,155,63 / 94,174,80
overlay_energy_1a_in_emissive.png     182 B  E03870B3A6FA19F8B68D2E79420C55D6  环上的绿色像素
overlay_energy_1a_tinted.png          126 B  3407D4E3F6C5F85D4B172596741514C3  4x4 白色渐变 178..255（x6..9/y6..9，压在环的空心里）
overlay_energy_4a_out.png             201 B  E01F85632BAF3B0CD74402AC41F4B2AC  8x8 环，内圈红 206,45,45 / 174,38,38 / 148,32,32
overlay_energy_4a_out_emissive.png    177 B  C97927EAC6A3015CCBD667DB021FDAC0  整圈 32 px
overlay_energy_4a_tinted.png          MD5 31FFA106E931530F98A004B835DC0C6B  4x4 棋盘（x5..10/y5..10，比环的空心更大，会盖到环上）
```
GT 电压色 `GTValues.VC`：LV `0xDCDCDC` / MV `0xFF6400` / HV `0xFFFF1E` / EV `0x808080` / UEV `0x0B5CFE`。tintindex 2 → `VC[tier]`，tintindex 1 → 喷漆色，其它（含 3）→ 不染色。
## 实现 `tools/build-transformers.ps1`（`-Name`/`-WhatIf`、源 MD5+尺寸钉死、备份 `%TEMP%\transformers-before\pack\`）
- `New-RingFace -Ring -Tint -Emissive -Colour`：先画环 → 再按 tint 乘 `Colour/255` 压核心 → 最后 emissive 直接置不透明原色。
- 五张面贴图：`overlay_out.png`（235 B，4a out 环 + 4a 棋盘核 + emissive）、`overlay_in_{mv,hv,ev,superconductor}.png`（230/231/230/231 B，1a in 环 + 1a 渐变核 × VC + 绿色 emissive）。
- 八个模型统一（454 B / 478 B，superconductor 那两份长一点）：
```json
{ "casing": "<tier>",
  "default_overlays": { "bottom": "…/transformer/overlay_out",
                        "output": "…/transformer/overlay_in_<tier>",
                        "side":   "…/transformer/overlay_out",
                        "top":    "…/transformer/overlay_out" },
  "loader": "modern_industrialization:machine",
  "no_overlay_on_output_side": true }
```
即 **IO 面 = 绿输入环、其余五面 = 红输出环**（格雷是「一 in + 五 out」），`bottom` 是新增槽（`MachineUnbakedModel.java:105` 有 `bottom` 字段，槽 16..23），这样六个面都有环；八台全部加 `no_overlay_on_output_side` 避免 IO 面红绿叠画。
- MI 三张旧 transformer 贴图（26 KB）已 0 引用，删除。
- **顺带修的真 bug**：`models/machine_casing/{mv,hv,ev,superconductor}.json` 一直是 `use_block_model` 指回 machine_hull 方块模型，而 hull 现在带 `facing` + 北面红环动画 → 所有 MV/HV/EV/UEV 机器机身北面会冒红环（LV 那档此前修过）。现四档全部改成扁平立方体：mv→`advanced_machine_hull{,_top,_bottom}`、hv→`turbo_machine_hull`、ev→`highly_advanced_machine_hull`、superconductor→`quantum_machine_hull`（`casing {lv,mv,hv,ev,superconductor}.json` 现 541/549/528/598/542 B）。
- **PowerShell 陷阱**：`$Tier`（hashtable）与循环变量 `$tier` 大小写不敏感同名，`foreach ($tier in $Tier.Keys)` 一轮后 `$Tier` 被替换成字符串 → 后续 `$Tier.Keys` 为空。改成 `$tierKey`。另 `@(($Hex -shr 16) -band 0xFF, …)` 会先算成数组 → 必须逐项赋值。
`VALIDATION PASSED`，`Files 1572 / PNGs 1203 / JSONs 222`。`tools/build-transformers.ps1` **尚未**加进 `tools/build-gt-pack.ps1` 的 `[post]` 列表。


---

## b170  2026-11-07 13:53  (tier 1, seq 9298-9307)

**主题**：新任务：五台储能单元（勘察）

【用户原文（m10884）】`接下来要处理的是储能单元（modern_industrialization:*_storage_unit）共五个，要求是以gtceu:uv_lapotronic_battery为白模按照等级进行重新上色，并且将格雷的4side动画变更为：仍然是4side，但是有动画的8格以储电单元当前储电12.5%为一格从下到上累计亮起，可以直接从循环动画拿色阶，就不要循环动画了改成这种能从外边就能看清容量的形式，4side同步`
## MI 侧结构（`.refer/Modern-Industrialization-1.21.x/src/main/java/aztech/modern_industrialization/machines/init/SingleBlockSpecialMachines.java:177-189`）
```java
    private static void registerEUStorage() {
        for (CableTier tier : CableTier.allTiers()) {
            String id = tier.name + "_storage_unit";
            String englishName = tier.shortEnglishName + " Storage Unit";
            MachineRegistrationHelper.registerMachine(englishName, id, bet -> new StorageMachineBlockEntity(bet, tier, id, 100000 * tier.eu),
                    AbstractStorageMachineBlockEntity::registerEnergyApi);

            MachineModelsToGenerate.register(id, new MachineModelProperties.Builder(tier.casing)
                    .addOverlay("side", MI.id("block/machines/electric_storage/overlay_side"))
                    .addOverlay("output", MI.id("block/overlays/output_energy"))
                    .build());
        }
    }
```
⇒ 五台 = `lv/mv/hv/ev/superconductor_storage_unit`，**都是 machine**（`StorageMachineBlockEntity`，容量 `100000 * tier.eu`），模型 = casing（lv/mv/hv/ev/superconductor，正是变压器那轮刚拍平的 5 个扁平立方体）+ 4 面 `machines/electric_storage/overlay_side` + IO 面 `overlays/output_energy`。
生成的模型文件 252 B（superconductor 264 B）：`{"casing":"<tier>","default_overlays":{"output":"…/overlays/output_energy","side":"…/machines/electric_storage/overlay_side"},"loader":"modern_industrialization:machine"}`；blockstate 103/115 B 单 `""` 变体。
包内 `textures/block/machines/electric_storage/` 现有 `overlay_front.png` 与 `overlay_side.png` 各 26746 B（MI 手绘，front 无人引用）。
## GT 白模 `gtceu:uv_lapotronic_battery`
`blockstates/uv_lapotronic_battery.json` 单变体 → `models/block/uv_lapotronic_battery.json`（254 B）= **`parent: minecraft:block/cube_bottom_top`**，`side = gtceu:block/casings/battery/uv_lapotronic/side`、`top` 与 `bottom` 都 = `…/uv_lapotronic/top`。
```
casings/battery/uv_lapotronic/side.png          711 B  MD5 01ADA4740A73ED5B9D2CC5FCAD54C0E9  16x128 = 8 帧
casings/battery/uv_lapotronic/side.png.mcmeta   66 B  781FCA73F5406144B165E41F5E4D9ECD  {"animation":{"frametime":4,"interpolate":true}}
casings/battery/uv_lapotronic/top.png           517 B  B260282F7BBA50118C834A723AD4A763  16x16
```
side 帧 0 的 ASCII（`#`亮 `+`中 `-`暗 `.`透明）：
```
###+########+###
###+#######++###
###++######++##+
##+++++++++++##+
##++-+++++--+##+
##++--------+##+
   （行 6..10 同为 ##++--------+##+）
##++-+++++--+##+
##+++++++++++#++
##++########+#++
##++#######++#++
+++++######+++++
```
⇒ 整面是机身，中间 x4..11 / y4..11 一块 8×8 的窗口，8 帧逐格点亮 —— 正好对应「8 格 = 每格 12.5%」。
同族素材：`casings/battery/{empty_tier_i,empty_tier_ii,empty_tier_iii,ev_lapotronic,iv_lapotronic,luv_lapotronic,zpm_lapotronic,uhv_ultimate}/`（各有 side/top；`uhv_ultimate/side.png` 509 B 也带 mcmeta 127 B）。

Open objectives:
1. **五台储能单元**（m10884）：白模 `gtceu:uv_lapotronic_battery` 按等级重上色；把 4 面改成「按当前储电 12.5%/格、从下到上累计点亮、静帧不循环、四面同步」，色阶可取循环动画里的帧色。**关键难点**：这是状态相关显示，MI 的 machine 模型系统只支持每面一张 sprite，必须落 Java —— 方案是给 `MachineBlockEntity` 的 `getModelData()` 加我们的 ModelProperty（储能单元 BE 是 `StorageMachineBlockEntity`，可算出 `level = ceil(charge/capacity * 8)`），再写一个自定义模型 loader 按 level 从 8 帧竖条里取那一帧；casing 与 IO 面需要一并由该 loader 绘制（或复用 casing 扁平模型 + 只替换 4 面）。
2. `tools/build-transformers.ps1` 还没挂进 `tools/build-gt-pack.ps1` 的 `[post]` 列表，需要补。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1572 / PNGs 1203 / JSONs 222`）。


---

## b171  2026-11-07 14:14  (tier 1, seq 9308-9319)

**主题**：变压器收尾 + 储能单位任务勘察

【已完成】把 `'build-transformers.ps1'` 补进 `tools/build-gt-pack.ps1` 的 `[post]` 列表（该列表现也含 `build-storage-units.ps1`）。
## MI 储能单位结构（`.refer/Modern-Industrialization-1.21.x/src/main/java/aztech/modern_industrialization/machines/init/SingleBlockSpecialMachines.java:177-189`）
```java
    private static void registerEUStorage() {
        for (CableTier tier : CableTier.allTiers()) {
            String id = tier.name + "_storage_unit";
            MachineRegistrationHelper.registerMachine(tier.shortEnglishName + " Storage Unit", id,
                    bet -> new StorageMachineBlockEntity(bet, tier, id, 100000 * tier.eu),
                    AbstractStorageMachineBlockEntity::registerEnergyApi);
            MachineModelsToGenerate.register(id, new MachineModelProperties.Builder(tier.casing)
                    .addOverlay("side", MI.id("block/machines/electric_storage/overlay_side"))
                    .addOverlay("output", MI.id("block/overlays/output_energy")).build());
        }
    }
```
⇒ 五台 `lv/mv/hv/ev/superconductor_storage_unit`，BE 是 `StorageMachineBlockEntity`，容量 `100000 * tier.eu`；模型 = casing + 4 面 `overlay_side` + IO 面 `overlays/output_energy`。包内 MI 原贴图 `textures/block/machines/electric_storage/{overlay_front,overlay_side}.png` 各 26746 B。
## 决定方案的源码事实
- `AbstractStorageMachineBlockEntity.java:53` `extends MachineBlockEntity implements Tickable, EnergyComponentHolder`；`:71` `super(bep, new MachineGuiParameters.Builder(name, false).build(), OrientationComponent.Params.noFacing(false, false))`；`:77` `this.energy = new EnergyComponent(this, euCapacity)`；`:83` `registerComponents(energy, redstoneControl)`；`:105-110` `getMachineModelData()` 只写 orientation（无 active）；`:130-132` `public EnergyComponent getEnergyComponent()`。
- `EnergyComponent.java:39` `public class EnergyComponent implements MachineComponent.ServerOnly, EnergyAccess` ⇒ **能量余额不同步到客户端**（GUI 有自己的包）→ 必须自己把等级塞进 BE 更新包（沿用 `MachineActiveFlag` 那条路：`getUpdateTag` 写、`load` 读、`sync(true)` 触发）。
## GT 白模实测
`casings/battery/uv_lapotronic/side.png` 16×128 = **8 帧**（`{"animation":{"frametime":4,"interpolate":true}}`），中间 x4..11 / y4..11 一块 8×8 窗口；每帧是「两行亮点」向上走的装饰循环，不是充能条。`top.png` 16×16，bottom 也用 top。


---

## b172  2026-11-07 15:34  (tier 1, seq 9323-9446)

**主题**：五台储电单元：Java 电量条（已实现，配色被用户否）

【用户原文（m10884）】`接下来要处理的是储能单元（modern_industrialization:*_storage_unit）共五个，要求是以gtceu:uv_lapotronic_battery为白模按照等级进行重新上色，并且将格雷的4side动画变更为：仍然是4side，但是有动画的8格以储电单元当前储电12.5%为一格从下到上累计亮起，可以直接从循环动画拿色阶，就不要循环动画了改成这种能从外边就能看清容量的形式，4side同步`
## MI 侧事实
`SingleBlockSpecialMachines.java:177-189` `registerEUStorage()`：五台 `lv/mv/hv/ev/superconductor_storage_unit`，`new StorageMachineBlockEntity(bet, tier, id, 100000 * tier.eu)`，模型 = casing + `side`=`machines/electric_storage/overlay_side` + `output`=`overlays/output_energy`。
`StorageMachineBlockEntity extends AbstractStorageMachineBlockEntity`；`EnergyComponent.java:39` `implements MachineComponent.ServerOnly` ⇒ **储量不同步到客户端**，必须自己走 BE 更新包。`AbstractStorageMachineBlockEntity` 有 `getEnergyComponent()`（`:130-132`）、`registerComponents(energy, redstoneControl)`（`:83`）、`OrientationComponent.Params.noFacing(false,false)`（`:71`）。
## 新增 Java（全部编译通过，`BUILD SUCCESSFUL in 56s`，jar 内 6 个新类）
- `src/main/java/com/smf/core/machines/EnergyLevelFlag.java`：`int smfcore$getEnergyLevel(); void smfcore$setEnergyLevel(int level);`
- `src/main/java/com/smf/core/mixin/StorageUnitLevelMixin.java`：`@Mixin(AbstractStorageMachineBlockEntity.class)` + `@Unique private int smfcore$level`；`@Inject(method="tick", at=@At("TAIL"))` 里服端算 `int target = capacity <= 0L ? 0 : (int) Math.min(8L, (long) Math.ceil(energy.getEu() * 8.0 / capacity));`，变化才 `self.sync(true)`。
- `src/main/java/com/smf/core/client/model/gauge/EnergyCubeBakedModel.java`：`public static final ModelProperty<Integer> LEVEL`；`BakedQuad[][] quads`（[帧][面]）；`getQuads` 取 `Mth.clamp(published, 0, quads.length-1)`。
- `.../EnergyCubeGeometry.java`：`fromJson` 读 `side`/`top`/`bottom`/`particle`；`bake` 用 `side.contents().height()/width()` 得帧数（9）；`buildQuad(f, sprite, frame, frames)` 用内置 `CUBE` 表 + `posAt` 双线性取点，UV 用 `sprite.getU(s)` / `sprite.getV(v0 + t*(v1-v0))`。
- `.../EnergyCubeModelLoader.java`：`smfcore:energy_cube`（`ResourceLocation.fromNamespaceAndPath("smfcore","energy_cube")`）。
- `src/main/java/com/smf/core/mixin/MachineEnergyLevelModelDataMixin.java`（**client 段**）：`@Inject(method = "getModelData()Lnet/neoforged/neoforge/client/model/data/ModelData;", at=@At("RETURN"), cancellable=true)` → `cir.setReturnValue(cir.getReturnValue().derive().with(EnergyCubeBakedModel.LEVEL, flag.smfcore$getEnergyLevel()).build());`
- `MachineBlockEntityActiveFlagMixin.java` 扩展：`getUpdateTag` 里 `putInt("smfcore_energy_level", …)`，`load` 里 `getInt` 回填。
- `src/main/resources/smfcore.mixins.json`：`mixins` 加 `"StorageUnitLevelMixin"`，`client` 加 `"MachineEnergyLevelModelDataMixin"`。
- `src/main/kotlin/com/smf/core/SMFCore.kt:77-78` 注册 `EnergyCubeModelLoader.register(modEventBus)`。
## 新建 `tools/build-storage-units.ps1`（`-Name`/`-WhatIf`、源 MD5 钉死、备份 `%TEMP%\storage-units-before\pack\`）
表 5 项（lv/mv/hv/ev/superconductor → `0xDCDCDC/0xFF6400/0xFFFF1E/0x808080/0x0B5CFE` = `GTValues.VC`）；源 `.refer/GregTech-Modern-1.21/.../textures/block/casings/battery/uv_lapotronic/{side.png MD5 01ADA4740A73ED5B9D2CC5FCAD54C0E9, top.png MD5 B260282F7BBA50118C834A723AD4A763}`；窗口 `$WinX0=4 $WinX1=11 $WinY0=4 $WinY1=11`、`$CellCount=8`。
做法：逐像素跨帧取**最暗/最亮**合成 `$dim`/`$lit`；9 帧竖条 16×144，帧 L 点亮底部 L 格（`$cell = $WinY1 - $y`）；窗口内用 40%/100% 两级 scale，窗口外用 40%–100% 明暗拉伸；模型写 `{"parent":"minecraft:block/block","loader":"smfcore:energy_cube","textures":{side/top/bottom/particle}}`。
产物：`<tier>_side.png` 16×144（1107–1160 B）、`<tier>_top.png` 16×16（353–382 B）、`models/block/<id>.json`（416–464 B）。校验：帧 n 恰好 n 格亮、亮格从下往上、亮暗差、亮格均匀。
【修过的自测 bug】第一版校验用绝对亮度阈值 40 判「亮的」→ 报 `frame 0 cell 0 should be dark but is lit (lum 95)`；改成相对判断（`minLit > maxDark + 10`、亮格 spread ≤ 20）。
`VALIDATION PASSED`，`Files 1587 / PNGs 1213 / JSONs 227`。`tools/build-gt-pack.ps1:252-257` 的 `[post]` 列表已补 `'build-transformers.ps1'` 与 `'build-storage-units.ps1'`。


---

## b173  2026-11-07 15:35  (tier 1, seq 9450-9486)

**主题**：储电单元汇报 + 用户四项纠正（当前任务规格）

【我汇报的内容（后被否）】电量条机制（`ceil(EU×8/容量)`、跨 12.5% 才 sync、`smfcore:energy_cube` loader）、五台产物 16×144 九帧、验证通过。
【用户原文（m11051，四项纠正，必须逐条满足）】
```
1、颜色完全错了，你都是从哪赋值的颜色：modern_industrialization:lv_storage_unit对应modern_industrialization:basic_machine_hull色阶；modern_industrialization:mv_storage_unit对应modern_industrialization:advanced_machine_hull色阶；modern_industrialization:hv_storage_unit对应modern_industrialization:turbo_machine_hull；modern_industrialization:ev_storage_unit对应modern_industrialization:highly_advanced_machine_hull；modern_industrialization:superconductor_storage_unit对应modern_industrialization:quantum_machine_hull，其实也就是那几个基础机壳的主题配色
2、gtceu:uv_lapotronic_battery的纹理特点是top/bottom四角各3*3部分是较主题色更鲜艳一些的颜色，4side的两侧也是，目前不仅配色是错的，也没看出边比中间鲜艳多少
3、此外，显示电量的部分也有纵向色阶，并且应当恒为红色，无电状态下的第一帧色应当参考gtceu:uhv_ultimate_battery侧面中间动画的第一帧，并且显示电量的8格也应当有两种不同色阶交替亮起，这里的色阶要以纵向色阶为基准（也就是说也不能是一条直线同种颜色）交替按两种亮度提亮
4、整体5个储电单元的纹理均需要完全重绘
```
## 已测得的关键素材（下一步直接据此重绘）
### `casings/battery/uv_lapotronic_battery/side.png`（16×128 = 8 帧，`frametime 4, interpolate`）帧 0
```
y00 9DDB92 9DDB92 8DCE86 | 425B42 | 99B299 A6BFA6 BED7BE BED7BE A6BFA6 A6BFA6 99B299 89A289 | 425B42 | 9DDB92 9DDB92 8DCE86
y03 9DDB92 8DCE86 68AD66 | 304930 | 425B42 536C53 667F66 667F66 536C53 536C53 425B42 425B42 | 304930 | 9DDB92 7BBF76 68AD66
y04 9DDB92 8DCE86 68AD66 | 304930 | 1E5A00 2B8200 39AC00 39AC00 2B8200 2B8200 1E5A00 1E5A00 | 304930 | 9DDB92 7BBF76 68AD66
y05 9DDB92 8DCE86 68AD66 | 304930 | 002700 003A00 004C00 004C00 003A00 003A00 002700 002700 | 304930 | 8DCE86 7BBF76 68AD66
y11 8DCE86 7BBF76 549D54 | 304930 | 1E5A00 2B8200 39AC00 39AC00 2B8200 2B8200 1E5A00 1E5A00 | 304930 | 8DCE86 7BBF76 549D54
y13 8DCE86 7BBF76 549D54 | 304930 | 99B299 A6BFA6 BED7BE BED7BE A6BFA6 A6BFA6 99B299 89A289 | 304930 | 8DCE86 68AD66 549D54
y15 68AD66 549D54 549D54 | 304930 | 789178 89A289 99B299 99B299 89A289 89A289 89A289 789178 | 304930 | 68AD66 549D54 549D54
```
⇒ **左右各 3 列（x0..2 / x13..15）是鲜艳绿**、并自身带垂直渐变；x3 与 x12 是暗分隔 `304930/425B42`；中间 x4..11 是窗口（y4..11 的暗绿 `002700/003A00/004C00` 阶梯，y4 与 y11 用亮绿 `1E5A00/2B8200/39AC00`，y13..15 与 y0..2 是浅灰绿「端盖」）。
### `uv_lapotronic/top.png`（16×16）
四角各 **3×3** 是鲜艳区（左上 `8DCE86/9DDB92/BCF4AD/…`、右上 `68AD66/8DCE86`、左下 `68AD66/8DCE86/BCF4AD`、右下 `8DCE86/68AD66`），x3/x12 与 y3/y12 是暗分隔 `425B42/304930`，内部是 `789178/89A289/A6BFA6/BED7BE/667F66` 的灰绿花纹。
### `casings/battery/uhv_ultimate_battery/side.png`（16×32 = 2 帧）
mcmeta：`{"animation":{"frametime":5,"interpolate":true,"frames":[{"index":0,"time":40},0,1]}}`
- **帧 0 窗口（x4..11 / y4..11）全是暗红**：`410000 540800 661A0B 661A0B 540800 540800 410000 410000`（逐行相同）—— 这就是「无电状态第一帧色」的依据。
- 帧 1 窗口变亮绿：`4D9C00 60C200 6CD600 6CD600 60C200 60C200 4D9C00 4D9C00`（y3/y12 是 `31420F/425320/556633`）。
- 它的红色族（用于亮态红阶）：`D54C4A`（最亮）/ `C94940` / `BB3D30` / `A93522` / `9B2811` / `8C1E08`；暗分隔 `2B2B2B` / `191919`。
### 五块 MI 机壳（包内，即已迁的格雷电压机壳）**调色板，每档恰好 9 个色调**
```
basic_machine_hull             9 色  (49,46,41)x7   (59,56,51)x4  (61,57,52)x29 (74,70,65)x24 (86,82,77)x8
                                    (99,95,89)x49 (109,105,99)x73 (121,117,111)x35 (133,128,123)x27
advanced_machine_hull          9 色  (68,98,101)x13 (82,110,115)x27 (99,130,139)x29 (114,148,162)x18
                                    (131,169,186)x37 (143,183,204)x78 (165,198,214)x40 (190,215,227)x12 (211,228,237)x2
turbo_machine_hull             9 色  (115,115,131)x13 (128,128,144)x27 (147,147,163)x37 (165,165,181)x30
                                    (185,185,201)x37 (199,199,215)x66 (215,215,231)x32 (234,234,250)x12 (249,249,255)x2
highly_advanced_machine_hull   9 色  (89,82,92)x14 (107,95,112)x29 (125,108,131)x29 (143,120,151)x36
                                    (161,133,171)x43 (179,146,190)x52 (194,156,206)x26 (209,171,217)x22 (220,184,227)x5
quantum_machine_hull           9 色（16x80 = 5 帧动画）(26,79,44)x65 (33,94,61)x135 (39,110,79)x240 (46,126,97)x180
                                    (51,141,113)x195 (57,157,131)x270 (63,171,147)x135 (69,188,165)x50 (75,202,181)x10
```
（`quantum_machine_hull` 是 5 帧动画、每帧 16×16；储电单元取**第一帧**的调色板即可。）

Open objectives:
1. **按 m11051 四条重绘五台储电单元全部纹理**：
   ① 机身配色改用各档 MI 机壳调色板（lv→basic、mv→advanced、hv→turbo、ev→highly_advanced、superconductor→quantum 第一帧），把格雷电池贴图当**亮度/结构模板**映射到这 9 色阶上；
   ② 保留并强化格雷的结构特征 —— top/bottom 四角 3×3、side 左右各 3 列必须是**该档色阶的最鲜艳端**（与中间明显不同，不能糊成一片）；
   ③ 电量窗口恒为**红色**、带**纵向色阶**；无电（帧 0）用 `uhv_ultimate_battery` 帧 0 的暗红（`410000/540800/661A0B`）按行做纵向渐变；亮起时用红色族从 `8C1E08`→`D54C4A` 的纵向色阶，且 8 格**交替两种亮度**（相邻格一档亮一档稍暗，不能是一条同色直线）；
   ④ 5 台全部重画（不是只改颜色参数），`16×144` 九帧竖条 + `16×16` 顶面照旧走 `smfcore:energy_cube`。
2. 重画后跑 `tools/build-storage-units.ps1`、`tools/validate-gt-pack.ps1`，并更新该脚本里的校验（纵向色阶、交替亮度、边角鲜艳度都要能自动验证）。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1587 / PNGs 1213 / JSONs 227`）。


---

## b174  2026-11-07 15:36  (tier 2, seq 4835-6289)

**主题**：(≈700K→5K). [gt_ctm 落地、机壳批次、储罐/桶/锤]

- **总目标（全程不变）**：`run/resourcepacks/GregTech-Refreshed-SMF/` 用格雷纹理覆盖 MI 四命名空间（`modern_industrialization` / `extended_industrialization` / `industrialization_overdrive` / `smfcore`）；工作模式：用户一次点一件，只动被点名的。
- **硬约束**：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；PowerShell 报 `[exit code: 1]` 多为 gradle 写 stderr 的假象。收尾恒跑 `tools/validate-gt-pack.ps1`（唯一警告恒为 `modern_industrialization:item/gravichestplate`）。
- **`smfcore:gt_ctm`**（GtCtmModelLoader/GtCtmGeometry/GtCtmBakedModel）：`textures.all`+`ctm`+`particle`（+可选 `top`/`top_ctm`/`bottom`/`bottom_ctm`/`active`/`active_ctm`），`行 = 竖直象限 + 2h`、`列 = 水平象限 + 2v`；**模型绝不能引用 `gtceu:` 贴图**（格雷 CTMBakedModel 会吞掉 `MachineModelClientData` → 正面 overlay 跑到背面）；必须 `parent: minecraft:block/block`。
- **带 `loader` 的模型 `getElements()` 返回空列表** → 物品模型必须另写纯 `cube_all`/`cube_column`，否则手上不可见或回落模组原图。
- **工具链**（都在 `tools/`）：`build-gt-ctm-casing.ps1`（11 项表，含 `CtmDir`/`GtCap`/`MirrorMod`/`Src='modern'`）、`build-plain-casing.ps1`（5 项，无 CTM）、`build-vent-pipe-casing.ps1`（6 个管道口 CTM，`WhiteModel` = vent/robust）、`build-tanks.ps1`、`build-barrels.ps1`、`build-hammers.ps1`、`build-io-hatches.ps1`、`build-machine-skins.ps1`、`build-gt-ctm-coil.ps1`、`tint-casings.ps1`、`trim-machine-face.ps1`、`build-freezer-overlays.ps1`、`build-transformers.ps1`、`build-storage-units.ps1`、`build-configurable-casings.ps1`、`build-machine-hulls.ps1`、`build-plasma-casing.ps1`、`build-creative-storage-unit.ps1`、`build-electrolytic-cell.ps1`；`tools/build-gt-pack.ps1:252` 的 `[post]` 列表必须同步（`-Clean` 会用 CTMI 重铺）。
- **已完成的一批**：frostproof / blastproof（含逐面 cap）/ tempered_glass / nonconducting / high_temperature_smelting / bronze_plated_bricks / clean_stainless / steel / solid_titanium / nuclear / plasma_handling_iridium / 三块电压机壳 / configurable_chest+tank 等全部机壳；八个储罐（GT creative_tank 几何 + 材料色 40%–100% 亮度拉伸 + 正面 10 帧 + `TankFacingMixin`）、八个桶（`gtceu:bronze_drum` 白模 + `cube_bottom_top`，creative 在 4 侧 58 格八边形窗内叠 10 帧动画）、四把锤子（128×128 干净 8× 放大 → 无损降回 16×16）。
- **教训**：储罐 emissive element 带 `neoforge_data{block_light:15,sky_light:15}` 会让破坏后两行 RGB 留在空中且 F3+A 不清除 → 去掉该覆盖即解；`sort` 必须用带属性的对象（PS 5.1 `Sort-Object { $t[$_].Lum }` 静默不排序）；`Backup-File` 必须带来源根（`...-before\mod\` vs `\pack\`），曾因同名相对路径互相吞掉**用户手绘的两块 CTM tile**。


---

## b175  2026-11-07 15:36  (tier 2, seq 6679-7510)

**主题**：(≈200K→3K). [格雷机器/多方块特化面体系、仓室 active、machine_hull]

- **格雷特化面体系**：每台机器类型一套 `textures/block/machines/<machine>/`（62 目录 478 张），同一机器的所有电压等级共用；多方块在 `textures/block/multiblock/<machine>/`（34 目录，23 种 MD5，**7 台共用一张 5718 B 大屏幕**：assembly_line / bedrock_ore_miner / cracking_unit / distillation_tower / evaporation_plant / large_miner / multiblock_workable）。MI 结构相同但两态、无独立 emissive、贴图整面画满。
- **仓室（hatch）不会显示 active 的真因**：`HatchBlockEntity.getMachineModelData()` 只 `new MachineModelClientData(casing)`，**从不 `.active(...)`**；而 `MachineBakedModel.getModelData/getQuads` 会把 `ModelData` 原样转给机壳模型 ⇒ 只要 gt_ctm 认 `isActive` + 仓室上报即可。已实现：`GtCtmGeometry` 读 `active`/`active_ctm`、`GtCtmBakedModel` 双套 quad + `ACTIVE` ModelProperty（`data.derive()` 保留 MI 的 KEY）、`HatchActiveFlagMixin`、`MachineBlockEntityActiveFlagMixin`（`smfcore_active` 走 `getUpdateTag`/`load`）、驱动按 `shape.hatchFlags` 打标记 + `machine.sync(true)`。
- **五块 machine_hull**：MI 无方向性 → `FacingCasingBlock`（`HORIZONTAL_FACING`，放置取 `getOpposite()`）+ `MIBlockCoilMixin` 加 `id.endsWith("_machine_hull")` 分支；GT 红圈是**特异化面**（`overlay_energy_1a_out` 8×8 环 + `_tinted` 4×4 核）→ 烘进正面纹理，`20 帧 × frametime 2` 环形扫描（20 格环 → 每帧恰好前进一格），`render_type` 与 `cutout` 无关但 `neoforge_data` 全亮保留。旧存档已放置的 hull 会读成 north。
- **教训**：`MIBlockCoilMixin` 曾为"看一眼"先调 `original.apply(properties)` → 造出未注册 Block → `java.lang.IllegalStateException: Some intrusive holders were not registered` 直接拒绝启动；`models/machine_casing/{mv,hv,ev,superconductor}.json` 曾是 `use_block_model` 指回 hull → 所有机器机身冒红环，已改成扁平立方体。


---

## b176  2026-11-07 15:36  (tier 2, seq 7511-8181)

**主题**：(≈260K→3K). [assembler、锅炉、IO 特化面（规格 + 落地）]

- **assembler**（`modern_industrialization:assembler ← gtceu:lv_assembler`，「完全照搬包括所有面」）：GT 是六面 LV 机壳 + 只有正面/顶面 overlay，背面侧面底面是 `gtceu:block/void`；MI 的 `MachineBakedModel.getSprite` 只设 front/top 时其余面为 null（等价 void）→ 直接覆盖 4 个槽，逐像素 0 差异；顺手把 `models/machine_casing/lv.json` 改扁平立方体去掉 hull 红环。
- **两台锅炉**：GT `lp/hp_steam_solid_boiler` 只有正面 overlay，机身 bricked_bronze/steel；GT 的 `overlay_front_active` **三帧完全相同**（mcmeta 是死的），真炉火在 firebox 方块上；用户选「B+C」→ 自写 12 帧橙火（`New-FireStrip`：每列独立火焰高度 + `Get-Flare` 向白热推），`advanced_large_steam_boiler` 用蓝火（另存 `_blue` 贴图 + 只覆盖它的模型）。
- **IO 特化面规格（用户 m09642，逐条已落地）**：IO 面 = 格雷 `overlay_pipe`（10×10 管口）+ 红/绿边框（6 帧 16×96），四箭头走 `item_auto`/`fluid_auto` 槽（`dual_hatch_output` 一个源切左右/上下，逐像素复制保住渐变）；4 侧面 = 管口内区 6×6；能量输入仓四面同图（环+核心+内发光），能量输出仓另留 4×4 核；能量核心按 `GTValues.VC` 烘焙（lv DCDCDC / mv FF6400 / hv FFFF1E / ev 808080 / superconductor 0B5CFE）。
- **关键 bug**：仓室 `OrientationComponent.Params.noFacing(...)` ⇒ `hasFacing=false`，`frontDirection` 恒 null → 写在 `front` 槽的 IO 面只出现在北面。**IO 面必须放 `output` 槽**（`sprites[24]`），30 个仓室模型全部据此重写；副作用是 MI 的小箭头被取代，正好清掉待办。
- **机器侧 57 个模型共用** `overlays/{output,item_auto,fluid_auto}` → 直接覆盖这三张共享贴图（`output` 变 16×96 六帧管口+红框，另两张 = 双箭头的一半），不改模型。`overlays/output_energy` 那 10 台未动。


---

## b177  2026-11-07 15:36  (tier 2, seq 8188-8861)

**主题**：(≈240K→3K). [大锅炉火焰、压缩机/切割机/炉子、搅拌机、水泵、离心机/反应器/焦炉、configurable]

- **`tools/build-machine-skins.ps1` 能力集**（现约 730 行，表驱动 `-Name`/`-WhatIf`、源 MD5+尺寸钉死）：`Files`（`Out` 槽 + `Src`/`GtSrc` + `Md5` + 可选 `Emissive`/`Mcmeta`/`Frame0`/`Crop`/`Flicker`/`Fire`/`GreyMask`）、`Copies`（逐字节）、`ModelFile`（`From`+`Replace` 列表 / `Literal`，支持数组）。emissive 合并支持「同高」「单帧 emissive 铺到动画基底」「静态基底 + 多帧 emissive（先把基底按帧数重复展开）」。
- **`GreyMask`**（焦炉）：`@{ ChromaMax=25; LumCavity=45; AlphaCavity=190; AlphaFrame=140 }` + active 那张 `KeepColoured=$true`；砖底抠透明、灰按亮度分两档半透明；**顺序必须是先蒙版再合自发光**，且 `Merge-Emissive -Opaque` 让火焰不被彩度规则抠掉。
- **批次**：压缩机三台（新目录 `compressor_gt/`）、切割机三台（插 `side`/`side_active`）、炉子三台（casing 改 `bricked_bronze`/`bricked_steel`，electric 走 `electric_furnace/`）、`fire_clay_bricks`（GT 图在 `machine_primitive_bricks.png`，连带蒸汽高炉）、搅拌机三台、水泵三台（`$pumpModel*` Literal，bronze/steel 用 `primitive_pump` 4 帧做 `side_active` + `overlay_pipe` 裁 6×6 做 top；electric 用 `overlay_adv_pump`/`overlay_screen`，顶面 `top`+`top_active` 补上 emissive 4 帧）、离心机、化学反应器、焦炉、`configurable_chest`/`configurable_tank`（外观全在 `models/machine_casing/<key>.json`，把 hermetic 徽章烘进侧面）。
- **验证器放宽**：`tools/validate-gt-pack.ps1` 第 4f 节原「CTMI 有 .mcmeta、本包同名 png 没 mcmeta」直接 Fail → 现在只在**本包 png 高度 > 16** 时才报，允许故意替换成静态单帧。


---

## b178  2026-11-07 15:36  (tier 2, seq 8868-9486)

**主题**：(≈190K→3K). [creative_storage_unit、蒸馏、五台机器、电解机、变压器、储电单元]

- **`creative_storage_unit`**：GT `creative_energy` 六面都挂 emissive 徽标（`template/sided/single`），MI 无自定义渲染层 → 模型必须写 `"render_type": "minecraft:cutout"`，否则发射器那 192 个 `rgb=(0,0,0),a=0` 的像素在 solid 层被画成黑板、整面发黑。
- **`distillery` / `distillation_tower`**：`ModelFile` 用 `Replace` 插 `side`/`side_active`/`top`/`top_active`；同时**删掉 `tools/trim-machine-face.ps1` 里 `'distillation_tower'` 表项**（它钉着 MI 原画 MD5，面板已换成格雷美术）。
- **`electric_blast_furnace` / packer / 两台采石场 / unpacker / wiremill / 两台电解机**：都是原地覆盖或小改槽位；采石场确认 `bedrock_ore_miner` 与 `large_miner` 八张图 MD5 全同；wiremill 在 `front_active` 后插 `side`/`side_active`。`smfcore:large_electrolyzer` 用 `Namespace=smfcore` + `Literal` 模型，并**删掉 side/side_active** 让 `nonconducting_casing` 透出。
- **八台变压器**：格雷是「一 in + 五 out」六面环（`transformer_like_machine` 模板），MI 只有 4side+top+IO ⇒ 新增 `bottom` 槽、`no_overlay_on_output_side: true`，IO 面绿输入环（1a in + `VC[tier]` 核心）、其余五面红输出环（4a out）；casing 取较高级那档。顺带把 `models/machine_casing/{mv,hv,ev,superconductor}.json` 改成扁平立方体。
- **五台储电单元**：Java 已实现并编译通过 —— `EnergyLevelFlag`、`StorageUnitLevelMixin`（`ceil(EU×8/容量)`，变化才 `sync(true)`）、`EnergyCubeBakedModel`（`ModelProperty<Integer> LEVEL`）、`EnergyCubeGeometry`（按 `side` 高度得 9 帧、`buildQuad` 取 `sprite.getV`）、`EnergyCubeModelLoader`（`smfcore:energy_cube`）、`MachineEnergyLevelModelDataMixin`（client 段 `getModelData()` 里 `derive().with(LEVEL, …)`）、`MachineBlockEntityActiveFlagMixin` 扩展 `smfcore_energy_level`。`EnergyComponent implements MachineComponent.ServerOnly` ⇒ 电量不同步，必须走 BE 更新包。

Open objectives:
- **按用户 m11051 四条重绘五台储电单元全部纹理**（当前任务）：① 机身配色改用各档 MI 机壳调色板（lv→`basic_machine_hull`、mv→`advanced_machine_hull`、hv→`turbo_machine_hull`、ev→`highly_advanced_machine_hull`、superconductor→`quantum_machine_hull` 第一帧），把格雷电池贴图当亮度模板映射到 9 色阶；② top/bottom 四角 3×3、side 左右各 3 列必须是该档色阶最鲜艳端（与中间明显不同）；③ 电量窗口恒红、带纵向色阶，无电帧用 `uhv_ultimate_battery` 帧 0 的暗红 `410000/540800/661A0B`，亮起用红色族 `8C1E08`→`D54C4A` 且 8 格**交替两种亮度**；④ 5 台全部重画。产物仍为 `16×144` 九帧 + `16×16` 顶面，走 `smfcore:energy_cube`；重画后跑 `tools/build-storage-units.ps1` + `tools/validate-gt-pack.ps1`，并把「纵向色阶/交替亮度/边角鲜艳度」写进脚本校验。
- 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。


---

## b179  2026-11-07 16:06  (tier 1, seq 9487-9506)

**主题**：MI 物品模型链路确认（储电单元）

- MI generated `models/item/lv_storage_unit.json` = `{"parent": "modern_industrialization:block/lv_storage_unit"}`，`superconductor_storage_unit` 同理 ⇒ 物品模型**继承方块模型**，而我们的方块模型带 `loader: smfcore:energy_cube`（`getElements()` 返回空表）→ 拿在手上完全看不见。必须另写纯 `cube_bottom_top` 的物品模型 + 一张 `16×16` 静态面（脚本新增 `<tier>_item.png`，取九帧里的第 4 帧 = 半电外观）。
- 包内 `assets/modern_industrialization/models/item/` 当时共 23 个文件，五台储电单元都不在里面。


---

## b180  2026-11-07 16:06  (tier 1, seq 9513-9598)

**主题**：储电单元按 m11051 四条重绘（第一轮 + 换白模）

## 重写 `tools/build-storage-units.ps1`（先 read 全 283 行，再整份 write）
- 表：`lv/mv/hv/ev/superconductor_storage_unit` → `basic/advanced/turbo/highly_advanced/quantum_machine_hull`。
- `Get-HullPalette`：只读机壳第 0 帧、统计 `R,G,B` 频次、按 `Lum` 排序，断言必须正好 **9 个色调**（五块机壳都是 9 个）。
- 第一版映射：侧面外三列（x≤2 / x≥13）与顶面四角 3×3 → 色阶 **6..8**，其余 → **0..5**。
- 电量条：8 格，`$cell = $WinY1 - $y`（底部为 0），帧 L 点亮底部 L 格；9 帧竖条 `16×144`。
## 修掉的三个自测 bug
1. `$stripHeight` 写在 `Build-Tier` 内部（函数局部），验证段读不到 → 报 `strip is 16x144, expected 16x`。改成脚本级 `$StripHeight = 16 * ($CellCount + 1)`。
2. 亮格与暗格只差 6.7 亮度 → `$DarkHi 0x661A0B → 0x540800`、`$LitLo 0x8C1E08 → 0x9B2811`。
3. 交替差 7.5 < 阈值 8 → `$AlternateScale 0.78 → 0.70`。
## 用户改口径（原话，见本条前的用户消息）
`来你直接拿gtceu:empty_tier_iii_battery当白模再重新上色重绘，4side显示电池电量部分也尊重白模，横向色阶色差小一点现在色差太大，最好是深红`
- 源切到 `.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/casings/battery/empty_tier_iii/`：`side.png` **342 B MD5 `4D38EE9D99030CF62222532A6ECE284D`**、`top.png` **479 B MD5 `459B41E3AA97C06BC0C53BCD07466224`**（纯灰度、单帧、无 mcmeta）。
- 白模实测结构：side 外三列 `DFDFDF/D2D2D2/C2C2C2/B1B1B1`、x3/x12 暗分隔 `696969/7B7B7B`、端盖亮到 `F7F7F7`、窗口 x4..11 / y4..11 每行相同 `8C8C8C 9F9F9F B1B1B1 B1B1B1 9F9F9F 9F9F9F 8C8C8C 8C8C8C`。
- 深红：`$DarkLo 0x410000 / $DarkHi 0x4E0600`，`$LitLo 0x7E1608 / $LitHi 0xB03B2A`；横向分层从 ±12% 压到 **±3%**（`$shape = 0.97 + 0.06 * $rel`，`$rel` 由该行 min/max 归一化）；交替 `$AlternateScale = 0.74`（0.86 时实测 gap 只有 2.6，校验不过）。
- 该轮产物：side 691–697 B、top 321–334 B、item 379–385 B；`VALIDATION PASSED`。
【当时的隐患（下一块才暴露）】映射仍是「边区 6..8 / 中间 0..5」的硬切分。


---

## b181  2026-11-07 16:06  (tier 1, seq 9600-9612)

**主题**：「缺少细节」：去掉区间硬切分，改为整面连续映射

【用户原话（m11162）】`你的纹理明显缺少细节，你并没有使用gtceu:empty_tier_iii_battery作为白模，请检查`
## 先排除「源文件找错」
`src/generated/resources/assets/gtceu/blockstates/empty_tier_iii_battery.json` → `gtceu:block/empty_tier_iii_battery`，该模型（`src/generated/resources/assets/gtceu/models/block/empty_tier_iii_battery.json`）就是：
```json
{ "parent": "minecraft:block/cube_bottom_top",
  "textures": { "bottom": "gtceu:block/casings/battery/empty_tier_iii/top",
                "side":   "gtceu:block/casings/battery/empty_tier_iii/side",
                "top":    "gtceu:block/casings/battery/empty_tier_iii/top" } }
```
⇒ 源用得对，问题在映射。
## 真正的根因
「边区 6..8 / 中间 0..5」是按**列/角**切的，而白模的亮框是**整条端盖横穿全宽**。同一个 `F7F7F7` 在 x0..2 变成边缘色阶 8，在 x3..12 却被压进中间色阶 5 → 端盖断成两截、x3/x12 出现硬缝，9 个色调塌成 2–3 个。这才是「不像白模、缺细节」。
## 修法
1. 删掉区间切分：每面只算一个亮度范围（side 排除窗口，top 全脸），
2. 新增 `Get-RampColour`：沿 9 个色阶**连续插值**（`$pos = $T * ($Ramp.Count - 1)`，取相邻两档做线性插值），白模的每个色调都得到自己的颜色，不再吸附到 9 个离散值。
```powershell
    $sideRange = Measure-Range $sideSrc { param($x, $y) -not (Test-Window $x $y) }
    $topRange  = Measure-Range $topSrc  { param($x, $y) $true }
...
    $t = 0.0
    if ($sideRange[1] -gt $sideRange[0]) { $t = ($lum - $sideRange[0]) / ($sideRange[1] - $sideRange[0]) }
    $colour = Get-RampColour $ramp $t
```
3. 旧校验「四角比中间亮 +25」在新方案下失真（白模中间本身也有亮斑）→ 换成两条：顶面**色数不得少于白模**，且逐像素横向比较**不得出现明暗反转**（`($dSrc * $dOut) -lt 0` 计数必须为 0）。
## 结果（本轮已验收）
```
lv   side 743 B  top 359 B  item 408 B  model 416 B
mv 752/362/414    hv 750/355/412    ev 750/362/414    superconductor 745/363/411/464 B
色调数：side 白模 9 → 输出 33；top 白模 9 → 输出 9；明暗反转 0
映射示例（lv y00）：DFDFDF→75716B  D2D2D2→6C6862  7B7B7B→3B3833  F7F7F7→85807B  C2C2C2→635F59
电量条（lv 满电，下→上）：7E1608 65150A 902213 701D12 A02C1C 7C2519 AE3826 862D20
```
`VALIDATION PASSED` — `Files 1597 / PNGs 1218 / JSONs 232`，仅 `modern_industrialization:item/gravichestplate` 一条固定警告。只改贴图与模型，F3+T 生效。

Open objectives:
1. 等用户看实物后对五台储电单元的反馈（当前实现：`empty_tier_iii` 白模 + 各档机壳 9 色阶连续映射 + 深红电量条）（m11162）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
AGENT.md 只允许 `./gradlew.bat build`，绝不 runClient。


---

## b182  2026-11-07 17:10  (tier 1, seq 9599-9624)

**主题**：「缺少细节」修复完成与验收

【用户原话（m11162）】`你的纹理明显缺少细节，你并没有使用gtceu:empty_tier_iii_battery作为白模，请检查`
## 结论：源没用错，是映射错了
`src/generated/resources/assets/gtceu/blockstates/empty_tier_iii_battery.json` → `gtceu:block/empty_tier_iii_battery`，其模型确为 `cube_bottom_top`，`bottom`/`top` 都指向 `casings/battery/empty_tier_iii/top`、`side` 指向 `casings/battery/empty_tier_iii/side`。
根因：上一版按「列/角」硬切区间（x≤2、x≥13、四角 3×3 走色阶 6..8，其余 0..5），而白模的亮框是**整条端盖横穿全宽**，同一个 `F7F7F7` 在边缘变 8、在中间被压成 5 → 端盖断成两截、x3/x12 出现硬缝、9 个色调塌成 2–3 个。
## 修法
删掉全部区间切分，每面只算一个亮度范围（side 排除电量窗口、top 全脸），沿 9 个色阶**连续插值**：
```powershell
    $sideRange = Measure-Range $sideSrc { param($x, $y) -not (Test-Window $x $y) }
    $topRange  = Measure-Range $topSrc  { param($x, $y) $true }
...
    $t = 0.0
    if ($sideRange[1] -gt $sideRange[0]) { $t = ($lum - $sideRange[0]) / ($sideRange[1] - $sideRange[0]) }
    $colour = Get-RampColour $ramp $t
```
校验也换了：原「四角比中间亮 +25」在新方案下失真（白模中间本身有亮斑），改成 ①顶面色数不得少于白模 ②逐像素横向比较不得出现明暗反转（`($dSrc * $dOut) -lt 0` 计数必须为 0）。
## 验收数据
```
side 白模 9 色调 -> 输出 33 色调；top 9 -> 9；明暗反转 0
lv y00 映射：DFDFDF→75716B  D2D2D2→6C6862  7B7B7B→3B3833  F7F7F7→85807B  C2C2C2→635F59
五台 side 743–752 B / top 355–363 B / item 408–414 B（item 取第 4 帧 = 半电外观）
VALIDATION PASSED — Files 1597 / PNGs 1218 / JSONs 232（仅 gravichestplate 警告）
```
只改贴图与模型 → F3+T 生效。


---

## b183  2026-11-07 17:10  (tier 1, seq 9628-9781)

**主题**：储电单元扳手输出面 + 启动卡死排查

## 任务一：给储电单元加扳手可指定的输出面（用户 m11193）
【用户原话（m11193）】`MI的储能单元也是可以用扳手指定IO面的，去源码看一下它指定的是input还是output，然后把这个能使用扳手指定的IO面特异纹理参考已有的对应电压的能量输入输出仓的特异面移植过来`
### 答案：output（不是 input）
```
AbstractStorageMachineBlockEntity.java:71
    super(bep, new MachineGuiParameters.Builder(name, false).build(),
          OrientationComponent.Params.noFacing(false, false));      // hasFacing=false, hasOutput=true
OrientationComponent.java:81-87  writeModelData 只在 hasOutput 时写 data.outputDirection
AbstractStorageMachineBlockEntity.java:115-116  extractableOnOutputDirection=true 时
    EnergyHelper.autoOutput(this, orientation, to, extractable)
```
MI 自己的模型槽也是 `addOverlay("output", MI.id("block/overlays/output_energy"))` ⇒ 那一面是**向外送电**的面。默认 `outputDirection = placer.getNearestViewDirection()`（放置时面向你的那面）。
### 实现
复用能量**输出仓**那张特异面 `block/hatch_io/energy_out_face_<tier>.png`（红环 `DE3A1D/C8220C/B40000` + 档位色核心 9A9A9A/B0B0B0/DCDCDC + 内发光；16×16 里 **64 不透明 / 192 透明**）。因为大部分透明，不能替换面只能浮在身体上：
- `src/main/java/com/smf/core/client/model/gauge/EnergyCubeGeometry.java`：新增可选 `output` 材质；`private static final float OVERLAY_OFFSET = 1.5e-3F;`（= 格雷的 `3 * Z_OFFSET`，`MachineBakedModel.java:54  public static float Z_OFFSET = 5e-4f;`）；`NORMALS` 按 `Direction#ordinal()` 外推；`buildQuad(int f, TextureAtlasSprite sprite, int frame, int frames, float outward)` 新增第 5 参；bake 里烘 6 个方向的徽章 quad。
- `src/main/java/com/smf/core/client/model/gauge/EnergyCubeBakedModel.java`：新增 `private final @Nullable BakedQuad[] outputQuads;`，`getQuads` 里
```java
        MachineModelClientData machineData = data.get(MachineModelClientData.KEY);
        if (machineData == null || machineData.outputDirection != side) { return List.of(body); }
        return List.of(body, this.outputQuads[side.ordinal()]);
```
  并 override `getRenderTypes(...)` 返回 `ChunkRenderTypeSet.of(RenderType.cutout())`（**注意**：先写的 `getRenderType(BlockState)` 编译失败 —— `错误: 方法不会覆盖或实现超类型的方法`，1.21.1 只有 `getRenderTypes(BlockState, RandomSource, ModelData)`）。
- `tools/build-storage-units.ps1` 的模型 JSON 增加 `"render_type": "minecraft:cutout"` 与 `"output": "modern_industrialization:block/hatch_io/energy_out_face_$tier"`；校验新增三条：必须 cutout、必须引用该徽章、徽章必须**不是全不透明**（全不透明会挡住机身）。
### 结果
`gradlew build` BUILD SUCCESSFUL；`STORAGE UNITS DONE`（model 529–589 B）；`VALIDATION PASSED — Files 1597 / PNGs 1218 / JSONs 232`；jar 内 `EnergyCubeBakedModel.class 5281 B`、`EnergyCubeGeometry.class 10974 B`。

## 任务二：启动卡死排查（用户 m11316 `查一下日志，现在启动就卡死`）
**结论：与我们的改动无关**，是「自动汉化更新」I18nUpdateMod 在主线程同步下载语言包，且发生在模组加载之前（transformation service 初始化阶段）。
证据：
- `run/logs/latest.log` 最后一行 `00:30:49.578`，停在 `Initializing transformation service I18nUpdateMod` + `GL info: NVIDIA GeForce RTX 2060 ...`。
- 同一秒 `run/logs/I18nUpdateMod.log`：`Downloading: http://downloader1.meitangdehulu.com:22943/Minecraft-Mod-Language-Modpack-1-21.zip -> C:\Users\XOS\.i18nupdatemod\1.21\Minecraft-Mod-Language-Modpack-1-21.zip.tmp`。
- 该 `.tmp` 到 `00:32:01` 只涨到 **1,537,640 B**（72 s ≈ 21 KB/s）。
- 上一次正常启动（`run/logs/debug-2.log.gz`）同一步只花 **1.1 s**（`23:10:03.745` → `23:10:04.855`）。
- **永远下不完**：mod 期望远端 MD5 `626B30324E3A9D5AEB9E78DC344D25D3`，而 CDN 实际给的仍是旧包 `4DFAC07D1F03F4181A0F38ACAA9B9F1C`（我从 shell 直接下载 3,527,805 B 仅 7 s，MD5 就是旧的）→ 下完校验不过 → 重下 → 死循环。
处置：`run/mods/[自动汉化更新] I18nUpdateMod-3.7.0-all.jar` 改名为 `...jar.disabled`（可逆，未删文件）；删除 `C:\Users\XOS\.i18nupdatemod\1.20\...tmp` 与 `1.21\...tmp`。按 AGENT.md 未启动 runClient。

## 任务三（进行中）：`modern_industrialization:fusion_chamber - gtceu:fusion_coil`（m11349 原文）
已查明的两侧结构：
```
MI（注意在 src/generated/resources，不在 src/main）
  blockstates/fusion_chamber.json   102 B  {"variants":{"":{"model":"modern_industrialization:block/fusion_chamber"}}}
  models/block/fusion_chamber.json  122 B  {"parent":"minecraft:block/cube_all","textures":{"all":"modern_industrialization:block/fusion_chamber"}}
  models/item/fusion_chamber.json    63 B  {"parent":"modern_industrialization:block/fusion_chamber"}
  textures/block/fusion_chamber.png  28628 B
GT
  textures/block/casings/fusion/fusion_coil.png        580 B   （两树同尺寸）
  textures/block/casings/fusion/fusion_coil_bloom.png  345 B   （自发光层，两树同尺寸）
  同目录还有 fusion_casing / _mk2 / _mk3（各带 .mcmeta + _ctm + _bloom）、fusion_casing_hatch(_yellow)、
  casings/transparent/fusion_glass(+_ctm，GregTech-Modern 另有 machine_casing_fusion.png 851 B)
```
尚未读：GT `blockstates/fusion_coil.json`、`models/block/fusion_coil.json`（是否走连接大图）、MI 侧包内现状（包内目前**没有** `fusion_chamber` 的 blockstate/model/item）。

Open objectives:
1. `modern_industrialization:fusion_chamber - gtceu:fusion_coil`（m11349）—— 待做：确认 GT 侧是否 CTM/mcmeta/bloom，决定用 `smfcore:gt_ctm` 还是纯 cube；产物走资源包。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1597 / PNGs 1218 / JSONs 232`，唯一警告 `modern_industrialization:item/gravichestplate`）。


---

## b184  2026-11-08 05:26  (tier 1, seq 9782-9798)

**主题**：汉化 mod 卡死收尾 + `fusion_chamber` 首次移植

## A. 启动卡死（用户 m11316 `查一下日志，现在启动就卡死`）—— 已解决
结论与我们的改动无关：`run/logs/latest.log` 停在 `00:30:49.578` 的 `Initializing transformation service I18nUpdateMod`；同一秒 `run/logs/I18nUpdateMod.log` 在下载 `http://downloader1.meitangdehulu.com:22943/Minecraft-Mod-Language-Modpack-1-21.zip`；`.tmp` 到 `00:32:01` 才 1,537,640 B（72 s ≈ 21 KB/s）；上一次正常启动（`run/logs/debug-2.log.gz`）同一步只花 1.1 s（`23:10:03.745` → `23:10:04.855`）。
永远下不完的原因：mod 期望远端 MD5 `626B30324E3A9D5AEB9E78DC344D25D3`，而 CDN 实际给的是 `4DFAC07D1F03F4181A0F38ACAA9B9F1C`（我直接从 shell 下载 3,527,805 B 只用 7 s，MD5 与本地那份完全相同）→ 校验不过 → 重下 → 死循环。
处置：`run/mods/[自动汉化更新] I18nUpdateMod-3.7.0-all.jar` → `...jar.disabled`（可逆，未删）；删掉 `C:\Users\XOS\.i18nupdatemod\1.20\...zip.tmp` 与 `1.21\...zip.tmp`。按 AGENT.md 未启动 runClient。

## B. `modern_industrialization:fusion_chamber - gtceu:fusion_coil`（用户 m11349）
两侧结构（MI 的资产在 `src/generated/resources`，不在 `src/main`）：
```
MI  blockstates/fusion_chamber.json   102 B  {"variants":{"":{"model":"modern_industrialization:block/fusion_chamber"}}}
    models/block/fusion_chamber.json  122 B  cube_all, all = modern_industrialization:block/fusion_chamber
    models/item/fusion_chamber.json    63 B  {"parent":"modern_industrialization:block/fusion_chamber"}
    textures/block/fusion_chamber.png 28628 B（MI 原画，18 色：紫 98,101,125 / 89,84,117 + 金 255,185,0 / 255,203,0 + 白 234,235,235）
    MIBlock.java:97  nonConductorBlock("Fusion Chamber", "fusion_chamber")  ← 纯方块，无 active
GT  blockstates/fusion_coil.json      168 B  active=false -> fusion_coil；active=true -> fusion_coil_active
    models/block/fusion_coil.json     115 B  cube_all, all = casings/fusion/fusion_coil      ← 无 mcmeta / 无 CTM
    models/block/fusion_coil_active   186 B  cube_2_layer/all: bot_all = fusion_coil, top_all = fusion_coil_bloom
    textures/block/casings/fusion/fusion_coil.png        580 B  4A0751AFC37903D20598DC521998752F  12 色、256 全不透明
    textures/block/casings/fusion/fusion_coil_bloom.png  345 B  23F35F798FEBA34C440B24ECB4FE0317  84 个不透明像素
```
`fusion_coil.png` 的 12 个色调 = 外圈 steel 机壳色（`49,46,41`×31 / `61,57,52`×54 / `74,70,65`×41 / `97,93,88`×5 / `121,117,111`×12 / `133,128,123`×29）+ 中间灰色环（`120,120,120`×19 / `145`×9 / `169`×24 / `197`×15 / `211`×9 / `229`×8 = **84**）+ 边界色；四向对称。
新建 `tools/build-plain-texture.ps1`（表驱动、`-Name`/`-WhatIf`、源 MD5+尺寸钉死、`%TEMP%\plain-texture-before\pack|mod\` 双根备份、写 `<ns>:<id>` 的 texture、校验 16×16 全不透明 + 空闲模型仍采样 `<ns>:block/<id>` 且无 `loader`）。
产物：`textures/block/fusion_chamber.png` 580 B（与源逐字节相同）；原 28628 B 已备份到 `%TEMP%\plain-texture-before\pack\modern_industrialization\textures\block\fusion_chamber.png`。`VALIDATION PASSED`（Files 1597 / PNGs 1218 / JSONs 232）。
当时向用户说明：格雷的 bloom 只在 `active=true` 时作为第二层叠上去，而 MI 的 Fusion Chamber 没有 active 状态，所以只搬了静止态。


---

## b185  2026-11-08 05:26  (tier 1, seq 9802-9891)

**主题**：`fusion_chamber` 加 active 状态（用户 m11399）

【用户原文（m11399）】`给modern_industrialization:fusion_chamber也加active状态吧，让它可以在聚变反应堆运行时亮起，只不过就是外边看不太到罢了`
## Java：复用已有机制，一处改动
`src/main/java/com/smf/core/mixin/MIBlockCoilMixin.java` 第三个分支加 `fusion_chamber`：
```java
        // Coils glow while their machine burns; the plasma-handling casing animates its conduit
        // pattern while the plasma turbine produces; the fusion chamber wall lights its coil ring
        // while the fusion reactor runs. All three need the same "active" blockstate property, so
        // all three are handed the same block class here.
        if (id.endsWith("_coil") || id.equals("plasma_handling_iridium_machine_casing")
                || id.equals("fusion_chamber")) {
            Function<BlockBehaviour.Properties, Block> replacement = ActiveCasingBlock::new;
            params.ctor = (Function) replacement;
            return;
        }
```
`ActiveCasingBlock`（`src/main/java/com/smf/core/blocks/ActiveCasingBlock.java`）`extends Block implements ActiveBlock`，`public static final BooleanProperty ACTIVE = BooleanProperty.create("active")`，默认 `false`。
注册路径确认能进钩子：`MIBlock.java:97` → `nonConductorBlock(englishName, id)` = `MIBlock.block(englishName, id, BlockDefinitionParams.defaultStone().dontConductRedstone())`（`MIBlock.java:141/161-162`）。
驱动链路确认：
```
FusionReactorBlockEntity extends AbstractElectricCraftingMultiblockBlockEntity
  extends AbstractCraftingMultiblockBlockEntity      ← private final IsActiveComponent isActive（:71）、public final void tick()（:98）
MultiblockMachines.java:492-519  fusionReactorShapeBuilder.add(x, y, z, fusionChamber)   ← SimpleMember
ShapeTemplate.java:39            public final Map<BlockPos, SimpleMember> simpleMembers = new HashMap<>();
```
`CraftingMultiblockActiveMembersMixin` 的 `@Inject(method="tick", at=@At("TAIL"))` → `smfcore$syncActiveMembers` → 遍历 `shape.simpleMembers` → `smfcore$setActive(level,pos,active)` 里判 `state.getBlock() instanceof ActiveBlock` 后 `level.setBlock(pos, state.setValue(property, active), Block.UPDATE_CLIENTS)`。停机/拆解时 `smfcore$litMembers` 清回 false，另有 `SMFMemberStateRestore.kt:81-82` 兜底。
## 资源包：三个新文件（脚本 `tools/build-plain-texture.ps1` 扩展出 ActiveGt 能力）
表项新增 `ActiveGt='block/casings/fusion/fusion_coil_bloom.png'`、`ActiveMd5='23F35F798FEBA34C440B24ECB4FE0317'`、`ActiveSize=345`；新增 `New-Composite`（逐像素 source-over，bloom `alpha=0` 时取底色，否则取 bloom 色并把 alpha 强制 255）与 `Write-Text`。
```
blockstates/fusion_chamber.json          212 B  active=false -> ...:block/fusion_chamber ; active=true -> ...:block/fusion_chamber_active
models/block/fusion_chamber_active.json  129 B  cube_all, all = modern_industrialization:block/fusion_chamber_active
textures/block/fusion_chamber_active.png 384 B  84 个像素被 bloom 覆盖（正好是整圈灰色环 19+9+24+15+9+8=84）
```
校验：blockstate 必须同时含 `"active=false"` 与 `"active=true"`、不得有 `athena`/`loader`；active 模型必须采样 `<id>_active` 且无 loader；亮暗两张必须相差 >0 像素（实测 **84**）。
点亮后的 12 色调：底色不变，灰环 6 档换成 `138,155,164` / `163,180,189` / `187,204,213` / `215,232,241` / `229,246,255` / `253,255,255`。
## 验证
`gradlew build` → `BUILD SUCCESSFUL in 10s`；`build\libs\smfcore-1.0.0.jar` 726189 B；`build\classes\java\main\com\smf\core\mixin\MIBlockCoilMixin.class` 3315 B，常量池里 `fusion_chamber` / `plasma_handling_iridium_machine_casing` / `_machine_hull` 都在。`VALIDATION PASSED` — `Files 1600 / PNGs 1219 / JSONs 234`（仅 gravichestplate 警告）。
已向用户说明：已放置的 chamber 默认 `active=false` 无需迁徙；chamber 在 15×15×15 壳内部、外面还隔着 `highly_advanced_machine_hull` 与玻璃，所以「外边看不太到」。

Open objectives:
1. **`smfcore:fusion_casing` 三合一任务（用户 m11447，进行中，原话）**：`新增装饰方块smfcore:fusion_casing 聚变机械方块，完全移植gtceu:fusion_casing（方块属性、纹理等，我看好像就是装饰方块也没有active状态），然后mixin MI原版的modern_industrialization:fusion_reactor多方块结构，将键值指向modern_industrialization:highly_advanced_machine_hull改为smfcore:fusion_casing，其他不变，最后将modern_industrialization:fusion_reactor底壳纹理尊重smfcore:fusion_casing，特异化面参考gtceu:luv_fusion_reactor`
   - 已查到、**尚未告知用户的关键反证**：`gtceu:fusion_casing` 并非纯装饰 —— `common/block/FusionCasingBlock.java:12  public class FusionCasingBlock extends ActiveBlock`，且 `blockstates/fusion_casing.json` 172 B 就是 `active=false` / `active=true` 两变体（active 走 `fusion_casing_active` = `cube_2_layer/all` + `fusion_casing_bloom`）；它还有连接大图（`fusion_casing.png.mcmeta` = `{"gtceu":{"connection_texture":"gtceu:block/casings/fusion/fusion_casing_ctm"}}`，CTM 1329 B）。
   - `GTBlocks.java:598-610  createFusionCasing(...)`：`FusionCasingBlock.CasingType` 枚举 `FUSION_CASING("fusion_casing", 2)` / `FUSION_CASING_MK2("fusion_casing_mk2", 3)` / `FUSION_CASING_MK3("fusion_casing_mk3", 3)`（另两个常量 `SUPERCONDUCTING_COIL` / `FUSION_COIL` 也走 `createFusionCasing`）；`FusionReactorMachine.java:326-328` `case LuV -> FUSION_CASING.get(); case ZPM -> FUSION_CASING_MK2.get(); default -> FUSION_CASING_MK3.get();`。
   - `gtceu:luv_fusion_reactor` 的 blockstate 是 `facing=…,upwards_facing=…` 全组合（每个变体带 `x`/`gtceu:z` 旋转），模型 `gtceu:block/machine/luv_fusion_reactor`。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1600 / PNGs 1219 / JSONs 234`）。


---

## b186  2026-11-08 05:30  (tier 1, seq 9892-9896)

**主题**：`fusion_chamber` active 汇报（已完结）

已向用户交付：`MIBlockCoilMixin` 第三个分支 `id.equals("fusion_chamber")` → `ActiveCasingBlock`；驱动走已有 `CraftingMultiblockActiveMembersMixin`（`FusionReactorBlockEntity` → `AbstractElectricCraftingMultiblockBlockEntity` → `AbstractCraftingMultiblockBlockEntity` 的 `IsActiveComponent`，聚变堆 `fusion_chamber` 全是 `SimpleMember`）；资源包 `blockstates/fusion_chamber.json` 212 B 双变体 + `models/block/fusion_chamber_active.json` 129 B + `textures/block/fusion_chamber_active.png` 384 B（bloom 覆盖正好 84 px = 整圈灰色环 120×19+145×9+169×24+197×15+211×9+229×8）；点亮后灰环 6 档 → `138,155,164`/`163,180,189`/`187,204,213`/`215,232,241`/`229,246,255`/`253,255,255`。
`gradlew build` BUILD SUCCESSFUL in 10s；jar 726189 B；`MIBlockCoilMixin.class` 3315 B 常量池含 `fusion_chamber`；`VALIDATION PASSED — Files 1600 / PNGs 1219 / JSONs 234`（仅 gravichestplate 警告）。已说明：已放置 chamber 默认 `active=false` 无需迁徙；chamber 藏在 15×15×15 壳内。


---

## b187  2026-11-08 05:30  (tier 1, seq 9905-9952)

**主题**：`smfcore:fusion_casing` 三合一任务：全部侦察结论 + 已完成的第一步

## 用户任务（m11447 原文）
`新增装饰方块smfcore:fusion_casing 聚变机械方块，完全移植gtceu:fusion_casing（方块属性、纹理等，我看好像就是装饰方块也没有active状态），然后mixin MI原版的modern_industrialization:fusion_reactor多方块结构，将键值指向modern_industrialization:highly_advanced_machine_hull改为smfcore:fusion_casing，其他不变，最后将modern_industrialization:fusion_reactor底壳纹理尊重smfcore:fusion_casing，特异化面参考gtceu:luv_fusion_reactor`

## A. GT 侧（结论：用户「没有 active 状态」的直觉在视觉上是对的）
- `.refer\GregTech-Modern-1.21\src\main\java\com\gregtechceu\gtceu\common\block\FusionCasingBlock.java:12` `public class FusionCasingBlock extends ActiveBlock`，构造器忽略 `casingType`；`CasingType` 枚举 `SUPERCONDUCTING_COIL("superconducting_coil",2)` / `FUSION_COIL("fusion_coil",2)` / `FUSION_CASING("fusion_casing",2)` / `FUSION_CASING_MK2("fusion_casing_mk2",3)` / `FUSION_CASING_MK3("fusion_casing_mk3",3)`，`getTexture()` = `GTCEu.id("block/casings/fusion/%s".formatted(name))`。
- `api\block\ActiveBlock.java`：extends Block implements IStructureChangeIgnored，默认 `ACTIVE=false`，`getAppearance` 返回 `defaultBlockState()`。
- `common\data\GTBlocks.java:598-612 createFusionCasing`：`.initialProperties(() -> Blocks.IRON_BLOCK)`、`.properties(p -> p.strength(5.0f, 10.0f).sound(SoundType.METAL))`、`.addLayer(() -> RenderType::cutoutMipped)`、`MINEABLE_WITH_CONFIG_VALID_PICKAXE_WRENCH` + `TOOL_TIERS[harvestLevel]`、`.item(BlockItem::new)`。
- `common\data\models\GTModels.java:256-270 createFusionCasingModel`：idle = `cubeAll(name, casingType.getTexture())`；active = `cube_2_layer/all`（`bot_all`=基图、`top_all`=基图+`_bloom`）；blockstate 两变体。
- 谁翻 active：`api\machine\multiblock\WorkableMultiblockMachine.java:218-219` `if (blockState.hasProperty(GTBlockStateProperties.ACTIVE)) { var newState = blockState.setValue(GTBlockStateProperties.ACTIVE, active); ...`
- **`fusion_casing_bloom.png` = 126 B、16×16、0 个不透明像素** ⇒ active 态与 idle 视觉完全相同，实际就是装饰方块。
- `casings\fusion\fusion_casing.png` 563 B 16×16 **14 色调 / 256 全不透明**；`fusion_casing_ctm.png` 1329 B 32×32 **16 色调 / 1024 全不透明**；`fusion_casing.png.mcmeta` 93 B = `{"gtceu":{"connection_texture":"gtceu:block/casings/fusion/fusion_casing_ctm"}}`。

## B. MI 聚变堆结构与可挂钩点
```
MultiblockMachines.java:104  private static SimpleMember highlyAdvancedHull;
                     :105  private static SimpleMember fusionChamber;
                     :449  private static void fusionReactor() {
                     :450      new ShapeTemplate.Builder(CableTier.EV.casing)
                     :487-490  add(±x, y, {z, 14-z}, highlyAdvancedHull)
                     :492-495  add(±x, y, {z, 14-z}, fusionChamber)
                     :510/512/513/514  add(..., highlyAdvancedHull, currentFlag)
                     :516-519  add(..., fusionChamber)
                     :524  build()
                     :525-529  registerMachine("Fusion Reactor","fusion_reactor", bet -> new FusionReactorBlockEntity(...))
                     :568  highlyAdvancedHull = SimpleMember.forBlock(MIBlock.BLOCK_DEFINITIONS.get(MI.id("highly_advanced_machine_hull")));
                     :589  fusionReactor();
```
grep 全树：`highlyAdvancedHull` **只被聚变堆用**（104 / 487-490 / 510-514 / 568）。
`ShapeTemplate.java`：`public final Map<BlockPos,SimpleMember> simpleMembers`、`public final MachineCasing hatchCasing`、`Builder.add(int,int,int,SimpleMember,@Nullable HatchFlags)` 与 `add(int,int,int,SimpleMember)`、`build()` 里 `remove(0,0,0)`。⇒ `hatchCasing` 只管仓室，**改控制器模型的 casing 不影响成型**。
`SimpleMember.forBlock(Supplier<? extends Block>)` 用 `state.is(block.get())` 匹配；另有 `static SimpleMember forBlockId(ResourceLocation id)`（内部 `forBlock(() -> BuiltInRegistries.BLOCK.get(id))`，注册期安全）。

## C. MI 机壳（casing）注册表 —— 让控制器底壳用我们的贴图
```
MachineCasings.java:46  public static final Map<ResourceLocation, MachineCasing> registeredCasings
                   :85  public static MachineCasing createBlockImitation(ResourceLocation key, Supplier<? extends Block> block)
                  :107  public static MachineCasing get(ResourceLocation key)   // 不存在则 throw
                  :116  public static MachineCasing get(String name)  // isValidPath ? MI.id(name) : parse(name)
MachineModelProperties.java:44  obj.addProperty("casing", casing.key.getPath());   // 只写 path！
```
⇒ 模型 JSON 里 `"casing": "fusion_casing"`，运行时走 `MachineCasings.get("fusion_casing")` → `MI.id(...)`，所以**注册键必须是 `modern_industrialization:fusion_casing`**（MI 本身没有这个键，不会冲突）。`createBlockImitation` 是 public，可由本模组调用；imitation 只影响显示名与 datagen，**运行时模型完全由资源包/罐内文件决定**，路径 `assets/modern_industrialization/models/machine_casing/<path>.json`（已验证 frostproof 就在这个位置）。
⚠ 不能用 `{"block": "...", "loader": "modern_industrialization:use_block_model"}`（如 `ev.json` 126 B `{"block":"modern_industrialization:highly_advanced_machine_hull","loader":"modern_industrialization:use_block_model"}`）去指向一个带 `loader` 的模型 —— `getElements()` 返回空表会让机器机身不可见。⇒ 我们自己写**纯 `cube_all`**。

## D. 控制器模型与特化面
MI `src\generated\resources\...\models\block\fusion_reactor.json`：
```json
{ "casing": "ev",
  "default_overlays": { "fluid_auto": ".../overlays/fluid_auto",
                        "front": ".../machines/fusion_reactor/overlay_front",
                        "front_active": ".../machines/fusion_reactor/overlay_front_active",
                        "item_auto": ".../overlays/item_auto",
                        "output": ".../overlays/output" },
  "loader": "modern_industrialization:machine" }
```
GT `luv_fusion_reactor`：`parent: block/block`、`loader: gtceu:machine`、`texture_overrides.all = gtceu:block/casings/fusion/fusion_casing`；`recipe_logic_status=idle|suspend` 用 `overlay_front` + `overlay_front_emissive`，`waiting|working` 用 `overlay_front_active` + `overlay_front_active_emissive`；模板 `gtceu:block/machine/template/cube_all/sided`。
**GT 特化面贴图在 `.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\textures\block\multiblock\fusion_reactor\`**（Refreshed 树没有 `textures\block\multiblock\`，只有 cleanroom / electric_blast_furnace / generator / large_turbine / primitive_blast_furnace 五个目录）：
```
overlay_front.png                  366 B  C0D12FDCC54FA91D2D579A641ABB2487  16x16 144 不透明
overlay_front_active.png           366 B  C0D12FDCC54FA91D2D579A641ABB2487  ← 与 front 完全相同
overlay_front_emissive.png         387 B  14866C3A2E6CD0C6254BCD8327B96153  16x64（4 帧）100 不透明 + mcmeta 45 B { "animation":{ "frametime":8 } }
overlay_front_active_emissive.png  387 B  14866C3A2E6CD0C6254BCD8327B96153  ← 与 emissive 完全相同
```
MI 现有贴图（`textures\block\machines\fusion_reactor\`，包内目前原样复制）：`overlay_front.png` 26933 B 16×16 10 色调 MD5 `419CF0D53F63DED3824A7574042C6D99`；`overlay_front_active.png` 27112 B 16×64 14 色调 MD5 `0127E882DE69EC353C46E93377F169B1` + mcmeta 68 B `{ "animation": { "interpolate": true, "frametime": 2 } }`。
⇒ MI 没有独立 emissive 槽，必须把 GT 的 emissive 逐帧烘进基础图：idle = 16×16（板 + emissive 帧 0），active = 16×64 四帧（板 + emissive 各帧）+ 自己的 mcmeta（`frametime 8`，不加 interpolate，与 GT 一致）。

## E. 已落地的代码改动（本块唯一实质修改）
`src\main\kotlin\com\smf\core\blocks\SMFBlocks.kt`：在 `NONCONDUCTING_CASING`（第 111-118 行）之后、`Electrolytic cell` 注释之前插入：
```kotlin
    val FUSION_CASING: DeferredBlock<Block> = REGISTRY.register("fusion_casing", Supplier {
        Block(
            BlockBehaviour.Properties.of()
                .mapColor(MapColor.METAL)
                .strength(5.0f, 10.0f)
                .sound(SoundType.METAL)
                .requiresCorrectToolForDrops()
        )
    })
```
（KDoc 写明「GT 的 bloom 是空的所以视觉上无 active；做成 ActiveCasingBlock 会让约一千块的壳每次启停全量重发」。`MapColor`/`SoundType`/`BlockBehaviour`/`Supplier` 在 `SMFBlocks.kt` 顶部已 import。）
**决定**：不做 `active` 属性 —— GT 的 bloom 0 像素、视觉无差别，且壳有约一千块，做成 ActiveBlock 会被 `CraftingMultiblockActiveMembersMixin` 每次启停扫一遍。

## F. 待做清单（原样保留）
1. `SMFItems.kt`：照 `:47 REGISTRY.registerSimpleBlockItem("id", SMFBlocks.X, Item.Properties())` 加 `FUSION_CASING`。
2. `SMFCore.kt`：加 `FMLCommonSetupEvent` 监听，`enqueueWork { MachineCasings.createBlockImitation(ResourceLocation.fromNamespaceAndPath("modern_industrialization","fusion_casing"), () -> SMFBlocks.FUSION_CASING.get()) }`。
3. 新建 `src\main\java\com\smf\core\mixin\MultiblockMachinesFusionCasingMixin.java`：
```java
@Mixin(MultiblockMachines.class)
public abstract class MultiblockMachinesFusionCasingMixin {
    @Shadow private static SimpleMember highlyAdvancedHull;   // 两个 @ModifyArg，index = 3
    // target: ShapeTemplate$Builder;add(IIIL...SimpleMember;)... 与 add(IIIL...SimpleMember;L...HatchFlags;)...
}   // member == highlyAdvancedHull ? SimpleMember.forBlockId(smfcore:fusion_casing) : member
```
   并登记进 `src\main\resources\smfcore.mixins.json` 的 `mixins`。
4. mod 资源：`assets\smfcore\blockstates\fusion_casing.json`（单变体）、`models\block\fusion_casing.json`（`smfcore:gt_ctm`，all=`smfcore:block/fusion_casing`、ctm=`smfcore:block/fusion_casing_ctm`、particle 同 all）、`models\item\fusion_casing.json`（纯 `cube_all`）、`textures\block\fusion_casing.png` 563 B 与 `fusion_casing_ctm.png` 1329 B（逐字节复制 GT 原生）；另写 **`assets\modern_industrialization\models\machine_casing\fusion_casing.json`** = 纯 `cube_all` → `smfcore:block/fusion_casing`。
5. 资源包：`assets\modern_industrialization\models\block\fusion_reactor.json`（复制 MI 的，`"casing": "ev"` → `"fusion_casing"`）+ 覆盖 `textures\block\machines\fusion_reactor\overlay_front{,active}.png` 与其 mcmeta。
6. 加 `en_us`/`zh_cn` lang（`assets\smfcore\lang\en_us.json` 8843 B、`zh_cn.json` 10159 B）；加合成配方（`src\main\resources\data\smfcore\recipe\*.json`，手写 MI 配方风格，否则生存模式造不出）；`$env:GRADLE_USER_HOME='D:\.env\.gradle'; .\gradlew.bat build --console=plain` + `tools\validate-gt-pack.ps1`。

Open objectives:
1. 完成上面 F 的 6 步（m11447）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1600 / PNGs 1219 / JSONs 234`，唯一警告 `modern_industrialization:item/gravichestplate`）。


---

## b188  2026-11-08 06:42  (tier 1, seq 9897-9901)

**主题**：聚变机壳任务下达 + 运行时上下文

【用户原文（m11447）】`新增装饰方块smfcore:fusion_casing 聚变机械方块，完全移植gtceu:fusion_casing（方块属性、纹理等，我看好像就是装饰方块也没有active状态），然后mixin MI原版的modern_industrialization:fusion_reactor多方块结构，将键值指向modern_industrialization:highly_advanced_machine_hull改为smfcore:fusion_casing，其他不变，最后将modern_industrialization:fusion_reactor底壳纹理尊重smfcore:fusion_casing，特异化面参考gtceu:luv_fusion_reactor`
运行时上下文：工作目录 `D:\IdeaProjects\SMF-core`，danger-full-access，审批禁用，不设 `sandbox_permissions`。


---

## b189  2026-11-08 06:42  (tier 1, seq 9953-9966)

**主题**：聚变机壳：注册与注入点的前置核实

- `src\main\kotlin\com\smf\core\items\SMFItems.kt` 的写法确认：`val X: DeferredItem<BlockItem> = REGISTRY.registerSimpleBlockItem("id", SMFBlocks.X, Item.Properties())`；插入点在 `ELECTROLYTIC_CELL`（原 :77-81）之后。
- `src\main\kotlin\com\smf\core\blocks\SMFBlocks.kt`：`object SMFBlocks`、`val REGISTRY: DeferredRegister.Blocks = DeferredRegister.createBlocks(SMFCore.ID)`；`MapColor`/`SoundType`/`BlockBehaviour`/`Supplier` 顶部已 import；插入点在 `NONCONDUCTING_CASING`（:111-118）之后、`Electrolytic cell` 注释之前。
- `aztech/modern_industrialization/machines/models/MachineCasings.java`：`:85  public static MachineCasing createBlockImitation(ResourceLocation key, Supplier<? extends Block> block)`；静态块里 `KubeJSProxy.instance.fireRegisterMachineCasingsEvent()`。
- `src\main\kotlin\com\smf\core\SMFCore.kt`：`class SMFCore(modEventBus: IEventBus, modContainer: ModContainer)`，`init{}` 里 `SMFBlocks.REGISTRY.register(modEventBus)` … `SMFMachines.init()`；`:41` 已 `import net.minecraft.resources.ResourceLocation`，`Supplier` 未 import（本轮补上）。


---

## b190  2026-11-08 06:42  (tier 1, seq 9970-10122)

**主题**：`smfcore:fusion_casing` 三合一实现完成（已验收并交付）

## 1. 方块与物品
`src\main\kotlin\com\smf\core\blocks\SMFBlocks.kt`（17651 B）在 `NONCONDUCTING_CASING` 之后插入 `FUSION_CASING`：
```kotlin
    val FUSION_CASING: DeferredBlock<Block> = REGISTRY.register("fusion_casing", Supplier {
        Block(
            BlockBehaviour.Properties.of()
                .mapColor(MapColor.METAL)
                .strength(5.0f, 10.0f)
                .sound(SoundType.METAL)
                .requiresCorrectToolForDrops()
        )
    })
```
KDoc 写明：GT 虽有 `ActiveBlock`，但 `fusion_casing_bloom.png` 是 126 B、**0 个不透明像素**，active 与 idle 视觉完全相同；且聚变堆壳约一千块，做成 `ActiveCasingBlock` 会被 `CraftingMultiblockActiveMembersMixin` 每次启停全扫一遍，所以只做纯装饰方块。
`src\main\kotlin\com\smf\core\items\SMFItems.kt`（16588 B）：`val FUSION_CASING: DeferredItem<BlockItem> = REGISTRY.registerSimpleBlockItem("fusion_casing", SMFBlocks.FUSION_CASING, Item.Properties())`。
## 2. MI 机壳注册（让机器模型能引用）
`src\main\kotlin\com\smf\core\SMFCore.kt`（13283 B）在 `SMFMachines.init()` 之后新增 `FMLCommonSetupEvent` 监听（同时新加 `import net.neoforged.fml.event.lifecycle.FMLCommonSetupEvent` 与 `import java.util.function.Supplier`）：
```kotlin
        modEventBus.addListener { event: FMLCommonSetupEvent ->
            event.enqueueWork {
                aztech.modern_industrialization.machines.models.MachineCasings.createBlockImitation(
                    ResourceLocation.fromNamespaceAndPath("modern_industrialization", "fusion_casing"),
                    Supplier { SMFBlocks.FUSION_CASING.get() }
                )
            }
        }
```
关键理由：模型 JSON 只存 casing 的 **path**（`MachineModelProperties.java:44  obj.addProperty("casing", casing.key.getPath())`），运行时 `MachineCasings.get("fusion_casing")` 会拼成 `MI.id(...)`，所以注册键必须是 `modern_industrialization:fusion_casing`（MI 没有这个名字，不覆盖任何东西）。
## 3. 多方块结构改写
`src\main\java\com\smf\core\mixin\MultiblockMachinesFusionCasingMixin.java`（3517 B，新建）：
```java
@Mixin(MultiblockMachines.class)
public abstract class MultiblockMachinesFusionCasingMixin {
    @Shadow private static SimpleMember highlyAdvancedHull;
    @Unique private static final SimpleMember SMFCORE_FUSION_CASING =
            SimpleMember.forBlockId(ResourceLocation.fromNamespaceAndPath("smfcore", "fusion_casing"));
    @ModifyArg(method = "fusionReactor", at = @At(value = "INVOKE", target = SMFCORE_ADD_PLAIN), index = 3)
    private static SimpleMember smfcore$fusionWall(SimpleMember member) {
        return member == highlyAdvancedHull ? SMFCORE_FUSION_CASING : member; }
    @ModifyArg(method = "fusionReactor", at = @At(value = "INVOKE", target = SMFCORE_ADD_FLAGGED), index = 3)
    private static SimpleMember smfcore$fusionWallWithFlags(SimpleMember member) {
        return member == highlyAdvancedHull ? SMFCORE_FUSION_CASING : member; }
}
```
两个 target 常量（字符串拼接成编译期常量）：
```
(IIILaztech/modern_industrialization/machines/multiblocks/SimpleMember;)Laztech/modern_industrialization/machines/multiblocks/ShapeTemplate$Builder;
(IIILaztech/modern_industrialization/machines/multiblocks/SimpleMember;Laztech/modern_industrialization/machines/multiblocks/HatchFlags;)Laztech/modern_industrialization/machines/multiblocks/ShapeTemplate$Builder;
```
已登记进 `src\main\resources\smfcore.mixins.json`（918 B）的 `mixins`，在 `"ActiveShapeAccessorMixin"` 之后。
`SimpleMember.java:134  static SimpleMember forBlockId(ResourceLocation id) { return forBlock(() -> BuiltInRegistries.BLOCK.get(id)); }` —— 接口静态方法隐式 public，且**惰性**取注册表，可在 MI 静态初始化期调用。
## 4. 资源（mod 侧，随 jar 生效，不依赖资源包）
```
assets/smfcore/blockstates/fusion_casing.json            75 B   {"variants":{"":{"model":"smfcore:block/fusion_casing"}}}
assets/smfcore/models/block/fusion_casing.json          225 B   parent minecraft:block/block + loader smfcore:gt_ctm，all/particle=smfcore:block/fusion_casing，ctm=smfcore:block/fusion_casing_ctm
assets/smfcore/models/item/fusion_casing.json           105 B   纯 cube_all
assets/smfcore/textures/block/fusion_casing.png         563 B   MD5 F70DB20776A85F39C64F5E8B86116710（= GT）
assets/smfcore/textures/block/fusion_casing_ctm.png    1329 B   MD5 9ADB20A88EC4C5C2C306F3FA7034B504（= GT）
assets/modern_industrialization/models/machine_casing/fusion_casing.json  225 B  同上 gt_ctm（MI 罐里没有这个 casing 模型，所以必须由本模组提供，否则关掉资源包机器机身会消失）
data/smfcore/recipe/fusion_casing.json                  416 B   assembler：1× highly_advanced_machine_hull + 200 mB soldering_alloy → 1× smfcore:fusion_casing，eu 8，duration 100
lang：assets/smfcore/lang/en_us.json 加 "block.smfcore.fusion_casing": "Fusion Casing"；zh_cn.json 加 "\u805a\u53d8\u673a\u68b0\u65b9\u5757"
```
CTM 大图核对：把 32×32 拆成四个 16×16 象限，四个 MD5 互不相同（`2d6f43c6…` / `053c99c9…` / `3c422112…` / `47177cb2…`）⇒ 完整 16 格，`smfcore:gt_ctm` 可直接用，无需补格。两棵树（Refreshed 与 GregTech-Modern）的 `fusion_casing.png`/`_ctm.png` 逐字节相同。
## 5. 资源包：控制器模型与特异化面
`tools\build-fusion-reactor.ps1`（14846 B，新建；已加入 `tools\build-gt-pack.ps1` 的 `[post]` 列表，在 `'build-storage-units.ps1'` 之后）：
```
输出 run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/
  models/block/fusion_reactor.json            497 B   MI 原模型把 "casing": "ev" 换成 "casing": "fusion_casing"，其余不动
  textures/block/machines/fusion_reactor/overlay_front.png                 339 B  16x16 = GT 屏(144 px) + emissive 帧0(22 px 青)
  textures/block/machines/fusion_reactor/overlay_front_active.png          560 B  16x64 四帧 = 屏 + 各帧 emissive(22/23/27/28 px)
  textures/block/machines/fusion_reactor/overlay_front_active.png.mcmeta    44 B  {"animation":{"frametime":8}}（GT 的，无 interpolate；MI 原来是 frametime 2 + interpolate，会把脉冲糊掉）
```
脚本要点：源 MD5 钉死（front `C0D12FDCC54FA91D2D579A641ABB2487` 366 B、emissive `14866C3A2E6CD0C6254BCD8327B96153` 387 B）；`New-CompositedFrame` 做 source-over 合成；`Save-Png` 先存 %TEMP% 再 `Move-Item` 避开 GDI+ 句柄；备份 `%TEMP%\fusion-reactor-before\pack\<ns>\<rel>`（已存 26933 / 27112 / 68 B 三份原件）；校验 idle 不丢像素、四帧互不相同、mcmeta 必须 frametime 8 且不含 interpolate、模型必须 `"casing": "fusion_casing"` 且不含 athena、仍保留 `modern_industrialization:machine` 与 front/front_active 两槽。
`overlay_front.png` 实测 144 不透明 / 34 灰阶；`overlay_front_emissive.png` 四帧 22/23/27/28 个青色点（`R<150, G>200, B>200`）。
## 6. 验证
`$env:GRADLE_USER_HOME='D:\.env\.gradle'; .\gradlew.bat build --console=plain` → `BUILD SUCCESSFUL in 9s`，`build\libs\smfcore-1.0.0.jar` **731910 B**；jar 内确认存在 `com/smf/core/mixin/MultiblockMachinesFusionCasingMixin.class` 2578 B、三份 smfcore 模型/blockstate、两张贴图、`assets/modern_industrialization/models/machine_casing/fusion_casing.json`、`data/smfcore/recipe/fusion_casing.json`，且 `smfcore.mixins.json` 918 B 含新 mixin。
`tools\validate-gt-pack.ps1` → **VALIDATION PASSED**，`Files 1601 / PNGs 1219 / JSONs 235`，唯一警告 `modern_industrialization:item/gravichestplate`。
**字节码核对（重要方法与教训）**：`javap` 在本机拿不到输出（`Get-Command javap` 有结果但调用返回 exit 1 且无输出）→ 改用「把 class 文件按 Latin-1 读成字符串再 `Contains`」的办法核对常量池：在 `MultiblockMachines.class` 里确认 `fusionReactor`、`highlyAdvancedHull` 以及两个 `add(...)` 描述符都在（描述符是独立常量，不含方法名，所以搜 `add(III...` 会失败、要搜 `(III...` 本身）。
已向用户交代两点：① 已用 `highly_advanced_machine_hull` 盖好的聚变堆**不再成型**；② 资源包必须压在 `CTMI.zip` 上面。


---

## b191  2026-11-08 06:42  (tier 1, seq 10124-10130)

**主题**：新任务勘察：`modern_industrialization:heat_exchanger - gtceu:large_brewer`（**仅特异化面**）

【用户原文（m11669）】`modern_industrialization:heat_exchanger - gtceu:large_brewer 仅特异化面`
## MI 侧
`src\generated\resources\...\models\block\heat_exchanger.json`：`casing: "stainless_steel_machine_casing_pipe"`，`default_overlays` = `fluid_auto`/`front`/`front_active`/`item_auto`/`output`，loader `modern_industrialization:machine`。⇒ 只覆盖 front 与 front_active 两张即可，不改模型、不动 casing。
包内现况：`run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization\textures\block\machines\heat_exchanger\` 只有两张，都是 **16×16 静态**（`overlay_front.png` 29925 B MD5 `994AF6C4A51EFC1FDD6DA9AA108E8B85`、`overlay_front_active.png` 28874 B MD5 `2233C0F002703FB7DDA1FC87EC57E71A`），无 mcmeta。
## GT 侧（关键发现）
`large_brewer` 不是 `multiblock/large_brewer`，而是 **gcym 系列**：`.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\textures\block\multiblock\gcym\large_brewer\`。gcym 下 24 台机器**共用同一张 `overlay_front.png`**（24 份里只有 1 个不同 MD5），即那张 5718 B 的通用大屏幕。
```
overlay_front.png                  5718 B  5BA676BE123E0013C65C10C01B160879  16x16  134 不透明 / 52 色调
overlay_front_emissive.png          219 B  74613D1AA8751C3DDF393EC619DB53F8  16x16   18 不透明 /  9 色调
overlay_front_active.png          10058 B  457B96DB54982121C51F2B8456E297D6  16x48  3 帧 / 402 不透明(134/帧) / 97 色调
overlay_front_active_emissive.png   312 B  B4F324B094FACF56C2BA6829ADD2D6D9  16x48  3 帧 / 69 不透明(23/帧) / 17 色调
overlay_front_active.png.mcmeta      87 B  07B653A97921BD9B2022618D01889510  = {"animation":{"frametime":16,"frames":[0,1,2]}}
overlay_front_active_emissive.png.mcmeta 87 B 同一 MD5（内容相同）
overlay_front_paused.png            571 B  CD68D4E068DC5FAA6075D27EB4566D20  16x16  134 不透明 / 43 色调
overlay_front_paused_emissive.png   569 B  FF79D391A4EA1E0BD479E0E4CE95D5DC  16x16   22 不透明 /  8 色调
```
MI 只有 idle/active 两态、没有 paused ⇒ 只用 front+front_emissive 与 front_active+front_active_emissive，**paused 那两张忽略**。
## 拟用工具（复用现成的，不新建脚本）
`tools\build-machine-skins.ps1`（1376 行）已具备所需能力：
- `$GtTextures = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block'`，`$gtDir = Join-Path $GtTextures $spec.GtRoot` ⇒ `GtRoot = 'multiblock/gcym/large_brewer'`；
- `Merge-Emissive`（:867-902）支持**同高**情形（16×48 + 16×48 逐帧叠、16×16 + 16×16 直接叠），正是这里需要的；
- `Mcmeta = 'overlay_front_active.png.mcmeta'` 会复制 GT 的 mcmeta（frametime 16 + frames [0,1,2]，无 interpolate）；
- 表项字段：`Ns` / `GtRoot` / `OutDir` / `Files = @(@{ Out; Src; Md5; Emissive; Mcmeta })`；参照 `'chemical_reactor'`（:498-512）那条的写法。
待写表项（插入到 `chemical_reactor` 之后）：
```powershell
    'heat_exchanger' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/gcym/large_brewer'
        OutDir = 'textures/block/machines/heat_exchanger'
        Files  = @(
            @{ Out = 'overlay_front.png'; Src = 'overlay_front.png'
               Md5 = '5BA676BE123E0013C65C10C01B160879'
               Emissive = 'overlay_front_emissive.png' }
            @{ Out = 'overlay_front_active.png'; Src = 'overlay_front_active.png'
               Md5 = '457B96DB54982121C51F2B8456E297D6'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta' }
        )
    }
```

Open objectives:
1. 给 `tools/build-machine-skins.ps1` 加 `heat_exchanger` 表项并 `-Name heat_exchanger` 实跑，产出 `overlay_front.png`（16×16）与 `overlay_front_active.png`（16×48 + mcmeta），再跑 `tools/validate-gt-pack.ps1`（m11669）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b192  2026-11-08 07:43  (tier 1, seq 10123-10147)

**主题**：`heat_exchanger` 特异化面移植（已完成并交付）

【用户原文（m11669）】`modern_industrialization:heat_exchanger - gtceu:large_brewer 仅特异化面`
## 关键发现：`large_brewer` 属于 gcym 系列
`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/multiblock/gcym/large_brewer/`，而 gcym 下 24 台机器的 `overlay_front.png` **只有 1 个不同 MD5**（即格雷的通用大机器终端屏），不是啤酒机专属。
```
overlay_front.png                  5718 B  5BA676BE123E0013C65C10C01B160879  16x16  134 不透明 / 52 色调
overlay_front_emissive.png          219 B  74613D1AA8751C3DDF393EC619DB53F8  16x16   18 不透明
overlay_front_active.png          10058 B  457B96DB54982121C51F2B8456E297D6  16x48  3 帧 / 402 不透明 / 97 色调
overlay_front_active_emissive.png   312 B  B4F324B094FACF56C2BA6829ADD2D6D9  16x48  3 帧 / 69 不透明
overlay_front_active.png.mcmeta      87 B  07B653A97921BD9B2022618D01889519  {"animation":{"frametime":16,"frames":[0,1,2]}}
overlay_front_paused.png(571 B) / _paused_emissive.png(569 B)  ← MI 无 paused 态，忽略
```
## 做法
给 `tools/build-machine-skins.ps1` 加表项（`GtRoot = 'multiblock/gcym/large_brewer'`），复用其 `Emissive`（同高合成）与 `Mcmeta`（照抄格雷 mcmeta）。**不改模型**：MI `heat_exchanger.json` 本就只有 `front`/`front_active` 两槽，casing 保持 `stainless_steel_machine_casing_pipe`。
产物：`overlay_front.png` 837 B 16×16、`overlay_front_active.png` 1055 B 16×48、mcmeta 87 B。原 29925 / 28874 B 备份到 `%TEMP%\machine-skins-before\pack\...\heat_exchanger\`。
## 技术结论
成品与格雷原图**逐像素 0 差异**，并非合成失败：格雷这张的 emissive 是**同色镂空副本**（如 `(4,4)` 底图 `194,3,2`、emissive 也是 `194,3,2`），发光来自 fullbright 渲染层而非颜色；MI 机器模型无独立 emissive 层，颜色又相同，故结果等于底图本身。表现上这块屏幕是**恒定亮度**，不会在黑暗中自发光。
`VALIDATION PASSED` — Files 1602 / PNGs 1219 / JSONs 235。


---

## b193  2026-11-08 07:43  (tier 1, seq 10151-10211)

**主题**：证实：格雷四台大型锅炉的特化面互不相同

【用户原文（m11735）】`证实一下gtceu:bronze_large_boiler、gtceu:steel_large_boiler、gtceu:titanium_large_boiler、gtceu:tungstensteel_large_boiler是不是用的同一机器特化面`
## 结论：四套独立贴图，只是共用版式
四个模型各自指向自己的目录（`src/generated/resources/.../models/block/machine/<n>_large_boiler.json`）：
```
gtceu:block/multiblock/generator/large_{bronze,steel,titanium,tungstensteel}_boiler/overlay_front*
casing：machine_casing_bronze_plated_bricks / _solid_steel / _stable_titanium / _robust_tungstensteel
```
MD5 全不同（唯一例外：steel 与 titanium 的 idle emissive 同为 `B3DFB896E04BE49C8DA4CAB707BA8C7B`，126 B）：
```
overlay_front.png        bronze 2059 75AE1194… | steel 2048 76C9C7B5… | titanium 2016 6D3F49F5… | tungstensteel 831 F8BD7BC3…
overlay_front_active.png bronze 2100 16x48     | steel 2048 16x16    | titanium 2019 16x16   | tungstensteel 826 16x16
```
- **不透明掩码四者完全相同**（都是 144 个不透明像素、位置逐个一致）；**颜色 110/256 像素不同**，色调数 bronze 17 / steel 12 / titanium 13 / tungstensteel 12。按第 8 行取样：`bronze 171,133,76（土黄）` / `steel 109,105,99（钢灰）` / `titanium 194,156,206（钛紫）` / `tungstensteel 134,141,176（钨蓝）`。
- 只有 bronze 带 `overlay_front_active.png.mcmeta`（`frametime 16, frames [0,1,2]`，16×48 三帧），而**三帧逐像素完全相同**（0/1、1/2、0/2 均 0 px）→ 又是一处 datagen 的死动画；另外三台是 16×16 单帧、无 mcmeta。
⇒ 四台若要移植必须分四次、各取各自目录，不能像 gcym 那 24 台共用。


---

## b194  2026-11-08 07:43  (tier 1, seq 10212-10289)

**主题**：四台大型锅炉：四种火焰色 + 高压两台换灰白脸（已验收交付）

【用户原文（m11756）】`那就可以由我们自己来复用已有的素材了，你说modern_industrialization:large_steam_boiler做的是橙黄火，modern_industrialization:advanced_large_steam_boiler做的是蓝火，modern_industrialization:high_pressure_large_steam_boiler做个红火，modern_industrialization:high_pressure_advanced_large_steam_boiler做个紫火你看怎么样`
【用户原文（m11806，追加纠正）】`需要这么改，因为modern_industrialization:large_steam_boiler与modern_industrialization:advanced_large_steam_boiler的底壳是modern_industrialization:bronze_plated_bricks所以特化面是个土黄脸，然后modern_industrialization:high_pressure_large_steam_boiler和modern_industrialization:high_pressure_advanced_large_steam_boiler底壳是modern_industrialization:clean_stainless_steel_machine_casing，他俩就不能是土黄脸了，得是灰白脸，配色得变一下`
## 四台 MI 锅炉的模型槽位（`src/generated/resources/.../models/block/`）
```
large_steam_boiler                      500 B  casing bronze_plated_bricks          front overlay_front / front_active overlay_front_active
advanced_large_steam_boiler             500 B  同上（字节完全相同）
high_pressure_large_steam_boiler        534 B  casing clean_stainless_steel_machine_casing  → overlay_front_advanced / overlay_front_active_advanced
high_pressure_advanced_large_steam_boiler 534 B 同上
```
## 火焰调色板（`New-FireStrip` 的 `$palettes`，索引 0 = 最靠近底部最热）
```powershell
'orange' = 255,232,138 / 255,168,52  / 232,108,30  / 168,62,20     （原有）
'blue'   = 214,246,255 / 130,198,255 / 74,132,255  / 38,64,198     （原有）
'red'    = 255,226,190 / 255,132,72  / 214,48,32   / 124,20,16     （新增）
'purple' = 246,226,255 / 200,140,255 / 146,76,226  / 74,28,148     （新增）
```
## 新增的脚本能力（都在 `tools/build-machine-skins.ps1`）
1. **`GtDir` 逐文件覆盖源目录**（让同一表项里某张图去隔壁格雷目录取，底图 / emissive / mcmeta 都跟着走）：
```powershell
$fileDir = if ($f.ContainsKey('GtDir')) { Join-Path $GtTextures $f.GtDir } else { $gtDir }
$srcPath = if ($f.ContainsKey('GtSrc')) { Join-Path $GtTextures $f.GtSrc } else { Join-Path $fileDir $f.Src }
$emiPath = Join-Path $fileDir $f.Emissive
$metaSrc = Join-Path $fileDir $f.Mcmeta
```
2. **`Dead = @(...)` 逐文件删除**（带 `Backup-File`，`-WhatIf` 只打印）——`build-gt-pack -Clean` 会从 CTMI 重新拷回，所以每次运行都要再删一遍。
## `'large_boiler'` 表项最终形态
`GtRoot = 'multiblock/generator/large_bronze_boiler'`、`OutDir = 'textures/block/machines/large_boiler'`：
```
overlay_front.png              ← bronze overlay_front        （土黄脸，两台中低压共用）
overlay_front_active.png       ← bronze overlay_front_active （橙火，12 帧）
overlay_front_active_blue.png  ← bronze，Palette blue        （蓝火，12 帧）
overlay_front_stainless.png    ← GtDir=multiblock/generator/large_steel_boiler，Src=overlay_front.png，Md5 76C9C7B51412ACA35F6222E79B982134（灰白脸）
overlay_front_active_red.png      ← GtDir=steel，Src=overlay_front_active.png，Md5 88572B1446257EA8B7EC2C9A6643CD7C，Palette red
overlay_front_active_purple.png   ← 同上，Palette purple
```
火焰窗口 `X0=4 X1=11 Y0=4 Y1=7`、12 帧、`FrameTime 2`。
`ModelFile` 改成数组，三份模型：
```
models/block/advanced_large_steam_boiler.json             517 B  casing bronze_plated_bricks                  front overlay_front            front_active overlay_front_active_blue
models/block/high_pressure_large_steam_boiler.json        532 B  casing clean_stainless_steel_machine_casing  front overlay_front_stainless  front_active overlay_front_active_red
models/block/high_pressure_advanced_large_steam_boiler.json 535 B 同上                                         front overlay_front_stainless  front_active overlay_front_active_purple
```
`Dead`：`overlay_front_advanced.png`（28936 B）与 `overlay_front_active_advanced.png`（28985 B），已备份到 `%TEMP%\machine-skins-before\pack\...\large_boiler\`，包内已删。
`large_steam_boiler` 不写模型（MI 原模型本就指向橙火那张）。
## 验证数据
```
MACHINE SKINS DONE: 13 file(s) written
overlay_front 679 B | overlay_front_active 1528 B | _blue 1533 B | _stainless 660 B | _red 1590 B | _purple 1600 B（mcmeta 各 44 B）
```
- 四张 active 图除火焰窗口外**逐像素 0 差异**；
- `overlay_front_stainless.png` 与格雷 `large_steel_boiler/overlay_front.png` **0 差异**；
- 机身行 y8 取样：土黄 `171,133,76 / 164,123,65 / 171,133,76 / 171,133,76`，灰白 `109,105,99 / 121,117,111 / 133,128,123 / 109,105,99`；
- 火焰帧 0：红 `178,40,27 → 242,125,68 → 255,226,190`，紫 `122,63,188 → 190,133,242 → 246,226,255`；
- **钢锅炉的炉口位置与铜锅炉完全一致（x4..11 / y4..7）**，所以同一套火焰代码直接复用；steel 的 idle emissive 是空图（0 不透明像素）。
- `VALIDATION PASSED` — Files 1605 / PNGs 1220 / JSONs 235（仅 gravichestplate 警告）。纯资源包改动。

Open objectives:
1. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b195  2026-11-08 08:01  (tier 1, seq 10290-10301)

**主题**：四台大型锅炉收尾与汇报（已完结）

最后一轮核对与交付：`overlay_front_stainless.png` 与格雷 `large_steel_boiler/overlay_front.png` 逐像素 0 差异；红/紫两张除火焰窗口（x4..11 / y4..7）外 0 差异；三份模型 `advanced_large_steam_boiler.json`(517 B, casing `bronze_plated_bricks`, front_active `overlay_front_active_blue`) / `high_pressure_large_steam_boiler.json`(532 B, casing `clean_stainless_steel_machine_casing`, front `overlay_front_stainless`, front_active `_red`) / `high_pressure_advanced_large_steam_boiler.json`(535 B, 同 casing，front_active `_purple`)；`overlay_front_advanced.png`(28936 B) 与 `overlay_front_active_advanced.png`(28985 B) 已删并备份。`VALIDATION PASSED — Files 1605 / PNGs 1220 / JSONs 235`。向用户说明钢锅炉那张脸的边框可能比铜的细一档，可再加同色描边。


---

## b196  2026-11-08 08:01  (tier 1, seq 10313-10418)

**主题**：柴油发电机三项改造：勘察 + 实现（已交付，但被用户指出两处错误）

【用户原文（m11846）】
```
modern_industrialization:lv_diesel_generator - gtceu:lv_combustion &
modern_industrialization:mv_diesel_generator - gtceu:mv_combustion &
modern_industrialization:hv_diesel_generator - gtceu:hv_combustion
仅移植顶部top一个面的动画并取消原MI 机器正面纹理渲染（不用mixin），然后这个机器是能用扳手指定IO面的，但是我也不知道这是个物品流体还是能量，需要你去查MI的源码再复用（拷贝也行）现有的资源（跟小机器一样）

modern_industrialization:large_diesel_generator - gtceu:large_combustion_engine 外壳改为服从modern_industrialization:stainless_steel_machine_casing_pipe，仅特化面移植
smfcore:large_gas_generator - gtceu:extreme_combustion_engine 外壳改为服从modern_industrialization:stainless_steel_machine_casing_pipe，仅特化面移植
```
## A. MI 源码结论（IO 面 = 能量输出，槽名是 `output`）
```
SingleBlockSpecialMachines.java:64-80  registerMachine(..., bet -> new GeneratorMachineBlockEntity(bet, "lv_diesel_generator", false, …))
GeneratorMachineBlockEntity.java:78    hasFacing ? new OrientationComponent.Params(true, false, false)
                                                 : OrientationComponent.Params.noFacing(false, false)
                                :171-174 getMachineModelData() 写 orientation.writeModelData(data)
                                :193     EnergyHelper.autoOutput(this, orientation, outputTier, extractable)
```
⇒ `hasFacing=false`、`hasOutput=true`，扳手写的是 `outputDirection`，那一面是**送电**面。
`MachineUnbakedModel.java:99-133` 的 `OverlaysJson` 字段只有 `top/top_active/side/side_active/bottom/bottom_active/front/front_active/left/.../back/.../top_s..top_e/bottom_s..bottom_e/output/item_auto/fluid_auto` —— **没有 `output_energy` 这个键**；模型里那句是 `"output": "…/overlays/output_energy"`（槽名 `output`、贴图名 `output_energy`），`MachineBakedModel.java:157` 里 `sprites[24]` 即 output 槽。
`MachineBakedModel.java:147-151` 缺贴图只跳过、不崩：
```java
var facingDirection = Objects.requireNonNullElse(data.frontDirection, Direction.NORTH);
TextureAtlasSprite sprite = getSprite(sprites, side, facingDirection, false);
if (sprite != null) { quads.add(ModelHelper.bakeSprite(vc, side, sprite, -Z_OFFSET)); }
```
## B. 已写进 `tools/build-machine-skins.ps1` 的三处改动
新增三个 here-string（在 `$largeElectrolyzerModel` 之后、`$Table` 之前）：
```powershell
$dieselGeneratorModel = @'
{
  "casing": "CASING",
  "default_overlays": {
    "output": "modern_industrialization:block/overlays/output",
    "top": "modern_industrialization:block/machines/diesel_generator/overlay_top",
    "top_active": "modern_industrialization:block/machines/diesel_generator/overlay_top_active"
  },
  "loader": "modern_industrialization:machine"
}
'@
$dieselGeneratorModelLv = $dieselGeneratorModel.Replace('CASING', 'lv')      # mv / hv 同理
```
`$largeDieselGeneratorModel` = 同 MI 原模型，`"casing": "stainless_steel_machine_casing_pipe"` ← **用户说这条错了，应为 `titanium_machine_casing_pipe`**，front/front_active 指向 `modern_industrialization:block/machines/large_diesel_generator/overlay_front(_active)`。
`$largeGasGeneratorModel` 同构，front 指向 `smfcore:block/machines/large_gas_generator/overlay_front(_active)`，casing `stainless_steel_machine_casing_pipe`（这条用户没否）。
表项（`$Table` 末尾，`'large_electrolyzer'` 之后）：
```
'diesel_generator'         Ns=modern_industrialization  GtRoot=generators/combustion
                           Files: overlay_top.png(1F7A6D92EE2A1CDEDEDF4D7AADF8B2CA) / overlay_top_active.png(D7485893578F68AD3AC1B65BEE7B98D1 + Mcmeta)
                           Dead : overlay_front.png / overlay_front_active.png / overlay_front_active.png.mcmeta
                           ModelFile: lv/mv/hv_diesel_generator.json
'large_diesel_generator'   GtRoot=multiblock/generator/large_combustion_engine
                           Files: overlay_front(5BA676BE123E0013C65C10C01B160879 + Emissive) /
                                  overlay_front_active(457B96DB54982121C51F2B8456E297D6 + Emissive + Mcmeta)
'large_gas_generator'      Ns=smfcore  GtRoot=multiblock/generator/extreme_combustion_engine  （两张源文件 MD5 与上一项完全相同）
```
## C. 产物与实测
```
machines/diesel_generator/     overlay_top.png 229 B 16x16（两段 6x12 灰白通气格栅，9 色 51..229）
                               overlay_top_active.png 285 B 16x32（2 帧，帧间差 36 px）
                               overlay_top_active.png.mcmeta 71 B {"animation":{"frametime":4,"interpolate":true}}
                               overlay_side.png / overlay_side_active.png 保留未动（无人引用）
machines/large_diesel_generator/   overlay_front 837 B 399E7733BB9D41C306B03BEC7CBC1806
                                   overlay_front_active 1055 B 05301F247EC730F4FE63E7E9AF32CEA1 + mcmeta 87 B
smfcore/.../large_gas_generator/   同上两个 MD5（与 heat_exchanger 那张 GT 大屏完全相同）
```
`overlay_top.png` 与 `overlay_top_active.png` 逐像素与格雷源 **0 差异**。资源包里已无任何 json 引用被删的 `machines/diesel_generator/overlay_front`。`VALIDATION PASSED — Files 1613 / PNGs 1222 / JSONs 240`。

## D. 用户指出的两个错误（待修，m11970 原文）
```
两个错误：1、modern_industrialization:large_diesel_generator底壳应为modern_industrialization:titanium_machine_casing_pipe
2、modern_industrialization:lv_diesel_generator、modern_industrialization:mv_diesel_generator、modern_industrialization:hv_diesel_generator在消耗燃液产生电量（工作）时顶部纹理仍保持静止无动画
```
错误 1 改法：`$largeDieselGeneratorModel` 里 `"casing": "stainless_steel_machine_casing_pipe"` → `"titanium_machine_casing_pipe"`。
错误 2 待查方向：贴图与 mcmeta（frametime 4 + interpolate、2 帧、帧间 36 px 差）都已就位，怀疑是**机器端从未把 `active` 报给客户端** —— 需核对 `GeneratorMachineBlockEntity.getMachineModelData()`（:171-174 一带）是否写了 `data.active = isActiveComponent.isActive`，以及 `IsActiveComponent` 变化时是否 `machine.sync()`；另外 `MachineBakedModel.getSprite` 对 UP 面 `spriteId = (facing2D + 4) * 2 = 12`，`isActive` 时 `+1 = 13` → `select(top_n_active, top_n, top_active, top)`，这条链路本身是对的。

Open objectives:
1. 修上述两个错误（m11970），重跑 `tools/build-machine-skins.ps1 -Name diesel_generator` / `-Name large_diesel_generator` + `tools/validate-gt-pack.ps1`。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b197  2026-11-08 11:52  (tier 1, seq 10419-10429)

**主题**：柴油发电机三项改造汇报（已完结）

已向用户交付并说明：MI 源码确认 IO 面是**能量输出**（`GeneratorMachineBlockEntity` 用 `noFacing(false, false)`，扳手写 `outputDirection`，`EnergyHelper.autoOutput`），槽名是 `output`（不是 `output_energy`）；lv/mv/hv 只移植 `top`/`top_active`（16×16 + 16×32 两帧，mcmeta `frametime 4, interpolate`），模型里删掉 `front`/`front_active` 两个键（MI 缺贴图只是跳过、不崩），`output` 指向 `overlays/output`；`large_diesel_generator` 与 `smfcore:large_gas_generator` 仅移正面（GT 两张源 MD5 相同 `399E7733` / `05301F24`）。`VALIDATION PASSED — Files 1613 / PNGs 1222 / JSONs 240`。


---

## b198  2026-11-08 11:52  (tier 1, seq 10435-10526)

**主题**：柴油发电机两处纠错（casing + 顶部动画不播）

## 错误 1：`large_diesel_generator` 底壳
`tools/build-machine-skins.ps1` 的 `$largeDieselGeneratorModel` 里 `"casing": "stainless_steel_machine_casing_pipe"` → **`titanium_machine_casing_pipe`**，同时改写上方注释（「MI 的大型柴油发电机本就是钛壳多方块，控制器改用钛管道机壳与四周墙体一致」）。`$largeGasGeneratorModel` 保持不锈钢（用户 m11846 原话）。
## 错误 2：顶部纹理运行时静止 —— 根因是 MI 渲染器根本不画
MI 的特化面分两条路：
```java
// MachineBakedModel.java:148（方块模型，空闲态）
TextureAtlasSprite sprite = getSprite(sprites, side, facingDirection, false);   // isActive 恒 false
// MachineBlockEntityRenderer.java:100（BER，运行态）
TextureAtlasSprite sprite = model == null ? null : MachineBakedModel.getSprite(model.getSprites(casing), d, facing, true);
```
但 BER 一进门就挡住了无朝向机器：
```java
// MachineBlockEntityRenderer.java:84-87（getCachedQuad 开头）
var facing = data.frontDirection;
if (data.frontDirection == null) { return null; }
```
三台柴油发电机用 `OrientationComponent.Params.noFacing(false, false)`（`GeneratorMachineBlockEntity.java:78`）⇒ `frontDirection` 恒 null ⇒ `_active` 贴图从未被绘制。`isActive` 本身没问题：`IsActiveComponent.updateActive` 变化时 `be.sync(false)`（`IsActiveComponent.java:35-38`），客户端能拿到 `data.isActive = true`。
## 修法：新增客户端 mixin
`src/main/java/com/smf/core/mixin/MachineBERFrontlessActiveMixin.java`（新建，3315 B）：
```java
@Mixin(MachineBlockEntityRenderer.class)
public abstract class MachineBERFrontlessActiveMixin {
    @Shadow private MachineBakedModel model;

    @Inject(method = "getCachedQuad", at = @At("HEAD"), cancellable = true)
    private void smfcore$activeOverlaysWithoutFacing(MachineModelClientData data, Direction side,
            CallbackInfoReturnable<BakedQuad> cir) {
        if (data.frontDirection != null || this.model == null) { return; }   // 有朝向的仍走 MI 缓存路径
        TextureAtlasSprite sprite = MachineBakedModel.getSprite(this.model.getSprites(data.casing), side,
                Direction.NORTH, true);
        if (sprite == null) { cir.setReturnValue(null); return; }
        cir.setReturnValue(ModelHelper.bakeSprite(new QuadBakingVertexConsumer(), side, sprite,
                -2 * MachineBakedModel.Z_OFFSET));
    }
}
```
理由：方块模型自己就用 `Objects.requireNonNullElse(data.frontDirection, Direction.NORTH)` 兜底，BER 也照此对齐；模型没声明的槽仍解析为 null，所以只多画顶面 `top_active`（`getSprite` 对 UP 面 `(2+4)*2+1 = 13`，`MachineUnbakedModel.java` 第 174 行 `select(top_n_active, top_n, top_active, top)`）。
已登记进 `src/main/resources/smfcore.mixins.json` 的 **`client`** 段（`MachineEnergyLevelModelDataMixin` 之后，文件 956 B）。
## 验证
`gradlew build` → `BUILD SUCCESSFUL in 4s`；jar 内 `MachineBERFrontlessActiveMixin.class` 3315 B；MI 2.5.6 运行时 jar（`D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\...jar`）的 `MachineBlockEntityRenderer.class` 里 `getCachedQuad` / `frontDirection` / `quadCache` / `getSprites` / 字段 `model` 均已确认存在（用 Latin-1 串扫描 class 文件的做法，`javap` 在本机不可用）。`large_diesel_generator.json` 已重写为 `titanium_machine_casing_pipe`。`VALIDATION PASSED — Files 1613 / PNGs 1222 / JSONs 240`。
已告知用户：这次动了 Java，**F3+T 不够，需要重启客户端**；若顶部仍不动说明注入没打上，备选是把 `overlay_top.png` 本身做成循环动画（代价是停机也转）。


---

## b199  2026-11-08 11:52  (tier 1, seq 10528-10578)

**主题**：三台蒸汽轮机 + 大型蒸汽轮机特化面（已完成并验证）

【用户原文（m12065）】
```
modern_industrialization:lv_steam_turbine - gtceu:lv_steam_turbine &
modern_industrialization:mv_steam_turbine - gtceu:mv_steam_turbine &
modern_industrialization:hv_steam_turbine - gtceu:hv_steam_turbine
格雷的应该只有一个动画面，把那个面移植到MI的正面即可，在机器工作时确保动画正常播放，此外这个机器也支持扳手设置IO面，你懂的，这个也要处理一下

modern_industrialization:large_steam_turbine - gtceu:steam_large_turbine 仅特化面，对于modern_industrialization:plasma_turbine我有一些其他想法，请稍等，先落地其他
```
## A. 三台小型蒸汽轮机
MI 模型（`src/generated/resources/.../models/block/lv_steam_turbine.json` 349 B，mv/hv 同构）：
```json
{ "casing": "lv",
  "default_overlays": { "front": ".../machines/steam_turbine/overlay_front",
                        "front_active": ".../machines/steam_turbine/overlay_front_active",
                        "output": "modern_industrialization:block/overlays/output_energy" },
  "loader": "modern_industrialization:machine" }
```
`SingleBlockSpecialMachines.java:161-174 registerSteamTurbine(CableTier tier, int eu, int fluidCapacity)` 里 `new GeneratorMachineBlockEntity(bet, id, true, …)` → **hasFacing = true**，所以 `front_active` 由 BER 正常绘制，不需要额外处理动画。
GT 侧（`generators/steam_turbine/`，Refreshed 与 GregTech-Modern 两树逐字节相同）：
```
overlay_side.png                471 B  16x16  单帧  MD5 A676D51808EDDF80ADC1BC3080242D1C   148 不透明
overlay_side_active.png         802 B  16x64  4 帧  MD5 EA9DA2366336C2B9E4F9406596665BDD   每帧 148 不透明
overlay_side_active.png.mcmeta   47 B  MD5 01DEAC5427CA3F13AFBC7C7172DA5DE1  {"animation":{"frametime":1}}
```
注意：`generators/gas_turbine/` 与 `steam_turbine/` 的三张文件 **MD5 完全相同**（格雷共用一张转子图）。GT 把它贴在侧面，MI 只画正面 ⇒ 按用户要求搬到 front/front_active。
`output` 槽从 `overlays/output_energy` 改为小机器共用的 **`modern_industrialization:block/overlays/output`**（管口 + 红环 16×96 六帧），与其它单方块机器一致。
## B. 大型蒸汽轮机
MI 模型 `large_steam_turbine.json`（530 B）用 `casing: clean_stainless_steel_machine_casing`，`front` = `.../steam_turbine/overlay_front_large`、`front_active` = `.../overlay_front_active_large`，另有 fluid_auto/item_auto/output —— **不改模型**，只原地覆盖这两张贴图。
GT `multiblock/generator/large_steam_turbine/`（Refreshed 树**没有** multiblock 目录，必须用 GregTech-Modern）：
```
overlay_front.png                  2023 B  16x16  196 不透明  MD5 E00284424687C72CC798F8AD7D851E8B
overlay_front_emissive.png          126 B  16x16    0 不透明  MD5 B3DFB896E04BE49C8DA4CAB707BA8C7B  ← 空
overlay_front_active.png           2221 B  16x64  4 帧 784 不透明  MD5 EBDDFA0DA0DCDC6E2B98DB90172DE5D6
overlay_front_active_emissive.png   328 B  16x64  4 帧 240 不透明  MD5 30E39C9D48970B878D72EB1329CECE6E
overlay_front_active.png.mcmeta      43 B  MD5 BB803E645E3793A75B91724AB18A340D  {"animation":{"frametime":2}}
overlay_front_paused.png(411 B) / _paused_emissive.png(190 B)  ← MI 无 paused 态，跳过
```
## C. 落地方式（`tools/build-machine-skins.ps1`，未新建脚本）
新增 here-string `$steamTurbineModel`（`"casing": "CASING"` 占位）+ `.Replace('CASING','lv'/'mv'/'hv')` 得 `$steamTurbineModelLv/Mv/Hv`，插在 `$Table` 之前；表尾（`'large_gas_generator'` 之后）新增两条：
```
'steam_turbine'        Ns=modern_industrialization  GtRoot=generators/steam_turbine
                       OutDir=textures/block/machines/steam_turbine
                       Files: overlay_front.png       <- overlay_side.png        A676D518…（无 Emissive）
                              overlay_front_active.png <- overlay_side_active.png EA9DA236… + Mcmeta overlay_side_active.png.mcmeta
                       ModelFile: lv/mv/hv_steam_turbine.json（Literal，casing 各档，output -> overlays/output）
'large_steam_turbine'  Ns=modern_industrialization  GtRoot=multiblock/generator/large_steam_turbine
                       OutDir=textures/block/machines/steam_turbine
                       Files: overlay_front_large.png        <- overlay_front.png + Emissive overlay_front_emissive.png  E0028442…
                              overlay_front_active_large.png  <- overlay_front_active.png + Emissive overlay_front_active_emissive.png + Mcmeta  EBDDFA0D…
```
## D. 验证数据
```
MACHINE SKINS DONE: 6 file(s) written（steam_turbine）/ 3 file(s)（large_steam_turbine）
逐像素比对：small front 0 / small front_active 0 / large front 0 / large front_active 0（与 GT 源完全一致）
小轮机 4 帧各自 148 不透明；相邻帧变化 25 / 24 / 22 / 20 px（转子在转）
大轮机 4 帧各自 196 不透明
mcmeta：小 47 B frametime 1；大 43 B frametime 2（都是 GT 原样）
small idle vs active frame 0 有 121 px 不同（换帧时会「亮起」，符合工作态）
lv_steam_turbine.json 内容确认：casing lv，front/front_active 指向 machines/steam_turbine/overlay_*，output = overlays/output
pack large_steam_turbine.json 未被改写（casing 仍是 clean_stainless_steel_machine_casing）
VALIDATION PASSED — Files 1616 / PNGs 1222 / JSONs 243（仅 gravichestplate 警告）
```
全部是资源包改动（只有三个新模型 JSON），**F3+T 即可，不需要重启**。
【PowerShell 坑】ASCII 预览循环里用了 `$l=[int](...)` 给亮度，把保存位图的 `$L`（大小写不敏感）覆盖成 Int32 → `[System.Int32] 不包含名为 GetPixel 的方法`，整段预览失败。位图变量一律用 `$bmpX` 之类不会撞名的名字。

Open objectives:
1. `modern_industrialization:plasma_turbine` —— 用户 m12065 明确说「我有一些其他想法，请稍等」，**暂勿动手**。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b200  2026-11-08 16:35  (tier 1, seq 10527-10581)

**主题**：三台蒸汽轮机 + 大型蒸汽轮机（已交付）

- MI 三台小轮机 `SingleBlockSpecialMachines.java:161-174 registerSteamTurbine(...)` 用 `GeneratorMachineBlockEntity(bet, id, true, …)` ⇒ `hasFacing = true`，`front_active` 由 BER 正常绘制，**无需 mixin**。
- 格雷转子图在 `generators/steam_turbine/`：`overlay_side.png` 471 B 16×16 MD5 `A676D51808EDDF80ADC1BC3080242D1C`；`overlay_side_active.png` 802 B 16×64 四帧 MD5 `EA9DA2366336C2B9E4F9406596665BDD` + mcmeta 47 B `{"animation":{"frametime":1}}`（`generators/gas_turbine/` 三张 MD5 完全相同）。按用户要求搬到 MI 的 `front`/`front_active`，`output` 改成小机器共用的 `overlays/output`。
- `large_steam_turbine` 只覆盖 `overlay_front_large.png`（16×16，GT `E00284424687C72CC798F8AD7D851E8B`，emissive 空图）与 `overlay_front_active_large.png`（16×64 四帧，GT `EBDDFA0DA0DCDC6E2B98DB90172DE5D6` + emissive + mcmeta frametime 2），模型不动。
- 验证：四张与 GT 源逐像素 0 差异；小轮机每帧 148 不透明、相邻帧差 25/24/22/20 px；idle 与 active 帧 0 差 121 px。`VALIDATION PASSED — Files 1616 / PNGs 1222 / JSONs 243`。纯资源包改动，F3+T 生效。


---

## b201  2026-11-08 16:35  (tier 1, seq 10589-10658)

**主题**：`plasma_turbine` 特化面：需求与全部勘察数据（**当前任务**）

【用户原文（m12124，逐条）】
```
我把这个特化面拆成三个部分：上面板，下面版，日字边框
上面版的外框部分取modern_industrialization:plasma_handling_iridium_machine_casing的底壳颜色（青绿，铱色）绿色动画部分保持动画不变，颜色变为rgb循环，下面版的外框部分取modern_industrialization:plasma_handling_iridium_machine_casing的底壳颜色（青绿，铱色），内部交替的部分（除边框外中心部分）颜色变为rgb循环（但不要变亮暗交替的设计），日字边框跟随modern_industrialization:plasma_handling_iridium_machine_casing的有动画部分的颜色，inactive（青蓝、蓝）和active（rgb循环）都是

根据以上来制作modern_industrialization:plasma_turbine的特化面，最终的效果是：（inactive/idle）modern_industrialization:plasma_handling_iridium_machine_casing外框底色->上面版外框&下面版外框，上面版内部黑色，下面版为天蓝+深蓝交替，日字边框为跟随modern_industrialization:plasma_handling_iridium_machine_casing的有动画部分的颜色，inactive（青蓝、蓝）；（active）上面版边框和内黑主体不变，动画部分格子形状等都不变，仅颜色rgb循环，下面版外框不变，内部交替的部分依然保持明暗交替但颜色变为rgb循环，日字边框跟随modern_industrialization:plasma_handling_iridium_machine_casing的active动画部分一起变色即可
```
## MI 侧事实
`MultiblockMachines.java:690` `MachineRegistrationHelper.addMachineModel("plasma_turbine", "steam_turbine", MachineCasings.PLASMA_HANDLING_IRIDIUM, true, false, false);`；`:538-547` 注册 `GeneratorMultiblockBlockEntity`。模型（`src/generated/resources/.../models/block/plasma_turbine.json` 544 B）：
```json
{ "casing": "plasma_handling_iridium_machine_casing",
  "default_overlays": { "fluid_auto": ".../overlays/fluid_auto",
                        "front": ".../machines/steam_turbine/overlay_front_iridium",
                        "front_active": ".../machines/steam_turbine/overlay_front_active_iridium",
                        "item_auto": ".../overlays/item_auto",
                        "output": ".../overlays/output_iridium" },
  "loader": "modern_industrialization:machine" }
```
源文件（`.refer/Modern-Industrialization-1.21.x/src/main/resources/assets/modern_industrialization/textures/block/machines/steam_turbine/`）：
```
overlay_front_iridium.png              16x16   28961 B  MD5 DB5F6BC00C73D143F4D7920BC840093F  alpha 全 255
overlay_front_active_iridium.png       16x64   29218 B  MD5 BD71F33C6BB893515099DE300BAAC49B  4 帧
overlay_front_active_iridium.png.mcmeta        45 B     MD5 E290C210ABC9AC9BC42FC8315B1AE534  {"animation":{"frametime":2}}
```
idle 只有 8 个色调（按亮度升序）：`89,84,117` / `98,101,125` / `108,118,134` / `138,144,155` / `159,163,169` / `185,187,190` / `213,214,214` / `234,235,235`（**没有任何绿色**）；active 四帧色调集合与 idle 完全相同（帧间只有 24–56 px 位移）。
idle 索引图（0 最暗 … 7 最亮）—— **这就是「日」字形**：
```
7776655555566777      row0  外框高光
7111111111111117      row1  外框暗线
7210000000000127      row2  上窗口顶部黑带
7201553113551027      row3  ┐
7205553125555027      row4  ├ 上面板（cols 3..12）
7205553025555027      row5  │
7203552012333027      row6  ┘
7201221630011027      row7  ┐ 中央横条（日字中间那笔）
6201100361221026      row8  ┘
6203332102553026      row9  ┐
5205555203555025      row10 ├ 下面板（cols 3..12）
5205555213555025      row11 │
6201553113551026      row12 ┘
5210000000000125      row13 下窗口底部黑带
5111111111111115      row14 外框暗线
4334344444434334      row15 外框底光
```
idle↔active 帧 0 的差异掩码（X = 会动）：
```
----------------
----------------
----------------
----XX-XXXXX----
---XX-XXXXXXX---
---X--XXXXX-X---
-----XXXXXXX----
---XXXX--XXXX---
---XXXX--XXXX---
----XXXXXXX-----
---X-XXXXX--X---
---XXXXXXX-XX---
----XXXXX-XX----
----------------
----------------
----------------
```
⇒ 动画区 = rows 3..12 / cols 3..12（正好两块窗口）。

## 参考色：`plasma_handling_iridium_machine_casing`
包内 `run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/block/`：
- 底壳 `plasma_handling_iridium_machine_casing.png` 361 B 16×16，**12 色**：9 档青绿 `61,102,89` / `74,122,107` / `87,144,126` / `99,164,143` / `111,185,161` / `124,206,180` / `136,226,197` / `144,239,209` / `153,254,222`，加 3 档青蓝 `173,213,255`(16px) / `175,233,255`(16px) / `177,253,255`(12px)（**这 44 px 就是「有动画部分」的 idle 颜色**）。
- `plasma_handling_iridium_machine_casing_active.png` **940 B，16×80 = 5 帧**，MD5 `4831E46B89E7B4A660BA1569AC6C70A1`，mcmeta `{"animation":{"interpolate":true,"frametime":20}}`。每帧在青绿底上换一组 RGB 色（×16 / ×16 / ×12 px）：
```
f0 品红  204,102,170 / 230,115,191 / 255,128,212
f1 橙红  204,131,115 / 230,148,130 / 255,164,144
f2 青绿  113,198,204 / 127,222,230 / 141,247,255
f3 蓝    87,120,204  / 98,135,230  / 109,150,255
f4 紫    121,98,204  / 136,111,230 / 151,123,255
```
（另有 `_ctm.png` 775 B、`_active_ctm.png` 2981 B + mcmeta。）

## 参考过的其它线索（都不采用）
- 格雷没有单方块 plasma turbine；`gtceu:plasma_large_turbine` 的正面是 gcym 共用的大屏幕 `multiblock/gcym/large_brewer/overlay_front.png` 5718 B MD5 `5BA676BE123E0013C65C10C01B160879`（52 色，无绿）。
- MI 的 IO 面 `overlays/output_iridium.png` 28724 B 未动（用户没提）。

## 已做的设计决策（写进脚本注释）
- 保留 MI 的**格子形状**（「动画部分格子形状等都不变」），只按区域重新上色；区域划分：`frame`(日字边框) / `panel`(两个面板的 1px 外框→铱青绿) / `upper`(上面板 10×4) / `lower`(下面板 10×4)，具体由 `Set-Region` 划定：
  `Set-Region 0 0 15 15 0`（整体先当 frame）→ `Set-Region 2 2 13 6 1` + `Set-Region 3 3 12 6 2`（上面板）→ `Set-Region 2 9 13 13 1` + `Set-Region 3 9 12 12 3`（下面板）。
- idle：日框按亮度映射到 `48,92,140` / `96,160,210` / `173,213,255` / `177,253,255`；panel 框映射到 teal 三档；上面板背景纯黑、格子用 `153,254,222`（绿）；下面板亮格 `135,206,250`（天蓝）、暗底 `16,40,110`（深蓝）。
- active：**5 帧、frametime 10、不 interpolate**（帧内有格子位移，插值会糊）；每帧取上面 `$HueCycle` 的一组 RGB；日框与 panel 框逐帧换色；上面板格子与下面板亮格用该帧亮色，下面板暗格用该帧暗色 ×0.55（保住明暗交替）。


---

## b202  2026-11-08 16:35  (tier 1, seq 10661-10663)

**主题**：新脚本首次运行失败（待修）

- 新建 `tools/build-plasma-turbine-face.ps1`（约 360 行，参数 `-Name` / `-WhatIf`，源 MD5 钉死，备份 `%TEMP%\plasma-turbine-before\pack\<ns>\<rel>`，`Save-Png` 先存 %TEMP% 再 Move-Item，校验：日框青色像素数、上面板黑底与格子数、下面板明暗交替、5 帧日框颜色必须互不相同）。
- 运行报错：
```
build-plasma-turbine-face.ps1 : Unable to index into an object of type System.Int32.
    + FullyQualifiedErrorId : CannotIndex  [exit code: 1]
```
  根因：`$Region = New-Object 'int[,]' $Size, $Size` 没有真正得到二维数组（`$Region` 变成 Int32）。**已在本机验证 `$Region = [int[,]]::new($Size, $Size)` 可用**（`$t=[int[,]]::new(4,4); $t[1,2]=7` 正常）→ 改成这一行即可。
- 另一个坑：语法检查时直接把 `$errs=$null` 传 `[ref]` 会打出几百条空的 `PARSE: 行号:` 假错误；正确写法是先 `$tokens=$null; $errs=$null`，再 `[System.Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$errs)`。

Open objectives:
1. 修 `tools/build-plasma-turbine-face.ps1` 的 `$Region` 构造 → `-WhatIf` → 实跑 → 目视校对 ASCII → `tools/validate-gt-pack.ps1` → 向用户汇报（m12124）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\gradle'`（实际为 `D:\.env\.gradle`）；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1616 / PNGs 1222 / JSONs 243`）。


---

## b203  2026-11-08 16:56  (tier 1, seq 10660-10666)

**主题**：plasma 面脚本首次运行失败

（接 b202）修 `$Region` 后仍报 `Unable to index into an object of type System.Int32.`；`[int[,]]::new(4,4); $t[1,2]=7` 在本机实测可用。语法检查 `[Parser]::ParseFile` 若直接把未初始化的 `$errs` 传 `[ref]` 会打出几百条空消息的假错误——必须先 `$tokens=$null; $errs=$null`。


---

## b204  2026-11-08 16:56  (tier 1, seq 10670-10814)

**主题**：plasma_turbine 特化面：脚本落地 + 三次返工（当前已交付但形状做错）

## 脚本 `tools/build-plasma-turbine-face.ps1`（约 360 行，`-Name` / `-WhatIf`）
- 表 `$Table['plasma_turbine']`：`IdleSrc='machines/steam_turbine/overlay_front_iridium.png'` MD5 `DB5F6BC00C73D143F4D7920BC840093F`、`ActiveSrc='..._active_iridium.png'` MD5 `BD71F33C6BB893515099DE300BAAC49B`、`OutDir='modern_industrialization:textures/block/machines/steam_turbine'`、`OutIdle`/`OutActive` 同名写回、`CellCut=150.0`（**后证明这条阈值思路是错的**）。
- 区域划分（`$Region = [int[,]]::new($Size,$Size)`，`Set-Region X0 Y0 X1 Y1 Id`）：`Set-Region 0 0 15 15 0`（整体先当日字框）→ `Set-Region 2 2 13 6 1` + `Set-Region 3 3 12 6 2`（上面板外框 + 内部）→ `Set-Region 2 9 13 13 1` + `Set-Region 3 9 12 12 3`（下面板）。
- 常量：`$TealDark=@(74,122,107)` `$TealMid=@(111,185,161)` `$TealBright=@(153,254,222)`；`$LowerSkyIdle=@(135,206,250)` `$LowerDeepIdle=@(16,40,110)`；`$HueCycle` 五组（品红 `204,102,170`/`230,115,191`/`255,128,212`、橙红 `204,131,115`/`230,148,130`/`255,164,144`、青 `113,198,204`/`127,222,230`/`141,247,255`、蓝 `87,120,204`/`98,135,230`/`109,150,255`、紫 `121,98,204`/`136,111,230`/`151,123,255`），全部取自 `plasma_handling_iridium_machine_casing_active.png`。
- 基础设施：`Read-Bitmap`（`[System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)`）、`Mix-Channel`、`Save-Png`（先存 `%TEMP%` 再 `Move-Item`）、`Backup-File -Path -Relative` → `%TEMP%\plasma-turbine-before\pack\<ns>\<rel>`（已存在则不覆盖）。

## 四个 PowerShell 5.1 坑（都踩过并修好）
1. **`New-Object 'int[,]' $Size, $Size` 返回的是标量 Int32**，不是二维数组 → `$Region[$x,$y]` 报 `Unable to index into an object of type System.Int32`。改用 `$Region = [int[,]]::new($Size, $Size)`。
2. **`$region` 与 `$Region` 大小写不敏感撞名**，`$region = $Region[$x, $y]` 一赋值就把数组覆盖成 Int32 → 同一句报错。全部改名 `$regionId`。
3. **换行分隔的嵌套 `@()` 会被展开拍平**：`@( @(48,92,140) \n @(96,160,210) )` 的 `Count` 是 6、`[1]` 是整数 92；必须写成逗号分隔 `@( @(48,92,140), @(96,160,210) )`。`$FrameIdle` 与 `$HueCycle` 都因此出错。
4. **`Scale-Colour` 返回 `[System.Drawing.Color]`** 而别处都是 `@(r,g,b)` 三元组 → `$colour[0]` 报 `Unable to index into an object of type System.Drawing.Color`。改成返回三元组。

## 帧数/节奏的三次调整
- 先做 5 帧 `frametime 10`；再改 40 帧 `frametime 2`（想让转子按 MI 原速 4 帧×2 tick 转、色相每 8 帧一换）；最后定为 **5 帧 `frametime 20` + `interpolate: true`**，与 `plasma_handling_iridium_machine_casing_active` 的 5 帧 / frametime 20 / interpolate 完全同拍，好让日字框与机壳一起变色。
- 交付态产物：`overlay_front_iridium.png` 270 B 16×16、`overlay_front_active_iridium.png` 684 B 16×80（5 帧）、`.png.mcmeta` 44 B = `{"animation":{"frametime":20,"interpolate":true}}`。
- 校验：全树只有 `plasma_turbine.json` 引用这两张图；`VALIDATION PASSED — Files 1616 / PNGs 1222 / JSONs 243`；`build-plasma-turbine-face.ps1` 已加进 `tools/build-gt-pack.ps1` 的 `[post]` 列表（第 258 行）。

## 当时的实现（后来被用户否掉）
`Get-IdleFrameColour` / `Get-HueFrameColour` / `Get-TealColour` 都是**按亮度阈值**选 3–4 个离散色；`Test-Cell`（`lum >= 150`）把像素二值化成「格子/背景」，上窗口非格子一律写纯黑、下窗口非格子写深蓝。active 也用 idle 的掩码（因为 MI 自己的 active 帧是**实心光斑**，阈值化后下窗口完全没有明暗交替）。
后果：8 个色调被压成 2–4 个，MI 原本靠色调层次表达的浮雕与格子内部渐变全没了 —— 这就是用户说的「形状变了」。

Open objectives:
1. **把特化面改成真正的「逐位置换色」**（用户 m12334）：不再做任何阈值二值化，按源图的 8 个色调逐格映射到各区域的 8 阶渐变，保住形状与明暗层次（进行中，见下一条）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1616 / PNGs 1222 / JSONs 243`）。


---

## b205  2026-11-08 16:56  (tier 1, seq 10816-10819)

**主题**：用户否决 + 正在做的重写

【用户原文（m12334）】`要不你自己比对一下制作的结果，这还是一个东西吗？文本化像素都不会是一种东西，其实我让你做的就是各个位置的换色我并没有让你改变任何形状，你在干什么`
## 根因（已定位）
不是「颜色选错」，是**形状被改**：阈值二值化把源图 8 个色调塌成 2–4 个（上窗口非格子强制纯黑、下窗口只剩两色、日字框 8 档变 4 档），MI 靠色调层次画出来的浮雕、格子内部渐变、边框光影全部消失。
## 正确做法（正在改 `tools/build-plasma-turbine-face.ps1`）
**逐像素色调索引 + 每区域一条等长渐变**，即纯调色板替换：
```powershell
function Get-ToneIndex {          # 按亮度找该像素在源调色板里的档位
    param($Pixel, [object[]] $Palette)
    $lum = (0.299 * $Pixel.R) + (0.587 * $Pixel.G) + (0.114 * $Pixel.B)
    $best = 0; $bestDelta = [double]::MaxValue
    for ($i = 0; $i -lt $Palette.Count; $i++) { $c = $Palette[$i]
        $delta = [math]::Abs(((0.299 * $c[0]) + (0.587 * $c[1]) + (0.114 * $c[2])) - $lum)
        if ($delta -lt $bestDelta) { $bestDelta = $delta; $best = $i } }
    return $best }

function New-Ramp {              # 两色之间等分成 $ToneCount 档
    param($From, $To, [int] $Steps)
    $ramp = @()
    for ($i = 0; $i -lt $Steps; $i++) { $t = 0.0; if ($Steps -gt 1) { $t = $i / ($Steps - 1.0) }
        $ramp += ,@((Mix-Channel $From[0] $To[0] $t), (Mix-Channel $From[1] $To[1] $t), (Mix-Channel $From[2] $To[2] $t)) }
    return ,$ramp }
```
- `$srcPalette` = 源图去重后的色调，按 `Lum` 排序（用 `[pscustomobject]@{R;G;B;Lum}` + `Sort-Object Lum`，**不能**用 `Sort-Object { }` 脚本块，PS 5.1 会静默不排序），`$ToneCount = $srcPalette.Count`（实测 8），少于 4 则 throw。
- 四条 ramp（`$idleRamps` 按 regionId 索引：0 日字框 / 1 面板框 / 2 上窗口 / 3 下窗口）：
  `New-Ramp (48,92,140) (177,253,255)`、`$rampTeal = New-Ramp $TealDark $TealBright`、`New-Ramp (0,0,0) $TealBright`、`New-Ramp $LowerDeepIdle $LowerSkyIdle`，步数全部 `$ToneCount`。
- idle 循环体已改成三行：
```powershell
            $tone = Get-ToneIndex $src $srcPalette
            $colour = $idleRamps[$regionId][$tone]
            $outIdle.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $colour[0], $colour[1], $colour[2]))
```
- active 每帧按色相建四条同类 ramp（`$hueRamps`，面板框仍用 `$rampTeal` 不变），循环体同构，只是 `$hueRamps[$regionId][$tone]`；`$cells` 统计改成「region 2/3 且 tone 为最亮档」的像素数。
- 已删除 `Get-IdleFrameColour` / `Get-HueFrameColour` / `Get-TealColour` / `Test-Cell` 四个函数。
## 还没做
- 验证段仍是旧的阈值式计数（`$frameCyan` / `$upperBlack` / `$upperCells` / `$lowerLight` / `$lowerDeep` 依赖 `lum` 阈值），需要改成**结构保真**校验：每区域「源色调数 == 输出色数」（防塌陷）、输出亮度随源色调单调不降、上窗口 tone0 像素仍为纯黑、active 5 帧日字框取色互不相同。
- 然后 `-WhatIf` → 实跑 → ASCII 对照源图 → `tools/validate-gt-pack.ps1` → 汇报。

Open objectives:
1. 完成上述重写与校验，重新产出 `overlay_front_iridium.png` / `overlay_front_active_iridium.png`（m12334）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1616 / PNGs 1222 / JSONs 243`）。


---

## b206  2026-11-08 17:00  (tier 1, seq 10820-10878)

**主题**：plasma 特化面改成「纯调色板替换」并验收（当前已完成）

## 最终实现（`tools/build-plasma-turbine-face.ps1`，约 400 行，`-Name` / `-WhatIf`）
核心是**逐像素查色调档位、再查该区域的等长渐变**，不做任何阈值/二值化：
```powershell
function Get-ToneIndex {      # 用亮度在源调色板里找档位（源图正好 8 色，实为精确命中）
    param($Pixel, [object[]] $Palette)
    $lum = (0.299 * $Pixel.R) + (0.587 * $Pixel.G) + (0.114 * $Pixel.B)
    $best = 0; $bestDelta = [double]::MaxValue
    for ($i = 0; $i -lt $Palette.Count; $i++) { $c = $Palette[$i]
        $delta = [math]::Abs(((0.299 * $c[0]) + (0.587 * $c[1]) + (0.114 * $c[2])) - $lum)
        if ($delta -lt $bestDelta) { $bestDelta = $delta; $best = $i } }
    return $best }
function New-Ramp {          # 两色之间等分成 $ToneCount 档，注意 ,$ramp 防止被枚举
    param($From, $To, [int] $Steps)
    $ramp = @(); for ($i = 0; $i -lt $Steps; $i++) { $t = 0.0; if ($Steps -gt 1) { $t = $i / ($Steps - 1.0) }
        $ramp += ,@((Mix-Channel $From[0] $To[0] $t), (Mix-Channel $From[1] $To[1] $t), (Mix-Channel $From[2] $To[2] $t)) }
    return ,$ramp }
```
- `$srcPalette` = 源 idle 图去重后按 `Lum` 排序的 8 个色调（用 `[pscustomobject]@{R;G;B;Lum}` + `Sort-Object Lum`）；`$ToneCount = $srcPalette.Count`。
- 四条 ramp（按 regionId 索引，0 日字框 / 1 面板框 / 2 上窗口 / 3 下窗口）：
```powershell
    $rampTeal = New-Ramp $TealDark $TealBright $ToneCount                    # 74,122,107 -> 153,254,222
    $idleRamps = @(
        (New-Ramp $FrameIdleDark $FrameIdleBright $ToneCount),              # 48,92,140 -> 177,253,255
        $rampTeal,
        (New-Ramp (0, 0, 0) $TealBright $ToneCount),                         # 上窗口：纯黑 -> 绿格
        (New-Ramp $LowerDeepIdle $LowerSkyIdle $ToneCount)                   # 下窗口：16,40,110 -> 135,206,250
    )
```
- idle 循环体三行：`$tone = Get-ToneIndex $src $srcPalette` / `$colour = $idleRamps[$regionId][$tone]` / `SetPixel(...)`。
- **active 用格雷自己的 4 帧当形状源**（转子照转），色相 5 帧循环，故取 `$srcFrame = $f % $srcFrames`：
```powershell
        $hueRamps = @(
            (New-Ramp $group[0] $group[2] $ToneCount),
            $rampTeal,
            (New-Ramp (0, 0, 0) $group[2] $ToneCount),
            (New-Ramp (Scale-Colour $group[0] 0.55) $group[2] $ToneCount)
        )
```
- 常量改名：`$FrameIdle`（4 色数组）删掉，改 `$FrameIdleDark=@(48,92,140)` / `$FrameIdleBright=@(177,253,255)`；`$TealMid` 已删；`CellCut` 仍留在表里但已无引用。
- 校验改成结构保真：每区域「源色调数 == 输出色数」（塌陷即报错）、区域至少 2 色、日字框青蓝像素 ≥20、上窗口的 tone0 像素必须正好等于纯黑像素数、下窗口明暗都 ≥8。
## 验收证据
```
tone map（源 vs 输出，逐像素）完全一致：identical: True（16 行全等）
每个区域每帧都是单调双射（monotone / bijective 全 True）：
  日字框 8 色 -> 8 色   面板框 2 -> 2   上窗口 6 -> 6   下窗口 6 -> 6
转子运动保留：帧间形变 56 px（源图同样是 56 px/帧）；frame 4 -> 0 为 0 px（5 色相套 4 帧，末帧回到帧 0 的形状）
idle 371 B 16x16   active 1129 B 16x80（5 帧，frametime 20，interpolate）
frame hue per frame: 211,106,176 / 211,136,119 / 117,205,211 / 90,124,211 / 125,102,211
色彩抽样：row0 日框 B1FDFF 9FE6EF 8CCFDE；row3 上窗口 162420 6DB59F 426D5F；row10 下窗口 659FD2 325796 10286E 436FAA
VALIDATION PASSED — Files 1616 / PNGs 1222 / JSONs 243
```
## 本轮踩到的 PS 5.1 坑（已全部修好）
1. `New-Object 'int[,]' $Size, $Size` **返回标量 Int32**，不是二维数组 → `$Region[$x,$y]` 报 `Unable to index into an object of type System.Int32`；改用 `$Region = [int[,]]::new($Size, $Size)`。
2. `$region` 与 `$Region` **大小写不敏感撞名**，`$region = $Region[$x,$y]` 一赋值就把数组覆盖成 Int32 → 全改名 `$regionId`。
3. 换行分隔的嵌套 `@()` 会被枚举拍平（`Count` 变 6、`[1]` 是整数 92）→ 必须逗号分隔。
4. `Scale-Colour` 返回 `[System.Drawing.Color]`，别处都按 `@(r,g,b)` 取下标 → 改成返回三元组。
5. `Parser::ParseFile` 前必须先 `$tokens=$null; $errs=$null`，否则 `[ref]` 抛错并打出几百条空消息假错误。
6. `$bmpActive` 只有 4 帧而输出 5 帧 → 直接索引越界 `Parameter must be positive and < Height`，用 `%` 回绕。

Open objectives:
1. 等用户验收 plasma_turbine 特化面（m12334 要求的「只换色不改形」）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1616 / PNGs 1222 / JSONs 243`）。


---

## b207  2026-11-08 17:28  (tier 1, seq 10879-10908)

**主题**：上一版（色调映射）汇报 + 用户否决

我交付了「纯调色板替换」的 plasma 特化面并附证据（tone map 逐像素一致、每区域单调双射、转子 56 px/帧）。
【用户原文（m12429）】`ok现在更糊了，要不然你重写一下就以gtceu:steam_large_turbine特化面，就改那个绿色动画部分变成rgb变色，这不难吧`
⇒ 需求改成极简：直接拿格雷 `steam_large_turbine` 那张特化面当底图，**只把会动的绿色部分换成 RGB 循环**，其余一律不动。


---

## b208  2026-11-08 17:28  (tier 1, seq 10912-11033)

**主题**：重写：GT `steam_large_turbine` 底图 + 绿色指示点 RGB 循环（再叠加铱色外框）

## A. 底图定位
`gtceu:steam_large_turbine` 的 blockstate（`src/generated/resources/assets/gtceu/blockstates/steam_large_turbine.json`，4504 B）→ 模型 `gtceu:block/machine/steam_large_turbine`，模型按 `recipe_logic_status` 分四态，贴图全在
`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/multiblock/generator/large_steam_turbine/`：
```
overlay_front.png                  2023 B  16x16  E00284424687C72CC798F8AD7D851E8B
overlay_front_active.png           2221 B  16x64 4 帧  EBDDFA0DA0DCDC6E2B98DB90172DE5D6
overlay_front_active_emissive.png   328 B  16x64 4 帧
overlay_front_active.png.mcmeta      43 B  {"animation":{"frametime":2}}
```
idle 调色板（11 色）：`0,0,0`×50 / `51,51,51`×24 / `59,55,32`×10 / `76,76,76`×38 / `99,107,115`×17 / `120,127,139`×16 / `142,148,161`×6 / `204,170,0`×10（金）/ `161,164,180`×8 / `175,180,193`×12 / `201,210,218`×5。
**绿色只出现在 active 帧**，且是**三阶渐变**（拖尾）：
```
76,255,0  bright  (9 / 4 / 9 / 5  px 逐帧)   ← 会动的那 9 个指示点
53,178,0  mid     (0 / 4 / 0 / 4)
30,102,0  dark    (0 / 4 / 0 / 4)
```
金/黄 `255,216,0`（active）/`204,170,0`（idle）在第 10–11 行是**静止**的（四帧完全相同）。
版面（ASCII，K=黑窗，Y=金，列号 0..15）：
```
 0 |                |
 1 | oooooooooooooo |
 2 | oggmmmmmmmmggo |
 3 | ogKKKKKKKKKKgo |
 4 | omKKKKKKKKKKmo |
 5 | omKKKKKKKKKKmo |
 6 | omKKKKKKKKKKmo |
 7 | ogKKKKKKKKKKgo |
 8 | oggmmmmmmmmggo |
 9 | oooooooooooooo |
10 | oggmmmmmmmmggo |
11 | ogoYoYoYoYoYgo |
12 | ogYoYoYoYoYogo |
13 | oggmmmmmmmmggo |
14 | oooooooooooooo |
```
黑窗 = x3..12 / y3..7（5 行 × 10 列 = 50 px，用户说的「5*11」含内侧边列）；金带 = x3..12 / y11..12（2 行 × 10 列，20 px 含间隔，用户说的「2*11」）。

## B. 用户第二轮要求（m12534 原文）
`再把特化面外框部分变成格雷铱色，你可以参考modern_industrialization:quantum_machine_casing的外框，中上的黑色5*11和下面黄色的2*11不要动，其他部分换色`
参考色 `run/resourcepacks/.../modern_industrialization/textures/block/quantum_machine_casing.png`（2286 B，我们之前移植的格雷量子机壳），**9 个色调**：
```
26,79,44 / 33,94,61 / 39,110,79 / 46,126,97 / 51,141,113 / 57,157,131 / 63,171,147 / 69,188,165 / 75,202,181
```
底图外框（排除黑窗与金带）正好 **8 个色调**：`51,51,51` / `76,76,76` / `99,107,115` / `120,127,139` / `142,148,161` / `161,164,180` / `175,180,193` / `201,210,218`（`59,55,32` 那 10 px 在金带里，受保护）。

## C. 最终实现（`tools/build-plasma-turbine-face.ps1` 全量重写，约 380 行）
三类像素，按优先级判定：**marker 优先于 protected**（绿色指示点就长在黑窗里，先判 marker 才能既保住黑底又保住 RGB 循环）：
```powershell
            $shade = Get-MarkerShade $p
            if ($null -ne $shade) { ... 写 Scale-Channel($Hue, $shade) ... continue }
            if (Test-Protected $x $y) { $out.SetPixel($x, $y, $p); continue }
            $key = '{0},{1},{2}' -f $p.R, $p.G, $p.B
            if ($frameMap.ContainsKey($key)) { $c = $frameMap[$key]; ... }
```
- `$ProtectedRects = @(@(3,3,12,7), @(3,11,12,12))`
- `$MarkerShades = @(@(30,102,0,0.40), @(53,178,0,0.70), @(76,255,0,1.00))`
- `$frameMap`：8 个原色调按亮度序 → 从 9 阶铱色里**均匀取样**的 8 阶（实测映射）：`51,51,51→26,79,44`、`76,76,76→33,94,61`、`99,107,115→39,110,79`、`120,127,139→46,126,97`、`142,148,161→57,157,131`、`161,164,180→63,171,147`、`175,180,193→69,188,165`、`201,210,218→75,202,181`（`51,141,113` 这一阶没被用到）。
- 色轮 6 阶：`255,0,0` / `195,195,0` / `0,255,0` / `0,246,246` / `0,0,255` / `255,0,255`，每色按原绿亮度 172.4 归一。
- 帧安排：4 帧转子 × 6 色 = **24 帧，frametime 2**（格雷原速），**不 interpolate**（上次发糊就是插值把色相跳变搅浑）。

## D. 产物与验收
```
overlay_front_iridium.png                277 B  16x16
overlay_front_active_iridium.png        2191 B  16x384（24 帧）
overlay_front_active_iridium.png.mcmeta   29 B  {"animation":{"frametime":2}}
verify: protected 0 pixel(s) changed inside the black window / gold band
        frame     8 of 8 tones repainted in the iridium ramp
        markers   258 pixel(s), 6 of 6 hues, 3 of 3 trail shades
VALIDATION PASSED — Files 1616 / PNGs 1222 / JSONs 243
```
产物里剩下的颜色正好是：`0,0,0`（黑窗）、`204,170,0`+`59,55,32`（金带）、8 阶铱色、以及各帧的色轮色与拖尾。纯资源包改动，F3+T。

## E. 本轮踩到的 PS 5.1 坑（新增两条）
1. **`New-Object System.Drawing.Bitmap(16, 16 * $outFrames, [PixelFormat]::Format32bppArgb)` 直接报** `Cannot convert the "System.Object[]" value ... to type "System.UInt32"`（未加括号的乘法让构造参数变成嵌套数组）。改用 `[System.Drawing.Bitmap]::new(16, (16 * $outFrames), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)`。
2. **`$outDir` 覆盖了 `$OutDir`**（大小写不敏感），导致验证段拿真实路径去 `-split ':'`，路径变成 `assets\D\IdeaProjects\...` → 找不到文件。局部变量一律叫 `$outFolder`，并在注释里写明原因。

Open objectives:
1. 等用户验收 plasma_turbine 特化面（铱色外框 + 黑窗/金带保留 + 绿色指示点 RGB 循环）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b209  2026-11-08 17:47  (tier 1, seq 11035-11055)

**主题**：继续/状态确认 + 脚本首次 WhatIf 尝试（消耗）

用户 m12550 `继续 (上一步工具「pwsh」可能未完成, 先确认状态再继续, 不要重复执行)`。该轮只是确认上一版（quantum 色阶版）已落盘、无残余进程；随后 `-WhatIf` 首次跑通但输出仍是 quantum 机壳的 8 阶绿，为后续「配色不搭」埋伏笔。无新的事实性结论。


---

## b210  2026-11-08 17:47  (tier 1, seq 11059-11073)

**主题**：外框改为 plasma 机壳深色（已交付）

【用户原文（m12571）】`配色不太搭，参考modern_industrialization:plasma_handling_iridium_machine_casing外边框的深色`
- 把 `$CasingSrc` 从 `quantum_machine_casing.png` 换成 `plasma_handling_iridium_machine_casing.png`（361 B 16×16，12 色：9 档青绿 `61,102,89`→`153,254,222` + 3 档青蓝 `173,213,255`/`175,233,255`/`177,253,255`）。
- 取消「9 阶里均匀取样」，改为**两端插值**：暗端 = `$casingTones[0]`（`61,102,89`），亮端 = `$casingTones[5]`（`124,206,180`，机壳中间阶），8 阶等分。刻意不进近白端，保证整块外框落在机壳调色板的暗半边。
```
51,51,51→61,102,89   76,76,76→70,117,102   99,107,115→79,132,115   120,127,139→88,147,128
142,148,161→97,161,141  161,164,180→106,176,154  175,180,193→115,191,167  201,210,218→124,206,180
```
- 该轮产物 `overlay_front_iridium.png` 278 B / `overlay_front_active_iridium.png` 2187 B，`VALIDATION PASSED`，已交付。


---

## b211  2026-11-08 17:47  (tier 1, seq 11076-11109)

**主题**：黄棕 2×11 雪佛龙带改成跟随机壳动画变色（**当前刚完成**）

【用户原文（m12587）】`最后把那个黄棕相间的部分2*11变成跟随modern_industrialization:plasma_handling_iridium_machine_casing的动画部分那样`
## 实现（`tools/build-plasma-turbine-face.ps1` 增量改动）
- `$ProtectedRects` 只剩黑窗 `,@(3,3,12,7)`；新增 `$BandRects = @( ,@(3,11,12,12) )`。
- **踩坑**：`@( @(3,3,12,7) )` 会被**拍平成 4 个 Int32**（`@()` 不叠加层级），`foreach ($rect in …)` 拿到 Int32 3 → 报 `Unable to index into an object of type System.Int32`（值 3）。必须写一元逗号 `,@(...)`。同一坑之前在 `$Region`/`$region` 上踩过。
- `$BandToneIndex = @{ '59,55,32' = 0; '204,170,0' = 2; '255,216,0' = 2 }` —— 底图**idle 金 = `204,170,0`、active 金 = `255,216,0`、两种状态的褐色填充都是 `59,55,32`**（实测逐格交替：y11 从 `59,55,32` 起、y12 从金起）。
- `$BandFrames` = `plasma_handling_iridium_machine_casing_active.png` 的 5 组三阶色（品红 `204,102,170`/`230,115,191`/`255,128,212`；鲑红 `204,131,115`/…/`255,164,144`；青 `113,198,204`/…/`141,247,255`；蓝 `87,120,204`/…/`109,150,255`；紫 `121,98,204`/…/`151,123,255`）；`$BandIdle` = 机壳 idle 的青蓝三阶 `173,213,255`/`175,233,255`/`177,253,255`。
- 帧色索引：`$bandIdx = [int][math]::Floor($f * $BandFrames.Count / $outFrames)`（24 帧 / 5 色 = 每色约 5 帧 ≈ 10 tick）。
- `Build-Face` 新增第 4 参 `[object[]] $Band`，判定顺序 **marker → band → protected → frame**；`Get-Tones` 的调色板过滤新增 `if (Test-Band $x $y) { return $false }`（否则 band 的 2 个色调会混进 frame 调色板，色调数从 8 变 10）。
- 新增 `Test-Band`，与 `Test-Protected` 同构。
## 验收
```
protected : 0 pixel(s) changed inside the black window
chevrons  : 480 pixel(s), 5 colour set(s) over the strip, idle on rest colours: True
frame     : 8 of 8 tones repainted in the iridium ramp
markers   : 258 pixel(s), 6 of 6 hues, 3 of 3 trail shades
overlay_front_iridium.png 278 B / overlay_front_active_iridium.png 2222 B（24 帧，frametime 2）
VALIDATION PASSED — Files 1616 / PNGs 1222 / JSONs 243
```
实测每帧雪佛龙取色：f0–4 品红、f5–9 鲑红、f10–14 青、f15–19 蓝、f20–23 紫；褐色填充同步取该组的三阶暗端。idle 行为 `173,213,255`/`177,253,255` 交替。
【已知差异】band 每色约 10 tick，而机壳本体是 `frametime 20`（每色 20 tick）—— 因为整个面是 24 帧一循环。若要完全锁步，需把面扩成 50 帧（5 色 × 10 帧 × frametime 2 = 100 tick = 机壳一个循环），代价是 active 图 800 px 高。

Open objectives:
1. 等用户验收 plasma_turbine 特化面（铱色外框 + 黑窗保留 + 指示点 RGB + 雪佛龙带跟随机壳色相）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1616 / PNGs 1222 / JSONs 243`）。


---

## b212  2026-11-08 17:58  (tier 1, seq 11110-11133)

**主题**：雪佛龙带跟随机壳变色（上一条 Open objective 的完成与交付）

- `tools/build-plasma-turbine-face.ps1` 增量：`$ProtectedRects` 只剩黑窗，新增 `$BandRects = @( ,@(3,11,12,12) )`、`$BandToneIndex = @{ '59,55,32'=0; '204,170,0'=2; '255,216,0'=2 }`（idle 金 `204,170,0`、active 金 `255,216,0`、褐色填充 `59,55,32`）、`$BandFrames` = 机壳 5 组三阶色、`$BandIdle` = 青蓝三阶；`Build-Face` 第 4 参 `$Band`，判定顺序 **marker → band → protected → frame**；`Get-Tones` 过滤加 `Test-Band`。
- **坑**：`@( @(3,3,12,7) )` 会被拍平成 4 个 Int32，`foreach ($rect in …)` 拿到 Int32 → `Unable to index into an object of type System.Int32`；必须写一元逗号 `,@(...)`。
- 验收：`protected 0`、`chevrons 480 px / 5 colour set(s)`、`frame 8/8`、`markers 258 px / 6 hues`，`VALIDATION PASSED — Files 1616 / PNGs 1222 / JSONs 243`。已向用户汇报（附帧序表与「节奏差一倍」的说明）。


---

## b213  2026-11-08 17:58  (tier 1, seq 11139-11172)

**主题**：帧率对齐机壳（当前已完成）

【用户原文（m12645）】`然后就是现在变色的帧率动画的帧率低，帧率对齐modern_industrialization:plasma_handling_iridium_machine_casing`
## 诊断
机壳是 **5 帧 × `frametime: 20` + `interpolate: true`** ⇒ 100 tick 一循环，且**每 tick 都在渐变**（插值），所以看起来是平滑流动的。我们原来是 24 帧 × frametime 2 = 48 tick，色阶每约 10 tick 硬切一次，既短又不插值 ⇒ 观感「帧率低/一顿一顿」。
## 修法（两处，都写进脚本注释）
1. **循环长度对齐**：新增常量 `$LoopFrames = 50`，`$outFrames = $LoopFrames`。50 帧 × frametime 2 = **100 tick = 机壳的 5 × 20**，两边永远同拍、不会漂移。
2. **把机壳的「插值渐变」自己烘进帧里**，而不是给 mcmeta 开 `interpolate`（开插值会把我们 4 个转子相位糊成一团）：
```powershell
function Mix-Channel { param([int] $From, [int] $To, [double] $T)
    $v = [int][math]::Round($From + (($To - $From) * $T))
    if ($v -lt 0) { return 0 }; if ($v -gt 255) { return 255 }; return $v }
function Get-BlendSet { param([object[]] $A, [object[]] $B, [double] $T)
    $out = @()
    for ($i = 0; $i -lt $A.Count; $i++) {
        $out += ,@((Mix-Channel $A[$i][0] $B[$i][0] $T), (Mix-Channel $A[$i][1] $B[$i][1] $T), (Mix-Channel $A[$i][2] $B[$i][2] $T)) }
    return ,$out }
```
   帧循环改成「取相邻两组做线性插值」：
```powershell
        $posH = $f * $HueCount / $outFrames
        $h0 = [int][math]::Floor($posH) % $HueCount ; $h1 = ($h0 + 1) % $HueCount ; $ht = $posH - [math]::Floor($posH)
        $hue  = @((Mix-Channel $hues[$h0][0] $hues[$h1][0] $ht), …)
        $posB = $f * $BandFrames.Count / $outFrames
        $b0 = [int][math]::Floor($posB) % $BandFrames.Count ; $b1 = ($b0 + 1) % $BandFrames.Count ; $bt = $posB - [math]::Floor($posB)
        $band = Get-BlendSet $BandFrames[$b0] $BandFrames[$b1] $bt
        $face = Build-Face $bmpActive $srcFrame $hue $band
```
3. mcmeta 回到 `{"animation":{"frametime":2}}`（**不加 interpolate**），转子保持清晰。
4. 校验放宽：不再是「正好 5 组色」，改成 `$bandSeen.Count -ge 20`、`$bandGold.Count -ge 20`、`$hueSeen.Count -ge 20`（渐变后每帧都不同）。
## 产物与实测
```
overlay_front_iridium.png          278 B   16x16
overlay_front_active_iridium.png  4901 B   16x800（50 帧，frametime 2，循环 100 tick）
mcmeta                            {"animation":{"frametime":2}}
verify: protected 0 / chevrons 1000 px, 50 colour set(s) / frame 8 of 8 / markers 537 px, 50 of 6 hues, 3 of 3 shades
金黄色雪佛龙逐帧位移 d≈7–12（每 2 tick 一小步），环缝 f49 245,128,216 -> f0 255,128,212 连续
VALIDATION PASSED — Files 1616 / PNGs 1222 / JSONs 243
```
## 本轮踩到的 PS 5.1 坑（新增）
- 用 here-string 做 `.Replace` 匹配多行代码时，若原文是 CRLF 而 here-string 是 LF 就会 **MISS**（静默不替换）→ 改按行号 `List<string>.RemoveRange/InsertRange` 替换。
- 一次性替换「单行 if + 语句」的整行时，只保留了 `if (...) {` 而丢掉语句与 `}` → `语句块或类型定义中缺少右"}"`，报在很后面的 `if (-not $WhatIf) {`。改完必须回读并用 `Parser::ParseFile` 复核。
- `$LoopFrames` 常量第一次没插进去（替换 MISS），导致 `The variable '$LoopFrames' cannot be retrieved because it has not been set.`

Open objectives:
1. 等用户验收 plasma_turbine 特化面最终形态（铱色外框 + 黑窗 + 指示点 RGB + 雪佛龙带与机壳同拍 100 tick 平滑渐变）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1616 / PNGs 1222 / JSONs 243`）。


---

## b214  2026-11-08 18:19  (tier 1, seq 11074-11232)

**主题**：雪佛龙带跟随变色 → 帧率对齐 → `large_tank` 特化面（均已交付）

## A. 黄棕 2×11 雪佛龙带改跟随机壳色相（用户 m12587：`最后把那个黄棕相间的部分2*11变成跟随modern_industrialization:plasma_handling_iridium_machine_casing的动画部分那样`）
- `tools/build-plasma-turbine-face.ps1`：`$ProtectedRects` 只剩黑窗 `,@(3,3,12,7)`；新增 `$BandRects = @( ,@(3,11,12,12) )`、`$BandToneIndex = @{ '59,55,32'=0; '204,170,0'=2; '255,216,0'=2 }`（idle 金 `204,170,0` / active 金 `255,216,0` / 褐色填充 `59,55,32`）、`$BandFrames` = 机壳 5 组三阶色、`$BandIdle` = 青蓝三阶；`Build-Face` 第 4 参 `$Band`，判定顺序 **marker → band → protected → frame**；`Get-Tones` 过滤加 `Test-Band`。
- **坑**：`@( @(3,3,12,7) )` 会被拍平成 4 个 Int32 → `Unable to index into an object of type System.Int32`；必须写一元逗号 `,@(...)`。
- 验收：`protected 0` / `chevrons 480 px, 5 colour set(s)` / `frame 8/8` / `markers 258 px, 6 hues`，`VALIDATION PASSED`。

## B. 帧率对齐机壳（用户 m12645：`然后就是现在变色的帧率动画的帧率低，帧率对齐modern_industrialization:plasma_handling_iridium_machine_casing`）
- 机壳 = 5 帧 × `frametime 20` + `interpolate: true` = **100 tick 一循环且每 tick 渐变**；旧版 24 帧 × frametime 2 = 48 tick、每约 10 tick 硬切 ⇒ 观感卡顿。
- 修法：`$LoopFrames = 50`（50 × 2 = 100 tick 与机壳同拍），并把插值**烘进帧里**（不给 mcmeta 开 interpolate，否则 4 个转子相位会糊）：
```powershell
        $posH = $f * $HueCount / $outFrames
        $h0   = [int][math]::Floor($posH) % $HueCount
        $h1   = ($h0 + 1) % $HueCount
        $ht   = $posH - [math]::Floor($posH)
        $hue  = @((Mix-Channel $hues[$h0][0] $hues[$h1][0] $ht), …)
        $band = Get-BlendSet $BandFrames[$b0] $BandFrames[$b1] $bt
```
  新增 `Mix-Channel`、`Get-BlendSet`；mcmeta 写 `{"animation":{"frametime":2}}`；校验放宽为 `-ge 20` 种颜色。
- 产物：`overlay_front_active_iridium.png` **4901 B 16×800（50 帧）**，雪佛龙逐帧位移 d≈7–12，环缝 `f49 245,128,216 → f0 255,128,212` 连续，`VALIDATION PASSED — Files 1616 / PNGs 1222 / JSONs 243`。
- **坑**：here-string `.Replace` 若原文 CRLF 而 here-string LF 会 **静默 MISS**（改用 `List<string>.RemoveRange/InsertRange`）；单行 `if (...) { stmt }` 整行替换时只留 `{` 会报 `语句块或类型定义中缺少右"}"`，报错点在很后面的 `if (-not $WhatIf) {`。

## C. `modern_industrialization:large_tank - gtceu:steel_multiblock_tank`（用户 m12712 一带，已交付）
- MI 模型 `src/generated/resources/.../models/block/large_tank.json`：`casing: "steel"`，`default_overlays` = `fluid_auto`/`front`=`…/machines/large_tank/overlay_front`/`item_auto`/`output`，**无 `front_active` 槽**。
- GT `steel_multiblock_tank`（`src/generated/resources/.../models/block/machine/steel_multiblock_tank.json` 1523 B）：`loader: gtceu:machine`，`texture_overrides.all = gtceu:block/casings/solid/machine_casing_solid_steel`，四态 `recipe_logic_status` 里 idle/suspend 用 `multiblock/multiblock_tank/overlay_front`，waiting/working 用 `overlay_front_active`。
- 两张 GT 图 **MD5 完全相同**（225 B，`67444A2581C698E0B4B6A32B2CCCA7B6`）⇒ 无动画，MI 单槽无损失。GT 那张是**中央 8×8 椭圆舷窗**（52 个不透明像素、5 个灰色调）；MI 原画是整面大框窗（28887 B、156 px、13 色调）。
- 做法：`tools/build-machine-skins.ps1` 表尾（`'large_steam_turbine'` 之后、`$Table` 收尾的 `}` 之前）新增 `'large_tank'` 表项：`Ns='modern_industrialization'`、`GtRoot='multiblock/multiblock_tank'`、`OutDir='textures/block/machines/large_tank'`、`Files=@(@{Out='overlay_front.png'; Src='overlay_front.png'; Md5='67444A2581C698E0B4B6A32B2CCCA7B6'})`，无 ModelFile。
- 结果：包内 212 B（GDI+ 重编码，**与源逐像素 0 差异**、52 不透明）；备份 `%TEMP%\machine-skins-before\pack\…\large_tank\overlay_front.png`（28887 B）；`VALIDATION PASSED`。只影响 `large_tank.json` 一处引用。

Open objectives:
1. `plasma_turbine` 特化面等用户验收（铱色外框 + 黑窗 + 指示点 RGB + 雪佛龙带 100 tick 同拍渐变）。
2. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1616 / PNGs 1222 / JSONs 243`）。


---

## b215  2026-11-08 18:19  (tier 1, seq 11234-11274)

**主题**：新任务：储罐尺寸 GUI + 原版玻璃连接纹理（勘察中）

【用户原文（m12742）】`目前遇到两个问题，由于我的LDLIB2新界面设计不足，导致modern_industrialization:large_tank多方块结构无法在结构预览中同时调整宽度高度与深度（目前只能调宽度）希望你能给出一个解决方法，并且目前minecraft原版的玻璃没有连接纹理，需要你仿照gtceu:tempered_glass制作一个原版玻璃的连接纹理`
## A. 储罐尺寸 GUI（勘察结论）
`.refer\Modern-Industrialization-1.21.x\src\main\java\aztech\modern_industrialization\machines\blockentities\multiblocks\LargeTankMultiblockBlockEntity.java`：
```java
    private static final int[] X_SIZES = new int[] { 3, 5, 7 };
    private static final int[] Y_SIZES = new int[] { 3, 4, 5, 6, 7 };
    private static final int[] Z_SIZES = new int[] { 3, 4, 5, 6, 7 };
    private static int getXComponent(int i) { return i / 25; }
    private static int getYComponent(int i) { return i % 25 / 5; }
    private static int getZComponent(int i) { return i % 25 % 5; }
    // handleClick(clickedLine, delta) → activeX/Y/Z 各自 clamp，然后
    int newShape = activeZ + activeY * 5 + activeX * 25;
    activeShape.setShape(this, newShape);
```
`registerGuiComponent(new ShapeSelection(behavior, createLineInfo(X_SIZES, MIText.ShapeTextWidth), createLineInfo(Y_SIZES, MIText.ShapeTextHeight), createLineInfo(Z_SIZES, MIText.ShapeTextDepth)))` —— **三条线本来都在**，服务端逻辑完整。
旧界面 `src\client\java\...\client\machines\guicomponents\ShapeSelectionClient.java`：每行两颗按钮，`getVerticalPos(lineId) = 46 + 16 * lineId`；面板宽 = `borderSize + outerPadding + btnSize + innerPadding + textMaxWidth + innerPadding + btnSize + outerPadding`，展开时高 = `getVerticalPos(params.size() - 1) - 10 + btnSize + outerPadding + borderSize`。
⚠ `.refer` 里的 MI 源码**没有任何 `lowdragmc` 引用**（是 LDlib2 之前的版本），无法据此定位新 GUI 的具体缺陷 —— 需要看运行时 jar（`D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\...jar`）或用户截图。
## B. 原版玻璃连接纹理（勘察结论）
GT `gtceu:tempered_glass` 三件套：
```
src/generated/resources/assets/gtceu/blockstates/tempered_glass.json    83 B   {"variants":{"":{"model":"gtceu:block/tempered_glass"}}}
src/generated/resources/assets/gtceu/models/block/tempered_glass.json  123 B   parent minecraft:block/cube_all, all = gtceu:block/casings/transparent/tempered_glass
src/main/resources/assets/gtceu/textures/block/casings/transparent/tempered_glass.png          240 B 16x16
src/main/resources/assets/gtceu/textures/block/casings/transparent/tempered_glass.png.mcmeta   108 B  {"gtceu":{"connection_texture":"gtceu:block/casings/transparent/tempered_glass_ctm"}}
src/main/resources/assets/gtceu/textures/block/casings/transparent/tempered_glass_ctm.png      326 B 32x32
```
**Chisel CTM 规则（决定性，来自 `.refer\GregTech-Modern-1.21\src\main\java\com\gregtechceu\gtceu\client\model\ctm\TextureConnections.java`）**：
- `submapOffsets[x][y] = (x, y)`，x,y ∈ 0..3 ⇒ 32×32 拼接图 = **4×4 个 8×8 子图**。
- 普通 16×16 图自带 2×2 四个「外角」子图，索引记作 `defaultSubmapCache = {{(4,4),(4,5)},{(5,4),(5,5)}}`。
- `fillSubmaps(x, y)`：`dirs = submapMap[x][y] = { { LEFT, TOP, TOP_LEFT }, { RIGHT, TOP, TOP_RIGHT } }, { { LEFT, BOTTOM, BOTTOM_LEFT }, { RIGHT, BOTTOM, BOTTOM_RIGHT } }`；
  - `if (connectedOr(dirs[0], dirs[1]))` 不成立 → 保持默认（用 base 的 4+x,4+y 角）；`else if (connectedAnd(dirs))` → `submapOffsets[x][y]`（两邻 + 对角全连）；`else` → `submapOffsets[x + (connected(dirs[0]) ? 2 : 0)][y + (connected(dirs[1]) ? 2 : 0)]`。
- 我们的 `src\main\java\com\smf\core\client\model\gtctm\GtCtmBakedModel.java` 的 `buildQuad(int f, int row, int col, boolean h, boolean v, boolean d, …)` 与此一致：`!h&&!v`→base 的 `(col*8,row*8)`；`h&&v&&d`→sheet 的 `(col*8,row*8)`；`h&&v&&!d`→`((col+2)*8,(row+2)*8)`；`h&&!v`→`(col*8,(row+2)*8)`；`!h&&v`→`((col+2)*8,row*8)`。
**tempered_glass_ctm.png 解码**（8×8 格，`o`=不透明边框 / `-`=半透明 / `.`=全透）：group(0..1, 0..1)（全连）无框；(2..3, 0..1) 只有左右侧竖框；(0..1, 2..3) 只有上下横框；(2..3, 2..3) 只在内角留少量像素。
## 待解决的关键点
1. 我们的 `GtCtmBakedModel` **没有 override `getRenderTypes(...)`**（`EnergyCubeBakedModel.java:121-124` 有：`ChunkRenderTypeSet.of(RenderType.cutout())`）⇒ 自定义 loader 的模型拿不到 JSON 的 `render_type`，玻璃必须补上这一条，否则会按 solid 渲染成不透。
2. 原版资源：`build\moddev\artifacts\neoforge-21.1.244-client-extra-aka-minecraft-resources.jar`（8.9 MB）里应有 `assets/minecraft/textures/block/glass.png`，需要从中取 16×16 原图当 base。
3. 玻璃的 `assets/minecraft/blockstates/glass.json` + `models/block/glass.json` 需要由资源包覆盖（`minecraft:` 命名空间可被资源包替换），且要保留 `render_type: minecraft:cutout`。

Open objectives:
1. 给储罐 GUI 出一个可实施方案（用户 m12742 第一问）。
2. 为 `minecraft:glass` 做 32×32 连接大图 + `smfcore:gt_ctm` 模型（含 render type 支持），仿 `gtceu:tempered_glass`（用户 m12742 第二问）。
3. `plasma_turbine` 特化面等用户验收。
4. 其余仍走 athena 的 blockstate 只剩 EI 8 个，等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b216  2026-11-08 18:24  (tier 1, seq 11275-11280)

**主题**：原版玻璃纹理取证 + LDlib2 布局 API 侦察

- 从 `build\moddev\artifacts\neoforge-21.1.244-client-extra-aka-minecraft-resources.jar` 取出 `assets/minecraft/textures/block/glass.png`（**147 B，16×16**）与 `glass_pane_top.png`（116 B）到 `tools\_vanilla\`。
- 原版玻璃像素（`#`=不透明 65 px，`.`=全透明 191 px）：
```
row0  ################        row2  #...#..........#
row1  #..............#        row3  #..#...........#
row12 #............#.#        row4  #.#............#
row13 #...........#..#        row15 ################
```
  即**一圈 1 px 边框** + 内部 5 个反光点 `(4,2)(3,3)(2,4)(12,12)(13,13)`。颜色：`208,234,233`×31 / `139,193,205`×19 / `168,208,217`×11 / `123,174,183`×4。
- LDLib2 用 Taffy flexbox：`.refer\LDLib2-1.21\src\main\java\com\lowdragmc\lowdraglib2\gui\ui\layout\TaffyLayoutStyle.dsl.kt` 有 `left(Number)`（:142）、`top(Number)`（:143）、`position(TaffyPosition)`（:334）⇒ 支持绝对定位，可在运行时摆放克隆出来的行。


---

## b217  2026-11-08 18:24  (tier 1, seq 11284-11360)

**主题**：两个问题的根因定位（当前任务）

## A. 储罐只能调宽度的根因（已确证，在我们自己的代码里）
`src\main\kotlin\com\smf\core\machines\ui\MultiblockUI.kt:266-274`
```kotlin
    fun incrementShape(delta: Int) {
        val multiblock = be ?: return
        val selection = (be as? MachineBlockEntity)?.guiComponents?.getNullable(ShapeSelection::class.java)
        if (selection != null) {
            selection.behavior.handleClick(0, delta)      // ← 行号硬编码 0
        } else {
            activeShapeComponent?.incrementShape(multiblock, delta)
        }
    }
```
MI 的 `ShapeSelection` 对储罐注册了**三条线**（宽 X=`{3,5,7}`、高 Y=`{3..7}`、深 Z=`{3..7}`），`handleClick(line, delta)` 内部按 `newShape = z + y*5 + x*25` 重算；我们永远只点第 0 行 ⇒ **只有宽度能动**。`shapeSelectionPresentation()`（`MultiblockUI.kt:133-158`）虽然已经取了三行文字并用 `" / "` 拼起来显示，但 `canDecrease/canIncrease` 只看 `first`。
UI 侧 `src\main\kotlin\com\smf\core\machines\ui\MachineUIs.kt:468-518 bindPreviewPage` 只绑定模板里唯一那对 `multiblock_structure_selector_back/front` + `multiblock_structure_level`，点击走 `ctx.incrementShape(±1)`。
⇒ 修法两步：① `incrementShape(line: Int, delta: Int)` 增行号参数（保留旧签名委托给 0）；② UI 按 `ShapeSelection` 的行数生成多行（模板只有一行，需要克隆或改用多行容器）。
## B. 原版玻璃连接纹理
`gtceu:tempered_glass` 的做法：`blockstates/tempered_glass.json`（83 B 单变体 → `gtceu:block/tempered_glass`）、`models/block/tempered_glass.json`（123 B，`parent: minecraft:block/cube_all`，`all = gtceu:block/casings/transparent/tempered_glass`）、`tempered_glass.png.mcmeta`（108 B）= `{"gtceu":{"connection_texture":"gtceu:block/casings/transparent/tempered_glass_ctm"}}`、`tempered_glass_ctm.png`（326 B 32×32）。
Chisel CTM 规则（`TextureConnections.java`）：32×32 拆成 **4×4 个 8×8 子图**；base 16×16 自带 2×2 外角（索引 4/4..5/5）；`fillSubmaps(x,y)`：都不连→base；三向全连→`submapOffsets[x][y]`；否则→`submapOffsets[x + (h?2:0)][y + (v?2:0)]`。
我们 `GtCtmBakedModel.buildQuad(int f, int row, int col, boolean h, boolean v, boolean d, …)` 与之完全一致。
**计划**：`minecraft:glass` 的 CTM 大图按「3 种 8×8 补丁」生成（每个角取原版对应象限）：
- 子图 (0..1, 0..1) 与 (2..3, 2..3)：两邻都连 → 去掉外侧行与列（透明）
- 子图 (2..3, 0..1)：只连左右 → 只去掉外侧**列**
- 子图 (0..1, 2..3)：只连上下 → 只去掉外侧**行**
（外侧列：左半象限取局部 x=0，右半取 x=7；行同理。）
**必须**给 `GtCtmBakedModel` 补 `getRenderTypes` —— 自定义 loader 的模型拿不到 JSON 的 `render_type`，NeoForge 默认走 `ItemBlockRenderTypes.getRenderLayers(state)`，玻璃会被按 solid 画成不透。
资源落点：`src/main/resources/assets/minecraft/{blockstates/glass.json, models/block/glass.json, textures/block/glass_ctm.png}`（`glass.png` 原图不动，当 base；玻璃 pane 不受影响，它只引用贴图）。

## C. 本轮已改的文件（Java 侧，尚未编译）
1. `src\main\java\com\smf\core\client\model\gtctm\GtCtmBakedModel.java`：
   - 新增 `import net.minecraft.client.renderer.ItemBlockRenderTypes;`、`import net.neoforged.neoforge.client.ChunkRenderTypeSet;`
   - 新增字段与构造参数：
```java
    private final ChunkRenderTypeSet renderTypes;
    GtCtmBakedModel(BakedQuad[][][] quads, BakedQuad[][][] activeQuads, TextureAtlasSprite particle,
                    boolean ambientOcclusion, boolean gui3d, boolean blockLight,
                    ItemTransforms transforms, ChunkRenderTypeSet renderTypes) { … }
    @Override
    public ChunkRenderTypeSet getRenderTypes(BlockState state, RandomSource rand, ModelData data) {
        if (this.renderTypes != null) { return this.renderTypes; }
        return ItemBlockRenderTypes.getRenderLayers(state);
    }
```
2. `src\main\java\com\smf\core\client\model\gtctm\GtCtmGeometry.java`：新增 `private final ChunkRenderTypeSet renderTypes;`、构造参数、以及
```java
    private static ChunkRenderTypeSet renderTypes(JsonObject json) {
        if (!json.has("render_type")) { return null; }
        String name = json.get("render_type").getAsString();
        return switch (name) {
            case "minecraft:solid" -> ChunkRenderTypeSet.of(RenderType.solid());
            case "minecraft:cutout" -> ChunkRenderTypeSet.of(RenderType.cutout());
            case "minecraft:cutout_mipped" -> ChunkRenderTypeSet.of(RenderType.cutoutMipped());
            case "minecraft:translucent" -> ChunkRenderTypeSet.of(RenderType.translucent());
            default -> throw new JsonParseException("smfcore:gt_ctm does not know render_type " + name);
        };
    }
```
**还没做**：`GtCtmGeometry.fromJson` 里 `new GtCtmGeometry(...)` 少传第 10 个参数 `renderTypes(json)`；`bake(...)` 里 `new GtCtmBakedModel(...)` 少传 `this.renderTypes`；`GtCtmGeometry` 还缺 `import net.minecraft.client.renderer.RenderType;` 与 `import net.neoforged.neoforge.client.ChunkRenderTypeSet;`。


---

## b218  2026-11-08 18:33  (tier 1, seq 11361-11385)

**主题**：原版玻璃 CTM：脚本首版与两次修正（完成）

新建 `tools/build-glass-ctm.ps1`（`-WhatIf`，参数 `$SrcPath = tools\_vanilla\glass.png` 147 B MD5 `4C39A1D599787BBE5E502FB2F644A213`、输出到 `src\main\resources\assets\minecraft\`）。
## 权威参照：逐格解码 `tempered_glass_ctm.png`（32×32，alpha 直方图 `a=128:936  a=255:88`，即半透明玻璃体 + 不透明框）
```
cell(0,0) 无框（只有玻璃体 + 3 个反光点）      cell(2,0) 整列左侧 #（1..8 行都有）
cell(0,2) 整行顶部 #（第 0 行全是 #）           cell(2,2) 只有 (0,0) 单个 # 像素
cell(2,3) 只有 (0,7) 单个 #                    cell(3,3) 只有 (7,7) 单个 #
```
⇒ 4×4 单元格的语义（与 `GtCtmBakedModel.buildQuad` 的映射一一对应）：
```
(0..1, 0..1)  h&&v&&d  两者+对角全连 -> 完全无框（列和行都去掉）
(2..3, 0..1)  !h && v  只上下连      -> 去掉「行」，保留左右竖向框（整列 8 px，含角像素）
(0..1, 2..3)  h && !v  只左右连      -> 去掉「列」，保留上下横向框（整行 8 px，含角像素）
(2..3, 2..3)  h&&v&&!d 两连但对角不连 -> 只剩「该象限外角」1 个框像素
```
第一版把 (2..3,0..1) 的「列/行」判反了（保了行、删了列），脚本自检直接报 `side-frame cell (2,0) lost part of its left column` / `top-frame cell (0,2) lost part of its top row`。
修法：`$stripColumn = $interior -or $topFrame`、`$stripRow = $interior -or $sideFrame`，并新增「存活框线豁免」——外角像素即使落在被剥离的行/列上也保留：
```powershell
                $drop = ($stripColumn -and $onOuterColumn) -or ($stripRow -and $onOuterRow)
                if (($keepColumn -and $onOuterColumn) -or ($keepRow -and $onOuterRow)) { $drop = $false }
                if ($drop) { $colour = $cleared }
```
（`$keepColumn = $sideFrame`、`$keepRow = $topFrame`；`$interior/$sideFrame/$topFrame/$diagonal` 由 `$cellX -lt 2` / `-ge 2` 组合判定；`$quadX = $cellX % 2`、`$quadY = $cellY % 2` 决定取 base 的哪个 8×8 象限与哪条是外缘。）
对角格单像素：`$cornerX = if ($quadX -eq 0) { 0 } else { $CellSize - 1 }`，Y 同理，颜色取 `$bmpSrc.GetPixel(0, 0)`（= `208,234,233`）。
## 最终产物（已生成并自检通过）
```
src\main\resources\assets\minecraft\textures\block\glass_ctm.png   352 B  32x32
src\main\resources\assets\minecraft\models\block\glass.json        244 B  parent block/block + loader smfcore:gt_ctm + render_type minecraft:cutout + all/particle=minecraft:block/glass, ctm=minecraft:block/glass_ctm
src\main\resources\assets\minecraft\models\item\glass.json           99 B  纯 cube_all（loader 模型没有 elements，物品必须另写）
src\main\resources\assets\minecraft\blockstates\glass.json           79 B  单变体 -> minecraft:block/glass
GLASS CTM DONE: 16 cell(s) in glass_ctm.png, connected vanilla glass with render_type cutout
```
自检覆盖：sheet 32×32、(0,0)/(1,1) 四边无框、(2,0) 左列 8 px 且顶行只剩角、(0,2) 顶行 8 px 且左列只剩角、(2,2) 恰好 1 px 且在外角、内部象限与 vanilla 逐像素相同、模型必须含 `render_type cutout` 且不含 `gtceu:`、item 模型不得带 loader、blockstate 指向 `minecraft:block/glass`。
**决策**：玻璃这套放**模组资源**而不是资源包 —— 连接纹理依赖 `smfcore:gt_ctm` 加载器，且 JSON 的 `render_type` 不会被自定义 geometry 继承。


---

## b219  2026-11-08 18:33  (tier 1, seq 11389-11426)

**主题**：玻璃的 render type 支持 + 构建验证（完成）

`GtCtmBakedModel.java` / `GtCtmGeometry.java` 各加一处（原因：NeoForge 只对「由 elements 构建的模型」应用 `render_type`，loader 模型必须自己带）：
```java
// GtCtmBakedModel
    private final ChunkRenderTypeSet renderTypes;
    GtCtmBakedModel(..., ItemTransforms transforms, ChunkRenderTypeSet renderTypes) { ... }
    @Override
    public ChunkRenderTypeSet getRenderTypes(BlockState state, RandomSource rand, ModelData data) {
        if (this.renderTypes != null) { return this.renderTypes; }
        return ItemBlockRenderTypes.getRenderLayers(state);
    }
// GtCtmGeometry
    private static ChunkRenderTypeSet renderTypes(JsonObject json) {
        if (!json.has("render_type")) { return null; }
        String name = json.get("render_type").getAsString();
        return switch (name) {
            case "minecraft:solid" -> ChunkRenderTypeSet.of(RenderType.solid());
            case "minecraft:cutout" -> ChunkRenderTypeSet.of(RenderType.cutout());
            case "minecraft:cutout_mipped" -> ChunkRenderTypeSet.of(RenderType.cutoutMipped());
            case "minecraft:translucent" -> ChunkRenderTypeSet.of(RenderType.translucent());
            default -> throw new JsonParseException("smfcore:gt_ctm does not know render_type " + name);
        };
    }
```
`fromJson(...)` 末尾传 `renderTypes(json)`，`bake(...)` 末尾传 `this.renderTypes`；新增 import `ItemBlockRenderTypes`、`ChunkRenderTypeSet`、`RenderType`。
NeoForge 默认实现（`IBakedModelExtension.java:84-85`）：`default ChunkRenderTypeSet getRenderTypes(...) { return ItemBlockRenderTypes.getRenderLayers(state); }`。
`$env:GRADLE_USER_HOME='D:\.env\.gradle'; .\gradlew.bat build --console=plain` → **BUILD SUCCESSFUL in 16s**（PowerShell 报 `[exit code: 1]` 是 gradle 写 stderr 的假象）。
jar 内确认：`assets/minecraft/{blockstates/glass.json 79 B, models/block/glass.json 244 B, models/item/glass.json 99 B, textures/block/glass_ctm.png 352 B}`、`GtCtmBakedModel.class 17156 B`、`GtCtmGeometry.class 9955 B`；用 Latin-1 串扫描确认 class 常量池含 `getRenderTypes` / `ItemBlockRenderTypes` / `ChunkRenderTypeSet`。


---

## b220  2026-11-08 18:33  (tier 1, seq 11428-11493)

**主题**：储罐尺寸 GUI：根因与可行 API（未改代码，仅勘察）

## 根因（在 `src\main\kotlin\com\smf\core\machines\ui\MultiblockUI.kt`）
```
MultiblockUI.kt:266-274  fun incrementShape(delta: Int) { ... selection.behavior.handleClick(0, delta) ... }   // ← 行号写死 0
MultiblockUI.kt:133-158  fun shapeSelectionPresentation(): ShapeSelectionPresentation   // 三条线已用 " / " 拼成 title，但 canDecrease/canIncrease 只看 first
MachineUIs.kt:468-518    private fun bindPreviewPage(root: UITemplateElement, ctx: MultiblockUIContext)
                         val previous = root.find<Button>("multiblock_structure_selector_back")
                         val next     = root.find<Button>("multiblock_structure_selector_front")
                         val title    = root.find<TextElement>("multiblock_structure_level")
                         previous?.setOnServerClick { _ -> ctx.incrementShape(-1) }
                         next?.setOnServerClick { _ -> ctx.incrementShape(1) }
```
`LargeTankMultiblockBlockEntity` 对 `ShapeSelection` 注册了三条线（宽 `{3,5,7}` / 高 `{3..7}` / 深 `{3..7}`），`handleClick(line, delta)` 里按 `newShape = activeZ + activeY*5 + activeX*25` 重算 ⇒ 永远只点第 0 行 = 只有宽度能改。
## LDlib2 侧可用 API（都已核实过签名）
```
UIElement.java:322       public UIElement layout(Consumer<LayoutStyle> layout)
UIElement.java:2146      public UIElement copy()  // CODEC 的 NBT 往返；beforeDeserialize 会 clearAllExternalChildren() 且 setId("")  ⇒ 副本不带运行时监听器、不带 id
UIElement.java:1715/1719 public UIElement addServerEventListener(String eventType, UIEventListener listener[, boolean useCapture])
UIElement.java:1723     RPCEventBuilder.simple(UIEvent.class, event -> {...}) 每次 addServerEventListener 建一个 RPCEvent
UISyncManager.java:45    public UISyncManager registerRPCEvent(RPCEvent rpcEvent) { rpcEvents.add(rpcEvent); }   // 纯 List，线上按「注册顺序索引」寻址 ⇒ 客户端与服务端必须按同样顺序构建 UI
LayoutStyle.java:977/982 public LayoutStyle left(StyleLength length) / top(StyleLength length)
LayoutStyle.java:1011/1016 public LayoutStyle left(float position) / top(float position)
UIElement.java:515-523   getMarginTop() / getMarginLeft()；另有 getLayoutX()/getLayoutY()/getSizeHeight()（见 UIElement.java:676-681 的用法）
```
Button 侧：`Button.setOnServerClick(listener)` = `addServerEventListener(UIEvents.MOUSE_DOWN, listener)`（`Button.java:131-134`）。
## 模板是二进制 NBT（不能手改）
`src\main\resources\assets\ldlib2\resources\global\multiblock_gui.ui.nbt`，**16016 B，未压缩（首字节 0A = 根 compound）**。抽取到的 id 串：`multiblock_integrity_status`、`multiblock_running_status`、`multiblock_info`、`multiblock_structure_selector_back`、`multiblock_structure_level`、`multiblock_structure_selector_front`、`multiblock_structure_material_list`、`multiblock_preview_scene`、`multiblock_preview_panel`、`tab_preview_panel`、`tab_preview`、`preview_tab`、`mi_origin_multiblock_module_panel`。
`TaffyPosition` 在 LDLib2 源码里没找到对应文件（`Get-ChildItem -Filter 'TaffyPosition.java'` 返回空），只有 `TaffyLayoutStyle.dsl.kt` 里引用。
## 尚未决定的实现路线（二选一）
- **A（推荐、风险低）**：`incrementShape(line: Int, delta: Int)` + `shapeLineCount()` + `shapeLinePresentation(line)` 三个纯服务端/数据侧 API；UI 侧在 `bindPreviewPage` 里当 `shapeLineCount() > 1` 时用 `previous.copy()` / `next.copy()` / `title.copy()` 克隆出第 2、3 行（副本无监听器、无 id，可安全重绑），用 `layout { it.left(x); it.top(y + k*step) }` 定位，各自 `setOnServerClick { ctx.incrementShape(k, ±1) }`。**无法在本机验证布局**（AGENT.md 禁止 runClient）。
- **B（零 UI 风险）**：只做服务端 API，把三条线做成「点标题切换当前行、± 只调当前行」，但同样需要新元素承接 RPC。

Open objectives:
1. 落地储罐三行调节（用户 m12742 第一问），按方案 A 改 `MultiblockUI.kt` + `MachineUIs.kt`，改完 `gradlew build` + `tools/validate-gt-pack.ps1`，并明确告知用户「布局只能由你在游戏里验」。
2. 原版玻璃连接纹理已生成并构建通过，等用户进游戏看效果（m12742 第二问）。
3. `plasma_turbine` 特化面等用户验收。
4. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1616 / PNGs 1222 / JSONs 243`）。


---

## b221  2026-11-08 19:00  (tier 1, seq 11427-11505)

**主题**：储罐尺寸 GUI 首版（改修饰键，后被实测否掉）

- 按「A 方案」改了 `src\main\kotlin\com\smf\core\machines\ui\MultiblockUI.kt`：新增 `shapeLineCount()`（`selection.params.size.coerceAtLeast(1)`）与 `fun incrementShape(line: Int, delta: Int)`（`selection.behavior.handleClick(line.coerceIn(0, selection.params.size - 1), delta)`），旧 `incrementShape(delta)` 委托给行 0；`shapeSelectionPresentation()` 的 `canDecrease/canIncrease` 从「只看 first」改成 `current.indices.any { ... }`（避免宽度顶到上限后按钮整体变灰）。
- `MachineUIs.kt` 的 `bindPreviewPage` 里两个按钮改成 `ctx.incrementShape(shapeLineFor(event), ±1)`，并加了 `shapeLineFor(event) = when { (event.modifiers and GLFW.GLFW_MOD_CONTROL) != 0 -> 2; (event.modifiers and GLFW.GLFW_MOD_SHIFT) != 0 -> 1; else -> 0 }`，新增 import `UIEvent` 与 `org.lwjgl.glfw.GLFW`。`gradlew build` BUILD SUCCESSFUL。
- **实测无效**（见下一条）：LDlib2 的鼠标事件不带 `modifiers`。


---

## b222  2026-11-08 19:00  (tier 1, seq 11509-11587)

**主题**：修饰键失效定案 + 改用鼠标键位 + 顺手修 JEI 崩溃

## 用户实测与报错（m13074 原文要点）
`经测试玻璃纹理正确，但UI部分我尝试使用Shift +点击或Ctrl +点击均无效果，是因为这个错误吗`
```
java.lang.IllegalStateException: There is no recipe category registered for: RecipeType[uid=modern_industrialization:large_tank, recipeClass=class net.minecraft.world.item.crafting.RecipeHolder]
A recipe category must be registered in order to use this recipe type.
	at mezz.jei.library.recipes.collect.RecipeTypeDataMap.get(RecipeTypeDataMap.java:38)
	...
	at com.smf.core.machines.ui.MachineUIs.openMachineRecipes(MachineUIs.kt:358)
	at com.smf.core.machines.ui.MachineUIs.bindInfoPanelRecipeLookup$lambda$9(MachineUIs.kt:326)
```
⇒ 与 shift/ctrl 无关，是点「查看配方」时我们自己的回退路径炸了。
## 根因一：修饰键根本不可用（LDlib2 源码）
`UIEvent.modifiers` 只在**键盘**事件里被赋值：
```java
// ModularUI.java —— 全部 5 处 ".modifiers = modifiers"
1155: var event = UIEvent.create(UIEvents.KEY_DOWN);   event.modifiers = modifiers;
1224: var event = UIEvent.create(UIEvents.VALIDATE_COMMAND);  event.modifiers = modifiers;
1235: var event = UIEvent.create(UIEvents.EXECUTE_COMMAND);   event.modifiers = modifiers;
1246: var event = UIEvent.create(UIEvents.KEY_UP);     event.modifiers = modifiers;
1259: var event = UIEvent.create(UIEvents.CHAR_TYPED); event.modifiers = modifiers;
// 鼠标按下只写 x / y / button：
 980: var event = UIEvent.create(UIEvents.MOUSE_DOWN);
 981: event.x = (float) mouseX;
 983: event.button = button;
```
而 `event.button` 会随 RPC 序列化（`UIEvent.java:26 readVarInt/writeVarInt(event.button)`），且服务端事件在目标阶段**无条件**发送：
```java
// UIEventDispatcher.java:94-103（target 阶段，与按哪个键无关）
        if (sendServer) {
            var serverEvent = target.getCaptureServerEvent(event.type);
            if (serverEvent != null) { target.sendEvent(serverEvent, event); }
            serverEvent = target.getBaubleServerEvent(event.type);
            if (serverEvent != null) { target.sendEvent(serverEvent, event); }
        }
```
## 根因二：JEI 崩溃
`large_tank` 不是配方机器，`RecipeType.create(ns, path, RecipeHolder::class.java)` 从没注册成 JEI 分类，`RecipeTypeDataMap.get()` 直接抛异常。已加保护（`MachineUIs.kt`，`openMachineRecipes` 末尾）：
```kotlin
        // Multiblocks that are not recipe machines at all (the large tank, for instance) never registered
        // their recipe type as a JEI category, and asking JEI for the categories of an unregistered type
        // throws IllegalStateException. Nothing to show in that case, so swallow it.
        runCatching { jeiRuntime.recipesGui.showTypes(listOf(fuelPage)) }
```
## 最终方案：用鼠标键位选行
`MachineUIs.kt`（删掉 GLFW import）：
```kotlin
    /**
     * The size line the arrow buttons step, chosen by the mouse button.
     * ... The click modifiers cannot help here: LDlib2 only fills [UIEvent.modifiers] for keyboard events,
     * so a mouse-down always carries zero. The mouse button itself is transmitted with the server event.
     */
    private fun shapeLineFor(event: UIEvent): Int = when (event.button) {
        1 -> 1
        2 -> 2
        else -> 0
    }
```
| 鼠标 | 调整 |
|---|---|
| 左键 `<` `/` `>` | 宽度 X `{3,5,7}` |
| 右键 `<` `/` `>` | 高度 Y `{3..7}` |
| 中键 `<` `/` `>` | 深度 Z `{3..7}` |

`gradlew build` → BUILD SUCCESSFUL；`tools/validate-gt-pack.ps1` → VALIDATION PASSED（`Files 1616 / PNGs 1222 / JSONs 243`）。
**用户已实测通过**（m13117：`兄弟，我测试过了，没有问题`）。

Open objectives:
1. 用户 m13117 新要求：`modern_industrialization:large_tank` 多方块核心在物品栏/JEI 按住 shift 的提示里已有「结构中的每个方块能存储64桶流体」，需要把**鼠标键位操作方式**也写进去，要求「尽量精悍」且**做好 i18n**（本轮进行中）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b223  2026-11-09 03:17  (tier 1, seq 11588-11613)

**主题**：按钮方案与 JEI 修复的汇报（已完结）

- 向用户交付：`MachineUIs.kt` 的 `shapeLineFor(event) = when (event.button) { 1 -> 1; 2 -> 2; else -> 0 }`（左键宽 / 右键高 / 中键深），并解释为什么修饰键不可用（LDlib2 只在键盘事件里填 `UIEvent.modifiers`，`ModularUI.java:980-985` 的 mouse-down 只写 x/y/button；而 `UIEventDispatcher.java:94-103` 在 target 阶段无条件把 server 事件发出去，所以 `button` 一定能到服务端）。
- JEI 崩溃修复：`openMachineRecipes` 末尾改成 `runCatching { jeiRuntime.recipesGui.showTypes(listOf(fuelPage)) }`，因为 `large_tank` 的 recipe type 从未注册成 JEI 分类，`RecipeTypeDataMap.get()` 会抛 `IllegalStateException: There is no recipe category registered for: RecipeType[uid=modern_industrialization:large_tank, ...]`。
- `gradlew build` BUILD SUCCESSFUL；提示用户这次动了 Java/Kotlin 需要重启客户端。用户随后实测通过。


---

## b224  2026-11-09 03:17  (tier 1, seq 11619-11811)

**主题**：工具提示 + 崩溃修复 + 三件方块移植（含 9 个用户请求）

## A. `large_tank` 按键提示（m13117 请求：把鼠标键位写进 shift 提示，要精悍、要做 i18n）
新建 `src/main/kotlin/com/smf/core/client/MachineTooltipHandler.kt`：
```kotlin
@EventBusSubscriber(modid = SMFCore.ID, value = [Dist.CLIENT])
object MachineTooltipHandler {
    private val LARGE_TANK = ResourceLocation.fromNamespaceAndPath("modern_industrialization", "large_tank")

    @JvmStatic
    @SubscribeEvent
    fun onItemTooltip(event: ItemTooltipEvent) {
        if (!Screen.hasShiftDown()) return
        val item = event.itemStack.item as? BlockItem ?: return
        if (BuiltInRegistries.BLOCK.getKey(item.block) != LARGE_TANK) return
        event.toolTip.add(Component.translatable("tooltip.smfcore.large_tank_size_keys").withStyle(ChatFormatting.GRAY))
    }
}
```
lang：`assets/smfcore/lang/en_us.json` 加 `"tooltip.smfcore.large_tank_size_keys": "Size arrows: left click width, right click height, middle click depth"`；`zh_cn.json` 加 `"尺寸箭头：左键调宽 / 右键调高 / 中键调深"`（按该文件既有习惯写成 `\uXXXX` 转义）。
**崩溃教训（m13193 用户报「游戏崩溃了」）**：`run/crash-reports/crash-2026-11-09_03.03.55-fml.txt` 里
```
Caused by 0: java.lang.RuntimeException: java.lang.IllegalArgumentException:
    Method ... MachineTooltipHandler.onItemTooltip(...ItemTooltipEvent) annotated with @SubscribeEvent is not static
Failure message: SMF Core (smfcore) has failed to load correctly
```
Kotlin `object` 里的普通函数编译成实例方法，FML 要求 `@SubscribeEvent` 方法必须 static → 加 `@JvmStatic` 后 `javap` 确认 `public static final void onItemTooltip(...)`。
**javap 可用**：`C:\Program Files\Zulu\zulu-25\bin\javap.exe`（之前说「本机没有 javap」是错的，只是不在 PATH 上）。
## B. `modern_industrialization:implosion_compressor - gtceu:implosion_compressor`（已完成）
- MI 单方块，casing `solid_titanium_machine_casing`，`front`=`machines/compressor/overlay_front_titanium`、`front_active`=`..._active_titanium`；这两个贴图**只有 `implosion_compressor.json` 引用**。
- GT 是多方块、casing `machine_casing_solid_steel`，四态：idle `overlay_front.png`(2064 B `FD5D00554C36E34CFF32A80D2D030318`)+emissive(126 B `B3DFB896...` **0 像素**)；paused 忽略；active `overlay_front_active.png`(2088 B `A9914E4A3423A64C12CCA6EF88B8929C`)+emissive(192 B，26 px：`25,25,25`×12/`32,13,0`×8/`64,26,0`×4/`0,255,0`×2)。
- 在 `tools/build-machine-skins.ps1` 表尾新增 `'implosion_compressor'`（`GtRoot='multiblock/implosion_compressor'`、`OutDir='textures/block/machines/compressor'`，两项各带 Md5 / Active 带 `Emissive`）。产物 673 B / 687 B，与源逐像素 0 差异，`VALIDATION PASSED`。
## C. `modern_industrialization:industrial_tnt - gtceu:industrial_tnt`（已完成，普通方块）
- GT：`cube_bottom_top`，`bottom=minecraft:block/tnt_bottom`、`side=gtceu:block/industrial_tnt_side`(1203 B `0A8EC81BB6B1C23D094D1060CAFDEFF5`)、`top=minecraft:block/tnt_top`。
- MI：同名三槽 `itnt` / `itnt_top` / `itnt_bottom`，只被 `industrial_tnt.json` 引用。
- 原版两张从 `build/moddev/artifacts/neoforge-21.1.244-client-extra-aka-minecraft-resources.jar` 解到 `tools/_vanilla/{tnt_top.png 200 B 72FB178F51DE893526849C8CC035B45D, tnt_bottom.png 105 B 2BDBB57EBF0334EA17BB3AAF65EE96B0}`。
- 新建表驱动工具 **`tools/build-plain-faces.ps1`**（`-Name`/`-WhatIf`、源 MD5+字节数钉死、支持 `gtceu:` 与 `minecraft:` 两种源命名空间、备份 `%TEMP%\plain-faces-before\<ns>\<rel>`、逐字节复制 + 写后校验 MD5），已加入 `tools/build-gt-pack.ps1` 的 `[post]` 列表（`'build-plain-faces.ps1'`）。三张图 MD5 与源完全相同，`VALIDATION PASSED`。
## D. 用户问「格雷科技有指南书吗」（答：没有）
GTCEu Modern **没有**游戏内指南书：物品表里没有 book/manual/guide 类物品；源码搜 `patchouli|guideme` 零命中（不是缺前置）。唯一相近的是 `gtceu:terminal`（`GTItems.java:2206`），语言文件 `"item.gtceu.terminal.tooltip": "Shift + R-Click on a controller to automatically build the multiblock"`，是**多方块预览/自动建造终端**（`TerminalBehavior` 存 `MultiblockMachineDefinition`/`MultiblockSchemaInfo`/`controllerPos`，开 `MultiblockPreviewWidget` 面板）。格雷的「说明书」实际是 JEI/EMI + 结构预览 + 外部 Wiki。
## E. `modern_industrialization:large_tank_hatch` 四个侧面统一为流体输出口（已完成）
- `LargeTankHatch.java:56` `super(bep, ..., OrientationComponent.Params.noFacingNoOutput())` ⇒ **既不报 frontDirection 也不报 outputDirection**，`MachineBakedModel` 里只有 `side` 槽会被烘焙，正好铺满四个水平面。
- 在 `tools/build-io-hatches.ps1` 新增 `tank` 分类（`$wanted` 现为 `@('item','fluid','energy','machine','tank')`），写出 `models/block/large_tank_hatch.json`（248 B）：
```json
{ "casing": "steel",
  "default_overlays": {
    "side":   "modern_industrialization:block/hatch_io/fluid_face_output",
    "output": "modern_industrialization:block/hatch_io/fluid_face_output" },
  "loader": "modern_industrialization:machine" }
```
  校验：必须 `casing steel`、两槽都指 `fluid_face_output`、**不得有 `"front"`**、不得含 `gtceu:`。
## F. 现成可复用的 `hatch_io` 资产清单（后续设计要用）
```
fluid_face_input.png     849 B  16x96(6 帧)  A2F6E32839B3  + mcmeta frametime 2   ← 绿框
item_face_input.png      849 B  16x96(6 帧)  A2F6E32839B3  （与 fluid 那张 MD5 相同）
fluid_face_output.png    809 B  16x96(6 帧)  7674F0E4C95B  + mcmeta frametime 2   ← 红框
item_face_output.png     809 B  16x96(6 帧)  7674F0E4C95B  （与 fluid 那张 MD5 相同）
fluid_side.png / item_side.png   217 B  16x16  6C6F837EC052   （6x6=36 个不透明像素）
item_auto_input.png   629 B 16x16  B7F4B164B32D      item_auto_output.png  641 B 16x16  18044E64FDF8   （橙色）
fluid_auto_input.png  634 B 16x16  699F117F0D69      fluid_auto_output.png 637 B 16x16  A17A9ABB61D7   （蓝色）
energy_* 共 15 张（5 档 × in_face/out_face/out_core）
```
⇒ 环框颜色只区分**输入(绿)/输出(红)**，物品与流体不区分；四箭头按物品(橙)/流体(蓝)区分。
**四箭头原始来源**（`tools/build-io-hatches.ps1` 的 `Assert-Source`）：`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/overlay/machine/` 下的 `overlay_item_hatch_input/output.png`、`overlay_fluid_hatch_input/output.png`、以及 `overlay_dual_hatch_output.png`（一个文件同时含橙左右 + 蓝上下两半，脚本按左右/上下切开复用，**不自绘**）。

Open objectives:
1. `modern_industrialization:nuclear_fluid_hatch`、`modern_industrialization:nuclear_item_hatch`（用户 m13327，当前任务，见下一条用户消息）。
2. `plasma_turbine` 特化面等用户验收（铱色外框 + 黑窗 + 指示点 RGB + 雪佛龙带同拍渐变）。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1616 / PNGs 1222 / JSONs 243`）。


---

## b225  2026-11-09 03:42  (tier 1, seq 11812-11843)

**主题**：`large_tank_hatch` 四面统一（已交付）

【用户原文（m13327 的上一件）】large_tank_hatch「4side均使用带红色动画的流体输出口特化面」
- `LargeTankHatch.java:56` `super(bep, ..., OrientationComponent.Params.noFacingNoOutput())` ⇒ 既不报 `frontDirection` 也不报 `outputDirection`，`MachineBakedModel` 里只有 `side` 槽会被烘焙，正好铺满四个水平面。
- 在 `tools/build-io-hatches.ps1` 新增 `tank` 分类，写出 `models/block/large_tank_hatch.json` 248 B（`casing: steel`、`side` 与 `output` 都指 `hatch_io/fluid_face_output`），校验：不得有 `"front"`、不得含 `gtceu:`。
- 当时产物与汇报已交付；后续（下一块）该模型改成指 `io_face_both`。


---

## b226  2026-11-09 03:42  (tier 1, seq 11849-11939)

**主题**：两个核反应堆仓室的特化面（已交付，含一次用户纠正）

【用户原文（m13327）】
```
接下来要处理两个特殊的仓室modern_industrialization:nuclear_fluid_hatch、modern_industrialization:nuclear_item_hatch，这两个仓室的不同之处在于，特异化面只存在于顶部，并且该仓室同时支持同一种材料的同时自动输入输出，所以我希望你为这两个分别设计顶部界面
1、首先制作一个新的动画环（之前都是分开的输入为绿输出为红，现在制作一个新的绿+红=？）作为顶部面，nuclear_fluid_hatch、nuclear_item_hatch统一，并把刚才给large_tank_hatch的4side改动也换成这个新的（因为我发现那个也是流体同时IO）
2、制作两种新的上下左右四箭头 …… 流体为左右外指（不变）上下内指（也是蓝……复用裁切已有资源不要自绘），物品为上下外指（不变）左右内指（也是橙……）
3、完成nuclear_fluid_hatch、nuclear_item_hatch即可
```
## A. MI 侧事实
```java
// NuclearHatch.java
super(bep, new MachineGuiParameters.Builder(isFluid ? "nuclear_fluid_hatch" : "nuclear_item_hatch", true).build(),
      OrientationComponent.Params.noFacingNoOutput(!isFluid, isFluid));
// OrientationComponent.java:154
public static Params noFacingNoOutput(boolean hasExtractItems, boolean hasExtractFluids) {
    return new Params(false, false, hasExtractItems, hasExtractFluids, false); }
// NuclearHatch.getMachineModelData()
data.outputDirection = Direction.UP;
data.itemAutoExtract = orientation.extractItems;
data.fluidAutoExtract = orientation.extractFluids;
// MachineBakedModel.java:157-164 —— 三个槽都烙在 data.outputDirection（这里= UP）上
if (sprites[24] != null)        { quads.add(ModelHelper.bakeSprite(vc, data.outputDirection, sprites[24], -3 * Z_OFFSET)); }
if (data.itemAutoExtract)      { quads.add(ModelHelper.bakeSprite(vc, data.outputDirection, sprites[25], -3 * Z_OFFSET)); }
if (data.fluidAutoExtract)     { quads.add(ModelHelper.bakeSprite(vc, data.outputDirection, sprites[26], -3 * Z_OFFSET)); }
```
⇒ 特化面走 **`top` 槽**；四箭头 `item_auto`/`fluid_auto` 也画在**同一顶面**。`NuclearHatch` 只注册一个 `AutoExtract(orientation, Display.BOTH)`，`tick()` 里 `autoInsertX(...)` 与 `autoExtractX(...)` 共用 `orientation.extractX` 一个开关 ⇒ 一个标志同时控制双向。
原模型：`nuclear_fluid_hatch.json` 247 B（`casing: nuclear_casing`、`fluid_auto -> overlays/fluid_auto`、`top -> overlays/output_fluid`）；`nuclear_item_hatch.json` 244 B（`item_auto -> overlays/item_auto`、`top -> overlays/output_item`）。
## B. 格雷箭头图的真实语义（实测逐格）
```
overlay_item_hatch_input  675 B 3F2EA01C24B24682FA4C828AC43B5CBF   四箭头全部「指向中心」
overlay_item_hatch_output 668 B 54966C1F81F2415588843E24E749FE16   四箭头全部「背离中心」
overlay_fluid_hatch_input 679 B 46DEF024691DBF758615A4FE3EA22033   同上（蓝）
overlay_fluid_hatch_output 680 B F5BCA67CA7AAB87DD0C8D6ACF5F7468B  同上（蓝）
overlay_dual_hatch_output 195 B 3535C34D1B3A92B93D87BF099CD87F13  橙左右外指 + 蓝上下外指
```
**顶面被 MI 转了 90°**（用户实测：`fluid_auto` 的上下箭头在顶面显示成左右），故「纹理上下轴 ↔ 玩家左右轴」。据此新图按纹理空间拼：流体=上下取 output、左右取 input；物品=左右取 output、上下取 input。
## C. 环的三种方案与最终决定（用户 m13405 纠正：`你理解错了，我的意思是类似红+绿=黄这样`）
- 第一版做成「红环 + 跑动绿点」，被否。
- 朴素混色实测都是泥：平均 `(217,80,80)+(131,205,119)` → `174,142,100`；相乘 → `111,64,37`；滤色 → `233,225,198`。
- **采用逐通道取亮、压蓝**：`R = Max(Rg,Rr)`、`G = Max(Gg,Gr)`、`B = Min(Bg,Br)` → `(217,205,80)` 正黄；整圈 28 px 落在 `152,135,33`～`228,234,128`，绿通道随源图高光逐帧移动（亮段从下往上走），6 帧 `frametime 2`。
## D. 代码（`tools/build-io-hatches.ps1`）
- `New-HatchModel` 新增第 7 个参数 `[string]$Top`；
- 新增 `New-DualRingFace $Port $InFrames $OutFrames $Frames`（逐通道合成，见上）；
- 新增 `New-ChevronPair $Horizontal $Vertical`（行带 y≤2 / y≥13 取 `$Vertical`，列带 x≤2 / x≥13 取 `$Horizontal`，其余透明）；
- `$wanted` 改为 `@('item', 'fluid', 'energy', 'machine', 'nuclear')`（原 `tank` 并入 `nuclear`）。
## E. 产物（`run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/`）
```
models/block/nuclear_fluid_hatch.json  256 B  {casing nuclear_casing, top -> hatch_io/io_face_both, fluid_auto -> hatch_io/nuclear_fluid_auto}
models/block/nuclear_item_hatch.json   254 B  {casing nuclear_casing, top -> hatch_io/io_face_both, item_auto  -> hatch_io/nuclear_item_auto}
models/block/large_tank_hatch.json     238 B  {casing steel, side 与 output 都 -> hatch_io/io_face_both}
textures/block/hatch_io/io_face_both.png          830 B  16x96 6 帧 + mcmeta 44 B {"animation":{"frametime":2}}
textures/block/hatch_io/nuclear_fluid_auto.png    209 B  16x16（蓝：上下外指 + 左右内指）
textures/block/hatch_io/nuclear_item_auto.png     216 B  16x16（橙：左右外指 + 上下内指）
```
## F. 校验（`-Name nuclear` 分支）
环的 28 个像素（x/y 4..11 的边框）逐帧必须**全部为黄**（`R>120 && G>90 && R>B+60 && G>B+40`），且**相邻帧不得完全相同**（防动画变静图）；两张箭头图上下带与左右带各须 ≥8 像素；三个模型必须含指定 needle、不得有 `"front"`、不得含 `gtceu:`。
`IO HATCH DONE` + `VALIDATION PASSED`（仅 gravichestplate 固定警告）。


---

## b227  2026-11-09 03:42  (tier 1, seq 11947-11950)

**主题**：运行时上下文快照（工作目录 `D:\IdeaProjects\SMF-core`；danger-full-access；审批禁用，不设 `sandbox_permissions`）

Open objectives:
1. 回答用户 m13427：格雷模组与 `.refer` 里有无 `nuclear_reactor`（核反应堆）相关纹理（**当前任务**）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1616 / PNGs 1222 / JSONs 243`）。


---

## b228  2026-11-09 05:47  (tier 1, seq 11940-11953)

**主题**：答复：格雷有无 nuclear_reactor 纹理（m13427）

搜索结论（两个 `.refer` GT 树 + GT 模组）：
- **GT 没有核反应堆方块，也没有 `nuclear_reactor` 相关贴图。** 命中项只有三类：① 核材料物品（uranium_235/238、plutonium_239/241、thorium、neutronium、duranium、ruthenium_trinium_americium_neutronate 的矿石/粉/板/杆/桶）；② 别的反应堆（`textures/block/generators/naquadah_reactor_{fluid,solid}/` 各 front/back/side/top + `_active` 与 47 B mcmeta；`textures/block/multiblock/fusion_reactor/` 366 B 那套与 `fusion/` 2259/2816/340 B；`machines/chemical_reactor/` 296/637/475 B 与 `multiblock/large_chemical_reactor/` 2006/2260/393 B）；③ 只有配方没有方块（`data/recipe/serialized/chemistry/NuclearRecipes.java` 1847 B、`ReactorRecipes.java` 34374 B）。
- **MI 侧有**，且包内这些图当时仍是 MI 原画：`textures/block/machines/nuclear_reactor/overlay_front.png` 28662 B、`overlay_front_active.png` 28729 B + mcmeta 45 B、`textures/block/machines/hatch_nuclear/overlay_top.png` 28294 B、`textures/block/nuclear_machine_casing.png` 454 B、`textures/gradient_maps/nuclear_alloy.png` 3018 B。机壳两套早已换过：`nuclear_casing.png` 2271 B + `_ctm` 749 B、`pipe_casing/nuclear_alloy_all.png` 335 B + `_ctm` 688 B。
- 结论：真正“欠着”的只有 `machines/nuclear_reactor/overlay_front(_active)` 一对正面；因为格雷没有对应物，只能借聚变堆正面、纳夸达反应堆正面（529/557 B + 4 帧）或自绘黄环。


---

## b229  2026-11-09 05:47  (tier 1, seq 11962-11968)

**主题**：答复：GTNH 用的是不是现代纹理（m13441）

- GTNH = **1.7.10** 整合包，底层是 **GT5U**（GregTech 5 Unofficial，由 GTNH 团队接手维护），贴图是经典 GT5 风格：16×16、纯平块面、高对比、无连接纹理。
- 我们目前移植的来源是 **GTCEu / GregTech Modern**（1.20.1 / 1.21 NeoForge），那套是 16×16 基础图 + **32×32 CTM 连接大图** + 独立 emissive 层 + 多帧动画，`.refer/GregTech_Refreshed_v0.7_Modern` 的 `Modern` 就是这个意思。
- 技术差别：GTNH 机壳一张图铺满；GTM 机壳靠 `_ctm.png` 让相邻同种方块自动连成整墙（正是我们 `smfcore:gt_ctm` 实现的 h/v/d 三向选格）。
- 对工作影响：无法从 GTNH 借任何东西补“核反应堆”那张脸（GT5 画法放进来会割裂）；反过来若想要 GT5 味道，`.refer` 里没有 GT5U 资源，得另找。
- 已向用户声明：该轮未联网核对（搜索服务缺 key），结论基于既有认知；版本与风格归属有把握，GTNH 用哪个社区美化包可能随时间变化。

Open objectives:
1. 用 `gtceu:radioactive_hazard_sign_block` 的警示牌特化面，在 `modern_industrialization:nuclear_alloy_machine_casing_pipe` 底壳上做出 `modern_industrialization:nuke`，保持四个侧面（m13597，进行中）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个，等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b230  2026-11-10 14:16  (tier 1, seq 11969-12024)

**主题**：`nuclear_reactor` 特化面改用 Modern REIndustrialization 的版本（已交付）

【用户原文（m13448）】`试一下D:\IdeaProjects\SMF-core\.refer\Modern REIndustrialization中nuclear_reactor给出的特化面`
## 源
```
.refer/Modern REIndustrialization/assets/modern_industrialization/textures/block/machines/nuclear_reactor/
  overlay_front.png              5480 B  16x16  MD5 1103D1713A06E74645DC727753B7969D
  overlay_front_active.png       5935 B  16x64  MD5 7FBFB30B10740D622C401A52F062C95D
  overlay_front_active.png.mcmeta 45 B          MD5 E290C210ABC9AC9BC42FC8315B1AE534  {"animation":{"frametime":2}}
.models/machine/nuclear_reactor.json 只是一个 overlay 片段（无 casing / 无 loader）
```
其 blockstate 指向 `modern_industrialization:block/nuclear_reactor`（MI 自己的模型），而 MI 模型本就采样这两个贴图名 ⇒ **只换贴图即可，模型不动**。
## 图的内容
138 个不透明像素 + 117 全透明 + 1 半透明：内缩圆角灰框（rows 2..13 / cols 2..13），上半是暗腔体 + 深绿燃料格 + 黄色指示条，中间一条 alpha 128 的横缝，下半是蓝/灰交替的回路格。四帧实测差异 f0↔f1 25 px、f1↔f2 24、f2↔f3 19、f3↔f0 20；idle ↔ active f0 差 37 px（黄色指示条逐帧右移、绿格逐个点亮）。
**透明能成立的前提**：MI 机器模型固定 `cutoutMipped` —— `MachineBakedModel.java:207-208  public ChunkRenderTypeSet getRenderTypes(...) { return CUTOUT_MIPPED; }`（`CUTOUT_MIPPED = ChunkRenderTypeSet.of(RenderType.cutoutMipped())`，`:56`）。
## 工具改动（`tools/build-plain-faces.ps1`）
- 新增 `$ReiTextures = Join-Path $RepoRoot '.refer/Modern REIndustrialization/assets/modern_industrialization/textures'`；
- `Resolve-Source` 增加 `rei:` 命名空间，并支持非图片后缀（`$fileName = if ($path.EndsWith('.png') -or $path.EndsWith('.mcmeta')) { $path } else { $path + '.png' }`）；
- 写盘循环里对 `.mcmeta` 跳过位图探测（只按字节数报告）；
- 表项：
```powershell
    'nuclear_reactor' = @{
        Ns     = 'modern_industrialization'
        OutDir = 'textures/block/machines/nuclear_reactor'
        Files  = @(
            @{ Out = 'overlay_front.png';        Src = 'rei:block/machines/nuclear_reactor/overlay_front';        Md5 = '1103D1713A06E74645DC727753B7969D'; Size = 5480 }
            @{ Out = 'overlay_front_active.png'; Src = 'rei:block/machines/nuclear_reactor/overlay_front_active'; Md5 = '7FBFB30B10740D622C401A52F062C95D'; Size = 5935 }
            @{ Out = 'overlay_front_active.png.mcmeta'; Src = 'rei:block/machines/nuclear_reactor/overlay_front_active.png.mcmeta'; Md5 = 'E290C210ABC9AC9BC42FC8315B1AE534'; Size = 45 }
        )
    }
```
  该脚本已在 `tools/build-gt-pack.ps1` 的 `[post]` 列表里，所以重建不会退回 MI 原画。
## 结果
三份写入并被 MD5 复核；MI 原件 28662 / 28729 / 45 B 备份到 `%TEMP%\plain-faces-before\modern_industrialization\textures\block\machines\nuclear_reactor\`。`VALIDATION PASSED — Files 1623 / PNGs 1225 / JSONs 246`。


---

## b231  2026-11-10 14:16  (tier 1, seq 12025-12058)

**主题**：删掉 `nuke` 的附加纹理，回到 MI 自身资源（已交付）

【用户原文（m13504）】`删除modern_industrialization:nuke的附加纹理，使其回到MI模组自身的纹理`
## 事实
包内四份与 MI jar / CTMI **逐字节相同**：
```
textures/block/nuke.png         28459 B  D94783574C2F1687BCFFBC3054F918BB
textures/block/nuke_bottom.png  28309 B  0C3E2742069E13C8CDE749613BC4A625
textures/block/nuke_top.png     28348 B  DF71AABB67C206FFE5C7D12F196B95C3
models/block/nuke.json            234 B  4B37D28ECB85128F627F7D5BF4A603D0
```
包内没有 `blockstates/nuke.json`（一直走 MI 自己的）。
## 做法
四份全部删除（备份 `%TEMP%\nuke-before\modern_industrialization\`），并给 `tools/build-gt-pack.ps1` 加了排除表，防止重建时从 CTMI 又拷回来：
```powershell
$script:DroppedFromCtmi = @(
    'modern_industrialization/textures/block/nuke.png'
    'modern_industrialization/textures/block/nuke_bottom.png'
    'modern_industrialization/textures/block/nuke_top.png'
    'modern_industrialization/models/block/nuke.json'
)
```
两条复制循环都加了 `if ($script:DroppedFromCtmi -contains ($t + '/' + ($rel -replace '\\', '/'))) { continue }`（模型循环同理用 `$nsDir.Name + '/' + $kind + '/' + …`），并在模型复制之后加一段显式 `Remove-Item` 清理旧残留。
守卫表达式用真实相对路径回放过：`nuke*` 与 `nuke.json` → SKIPPED，`nuclear_casing.png` / `nuclear_reactor.json` → copied（不误伤）。
## 结果
`VALIDATION PASSED — Files 1619 / PNGs 1222 / JSONs 245`（1623→1619）。


---

## b232  2026-11-10 14:52  (tier 1, seq 12059-12114)

**主题**：`nuclear_alloy_machine_casing_pipe` 配色改为与 `nuclear_casing` 一致（已交付）

【用户原文（m13538）】`将modern_industrialization:nuclear_alloy_machine_casing_pipe配色改为modern_industrialization:nuclear_casing，注意是配色，纹理不要变`
## 做法（`tools/build-vent-pipe-casing.ps1`）
- 原表项借 `hpca/computer_casing/side.png` 再乘紫调 `PaletteTint = 0x947C93`（那是给 `blastproof_casing` 用的），换成机壳自己的源头贴图，`PaletteIn`/`PaletteTint` 全删：
```powershell
    'nuclear_alloy_machine_casing_pipe' = @{
        Material   = 'nuclear_alloy'
        Palette    = 'textures/block/casings/gcym/corrosion_proof_casing.png'
        PaletteMd5 = 'D34EB11AD53F0940B6BA63409EDDBFF6'
        DarkLift   = 0.0
        WhiteModel = 'robust'
        Short      = 'nuclear_alloy'
    }
```
  `tools/build-gt-ctm-casing.ps1` 里 `nuclear_casing` 的 `GtBase` 正是 `block/casings/gcym/corrosion_proof_casing`（`BaseMd5 = D34EB11AD53F0940B6BA63409EDDBFF6`，2271 B），所以两边永远同源。
- 新增每表项可覆盖的 `DarkLift`（默认 `$RobustDarkLift = 0.34`）：
```powershell
        $lift = if ($spec.Contains('DarkLift')) { [double]$spec.DarkLift } else { $RobustDarkLift }
        $outBase     = Convert-ToPalette $bmpRobustBase    $ramp $range[0] $range[1] $lift
        $outSheet    = Convert-ToPalette $bmpRobustSheet   $ramp $range[0] $range[1] $lift
```
  原因：`Convert-ToPalette` 的 `$t = $DarkLift + (1.0 - $DarkLift) * $t` 会把输入压进 `[0.34,1]`，整条色阶只剩中间偏亮那段；机壳最暗本就是 `32,34,23`（近黑），抬起只会变成另一种材质。头部参数说明补了 `DarkLift` 条目。
## 结果
```
管道      32,34,23  46,47,33  60,60,43  72,72,53  87,84,64  101,97,75  111,106,82  122,116,91  140,133,105
核机壳    32,34,23  45,46,32  59,59,43  72,72,53  86,83,63  100,96,74   112,107,83  126,120,94  140,133,105
nuclear_alloy_all.png 335 B(MD5 9A5E706738336533D385CEAE0C554DE7) + _ctm 688 B
"GregTech robust casing sheet recoloured 1:1 (no cells rebuilt)"；VALIDATION PASSED — Files 1619 / PNGs 1222 / JSONs 245
```
差值 ≤4 来自插值取整。纹理形状（robust 白模的浮雕与连接格）一字未改。


---

## b233  2026-11-10 14:52  (tier 1, seq 12117-12124)

**主题**：`nuke` 换成格雷警示牌（已交付）

【用户原文（m13597）】`把gtceu:radioactive_hazard_sign_block特化面扣下来安在modern_industrialization:nuclear_alloy_machine_casing_pipe底壳上当modern_industrialization:nuke，还保持4side就行`
## 源
`gtceu:radioactive_hazard_sign_block`：blockstate 98 B、模型 135 B（`cube_all`，`all = gtceu:block/casings/signs/machine_casing_radioactivehazard`）、贴图 `.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/casings/signs/machine_casing_radioactivehazard.png` **592 B / MD5 06E1F1C6BE5B5AEEB33C0F8202390871 / 16×16 / 17 色调 / 无透明**。
- 琥珀警示符 6 档共 **74 px**：`228,181,44`×36 / `217,167,37`×12 / `153,88,0`×10 / `162,100,5`×10 / `206,154,31`×4 / `134,105,45`×2。
- 钢板灰 8 档：`49,45,41`×32 / `133,128,123`×27 / `74,70,65`×21 / `121,117,111`×19 / `86,82,77`×19 / `61,57,52`×15 / `109,105,99`×13 / `99,95,89`×13。
## 抠图判据（`tools/build-nuke.ps1`）
```powershell
function Test-SignPixel {
    param($Pixel)
    return (($Pixel.R -gt ($Pixel.B + $SignMinWarm)) -and ($Pixel.R -gt $SignMinRed))
}   # $SignMinWarm = 30, $SignMinRed = 120
```
灰板最暖一档 `49,45,41` 的 R−B = 8，离阈值极远，不会误判；抗锯齿边全部落在阈值内侧，74 px 不多不少。
## 产物（`run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/`）
```
textures/block/nuke.png  382 B  MD5 6BE9B6C30E7A2A61D7BF7F87F21BC8C4   机壳 + 74 px 警示符（四面共用）
textures/block/nuke_top.png / nuke_bottom.png  322 B  MD5 584BEDA677127488A42C64DA43E229AD（当时=机壳原样，后被改）
```
自检：符号像素数 == 74；其余 182 px 与机壳逐像素相同；上下盖与机壳逐像素相同。
`VALIDATION PASSED — Files 1622 / PNGs 1225 / JSONs 245`。


---

## b234  2026-11-10 14:52  (tier 1, seq 12128-12151)

**主题**：校验与重建链路（已交付）

- `tools/build-gt-pack.ps1` 的 `[post]` 列表末尾加入 `'build-nuke.ps1'`（注释：Needs build-vent-pipe-casing.ps1 to have written the nuclear alloy casing first）——顺序要紧，它读的是管道脚本刚生成的机壳。
- `$script:DroppedFromCtmi` 从四条收成一条（只留 `modern_industrialization/models/block/nuke.json`），三张贴图归 `build-nuke.ps1` 生成，否则 `-Clean` 会被 CTMI 原画盖掉。
- 两脚本 `Parser::ParseFile` 全通过；`VALIDATION PASSED — Files 1622 / PNGs 1225 / JSONs 245`。


---

## b235  2026-11-10 14:52  (tier 1, seq 12218-12262)

**主题**：`nuke` 顶底换成凹盖 + 查出 TNT 根因（已交付）

【用户原文（m13639）】`我发现核弹的顶部和底部你用的还是原本的TNT，要不然你换个色吧，现在看着太违和，或者你把侧面这个modern_industrialization:nuclear_alloy_machine_casing_pipe面中间扣空盖在顶部和底部也行，这个不用做连接纹理`
## A. 凹盖（`tools/build-nuke.ps1` 新增 `Get-ToneList` / `Get-Opaque` + 盖子生成）
```
band 0..1 / 14..15   机壳铆钉边框，逐像素原样（共 112 px = 256 - 12x12）
rim  2 / 13          上/左 1 px 阴影 = 机壳最暗档 32,34,23；下/右 1 px 受光 = 第 4 档 72,72,53
floor 3..12          2x2 网格，在 32,34,23 与 46,47,33 之间按 (floor(x/2)+floor(y/2))%2 交替
```
只用机壳自己 9 档里的 3 档；无连接纹理、无 mcmeta（`nuke` 本就是 `cube_bottom_top`）。
校验：外圈必须 112 px 与机壳全等；凹坑颜色数必须 3；三色必须在机壳调色板内。
产物 `nuke_top.png` / `nuke_bottom.png` **285 B，MD5 F845ED11D4B14B938A18F3319D9BA578**。
## B. 真正的根因：模型根本没指向 `nuke_top`
用户 m13679 原文：`我并没有安装CTMI资源包，目前核弹的顶和底仍然是原版MI样式`
从**实际运行的 jar**（`D:\.env\gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\532d3bfb1649c2934907e1113bc79313165b06c0\Modern-Industrialization-2.5.6-sources.jar`）里读出：
```json
{ "parent": "minecraft:block/cube_bottom_top",
  "textures": { "top": "minecraft:block/tnt_top",
                "bottom": "minecraft:block/tnt_bottom",
                "side": "modern_industrialization:block/nuke" } }
```
与 `.refer/Modern-Industrialization-1.21.x` 那份（`top = nuke_top`、`bottom = nuke_bottom`）不一致 —— `.refer` 是较新分支，2.5.6 用原版 TNT ⇒ 只换贴图永远看不到效果（side 一直指 `modern_industrialization:block/nuke`，所以只有侧面会变）。
**修法**：资源包自带 `assets/modern_industrialization/models/block/nuke.json`：
```json
{ "parent": "minecraft:block/cube_bottom_top",
  "textures": { "top": "modern_industrialization:block/nuke_top",
                "bottom": "modern_industrialization:block/nuke_bottom",
                "side": "modern_industrialization:block/nuke" } }
```
（219 B；物品模型 `models/item/nuke.json` 继承方块模型，手持/物品栏自动跟着变。）
脚本新增模型校验：必须含 `cube_bottom_top` 与三个 `modern_industrialization:block/nuke*` needle，且**不得**出现 `tnt_top|tnt_bottom`。`$script:DroppedFromCtmi` 清空为 `@()`（模型归我们），避免 `-Clean` 再删掉。
## C. 顺带发现
jar 里 `assets/modern_industrialization/textures/block/nuke.png` 只有 **2782 B**，而 `.refer` 那份 28459 B —— 2.5.6 的 nuke 侧面美术也被换过；要参考原版得看 jar。
## D. 最终验收
```
== nuke : 74 sign pixel(s) ...  side 16x16, 74 sign, 182 casing untouched
   lid : 112 frame pixel(s) kept, cavity hollowed to 3 casing tone(s)
NUKE FACE DONE
VALIDATION PASSED — Files 1623 / PNGs 1225 / JSONs 246（JSON +1 = 新模型）
```

Open objectives:
1. `modern_industrialization:oil_drilling_rig - gtceu:mv_fluid_drilling_rig` 仅特化面（m13704，当前任务）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1623 / PNGs 1225 / JSONs 246`）。


---

## b236  2026-11-10 15:35  (tier 1, seq 12263-12284)

**主题**：`nuke` 模型覆盖的复查与汇报（已完结）

- 复查落盘状态：`build-gt-pack.ps1` 解析通过；包内 `nuke.png` 382 B `6BE9B6C30E7A2A61D7BF7F87F21BC8C4`、`nuke_top.png` / `nuke_bottom.png` 322→285 B；`[post]` 列表 L282 含 `'build-nuke.ps1'`。
- 从运行中的 jar（`D:\.env\gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\532d3bfb1649c2934907e1113bc79313165b06c0\Modern-Industrialization-2.5.6-sources.jar`）读出 `assets/modern_industrialization/models/block/nuke.json` 202 B = `top: minecraft:block/tnt_top`、`bottom: minecraft:block/tnt_bottom`、`side: modern_industrialization:block/nuke`；blockstate 92 B 单变体；item 模型 53 B 继承方块模型 ⇒ 确认「只换贴图无效」的根因。
- 已向用户汇报并交付：包内自带 `models/block/nuke.json`（219 B，三槽全指 `modern_industrialization:block/nuke*`）；`tools/build-nuke.ps1` 同时写四份文件并新增模型校验（必须含 `cube_bottom_top` 与三个 nuke needle，且不得出现 `tnt_top|tnt_bottom`）；`$script:DroppedFromCtmi` 清空为 `@()`。
- 顺带发现：jar 里 `textures/block/nuke.png` 只有 2782 B，`.refer` 那份 28459 B —— 2.5.6 的侧面美术也换过，参考原版要看 jar。
- 验收：`NUKE FACE DONE`；`VALIDATION PASSED — Files 1623 / PNGs 1225 / JSONs 246`。


---

## b237  2026-11-10 15:35  (tier 1, seq 12290-12378)

**主题**：`oil_drilling_rig` 与 `polarizer` 两件特化面移植（均已交付）

## A. `modern_industrialization:oil_drilling_rig - gtceu:mv_fluid_drilling_rig`（仅特化面）
- 两侧同壳：MI `casing: "lv"`?? 实际 MI 模型是 `"casing": "steel"`，`front`/`front_active` = `machines/oil_drilling_rig/overlay_front(_active)`；格雷三档（mv/hv/ev）的 `multiblock/fluid_drilling_rig/` 用 `texture_overrides.all = gtceu:block/casings/solid/machine_casing_steel`，`recipe_logic_status` 四态：idle/suspend(paused)/waiting/working。
- GT 源尺寸与 MD5：`overlay_front.png` 2060 B `4FE52D974AF7AF4BB81238D2C25F6252`（16×16，144 不透明）、`overlay_front_active.png` 2065 B `939BB25630CB657CE36C04AA7447DDA6`（16×16，144）、`overlay_front_emissive.png` 126 B（0 px）、`overlay_front_active_emissive.png` 166 B（18 px）、`overlay_front_paused*.png` 290/162 B（跳过，MI 无暂停态）。
- `tools/build-machine-skins.ps1` 新增 `'oil_drilling_rig'`（`GtRoot='multiblock/fluid_drilling_rig'`、`OutDir='textures/block/machines/oil_drilling_rig'`），两项：front（无 Emissive）、front_active（带 Emissive）；`Dead = @('textures/block/machines/oil_drilling_rig/overlay_front_active.png.mcmeta')` —— 因为 MI 原 active 是 **16×64 四帧** 配 `frametime 2`，而格雷 active 是 **单帧 16×16**，留着旧 mcmeta 会把静态图当动画播。
- **必须同时撤掉 `tools/trim-machine-face.ps1` 的 `'oil_drilling_rig'` 表项**（它把 MI 原画裁到 x2..13 / y2..13，并钉着 MI 的 MD5；现在这张是格雷原图，再裁就是二次破坏）。该表已清空为 `[ordered]@{}` 并写明两件曾在此、现已迁走的理由；`tools/build-gt-pack.ps1` 的 `[post]` 里也把 `'trim-machine-face.ps1'` 摘掉，换成三行注释说明。
- 验收：两张图与源 **0 px 差异**；idle↔active 差 20 px；emissive 18 px 与底图**同色**（合并后 0 视觉变化，格雷靠 fullbright 渲染层发光，MI 无此层）；产物 682 B / 682 B；`VALIDATION PASSED — Files 1622 / PNGs 1225 / JSONs 246`（少的那 1 个文件就是删掉的 mcmeta）。

## B. `modern_industrialization:polarizer - gtceu:lv_polarizer`（特化面）
- MI 模型四槽：`casing: "lv"` + `front`/`front_active`/`top`/`top_active`；格雷 `lv_polarizer` 的 `parent` 是 `gtceu:block/casings/voltage/lv`（同一种 LV 机壳）⇒ **模型不用改**。
- GT 源（`machines/polarizer/`，全 16×16）：`overlay_front.png` 276 B `337E2E28B0051DAFA762EA60D440AB9D`（132 px）、`overlay_front_active.png` 317 B `99FED0490D0D396E0D2AAA196BA0425E`（132）+ emissive 221 B（38 px）、`overlay_top.png` 319 B `3598FE6C4024774BDB9647B4258C3F20`（144）、`overlay_top_active.png` 301 B `612A5372D2F538F882EF2BF4230F36FB`（144）+ emissive 264 B（64 px）；两张 idle emissive 都是空图（126 B）；`overlay_front_paused*.png` 跳过。
- `tools/build-machine-skins.ps1` 新增 `'polarizer'`（`GtRoot='machines/polarizer'`、`OutDir='textures/block/machines/polarizer'`，四项，两件 active 带 `Emissive`）。
- 验收：四张与源 **0 px 差异**；front idle↔active 差 42 px、top 差 80 px；emissive 38/38 与 64/64 均与底图同色；产物 236 / 261 / 260 / 254 B；`VALIDATION PASSED — Files 1622 / PNGs 1225 / JSONs 246`。

Open objectives:
1. `modern_industrialization:replicator`（m13796，当前任务，见下一条用户消息）：外壳改成 `modern_industrialization:plasma_handling_iridium_machine_casing` 并随 active 播 RGB 动画；特化面四侧面改为面向玩家的单面，参考 `gtceu:network_switch`。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1622 / PNGs 1225 / JSONs 246`）。


---

## b238  2026-11-10 15:57  (tier 1, seq 12379-12397)

**主题**：`replicator` 换壳 + 单面化（已落地，但外壳 active 未生效）

【用户原文（m13796）】`modern_industrialization:replicator 外壳服从modern_industrialization:plasma_handling_iridium_machine_casing同样响应active机器运行时有rgb动画，特化面4side变为面向玩家的一个面参考gtceu:network_switch`
## 侧实况
MI `models/block/replicator.json`：`casing: "superconductor"`，overlays = `fluid_auto`/`front`/`front_active`/`item_auto`/`output`/`side`/`side_active`，loader `modern_industrialization:machine`。MI 贴图：`overlay_front.png` 16×16、`overlay_front_active.png` 16×112（7 帧）+ mcmeta frametime 2、`overlay_side(_active)` 同尺寸。
GT `multiblock/network_switch/`：`overlay_front.png` 433 B 16×64 **4 帧** `F714358667F666A15D97712DC1AA9619` + emissive 245 B（48 px）；`overlay_front_active.png` 560 B 16×80 **5 帧** `B533334DEA8DF5E55C131B470E9516AB` + emissive 407 B（127 px）；四个 `.mcmeta` 全是 46 B `{"animation":{"frametime":8}}`。
## 改动
`tools/build-machine-skins.ps1`：`$Table` 之前新增 here-string `$replicatorModel`（casing 改 `plasma_handling_iridium_machine_casing`，删 `side`/`side_active`，保留 fluid_auto/item_auto/output）；表尾新增 `'replicator'`（`GtRoot='multiblock/network_switch'`、`OutDir='textures/block/machines/replicator'`、两项带 `Emissive`+`Mcmeta`、`Dead` 三张 side 文件、`ModelFile` 用 `Literal`）。
产物：`overlay_front.png` 492 B + mcmeta 46 B、`overlay_front_active.png` 621 B + mcmeta 46 B、`models/block/replicator.json`；三张 side 文件已删并备份到 `%TEMP%\machine-skins-before\pack\…\replicator\`。与 GT 源 **diff=0**。`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。


---

## b239  2026-11-10 15:57  (tier 1, seq 12401-12463)

**主题**：运行时整面转 UU 粉 + 帧率翻倍（已落地并验收）

【用户原文（m13817）】`做一点改动，机器运行时整个特化面有色点（除了黑）色调变为uu物质粉（包括边框），并且动画加速，然后要求静止和运行时的两种动画都要提高一下帧率`
## UU 粉的取色依据
MI `textures/fluid/uu_matter_still.png`（16×512）调色板：`165,0,123`×3299 / `174,0,130`×3119 / `194,0,145`×1106 / `210,0,157`×257 / `254,0,190`×207，**G 恒 0，色相 315°**。GT 的 `UUMatter`（`UnknownCompositionMaterials.java:557`）只有 `.customStill()` 没有颜色，所以以 MI 那张为准。
active 面每帧 256 px 里 **188 个纯黑 (0,0,0)** + 68 个蓝色调（最暗非黑是 `0,41,90`）。
## 新脚本 `tools/recolor-replicator.ps1`
- 输入就是 skins 刚写出的两张表；输出覆盖同名两张 + 各一份 `.mcmeta`；备份 `%TEMP%\replicator-face-before\`。
- 换色：`Convert-ToUuPink` 只换色相不动明度 —— `H=315, S=1, V=max/255`，`b = satMax * (1 - (315-300)/60) = 0.75*satMax`；黑(`每个通道 ≤ 24`)原样。
- 中间帧：`Get-Halfway`，**只要任一端是黑就取非黑那端**（188/256 是黑，半混会糊出一圈发光晕）。
- 帧率：idle 4→8 帧 `frametime 4`（循环仍 32 tick，2× 顺滑）；active 5→10 帧 `frametime 2`（循环 40→20 tick，**快一倍** + 2× 顺滑）。
- 自检：idle 首帧必须与源逐像素相同、黑像素必须原样、粉色必须 `G≤16 且 R>B 且 R≥60`、帧数/尺寸。
```
black pixels kept flat : 933     pixels turned uu pink : 347
overlay_front.png        627 B  16x128  8 帧  + mcmeta frametime 4
overlay_front_active.png 712 B  16x160 10 帧  + mcmeta frametime 2
VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247
```
已加进 `tools/build-gt-pack.ps1` 的 `[post]` 列表（紧跟 `'build-machine-skins.ps1'` 之后，注释写明依赖顺序）。
**PS 坑**：`[System.Drawing.Bitmap]::FromFile()` 会锁住源文件，而输出正是同一个路径 → `Move-Item : The file exists.`；必须在写盘前先 `$idleSrc.Dispose(); $activeSrc.Dispose()`。


---

## b240  2026-11-10 15:57  (tier 1, seq 12465-12505)

**主题**：排查：外壳没有跟随 plasma 机壳播 active（进行中）

【用户原文（m13879）】`额试了一下机器运行时并没有显示服从外壳modern_industrialization:plasma_handling_iridium_machine_casing的active动画`
## 我们这边的链路（全部核对过，本身是对的）
```
GtCtmBakedModel.java:73   public static final ModelProperty<Boolean> ACTIVE = new ModelProperty<>();
GtCtmBakedModel.java:326  getQuads(state, side, random, data, renderType) {
GtCtmBakedModel.java:342      if (this.activeQuads != null && Boolean.TRUE.equals(data.get(ACTIVE))) { table = this.activeQuads; }
GtCtmBakedModel.java:417      MachineModelClientData machine = data.get(MachineModelClientData.KEY);
GtCtmBakedModel.java:418      boolean active = machine != null && machine.isActive && this.activeQuads != null;
GtCtmBakedModel.java:420      if (bits == 0L && !active) { return data; }
GtCtmBakedModel.java:427      if (active) { builder.with(ACTIVE, Boolean.TRUE); }
```
`GtCtmGeometry.java:179-196`：`textures.active` 存在时 `activeQuads = GtCtmBakedModel.buildQuads(activeBases, activeSheets)`（`buildQuads` 出 `BakedQuad[6][4][8]`）。
## MI 侧链路
```
MachineBakedModel.java:57-66  public static final String CASING_FOLDER = "machine_casing";
                              getCasingModelId(casing) = ModelResourceLocation.standalone(casing.key.withPath(p -> "machine_casing/" + p));
                              getCasingModel(casing) = Minecraft.getInstance().getModelManager().getModel(getCasingModelId(casing));
MachineBakedModel.java:118-126 getModelData(level,pos,state,modelData) { var machineData = modelData.get(MachineModelClientData.KEY);
                                  if (machineData == null) return modelData;
                                  casing = Objects.requireNonNullElse(machineData.casing, baseCasing);
                                  return getCasingModel(casing).getModelData(level, pos, state, modelData); }
MachineBakedModel.java:143        quads.addAll(getCasingModel(casing).getQuads(state, side, rand, extraData, renderType));
ReplicatorMachineBlockEntity.java:117  data.isActive = isActiveComponent.isActive;
ReplicatorMachineBlockEntity.java:182/186/192  isActiveComponent.updateActive(false/true/false, this);
IsActiveComponent.java    ClientOnly 组件；updateActive 变化时 be.sync(false)；writeClientNbt/readClientNbt 同步 isActive
```
包内 `models/machine_casing/plasma_handling_iridium_machine_casing.json`（558 B）确实带 `all`/`ctm`/`active`/`active_ctm` 四张；四张图存在且尺寸正常：base 16×16 361 B、ctm 32×32 775 B、active 16×80 940 B + mcmeta `{"animation":{"interpolate":true,"frametime":20}}`、active_ctm 32×160 2981 B + 同一份 mcmeta。
## 关键怀疑点：ModelData 缓存不会自己刷新
NeoForge `ModelDataManager.java`：
```
 49  public void requestRefresh(BlockEntity blockEntity) { needModelDataRefresh.computeIfAbsent(SectionPos.asLong(pos), …).add(pos); }
117  private void refreshAt(long section) { Set<BlockPos> needUpdate = needModelDataRefresh.remove(section);
131      … newData = toUpdate.getModelData();  // 只重算 needModelDataRefresh 里登记过的坐标
```
`SectionCompiler.java:79-80`：
```java
var modelData = region.getModelData(blockpos2);
modelData = model.getModelData(region, blockpos2, blockstate, modelData);
```
⇒ 每次区块重建都重跑我们的 `getModelData`，但喂进去的 `region.getModelData(pos)` 是 **缓存值**，只有 `requestRefresh` 过的坐标才会更新。
MI 里只有两处调用 `requestModelDataUpdate()`：`MachineBlockEntity.java:242` 与 `PipeBlockEntity.java:456`；**我们的 mixin 一处都没有**（`grep requestModelDataRefresh|requestModelDataUpdate|ModelDataManager` 在 `src\main\java\com\smf\core\mixin\*` 全空）。
`HatchActiveFlagMixin.java` 现状：只 `@Inject(method = "getMachineModelData", at = @At("RETURN"))` → `data.active(true)`，没有触发任何 ModelData 刷新。
## 下一步（待执行）
读 `.refer\Modern-Industrialization-1.21.x\src\main\java\aztech\modern_industrialization\machines\MachineBlockEntity.java` 第 230-250 行，确认 `requestModelDataUpdate()` 是不是在 `sync()` 里被调用；若是，则 isActive 翻转时缓存会刷新，问题在别处；若不是，就在客户端把 `isActive` 变化（`MachineBlockEntityActiveFlagMixin` 读 tag 处或 `IsActiveComponent.readClientNbt`）接一次 `requestModelDataUpdate()`。

Open objectives:
1. 让 `replicator`（以及 `plasma_turbine`）的外壳真的随 active 播 RGB（m13879）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1622 / PNGs 1223 / JSONs 247`）。


---

## b241  2026-11-10 16:32  (tier 1, seq 12464-12517)

**主题**：外壳不随 active 变色的根因与修复（已交付）

【用户原文（m13879）】`额试了一下机器运行时并没有显示服从外壳modern_industrialization:plasma_handling_iridium_machine_casing的active动画`
## 根因
`IsActiveComponent.updateActive` 调 `be.sync(false)`，那个 `false` 落进更新包的 `remesh` 标记；客户端 `MachineBlockEntity.load`（`.refer/.../machines/MachineBlockEntity.java:230-245`）只在 `forceChunkRemesh` 为真时才 `WorldHelper.forceChunkRemesh(...)` + `requestModelDataUpdate()`：
```java
        } else {
            boolean forceChunkRemesh = tag.getBoolean("remesh");
            for (MachineComponent component : components) { component.readClientNbt(tag, registries); }
            if (forceChunkRemesh) { WorldHelper.forceChunkRemesh(level, worldPosition); requestModelDataUpdate(); }
        }
```
NeoForge 的 `ModelDataManager.refreshAt` 只重算 `needModelDataRefresh` 里登记过的坐标（`ModelDataManager.java:117-140`），`SectionCompiler.java:79-80` 每次重建拿的 `region.getModelData(pos)` 是缓存 ⇒ 缓存永远停在 `isActive=false`，`smfcore:gt_ctm` 永远拿不到 `ACTIVE`。正面之所以会变，是因为 `MachineBlockEntityRenderer` 每帧直接读组件。
## 修复
新建 `src/main/java/com/smf/core/mixin/IsActiveComponentRemeshMixin.java`：
```java
@Mixin(IsActiveComponent.class)
public class IsActiveComponentRemeshMixin {
    @Redirect(method = "updateActive",
            at = @At(value = "INVOKE",
                    target = "Laztech/modern_industrialization/machines/MachineBlockEntity;sync(Z)V"))
    private void smfcore$remeshOnActiveChange(MachineBlockEntity machine, boolean forceRemesh) {
        machine.sync(true);
    }
}
```
已登记进 `src/main/resources/smfcore.mixins.json` 的 `mixins`（`HatchActiveFlagMixin` 之后，文件现 995 B）。`MIBlockEntity.sync(boolean)` 源码：`syncCausesRemesh = syncCausesRemesh || forceRemesh; super.sync();`，`getUpdateTag` 写 `putBoolean("remesh", syncCausesRemesh)`。
## 验证
`gradlew build` BUILD SUCCESSFUL 15s；jar 内 `com/smf/core/mixin/IsActiveComponentRemeshMixin.class` 1163 B；常量池含 `Laztech/modern_industrialization/machines/MachineBlockEntity;sync(Z)V` / `updateActive` / `smfcore$remeshOnActiveChange`；MI 2.5.6 jar 的 `IsActiveComponent.class` 含 `updateActive` / `MachineBlockEntity` / `sync`。`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。代价：每次启停各重建一次区块。需重启客户端（Java 改动）。


---

## b242  2026-11-10 16:32  (tier 1, seq 12521-12592)

**主题**：`steam_blast_furnace` 移植 + `trash_can` 组成分析 + 原版熔岩动画

## A. `modern_industrialization:steam_blast_furnace - gtceu:primitive_blast_furnace`（已交付）
- MI 模型 `models/block/steam_blast_furnace.json`：`casing: "firebricks"`，overlays `fluid_auto`/`front`/`front_active`/`item_auto`/`output`。机壳 `MachineCasings.java:63` `FIREBRICKS = createBlockImitation(MI.id("firebricks"), () -> MIBlock.BLOCK_FIRE_CLAY_BRICKS.asBlock())`，而 `fire_clay_bricks` 早已换成格雷 `machine_primitive_bricks` ⇒ 脸和墙同源。
- GT `multiblock/primitive_blast_furnace/`：`overlay_front.png` 296 B `6B19DB0B7DE846F67C38C2C7D5FB0DB0`（16×16，140 不透明，17 色）、`overlay_front_active.png` 2212 B `C3B92BA69095C722D46B68C973ECC02D`（16×16，140 不透明，44 色）、`overlay_front_emissive.png` 126 B（0 px）、`overlay_front_active_emissive.png` 1912 B（16×16，**24 px**）+ mcmeta 38 B `{"animation":{"frametime":1}}`（单帧，死数据，不抄）。
- 只 `steam_blast_furnace.json` 引用 `machines/steam_blast_furnace/overlay_*`。
- 表项 `'steam_blast_furnace'`（`GtRoot='multiblock/primitive_blast_furnace'`、`OutDir='textures/block/machines/steam_blast_furnace'`，active 带 `Emissive`）加进 `tools/build-machine-skins.ps1`。
- 验收：front 与源 **0 px 差异**；active 与源差 **24 px**（正好那 24 个发光像素：`255,216,0`×9 / `255,143,0`×8 / `255,255,151`×4 / `255,255,255`×3，合成时取发光色不糊）；active vs idle 60 px；产物 263 B / 702 B；原件 28095 / 27191 B 备份到 `%TEMP%\machine-skins-before\pack\…\steam_blast_furnace\`；`VALIDATION PASSED`。
## B. `modern_industrialization:trash_can` 纹理组成（答用户 m13990「看一下这个东西的纹理组成」）
- blockstate 单变体 → `models/block/trash_can.json` = `minecraft:block/cube_all`，`all = modern_industrialization:block/trash_can`；item 模型直接继承方块模型；`TrashCanBlock extends Block`（`MIBlock.java:86-88`，`destroyTime 6.0f` / `explosionResistance 1200`），无 BE、无 overlay 槽。
- `textures/block/trash_can.png` **31765 B / 16×320 = 20 帧** + `trash_can.png.mcmeta` 426 B `frametime 2` + 往返时间轴 `0..19,18..1`（38 步 × 2 tick = **76 tick ≈ 3.8 s**）。
- 每帧 256 px 全不透明：**168 个静止像素**（外框 7 档冷灰 `86,84,87`×60 / `62,58,63`×32 / `48,44,49`×24 / `72,69,73`×16 / `34,29,35`×16 / `111,111,112`×12 / `102,101,103`×8）+ **88 个动画像素**（x3..12 / y3..12，20 帧共 252 种颜色，其中 250 种暖色 `207,73,10` / `204,64,8` / `203,37,7` …）+ `(5,3)` 一颗常亮红灯。
- 每步变化 51–85 px。
## C. 原版熔岩有没有动画（答用户 m14008）
从 `build\moddev\artifacts\neoforge-21.1.244-client-extra-aka-minecraft-resources.jar` 取：
```
lava_still.png  16x320  20 帧  mcmeta 426 B  frametime 2 + 往返 0..19,18..1  → 76 tick
lava_flow.png   32x512  16 帧  mcmeta  44 B  frametime 3（线性）            → 48 tick
water_still.png 16x512  32 帧  frametime 2                                  → 64 tick
water_flow.png  32x1024 32 帧  frametime 3                                  → 96 tick
```
两个易踩点：静止是**往返**播放（76 tick 不是 40）；`lava_flow` 单帧是 **32×32**（内含 2×2 个 16×16 象限供朝向挑选）。`lava_still.png.mcmeta` 与 `trash_can.png.mcmeta` **MD5 完全相同**（`2ED0C5A332C50B1FDCA5D11348747BF4`）。


---

## b243  2026-11-10 16:32  (tier 1, seq 12636-12651)

**主题**：`trash_can` 加深色外框 + 钢制管道机壳重新调色（已完成，待汇报）

【用户原文（m14048）】`动画部分加一圈深色外框，现在看着很没有钢质感其实包括modern_industrialization:steel_machine_casing_pipe也是，你要不然稍微调调色`
## A. `steel_machine_casing_pipe` 调色（`tools/build-vent-pipe-casing.ps1`）
根因：该表项没写 `DarkLift`，落到了默认 `$RobustDarkLift = 0.34`；`Convert-ToPalette` 里的 `$t = $DarkLift + (1.0 - $DarkLift) * $t` 把整条色阶压进 `[0.34,1]`，于是最暗止步于 lum 50，钢板变成一片灰。GT 自己的 `machine_casing_pipe_steel.png` 是 **16,16,16 起、133,128,123 止**，深沟全靠这几档近黑。
改法（表项 + 注释）：
```powershell
    'steel_machine_casing_pipe' = @{
        Material   = 'steel'
        Palette    = 'textures/block/casings/pipe/machine_casing_pipe_steel.png'
        PaletteMd5 = 'CB44E2201ED3523067796DA4A3E50878'
        # DarkLift 0: GregTech's own pipe texture runs from 16,16,16 up to 133,128,123, and those
        # deep grooves are what makes it read as steel. Lifting the ramp (the 0.34 default) squashed
        # the result into 51..133 -- flat grey, which is exactly the complaint this fixes.
        DarkLift   = 0.0
        WhiteModel = 'robust'
        Short      = 'steel'
    }
```
重跑 `-Name steel_machine_casing_pipe` 后调色板（9 档）：
```
改前  51,50,49 x3 / 52,52,52 x32 / 59,56,51 x52 / 64,60,55 x25 / 79,75,70 x22 / 94,90,85 x43 / 105,101,95 x37 / 115,111,105 x26 / 133,128,123 x16
改后  16,16,16 x3 / 40,40,40 x32 / 46,44,41 x52 / 51,51,51 x25 / 59,56,51 x22 / 73,69,64 x43 / 91,87,82 x37 / 106,102,96 x26 / 133,128,123 x16
```
`steel_all.png` 332 B MD5 `EBC676CCDA6844462E9AA109747F6D7B`，`steel_all_ctm.png` 682 B。MI 生成树里**没有任何机器模型**用 `"casing": "steel_machine_casing_pipe"`，只有那个方块自己用它 ⇒ 影响面仅限该机壳方块 + 引用同一张贴图的 `trash_can`。
## B. `trash_can` 深色外框（`tools/build-trash-can.ps1`）
- 新增常量 `$RingWidth = 1`、`$RimLift = 10`；掩码从 bool 改三态 `$mask = [int[,]]::new($Size,$Size)`：`0` 钢板 / `1` 熔岩圆 / `2` 外框环（半径 `(5,6]`）。
- 外框色取**该钢板最暗一档 + `$RimLift`**：最暗 `16,16,16` → 环色 `26,26,26`（比周围 40/46 的钢板暗，读作一道槽，又不至于击穿成纯黑）。
- 因为上游 `steel_all.png` 会随调色改变，`$BaseMd5` 置空（`''`），`Assert-Source` 里加 `if ($Md5 -eq '') { return }`，只钉字节数 332。
- 校验扩成三路：`shell / lava / bezel` 各自回读比对。
## 结果
```
== trash_can  <-  steel pipe casing + 20 lava frame(s)
   circle     : 80 px across 10 px
   bezel      : 32 px, 1 px wide, colour 26,26,26 (plate darkest 16,16,16 + 10)
   shell      : 0 mismatch(es)   lava: 0   bezel: 0
   output     : 4350 B  E0B25D4178C6DB6BF72EAEBAFA461A66
TRASH CAN DONE
VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247
```
ASCII（frame 0，L=熔岩 / `#`=外框 / O=亮钢板 / o=中灰 / +=暗 / .=最暗）：
```
+++++++++++++++.
+OOOO+OOOO+OOOO+
+Oooo+####+Oooo+
+Ooo##LLLL##ooo+
+oo#LLLLLLLL#oo+
+++#LLLLLLLL#+++
+O#LLLLLLLLLL#o+
+O#LLLLLLLLLL#o+
+O#LLLLLLLLLL#o+
+O#LLLLLLLLLL#o+
+++#LLLLLLLL#+++
+OO#LLLLLLLL#OO+
+Ooo##LLLL##ooo+
+Oooo+####+Oooo+
+oooo+oooo+oooo+
.++++++++++++++.
```
`tools/build-trash-can.ps1` 已在 `tools/build-gt-pack.ps1` 的 `[post]` 列表（`'build-nuke.ps1'` 之后，第 284 行）。

Open objectives:
1. 向用户汇报本轮「深色外框 + 钢制管道机壳调色」（m14048）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1622 / PNGs 1223 / JSONs 247`）。


---

## b244  2026-11-11 04:27  (tier 1, seq 12593-12688)

**主题**：`trash_can` 深色外框 + 钢制管道机壳调色（已交付并汇报）

【用户原文（m14048）】`动画部分加一圈深色外框，现在看着很没有钢质感其实包括modern_industrialization:steel_machine_casing_pipe也是，你要不然稍微调调色`
## 钢质感根因（已修）
`tools/build-vent-pipe-casing.ps1` 里 `'steel_machine_casing_pipe'` 没写 `DarkLift`，落到默认 `$RobustDarkLift = 0.34`；`Convert-ToPalette` 的 `$t = $DarkLift + (1.0 - $DarkLift) * $t` 把色阶压进 `[0.34,1]`，最暗止步 lum 50 ⇒ 一片中灰。GT 自己的 `machine_casing_pipe_steel.png` 是 `16,16,16` 到 `133,128,123`。
表项加 `DarkLift = 0.0`（附注释说明「深沟就是钢的读感，抬升等于抹平」），重跑后 9 档：
```
改前  51,50,49 / 52,52,52 / 59,56,51 / 64,60,55 / 79,75,70 / 94,90,85 / 105,101,95 / 115,111,105 / 133,128,123
改后  16,16,16 / 40,40,40 / 46,44,41 / 51,51,51 / 59,56,51 / 73,69,64 / 91,87,82 / 106,102,96 / 133,128,123
```
`pipe_casing/steel_all.png` 332 B MD5 `EBC676CCDA6844462E9AA109747F6D7B`，`steel_all_ctm.png` 682 B。**MI 生成树里没有任何机器模型写 `"casing": "steel_machine_casing_pipe"`**，只有该机壳方块自己 + 读同一张贴图的 `trash_can` ⇒ 影响面局域。
## `trash_can` 外框（`tools/build-trash-can.ps1`）
- 新增 `$RingWidth = 1`、`$RimLift = 10`；掩码从 bool 改三态 `$mask = [int[,]]::new($Size,$Size)`：`0` 钢板 / `1` 熔岩圆 / `2` 外框环（半径 `(5,6]`），每帧 80 熔岩 px + 32 环 px。
- 环色 = 该钢板**最暗一档 + `$RimLift`**：`16,16,16` → `26,26,26`（比周围 40/46 暗一档，读作槽，不击穿成黑）。
- 上游 `steel_all.png` 是生成物、会随调色变 → `$BaseMd5 = ''`，`Assert-Source` 加 `if ($Md5 -eq '') { return }`，只钉字节数 332。
- 校验三路 `shell / lava / bezel` 回读比对，全 0 mismatch。
```
== trash_can  <-  steel pipe casing + 20 lava frame(s)
   circle : 80 px across 10 px
   bezel  : 32 px, 1 px wide, colour 26,26,26 (plate darkest 16,16,16 + 10)
   shell  : 0 mismatch(es)   lava: 0   bezel: 0
   output : 4350 B  E0B25D4178C6DB6BF72EAEBAFA461A66
TRASH CAN DONE
VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247
```
已加进 `tools/build-gt-pack.ps1` 的 `[post]` 列表（第 284 行 `'build-trash-can.ps1'`，在 `'build-nuke.ps1'` 之后，因为它读 `build-vent-pipe-casing.ps1` 刚写出的 `steel_all.png`）。


---

## b245  2026-11-11 04:27  (tier 1, seq 12698-12783)

**主题**：矿石批量移植：格雷矿斑渲染机制的全部取证（当前任务）

【用户原文（m14106）】
```
现在你需要做如下整体代换，如modern_industrialization:bauxite_ore - gtceu:bauxite_ore、modern_industrialization:deepslate_bauxite_ore - gtceu:deepslate_bauxite_ore，代换规则如下：完全照搬格雷矿斑渲染机制（若不同则替换原版MI机制），完全移植格雷纹理，特别注意格雷渲染方式并确保移植后的纹理完全与格雷一致，移植的规则为：除前缀外的原矿石id必须完全重合（*_ore、deepslate_*_ore），有任何一个字母不同则维持原MI纹理不变，现在请编写批量工具，且仅落地modern_industrialization:bauxite_ore - gtceu:bauxite_ore、modern_industrialization:deepslate_bauxite_ore - gtceu:deepslate_bauxite_ore，我要进行查验与可能的微调，没问题后再进行批量对照与移植
```
## A. 格雷的矿斑渲染机制（三层复合，全部核对过源码）
`client/model/runtimegen/OreBlockModelGenerator.java`：
```java
    public static final String ORE_MODEL_NAME_FORMAT = "block/material_sets/%s/ores/%s/%s";   // iconSet, tagPrefix, iconType
    // 模板读取：MaterialIconType.ore.getBlockModelPath(iconSet, true) → models/block/material_sets/<iconSet>/ore.json
    newJson.getAsJsonObject("children").getAsJsonObject("base_stone")
           .addProperty("parent", oreType.baseModelLocation().toString());   // 只替换底座石头
```
模板 `assets/gtceu/models/block/material_sets/dull/ore.json`：
```json
{ "parent": "block/block", "loader": "neoforge:composite",
  "textures": { "particle": "gtceu:block/material_sets/dull/ore" },
  "children": {
    "base_stone": { "render_type": "solid" },
    "ore_texture": { "parent": "block/block",
      "textures": { "layer0": "gtceu:block/material_sets/dull/ore",
                    "layer1": "gtceu:block/material_sets/dull/ore_layer2", "particle": "#layer0" },
      "render_type": "translucent",
      "elements": [ { 六面 "texture": "#layer0", "tintindex": 0 }, { 六面 "texture": "#layer1", "tintindex": 1 } ] } },
  "item_render_order": [ "base_stone", "ore_texture" ] }
```
着色来源 `api/block/MaterialBlock.java:80-87`：`(state, reader, pos, tintIndex) -> block.material.getLayerARGB(tintIndex)`；`Material.getLayerARGB(int)`：`layerColor = getMaterialARGB(layerIndex)`，`getMaterialARGB() = materialInfo.colors.getInt(0) | 0xff000000`。⇒ tint0 = 主色、tint1 = 副色，**alpha 恒 255**，按 vanilla 的 `tintindex` 相乘（纹理 RGB × tint RGB / 255），纹理自身 alpha 保留。
⇒ 最终外观 = **石头底图 + layer0 主色斑点（不透明）+ layer1 副色柔和边（低 alpha）**。
## B. 掩码贴图（16×16，Refreshed 包与 GT-Modern **逐字节相同**）
```
material_sets/dull/ore.png         297 B  16x16  MD5 FCCE5F632B940D7A7BCA4EDA8F8DDAE0
   0,0,0,a0 x193 | 205,205,205 x20 | 174,174,174 x19 | 240,240,240 x13 | 161,161,161 x8 | 255,255,255 x3   → 63 个不透明像素
material_sets/dull/ore_layer2.png  312 B  16x16  MD5 073B49C5C967735968E5F745E2635EF7
   0,0,0,a0 x196 | 205,205,205,a64 x20 | 174,174,174,a96 x19 | 240,240,240,a32 x13 | 161,161,161,a128 x8 → 60 个半透明像素
```
## C. bauxite 的材料定义
`.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials/FirstDegreeMaterials.java:289`：
```java
        Bauxite = new Material.Builder(GTCEu.id("bauxite"))
                .dust(1).ore()
                .color(0xcfb853).secondaryColor(0xe6220c)
                .flags(DISABLE_DECOMPOSITION)
                .components(Aluminium, 2, Oxygen, 3)
                .buildAndRegister();
```
⇒ 主色 `207,184,83`、副色 `230,34,12`；未写 `.iconSet(...)`，默认 `MaterialIconSet.DULL`（`Material.java:143  materialInfo.iconSet = MaterialIconSet.DULL;`）⇒ 掩码目录 `material_sets/dull/`。
## D. MI 侧
`models/block/bauxite_ore.json` = `{"parent":"minecraft:block/cube_all","textures":{"all":"modern_industrialization:block/bauxite_ore"}}`（deepslate 同构，129 B）⇒ **纯单层 `cube_all`**，模型不用改，把复合结果烘成一张 16×16 即可。
MI 原图：`bauxite_ore.png` 16×16 28482 B MD5 `4954E322A0465D08D21008EA397C9AF8`；`deepslate_bauxite_ore.png` 16×16 28544 B MD5 `C6C0EE9AD13E91D805B319B44D402950`。
## E. 原版石头底图（已从 `build\moddev\artifacts\neoforge-21.1.244-client-extra-aka-minecraft-resources.jar` 解到 `tools\_vanilla\`）
```
stone.png      16x16  157 B  MD5 DA1F07F1181EAA52364E178566BF1D16
deepslate.png  16x16  185 B  MD5 8E16B4054FE647410E2EE0AE8B980338
```
## F. 批量范围（`-Discover` 的判定依据）
MI `models/block/` 里共 **24** 个 `*_ore`：antimony / bauxite / deepslate_antimony / deepslate_bauxite / deepslate_lead / deepslate_lignite_coal / deepslate_monazite / deepslate_nickel / deepslate_salt / deepslate_tin / deepslate_tungsten / deepslate_uranium / iridium / lead / lignite_coal / monazite / nickel / platinum / quartz / salt /（另 4 个）。
其中 **13 个**在格雷纹理转储（`.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/<id>.png`）里有同名文件：`bauxite_ore`、`deepslate_bauxite_ore`、`deepslate_lead_ore`、`deepslate_monazite_ore`、`deepslate_nickel_ore`、`deepslate_salt_ore`、`deepslate_tin_ore`、`lead_ore`、`monazite_ore`、`nickel_ore`、`platinum_ore`、`salt_ore`、`tin_ore`。
## G. 已排除的歧路
- Refreshed 包根目录的 `assets/gtceu/bauxite_ore.png` 是 **128×128 手绘**（256 个 8×8 块里 208 个不均匀，不是 8× 整数放大），**不能**当作 16×16 用；包内真正生效的矿石相关文件只有 `textures/block/material_sets/<iconSet>/ore(. _layer2).png`，且与 GT-Modern 逐字节相同 ⇒ 格雷实机外观就是「石头 + 掩码着色」，与那些根目录 PNG 无关。
- `bauxite_indicator.png` 128×128 **整张全透明**（1 种色 a0 ×16384），是矿脉指示方块用的，与本任务无关。

Open objectives:
1. 写 `tools/port-ores.ps1`（表驱动 + `-WhatIf` + `-Name` + `-Discover`），只落地 `bauxite_ore` / `deepslate_bauxite_ore`，其余等用户查验后批量（m14106）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1622 / PNGs 1223 / JSONs 247`）。


---

## b246  2026-11-11 04:31  (tier 1, seq 12784-12813)

**主题**：`tools/port-ores.ps1` 批量工具落地 + 两件样品烘焙（当前任务主体，已完成待查验）

## 机制核实（全部来自源码，非推测）
- 每个 `iconSet` 只有**一份**共享模型：`OreBlockModelGenerator.ORE_MODEL_NAME_FORMAT = "block/material_sets/%s/ores/%s/%s"`，生成时只替换 `children.base_stone.parent`。模板 `assets/gtceu/models/block/material_sets/dull/ore.json`（1822 B）已逐行读过：`neoforge:composite`，`base_stone` = `render_type: solid`（无 elements，靠 parent 提供），`ore_texture` = 两个同尺寸 cube，六面 `tintindex 0` → `layer0 = material_sets/dull/ore`、`tintindex 1` → `layer1 = material_sets/dull/ore_layer2`，`render_type: translucent`，`item_render_order: [base_stone, ore_texture]`。
- 石头底座来自 `TagPrefix.java`：`L87 ore … registerOre(…, ResourceLocation.withDefaultNamespace("block/stone"), false, false, true)`、`L129 oreDeepslate … "block/deepslate"`（另有 granite/diorite/andesite/tuff/sand/red_sand/gravel/basalt/marble/red_granite，本期不用）。
- 着色 = vanilla `tintindex`：纹理 RGB × tint RGB / 255，纹理 alpha 保留；tint 来自 `Material.getLayerARGB(i) = colors.getInt(i) | 0xFF000000`。
## 脚本（`tools/port-ores.ps1`，约 330 行，已通过 Parser::ParseFile）
- 参数：`-Name <id[]>` / `-WhatIf` / `-Discover` / `-All`。
- 表：`$StoneBases = @{ 'ore' = stone.png; 'ore_deepslate' = deepslate.png }`；`$Pending = @('bauxite_ore','deepslate_bauxite_ore')`（审查批次，`-All` 才铺开）。
- `Get-MaterialTable`：正则 `new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(?<body>[\s\S]*?)\.buildAndRegister\(\)` 扫 `common/data/materials/*.java` 全部 8 个文件，取 `.color(0x…)` / `.secondaryColor(0x…)` / `.iconSet(MaterialIconSet.X)`（缺省 `dull`，对应 `Material.java:143`）⇒ **解析出 653 个材料**，颜色上游一改这里自动跟上。
- `Split-OreId`：`^(deepslate)_(.+)_ore$` → `ore_deepslate` + material；`^(.+)_ore$` → `ore` + material。
- `New-OreTexture`：石头底 → 有 alpha 的 mask0 用主色 tint 并 source-over → mask1 用副色 tint 再 source-over；`Convert-Tint` / `Blend-Over` 全整数四舍五入。
- `Save-Bitmap`：先存 `%TEMP%` 再 `Move-Item`（GDI+ 句柄）；备份 `%TEMP%\ores-before\pack\modern_industrialization\textures\block\`。
- 校验：重建一遍逐像素对比落盘文件，并统计「两个 mask 都透明」的像素数（必须 = 保留原石头的像素）。
- 已加进 `tools/build-gt-pack.ps1` 的 `[post]` 列表（末位，注释说明 `-Clean` 会把 MI 原画从 CTMI 拷回）。
## `-Discover` 实测
```
materials parsed : 653
discovered 13 ore(s): bauxite_ore* / deepslate_bauxite_ore* / deepslate_lead_ore / deepslate_monazite_ore /
  deepslate_nickel_ore / deepslate_salt_ore / deepslate_tin_ore / lead_ore / monazite_ore / nickel_ore /
  platinum_ore / salt_ore / tin_ore      （* = 审查批次）
kept on MI art (11): antimony_ore, deepslate_antimony_ore, deepslate_lignite_coal_ore, deepslate_tungsten_ore,
  deepslate_uranium_ore, iridium_ore, lignite_coal_ore, quartz_ore, titanium_ore, tungsten_ore, uranium_ore
```
材料配色（主/副）：bauxite `CFB853`/`E6220C`；lead `7E6F82`/`290633`；monazite `D0EE98`/`520505`；nickel `CCDFF5`/`59563A`；salt `FAFAFA`/（无副色→回落主色）；tin `FAFEFF`/`4E676C`；platinum `FFF4BA`/`8D8D71`。
## 两件样品产物
```
bauxite_ore.png           353 B  MD5 FA5E9DE519CE72E89027830E866F9438   （原 28482 B / 4954E322…）
deepslate_bauxite_ore.png 375 B  MD5 A75F649C6B73444C9A7675A096BFDE25   （原 28544 B / C6C0EE9A…）
verify: 0 mismatch(es)，193 px 保持原石头（256 - 63 = 193 ✓）
```
矿斑 = 63 px / 5 个输出色调（`166,148,67`×20、`141,126,57`×19、`195,173,78`×13、`131,116,52`×8、`207,184,83`×3），副色薄边 60 px。
调色板：`bauxite_ore` 9 色 = 石头 4 档（`127,127,127`×92 / `116,116,116`×57 / `143,143,143`×35 / `104,104,104`×9 = 193）+ 矿斑 5 档；`deepslate_bauxite_ore` 10 色 = 深板岩 5 档（`81,81,81`×56 / `61,61,67`×50 / `100,100,100`×45 / `47,47,55`×21 / `121,121,121`×21 = 193）+ 同样 5 档矿斑。
矿斑分布（`#` 斑、`+` 副色边、`.` 石头，两张一致）：
```
................
..........####..
..###......##...
.###............
.......#####....
....#######..##.
......###.......
................
...##....####...
..#####...##....
....##..........
...........##...
....##..#######.
.##......####...
..##............
................
```
`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`（唯一警告仍是 gravichestplate）。

Open objectives:
1. 等用户查验这两件样品；确认后 `-All` 铺开另外 11 件（m14106）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1622 / PNGs 1223 / JSONs 247`）。


---

## b247  2026-11-11 05:30  (tier 1, seq 12814-12839)

**主题**：矿石批量移植全部落地（已交付）

用户看到两件样品后批准批量（"移植的很好，你可以进行批量移植了"），于是 `tools/port-ores.ps1 -All` 一次铺开 13 件：
```
bauxite_ore            353 B FA5E9DE519CE72E89027830E866F9438   9 色 / 矿斑 63 px
deepslate_bauxite_ore  375 B A75F649C6B73444C9A7675A096BFDE25  10 色 / 63 px
lead_ore               349 B F3B9204056023CF7EEFC0A3D8C3579A4   9 色
deepslate_lead_ore     370 B 9C372A90A57A6E3819AA904854D2FB13  10 色
monazite_ore           349 B 08D9382DC99E0BBB65BD471712E6DEFC   9 色
deepslate_monazite_ore 373 B A66F3950BC6A58CD754AE390D4CCDC90  10 色
nickel_ore             349 B 0194A114C87E4642A01FB968819CB09F   9 色
deepslate_nickel_ore   375 B A48F9325A0BCB45049126E89357FBD04  10 色
salt_ore               339 B CAD7D42DAB5F46B75800D692EC870345   9 色
deepslate_salt_ore     361 B FC829EC7F6B14C6F0D05D0AD52C36BCE  10 色
tin_ore                353 B E4B2C66438BDABC366252BFB1A03A5F8   9 色
deepslate_tin_ore      372 B 05B03B5712CEC24B8263205F7D828CCD  10 色
platinum_ore           349 B 27EBF1FFC6E06F198DEE70585767F9A6   9 色（MI 无 deepslate 版）
```
每件 `verify: 0 mismatch(es), 193 px keep the bare stone`；stone 版恒 9 色（石头 4 档 + 矿斑 5 档），deepslate 版恒 10 色。保持 MI 原画的 11 件：`antimony_ore`、`deepslate_antimony_ore`、`lignite_coal_ore`、`deepslate_lignite_coal_ore`、`tungsten_ore`、`deepslate_tungsten_ore`、`uranium_ore`、`deepslate_uranium_ore`、`iridium_ore`、`quartz_ore`、`titanium_ore`（GT 侧叫 lignite/tungsten/uranium 或根本没有对应矿）。`salt` 无 `.secondaryColor()`，副色回落主色。原图备份 `%TEMP%\ores-before\…`；`port-ores.ps1` 已在 `build-gt-pack.ps1` 的 `[post]` 末位。`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。


---

## b248  2026-11-11 05:30  (tier 1, seq 12844-12923)

**主题**：粗矿块（raw_*_block）批量移植（已交付）

## 格雷机制（已核实）
```
api/data/tag/TagPrefix.java:206-215
  rawOreBlock = new TagPrefix(GTCEu.id("raw_ore_block"))
      .idPattern("raw_%s_block")                 → gtceu:raw_lead_block
      .generationCondition(hasOreProperty)       → 只有带 .ore() 的材料才有
assets/gtceu/models/block/material_sets/dull/raw_ore_block.json  (227 B)
  { "parent": "gtceu:block/cube_2_layer/tinted_both/all_translucent",
    "textures": { "bot_all": "…/material_sets/dull/raw_ore_block",
                  "top_all": "…/material_sets/dull/raw_ore_block_secondary" } }
cube_2_layer/tinted_both/default.json —— 两个同位立方体：
  bot_* 六面 tintindex 0（主色）   top_* 六面 tintindex 1（副色）
```
⇒ 外观 = 主色染的灰岩底 + 副色染的暗纹半透明叠上去（与矿石同一套 tintindex 数学）。
遮罩（`material_sets/dull/`）：`raw_ore_block.png` **267 B、MD5 D6D0CB75B6A4FA8BBE13AFFEA1227A1D**，7 档灰 `86/103/121/149/184/207/228` 共 256 px 全不透明；`raw_ore_block_secondary.png` **445 B、MD5 9B606A692BC111412DA7678824B3FE08**，同 7 档灰、alpha `37/79/141/192/224/255`。
`material_sets/radioactive/raw_ore_block.json` 只覆盖 `top_all`、底座继承 metallic，其 `_secondary.png` 是 **16×256 的 16 帧动画**（`{"animation":{}}`）——脚本对高度 >16 的遮罩显式报错拒绝压平。
## 工具 `tools/port-raw-blocks.ps1`（`-Name/-WhatIf/-Discover/-All`，与 port-ores 同构）
- 复用材料表解析（653 个材料），新增 `HasOre`（body 匹配 `\.ore\(|OreProperty|PropertyKey\.ORE`）；
- `Resolve-RawTemplate` 走 `parent` 链取 `bot_all`/`top_all`（支持 radioactive→metallic 继承）；
- `New-RawBlockTexture`：底层 tint 主色 alpha 255 → 顶层 tint 副色按其 alpha 做 source-over；遮罩高 >16 直接 throw `-- an animated sheet, which a cube_all MI model cannot show; refusing to flatten it`；
- 校验：重建比对 + `256/256 px opaque`。
## 结果（5 件）
```
raw_lead_block      353 B D421CD0FBF94D4B3589CB485317A5D2A   7 色  lead     7E6F82 / 290633
raw_nickel_block    355 B 64D8D295DB5E45C87008378249E92CA6   7 色  nickel   CCDFF5 / 59563A
raw_platinum_block  354 B B2CFF181AA1263D5B70F300F1DAB7FE4   7 色  platinum FFF4BA / 8D8D71
raw_silver_block    355 B D95CDE93EDC34A6D97A1B7BCB50C542A   7 色  silver   DCDCFF / 5A4705
raw_tin_block       353 B EC0E8CB67C98E05F2401676D572999D0   7 色  tin      FAFEFF / 4E676C
```
保持 MI 原画 5 件及原因：`raw_antimony_block`/`raw_iridium_block`/`raw_titanium_block`/`raw_tungsten_block`（GT 材料无 `.ore()`，不生成粗矿块）、`raw_uranium_block`（GT 没有名为 uranium 的材料，只有 uranium_235/238）。`port-raw-blocks.ps1` 已加进 `build-gt-pack.ps1` 的 `[post]`（紧跟 `port-ores.ps1`）。`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。


---

## b249  2026-11-11 05:30  (tier 1, seq 12925-12940)

**主题**：排查：格雷的粗矿块为什么比移植结果更白（进行中）

【用户原话（m14315）】`我发现格雷的纹理比你移植过来要略白（或者说略亮），请查看源码是否有额外代码层面或纹理层面的遮罩`
## 已排除的代码路径
- `Material.getLayerARGB(int)`（`api/data/chemical/material/Material.java:386-395`）：
```java
    public int getLayerARGB(int layerIndex) {
        if (layerIndex < -100) { layerIndex = -layerIndex - 101; }
        if (layerIndex > materialInfo.colors.size() - 1 || layerIndex < 0) return -1;
        int layerColor = getMaterialARGB(layerIndex);
        if (layerColor != -1 || layerIndex == 0) return layerColor;
        else return getMaterialARGB(0); }
    public int getMaterialARGB(int index) { return materialInfo.colors.getInt(index) | 0xff000000; }
```
  ⇒ **没有任何提亮**，就是 `colors[i] | 0xFF000000`；tint 为 `-1` 时等于白色（不变）。
- `MaterialBlock.tintedColor()`（`api/block/MaterialBlock.java:80-87`）同样只返回 `block.material.getLayerARGB(tintIndex)`。
- 图标集：`Material.java:143 materialInfo.iconSet = MaterialIconSet.DULL;`；`MaterialInfo.verifyInfo`（`:1952-1964`）对 DUST/INGOT 仍是 DULL；`.ore()` 不改图标集。⇒ 这五件的遮罩就是 `dull/` 那两张（已核对，无 `.iconSet(` 调用）。
- `client/model/runtimegen/MaterialBlockModelGenerator.java` 全文只有 `addBlockState(createSimpleBlock)` + `addItemModel(new DelegatedModel(modelId))`，**没有额外层**；也没有 item 专用模型（物品直接复用方块模型）。
- 全 java 树 grep `raw_ore_block_old` 零命中。
## 已量化的纹理数据
```
dull/raw_ore_block.png           16x16  alpha 加权平均亮度 142.0   256 px 有 alpha
dull/raw_ore_block_old.png       16x16  平均亮度 79.1  （孤儿文件，无引用）
dull/raw_ore_block_secondary.png 16x16  平均亮度 76.5   252 px 有 alpha
```
## 与 Refreshed 包 128×128 手绘图的对照（**方向相反**，不能解释用户的观感）
`GregTech_Refreshed_v0.7_Modern/assets/gtceu/raw_<material>_block.png` 都是 128×128、**208/256 个 8×8 块不均匀**（手绘，不是整数放大），且路径 `assets/gtceu/raw_*.png` 不是合法贴图位置（游戏不会加载）。平均亮度对比（dump 均比我烘的暗）：
```
tin       41.9 vs 我 94.5      lead   16.5 vs 36.9
nickel    49.9 vs 82.2         platinum 62.6 vs 103.8      silver 48.1 vs 78.9
```
⇒ 用户看到的“格雷更白”既不是我算错 tint，也不是那批手绘图。
## 下一步待查（当前思路）
1. **渲染顺序**：`all_translucent` 让**两层都在 translucent pass**，两个同位立方体的排序键完全相同；若实际绘制顺序是 top 先、bottom 后，最终可见的就是**明亮的那层底图**（平均亮度 142，远高于我合成的 ~37），这正好对应“格雷更白”。需要确认 vanilla 对同距离 quad 的稳定排序方向，或找 GT 是否给某一层加了 `"shade": false`/偏移。
2. 备选：MI 的 `cube_all` 走 solid/环境光遮蔽，而 GT 的 `all_translucent` 不受 AO 影响，观感偏亮——但这是逐面着色，无法烘进贴图。

Open objectives:
1. 查清并修正粗矿块亮度差异（m14315）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1622 / PNGs 1223 / JSONs 247`）。


---

## b250  2026-11-11 08:48  (tier 1, seq 12924-12946)

**主题**：粗矿块亮度差异：结论与口径

【用户原话（m14315）】`我发现格雷的纹理比你移植过来要略白（或者说略亮），请查看源码是否有额外代码层面或纹理层面的遮罩`
【用户随后（m14410）】`不用了，大致懂你意思，接下来请处理块，特征为*_block并带有#c:storage_blocks(/*)标签` —— 亮度这条就此收尾，不再调参。
结论：源码里没有任何额外遮罩；`Material.getLayerARGB` 就是 `colors[i] | 0xFF000000`，`MaterialBlock.tintedColor()` 直通，`MaterialBlockModelGenerator` 只写 blockstate + `DelegatedModel`。唯一差别是格雷两层都走 `render_type: translucent`（不吃 AO、与相邻面混色），烘不进单层 `cube_all`。


---

## b251  2026-11-11 08:48  (tier 1, seq 12950-13020)

**主题**：亮度的取证 + 给 `port-raw-blocks.ps1` 加 `-SecondaryAlpha`

## 取证（三处都排除）
- 装进游戏的 jar `run/mods/gtceu-1.21.1-8.0.0-SNAPSHOT+20261028-203457-a373c6e.jar` 里 `material_sets/dull/raw_ore_block.png` 267 B `D6D0CB75B6A4FA8BBE13AFFEA1227A1D`、`_secondary.png` 445 B `9B606A692BC111412DA7678824B3FE08` —— 与 `.refer` 逐字节相同；`cube_2_layer/tinted_both/default.json` 也没有 `shade:false` / `neoforge_data`（`shade:false` + 全亮只存在于**非染色**的 `cube_2_layer/default.json`，粗矿块不走那条）。
- Refreshed 包：`textures/block/material_sets/dull/raw_ore_block*.png` 全部**不存在**，`models/block/material_sets/` 目录也不存在 ⇒ 用的是模组 jar 里的遮罩。
- `assets/gtceu/raw_*_block.png`（128×128）是手绘、208/256 个 8×8 块不均匀、路径非法，且更暗（lead 不透明像素平均 24.2）。
## 精确复核：我的合成 == 格雷的合成
用两张遮罩 + lead 的 `7E6F82`/`290633` 重算一遍 → 平均亮度 **36.9**；磁盘上 `raw_lead_block.png` 实测 **36.9**，逐像素一致。遮罩 alpha 分布：`0:4 / 37:22 / 79:45 / 141:62 / 192:58 / 224:45 / 255:20`，底层 256 px 全 `a=255`、7 档灰 `86/103/121/149/184/207/228`。
## 新增参数
`tools/port-raw-blocks.ps1` 增加 `[ValidateRange(0.0,1.0)][double] $SecondaryAlpha = 1.0`，并在 `New-RawBlockTexture` 里 `$coverage = ($t.A/255.0) * $SecondaryAlphaScale`（`$SecondaryAlphaScale = $SecondaryAlpha` 提到脚本级供函数读）。缺省 1.0 重跑五件，MD5 与之前**完全一致**（`raw_tin_block` 仍 `EC0E8CB67C98E05F2401676D572999D0`）。
亮度档位表（供以后要“略白”时用）：
```
lead 1.0→36.9  0.8→42.8  0.6→48.5  0.4→54.3  0.0→65.6
tin  1.0→94.5  0.8→103.9 0.6→113.0 0.4→122.4 0.0→140.9
```
`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。


---

## b252  2026-11-11 08:48  (tier 1, seq 13022-13047)

**主题**：存储方块任务：机制取证 + `tools/port-storage-blocks.ps1`（**已写，尚未运行**）

【用户原话（m14410）】`不用了，大致懂你意思，接下来请处理块，特征为*_block并带有#c:storage_blocks(/*)标签`
## A. 格雷存储方块机制（源码已核实）
```
api/data/tag/TagPrefix.java  block = new TagPrefix(GTCEu.id("block"))
    .defaultTagPath("storage_blocks/%s").unformattedTagPath("storage_blocks")
    .materialIconType(MaterialIconType.block).generateBlock(true)
    .generationCondition(m -> m.hasProperty(INGOT) || m.hasProperty(GEM) || m.hasFlag(FORCE_GENERATE_BLOCK))
    （idPattern 为默认的 "%s_block" → gtceu:steel_block）

assets/gtceu/models/block/material_sets/dull/block.json   （neoforge:composite）
  children.base      : parent gtceu:block/cube/tinted/all_0, render_type solid,
                       textures.all = gtceu:block/material_sets/dull/block
  children.secondary : parent gtceu:block/cube/tinted/all,   render_type translucent,
                       textures.all = gtceu:block/material_sets/dull/block_secondary
  item_render_order: [base, secondary]
cube/tinted/all_0.json  → 单立方体，六面 tintindex 0（主色）
cube/tinted/all.json    → cube/tinted/default.json，六面 tintindex 1（副色）
```
⇒ 与粗矿块同一套 tint 数学：主色染的灰底 + 副色染的半透明副层。
遮罩：`material_sets/dull/block.png` **307 B / MD5 `49E8C7CBCC1AC0C1C5A38E640C88763C`**、`dull/block_secondary.png` **733 B / MD5 `259671C2F60F226955A241AAEBBE1111`**。
各图标集可用遮罩（有 `block.png` 的只有）：dull / emerald / fine / glass / lapis / lignite / netherstar / opal / paper / powder / quartz / rough / sand / shiny / wood（**metallic 没有 block 遮罩**）；`radioactive` 只有 `block_secondary.png`。本期 29 件全落在 `dull`。
## B. MI 侧
- 标签源：`.refer/Modern-Industrialization-1.21.x/src/generated/resources/data/c/tags/block/storage_blocks/` 共 **50** 个 json（`aluminum` … `yttrium`，每个一个方块）；另有 `c:\tags\block\storage_blocks.json` 1748 B。
- MI 模型一律 `{"parent":"minecraft:block/cube_all","textures":{"all":"modern_industrialization:block/<id>"}}`（118–125 B），贴图 16×16、26–28 KB 的 MI 原画；包内目前是 MI 原件。
## C. 配对结果（脚本 `-Discover` 的逻辑已算过一遍）
- **29 件可移植**（图标集全是 dull）：`annealed_copper` `antimony` `battery_alloy` `beryllium` `bronze` `chromium` `coke` `cupronickel` `electrum` `invar` `iridium` `kanthal` `lead` `monazite` `neodymium` `nickel` `platinum` `salt` `silicon` `silver` `soldering_alloy` `stainless_steel` `steel` `tin` `titanium` `tungsten` `uranium_235` `uranium_238` `yttrium`（各 `_block`）。
- **8 件保持 MI 原画**（格雷没有同名材料）：`aluminum`（格雷叫 aluminium）、`he_mox`、`he_uranium`、`le_mox`、`le_uranium`、`lignite_coal`、`plutonium`、`uranium`。
- **3 件保持 MI 原画**（格雷材料无 ingot/gem 标志，不生成方块）：`bauxite`、`sodium`、`sulfur`。
- **10 件 raw_\*_block** 归 `tools/port-raw-blocks.ps1`，本脚本跳过。
## D. 新脚本 `tools/port-storage-blocks.ps1`（约 380 行，结构照抄 port-raw-blocks）
- 参数：`-Name <id[]>` / `-WhatIf` / `-Discover` / `-All`；`$Pending = @('steel_block','lead_block','tin_block')`。
- `Get-MaterialTable`：同一条正则扫 `common/data/materials/*.java`（653 材料），新增 `HasBlock`（`\.ingot\(|PropertyKey\.INGOT` / `\.gem\(|PropertyKey\.GEM` / `FORCE_GENERATE_BLOCK`）。
- `Get-TaggedStorageBlocks`：扫 `data/c/tags/block/storage_blocks/*.json` 里的 `"modern_industrialization:([a-z0-9_]+_block)"`，剔除 `raw_*`。
- `Resolve-BlockTemplate`：读 `material_sets/<icon>/block.json`（缺失回落 dull），用 `"all"\s*:\s*"gtceu:block/material_sets/([a-z0-9_]+)/([a-z0-9_]+)"` 取第 1、2 个命中 = base / secondary。
- `New-StorageBlockTexture`：主色 tint base（不透明）→ 副色按 alpha source-over；遮罩高 ≠16 时 throw（拒绝压平动画）。
- `Save-Bitmap` 先写 `%TEMP%` 再 `Move-Item`；备份 `%TEMP%\storage-blocks-before\pack\modern_industrialization\textures\block\`；校验为「重建一遍逐像素比对 + 256/256 opaque」。
- 收尾打印 `STORAGE BLOCK PORT DONE: N block(s) baked from GregTech's block + block_secondary masks`。

Open objectives:
1. 跑 `tools\port-storage-blocks.ps1 -Discover` → `-WhatIf` → `-All`（29 件），加进 `build-gt-pack.ps1` 的 `[post]`，跑 `validate-gt-pack.ps1`，向用户汇报（m14410）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1622 / PNGs 1223 / JSONs 247`）。


---

## b253  2026-11-11 09:18  (tier 1, seq 13021-13050)

**主题**：存储方块任务启动 + 新脚本 `tools/port-storage-blocks.ps1`

【用户原话（m14410）】`不用了，大致懂你意思，接下来请处理块，特征为*_block并带有#c:storage_blocks(/*)标签`
## 格雷机制（源码已核实）
```
api/data/tag/TagPrefix.java  block = new TagPrefix(GTCEu.id("block"))
    .defaultTagPath("storage_blocks/%s").unformattedTagPath("storage_blocks")
    .materialIconType(MaterialIconType.block).generateBlock(true)
    .generationCondition(m -> m.hasProperty(INGOT) || m.hasProperty(GEM) || m.hasFlag(FORCE_GENERATE_BLOCK))
    （idPattern 默认 "%s_block" → gtceu:steel_block）

assets/gtceu/models/block/material_sets/dull/block.json  (neoforge:composite)
  children.base      : parent gtceu:block/cube/tinted/all_0, render_type solid,
                       textures.all = gtceu:block/material_sets/dull/block
  children.secondary : parent gtceu:block/cube/tinted/all,   render_type translucent,
                       textures.all = gtceu:block/material_sets/dull/block_secondary
  item_render_order: [base, secondary]
cube/tinted/all_0 → 六面 tintindex 0；cube/tinted/all → cube/tinted/default，六面 tintindex 1
```
遮罩：`dull/block.png` **307 B / MD5 `49E8C7CBCC1AC0C1C5A38E640C88763C`**（11 档灰 155–248，全不透明，231,231,231×97 为主）；`dull/block_secondary.png` **733 B / MD5 `259671C2F60F226955A241AAEBBE1111`**（灰阶 + alpha 3–255 的噪声层，仅 1 px 全透）。
有 `block.json` 的图标集只有 dull / emerald / fine / glass / lapis / lignite / netherstar / opal / paper / powder / quartz / rough / sand / shiny / wood；`metallic` 没有，`radioactive` 只有 secondary。本期 29 件全在 `dull`。
## MI 侧
标签源 `data/c/tags/block/storage_blocks/*.json`（50 条，含 10 个 `raw_*`）；MI 模型一律 `cube_all`，贴图 16×16、26–28 KB。
## 脚本（结构照抄 port-raw-blocks）
参数 `-Name` / `-WhatIf` / `-Discover` / `-All`；`$Pending = @('steel_block','lead_block','tin_block')`；`Get-MaterialTable`（653 材料，含 `HasBlock`）、`Get-TaggedStorageBlocks`（扫标签 json，剔除 `raw_*`）、`Resolve-BlockTemplate`（读 `material_sets/<icon>/block.json`，用 `"all"\s*:\s*"gtceu:block/material_sets/([a-z0-9_]+)/([a-z0-9_]+)"` 取第 1、2 个命中 = base / secondary，缺失回落 dull）、`New-StorageBlockTexture`（主色 tint base 不透明 → 副色按 alpha source-over；遮罩高 ≠16 直接 throw 拒绝压平动画）、`Save-Bitmap`（先写 `%TEMP%` 再 `Move-Item`）、备份 `%TEMP%\storage-blocks-before\pack\modern_industrialization\textures\block\`、校验「重建一遍逐像素比对 + 256/256 opaque」。


---

## b254  2026-11-11 09:18  (tier 1, seq 13054-13143)

**主题**：批量落地 29 件 + aluminum_block 别名

## `-Discover`
```
materials parsed : 653 (primary/secondary colour + icon set + ingot/gem)
tagged *_block   : 40 (c:storage_blocks/*, raw blocks excluded)
discovered 29 storage block(s) with an exact GregTech counterpart
kept on MI art (11): aluminum_block / bauxite_block / he_mox_block / he_uranium_block /
  le_mox_block / le_uranium_block / lignite_coal_block / plutonium_block / sodium_block /
  sulfur_block / uranium_block
```
## `-All` 产物（29 件，全部 `verify : 0 mismatch(es), 256/256 px opaque`）
```
annealed_copper 832 B AD0FF0831F49CDF4AA2C61D312D6AEC0   antimony 799 B 2F6F90776C5B59F7EC83D99F7F5B3E9A
battery_alloy  836 B 27C849D88CDFAC9A4D085A6808D5146A   beryllium 792 B 836056609A4D65ECADFC98B6E4CFD856
bronze         820 B 689B81D9E68E375481D4DB44D0BA69B7   chromium  826 B A8DF49119EC87C83F343A162982A12C6
coke           671 B 9DB394F804FEA7C746388BA66EE3C8D0   cupronickel 847 B D1231949DFC4C881F74DC4267CF38780
electrum       837 B 4350B4751AD10350BAFA931FE65DAF82   invar     817 B 8EE0FCF3EE9BE9BF1F4C20DB5452E235
iridium        791 B 77862146A4114ECE9B3A3E895A283CDC   kanthal   809 B 122DEC9823FF1EA8AFCFF8E755AAAC79
lead           736 B 79A46E5701425FC08F8E0C0B039F9CA9   monazite  839 B E710814E1B57D06DEE54D2F950FD09A0
neodymium      680 B B3F83CEEEEAFB27CC93FECEC3927345A   nickel    816 B 2E3C08528597E7163DE25615348FC6C7
platinum       815 B E361DCBE81C581A8C8CBB93D2B02C54D   salt      672 B E019D76DBB12E79280ED981EF74B683C
silicon        725 B FDE7E0668957EA549D525448ABE8D4F3   silver    843 B 01B50EC4CE758C65FD5082D111D26E35
soldering_alloy 706 B 7C1C9F4CA49925A9399F59463AF006F8  stainless_steel 806 B FF9397B54BD60FFFF46BB7F7DCFE859C
steel          783 B C043FF73B677571D406F7F980F25CECB   tin       810 B 8C839AA67A111D6660A6594D43B41165
titanium       785 B E84A1ADADC2BCF08C01B9A47E1D6D737   tungsten  592 B AD688C7330F3F5C4F9769E7D37D6D3FD
uranium_235    773 B B7FC15657307803AC39BC210B58F85CF   uranium_238 625 B 3D709F8BB900BAB1C1FD619B416526A8
yttrium        726 B C731BAE27442E097436088AB4290A645
```
`tools/build-gt-pack.ps1` 的 `[post]` 列表已加 `'port-storage-blocks.ps1'`（在 `'port-raw-blocks.ps1'` 之后）。`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。
## aluminum_block 的例外（用户 m14481 追问，m14485 再问拼写）
- MI 拼 `aluminum`（美式/Webster），格雷拼 `aluminium`（英式/IUPAC 1990 标准）——**两边都没拼错**；`ElementMaterials.java:31 Aluminium = new Material.Builder(GTCEu.id("aluminium"))`，body 含 `.ingot()`、`.ore()`、`.color(0x7db9d8).secondaryColor(0x756ac9c)`。
- 格雷的材料方块 blockstate 不在转储里（`MaterialBlockModelGenerator` 用 `GTDynamicResourcePack.addBlockState(...)` 运行时生成；转储里 32 个 `*_block.json` 全是线圈/警示牌），所以判定只能靠材料 id。
- 加显式别名表 + `-Strict` 开关后移植成功：`aluminum_block.png` **800 B / MD5 `22FCEEF60BFFA858CEA1A934D4B2D1E9`**，`0 mismatch, 256/256 opaque`；原件 28239 B 备份在 `%TEMP%\storage-blocks-before\...`。`-Strict` 实测会拒绝：`== aluminum_block : material 'aluminum' not found in GT sources, skipping`。
- 保持原画的 10 件原因：`bauxite/sodium/sulfur`（GT 该材料只有 dust，无 ingot/gem ⇒ 不生成方块）、`he_mox/he_uranium/le_mox/le_uranium`（GT 无此材料）、`lignite_coal`（GT 叫 `lignite`）、`plutonium`/`uranium`（GT 只有 `plutonium_239/241`、`uranium_235/238`）。
- 修过的 PS 5.1 坑：`if/else` 赋给变量会拆掉单元素数组 → `$targets.Count` 在 `Set-StrictMode 2.0` 下抛 `PropertyNotFoundStrict`，外面套 `@()` 解决；色调转储原本一百多行，改成只列最重 12 档 + `... N more tone(s)`。


---

## b255  2026-11-11 09:18  (tier 1, seq 13150-13187)

**主题**：英美拼写差异审计 + 抽出共享别名模块（**已改三个工具，尚未重跑**）

【用户原话（m14536）】`同类英美差异也要算作同等物品，请检查之前从矿石、粗矿块、矿块的移植，将这些也补上映射（就如铝还有你说的sulfur还有别的几处）`
## A. 审计结果（三族全扫，候选变换：aluminum/aluminium、sulfur/sulphur、cesium/caesium、fiber/fibre、mold/mould、color/colour、meter/metre、liter/litre、gray/grey 双向）
```
=== ore materials: exact miss but a variant exists? ===      （无输出）
=== storage block materials: exact miss but a variant exists? ===
  aluminum_block               aluminum  ->  aluminium
=== raw block materials: same check ===                       （无输出）
```
⇒ **三族里只有 `aluminum` 一个真·拼写差异**。`sulfur` 在格雷里存在但只有 dust（无 ingot/gem，也没有 `FORCE_GENERATE_BLOCK`），所以 `sulfur_block` 无论如何都生成不出来；`lignite_coal`→`lignite`、`uranium`→`uranium_238` 属于不同名词/不同物质，**不**进别名表。
## B. 顺带查出的真 bug：格雷有个七位十六进制颜色
全仓只有一处超长字面量：`ElementMaterials.java` 的 `aluminium` ——
```java
.ingot()
.liquid(new FluidBuilder().temperature(933))
.ore()
.color(0x7db9d8).secondaryColor(0x756ac9c)
```
`0x756ac9c` 是 7 位（上游笔误），Java 存成 int 后 `| 0xFF000000` ⇒ 真正生效的副色是低 24 位 **`0x56AC9C`**，而我原来的正则 `0x([0-9a-fA-F]{6})` 只吃了前六位 `756AC9` ⇒ 之前 `aluminum_block` 的副色是错的。
## C. 新建共享模块 `tools/material-alias.ps1`（三个移植工具都 dot-source 它）
```powershell
$MaterialAliases = @{
    # MI id       = GregTech id
    'aluminum'    = 'aluminium'
}

function ConvertTo-GtColour {
    param([string] $Hex)
    if ([string]::IsNullOrWhiteSpace($Hex)) { return $null }
    $value = [Convert]::ToInt64($Hex, 16) -band 0xFFFFFF
    return ('{0:X6}' -f $value) }

function Get-MaterialKey {
    # Maps an MI material name onto a GregTech one: identical, or through $MaterialAliases.
    param($Materials, [string] $Material, [switch] $Strict)
    if ($Materials.ContainsKey($Material)) { return $Material }
    if (-not $Strict -and $MaterialAliases.ContainsKey($Material)) {
        $alias = $MaterialAliases[$Material]
        if ($Materials.ContainsKey($alias)) { return $alias } }
    return $null }
```
文件头部注释写明「MI 全美式、格雷全英式/IUPAC，两种拼写都是合法英语」「显式表而不是猜字符串相似度，`lignite_coal` vs `lignite` 这类必须不合并」「`0x756ac9c` 的低 24 位才是渲染器真正用的颜色」。
## D. 三个工具的具体改动（均已 `Parser::ParseFile` 通过）
`tools/port-ores.ps1`
- dot-source；颜色正则 `{6}` → `{6,8}` 并改走 `ConvertTo-GtColour`；
- 材料表新增 `HasOre = [bool]($body -match '\.ore\(|OreProperty|PropertyKey\.ORE')`；
- 候选函数把「`Test-Path $GtDump "$id.png"`（128×128 手绘转储）」这条代理判据**换成真判据**：`$key = Get-MaterialKey $Materials $split.Material` + `$Materials[$key].HasOre`（格雷每个图标集只有一张共享矿斑遮罩，转储 PNG 根本不是实际贴图）；
- 主循环 `$key = Get-MaterialKey $materials $split.Material`、`$mat = if ($key) { $materials[$key] } else { $null }`，日志里的材料名改打 `$key`。
`tools/port-raw-blocks.ps1`
- dot-source；颜色正则同上；
- `Get-RawBlockCandidates` / `-Discover` 列表 / 主循环 / 「kept」原因段全部改成 alias 感知（`$key`），并把 `$Materials[$material].HasOre`、`$Materials[$material].IconSet` 换成 `$key`；
- `$targets` 外面套 `@()`：`@(if (...) { @($Name) } elseif ($All) { @(Get-RawBlockCandidates $materials) } else { @($Pending) })`（单元素会被 if/else 拆成裸字符串，`Set-StrictMode 2.0` 下 `.Count` 会炸）。
`tools/port-storage-blocks.ps1`
- 删掉本地 `$MaterialAliases` / `Resolve-MaterialId` / `Get-MaterialKey` 三块，改为 dot-source 共享模块；颜色正则同上；
- 四处调用改成 `Get-MaterialKey $materials $material -Strict:$Strict`（`-Strict` 让别名表失效，退回逐字符匹配）。

Open objectives:
1. 依次重跑 `port-ores.ps1 -All`、`port-raw-blocks.ps1 -All`、`port-storage-blocks.ps1 -All`，确认除 `aluminum_block` 副色由 `756AC9` 变 `56AC9C` 外其余 MD5 全不变，再跑 `tools/validate-gt-pack.ps1`，向用户汇报（m14536）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1622 / PNGs 1223 / JSONs 247`）。


---

## b256  2026-11-11 10:31  (tier 1, seq 13144-13204)

**主题**：英美拼写：谁错了 + 抽出共享别名模块 + 三族重跑

【用户 m14531】`这是谁的单词拼错了` —— 答复：**两边都没错**。MI 用美式 `aluminum`，格雷用英式/IUPAC `aluminium`（`ElementMaterials.java:31`）；Davy 1807 先造 `aluminum`，1812 有人提议统一成 `-ium`，IUPAC 1990 定 `aluminium` 为标准。正因两个都是合法拼法，工具不能靠相似度猜。
【用户 m14536】`同类英美差异也要算作同等物品，请检查之前从矿石、粗矿块、矿块的移植，将这些也补上映射（就如铝还有你说的sulfur还有别的几处）`
## 审计
用 aluminum/aluminium、sulfur/sulphur、cesium/caesium、fiber/fibre、mold/mould、color/colour、meter/metre、liter/litre、gray/grey 双向变换扫三族：**只有 `aluminum` 一个真差异**。`sulfur` 在格雷里只有 dust（无 ingot/gem、无 `FORCE_GENERATE_BLOCK`）⇒ `sulfur_block` 根本生成不出来；`lignite_coal`→`lignite`、`uranium`→`uranium_238` 是不同名词，不进表。
## 顺带修的真 bug
`ElementMaterials.java` 的 `aluminium` 有 `.color(0x7db9d8).secondaryColor(0x756ac9c)` —— `0x756ac9c` 是 **7 位**上游笔误，Java `| 0xFF000000` 后真正生效的是低 24 位 **`0x56AC9C`**，而原正则 `{6}` 只吃前六位 `756AC9` ⇒ 之前 `aluminum_block` 副色是错的。全仓仅此一处。
## 新建 `tools/material-alias.ps1`（三个移植工具 dot-source）
```powershell
$MaterialAliases = @{
    # MI id      = GregTech id
    'aluminum'   = 'aluminium'
}
function ConvertTo-GtColour {            # 按 Java int 语义取低 24 位
    param([string] $Hex)
    if ([string]::IsNullOrWhiteSpace($Hex)) { return $null }
    $value = [Convert]::ToInt64($Hex, 16) -band 0xFFFFFF
    return ('{0:X6}' -f $value) }
function Get-MaterialKey {               # 完全同名 → 原名；否则查别名表
    param($Materials, [string] $Material, [switch] $Strict)
    if ($Materials.ContainsKey($Material)) { return $Material }
    if (-not $Strict -and $MaterialAliases.ContainsKey($Material)) { ... }
    return $null }
```
三脚本改动：颜色正则 `{6}`→`{6,8}` 且全走 `ConvertTo-GtColour`；所有材料查找改 `Get-MaterialKey`；`port-ores.ps1`/`port-raw-blocks.ps1` 的 `if/else` 赋值单元素数组用 `@()` 兜住；`port-storage-blocks.ps1` 删掉本地别名三块、四处调用带 `-Strict:$Strict`。
顺带把 `port-ores.ps1` 的配对准入从「转储里有没有 128×128 同名 PNG」换成真判据「格雷材料有没有 `.ore()`」——结果仍是同样 13 件，并证实 `antimony/iridium/titanium/tungsten` 在格雷里 **没有 `.ore()`**（压根没有对应矿石方块），`quartz` 格雷没有同名材料。
## 重跑结果
```
ore 13 件 / raw 5 件 / storage 30 件 全部 verify 0 mismatch
only CHANGED: block/aluminum_block.png  22FCEEF6… -> E8BE3CC62240357F2CD20749B9AC62FD（副色 756AC9 → 56AC9C）
changed: 1 / 75
VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247
```


---

## b257  2026-11-11 10:31  (tier 1, seq 13211-13298)

**主题**：叶片（`*_blade`）批量移植：六件全部落地

【用户 m14605 原话】
```
modern_industrialization:aluminum_blade - gtceu:aluminium_turbine_blade
modern_industrialization:bronze_blade - gtceu:bronze_turbine_blade
modern_industrialization:copper_blade - 仿照上面的形状（应该是白模）以及minecraft:copper_ingot铜配色上色即可
modern_industrialization:stainless_steel_blade - gtceu:stainless_steel_turbine_blade
modern_industrialization:tin_blade - 仿照上面的形状（应该是白模）以及gtceu:tin_ingot锡配色上色即可
modern_industrialization:titanium_blade - gtceu:titanium_turbine_blade
```
## 机制
格雷叶片 = 三层（`models/item/material_sets/dull/turbine_blade.json`）：layer0 `turbine_blade`（tint0 主色）/ layer1 `_secondary`（tint1 副色）/ layer2 `_overlay`（tint2 白）。MI 是单层 `minecraft:item/generated`（`models/item/<id>.json` 只有 `layer0`）⇒ **只换贴图**。
`material_sets` 里只有 **dull / shiny** 两套有 `turbine_blade.png`，`copper`/`tin` 不是叶片材料 ⇒ 无格雷原版可抄。
## 新建 `tools/port-blades.ps1`（`-Name`/`-WhatIf`/`-List`）
- `gt` 模式：`.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/<material>_turbine_blade.png` 是 128×128 合成渲染，先证明是**干净 8× 最近邻放大**（256 个 8×8 块内部零差异，否则 throw "hand art … refusing to resample"），再按 `(x*8,y*8)` 取回 16×16。
- `ingot` 模式：`New-WhiteModel` 把三张掩码不染色叠成白模；`copper` 用原版 `copper_ingot.png`（204 B，8 个不透明色调）的实际调色板，`tin` 用格雷材料色 `fafeff`/`4e676c` 之间的 8 阶 ramp；按白模亮度归一化后映射（`Get-RampColour` 线性插值）。
- 校验：16×16、不透明 ≥100、色调 ≥6；gt 模式逐像素等同 8× 采样；ingot 模式 alpha 掩码必须与白模一致（形状不许动）。
## 结果
```
aluminum_blade        248 B D477FC64596C859931A5866EB0BD3ACE   （GT 渲染）
bronze_blade          248 B B3A175A70C7981BEC2E9D201CEF83E19
stainless_steel_blade 244 B D313B95EFA87D0F769BB3D5C968A754A
titanium_blade        248 B ECCA9B65F2EC16B1DD9B4014D89C7FA3
copper_blade          248 B F72661291DDC4BE449D1C15116756C0D   （原版铜锭配色）
tin_blade             249 B 38AB5EEA73AA320F20C402D536AFA47E   （格雷锡锭配色）
```
六张 alpha 掩码逐像素相同，且与格雷渲染降采样后也 0 漂移 ⇒ 轮廓同一套。每件 8 色。
## PS 坑
`Test-Output` 返回单个字符串被解包 → `$errors.Count` 抛 `The property 'Count' cannot be found on this object`；调用处改 `$errors = @(Test-Output ...)`。`-WhatIf` 一开始报的是磁盘上旧文件的尺寸（因为没写），改成先 Save 到 `%TEMP%\blade-<id>.png` 再算 size/MD5、WhatIf 时删掉，报告才是"将写入什么"。
已挂进 `tools/build-gt-pack.ps1` 的 `[post]`（`'port-storage-blocks.ps1'` 之后）。


---

## b258  2026-11-11 10:31  (tier 1, seq 13300-13306)

**主题**：螺栓（`*_bolt`）批量移植：十件全部直连

【用户 m14656 原话】`现在要批量处理MI的10个螺栓modern_industrialization:*_bolt，依旧跟上面的叶片一样，取格雷白模gtceu:*_bolt，若能匹配到相同的材料则直接移植，若匹配不到就去匹配格雷相同材料的锭或者粉，拿到格雷的配色并进行上色`
- 格雷螺栓同为三层：`models/item/material_sets/dull/bolt.json` → `bolt` / `bolt_secondary` / `bolt_overlay`；MI 同样是单层 `item/generated` ⇒ 只换贴图。
- 转储里 62 张 `<material>_bolt.png`，MI 这 10 个材料全都有，且**全部是干净 8× 放大** ⇒ 十件全部走 `gt` 直连（`aluminum` 经别名表落 `aluminium`）。
- 新建 `tools/port-bolts.ps1`（`-Name`/`-WhatIf`/`-List`），模式解析顺序 `<mat>_bolt.png` → `<mat>_ingot.png` → `<mat>_dust.png` → 材料 primary/secondary ramp；兜底分支用 `nickel` 临时探针实测通过（`nickel_bolt_probe  206 B  6ACAE7634ED0719F3D966E91BED60DB1  8 tone(s)`，探针脚本跑完即删）。
- 阈值踩坑：初版「不透明 ≥40」把十件全判失败，因为**螺栓本体只有 32 个不透明像素**（六角头+螺柱；叶片是 114）→ 放宽到 ≥28、色调 ≥4。
- 产物：`aluminum_bolt` 205 B `1B72AF5857120F7EBB6D1373F373918C`、`bronze_bolt` 205 B `E28F8578FFAB4992E0DF05DE647B7055`、`copper_bolt` 206 B `10A971469FA01499939555FA81C501FE`、`gold_bolt` 207 B `DD37574210794125832CB3DCFB3E4253`、`invar_bolt` 206 B `3AAB9F5012B375292354DB96AF6E23E0`、`iron_bolt` 204 B `84B798F9577B3ADF0E1086E6F0813126`、`stainless_steel_bolt` 207 B `F65314B51CEB1A01D7EC75014172B8CF`、`steel_bolt` 206 B `390C692911D2FF883E6894991E7607E8`、`tin_bolt` 206 B `2E4650CA372587B4FB23C86D8FEE1216`、`titanium_bolt` 206 B `C656DA9172EB3CF533E92FB9864E8426`。
- 已挂进 `tools/build-gt-pack.ps1` 的 `[post]`（`'port-blades.ps1'` 之后，现 L300）。`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。

Open objectives:
1. 弯曲板 `modern_industrialization:*_curved_plate`（用户 m14682）映射到 `gtceu:*_foil`，规则同前：取白模，能对上材料就直连，否则用锭/粉配色上色 —— 正在进行（见下一条）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1622 / PNGs 1223 / JSONs 247`）。


---

## b259  2026-11-11 12:34  (tier 1, seq 13299-13309)

**主题**：弯曲板任务下达 + 首轮侦察

【用户 m14682】`现在要处理弯曲板modern_industrialization:*_curved_plate，因为格雷没有弯曲板，故做如下映射：gtceu:*_foil（也就是*箔），依旧沿用之前的规则，取白模，匹配材料则移植，匹配不到则根据匹配锭、粉取色上色`
侦察结论：
- MI 共 **11** 个 `*_curved_plate`：aluminum / battery_alloy / blastproof_alloy / bronze / copper / gold / iridium / stainless_steel / steel / tin / titanium。
- 格雷箔渲染共 **62** 张（`.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/<material>_foil.png`，均 128×128 干净 8× 放大，123 个不透明像素）。
- 逐件可得性：bronze / copper / gold / iridium / stainless_steel / steel / tin 有箔；`aluminum` 经别名表→`aluminium` 也有；`titanium`、`battery_alloy` **没有箔**但都有锭/粉；`blastproof_alloy` 格雷**根本没有这个材料**。
- 格雷 `material_sets/dull/foil.png` + `foil_secondary.png`（19 opaque + 83 partial）+ `foil_overlay.png`（4 partial）＝三层白模，覆盖 123 px。


---

## b260  2026-11-11 12:34  (tier 1, seq 13313-13383)

**主题**：弯曲板全部落地 + 双层锭首轮（后被否）

## A. 新建 `tools/port-curved-plates.ps1`（`-Name`/`-WhatIf`/`-List`）
三模式：`gt`（箔渲染干净 8× → 采样回 16×16）、`tint`（白模 + 锭调色板按亮度映射，无锭退粉、再退材料色）、`keep`（格雷无此材料 → 维持 MI 原画）。
`-List` 解析：8 gt（aluminium/bronze/copper/gold/iridium/stainless_steel/steel/tin）、2 tint（battery_alloy、titanium）、1 keep（blastproof_alloy）。
产物（`run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/`）：
```
aluminum_curved_plate        254 B 1B9C743373F41B5E5B69B4D9F0CB1798
battery_alloy_curved_plate   254 B 4C299350FD2920E3C5F0C362D690273C
bronze_curved_plate          254 B C6F6004E8799E337F7D15B7267913D6B
copper_curved_plate          259 B DAA660FD3C872569DEC01F05A1EE0DB6
gold_curved_plate            259 B 36D5E34569CEF57DBF7E5ECDD6EB0F8D
iridium_curved_plate         254 B 501567DE35F7752819B02B25B971E010
stainless_steel_curved_plate 249 B 53FFE98501FB5DF13EA58546BD590E63
steel_curved_plate           253 B D26C8CF9CF93E0D71D86BC359155E871
tin_curved_plate             255 B D9FB57BA3DF5B0FAD0EFA12121FC186F
titanium_curved_plate        255 B EB669CCBD80506616D7413C8305FACD2
CURVED PLATE PORT DONE: 10 plate(s) ported (8 gt, 2 tint), 1 kept on MI art
```
每件 8 色调、alpha 掩码与白模逐像素相同；`gt` 模式与 8× 采样点 0 漂移。已加进 `build-gt-pack.ps1` 的 `[post]`。`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。
## B. 双层锭首轮（用户 m14722：`接下来要处理双层锭modern_industrialization:*_double_ingot，共有26个，由于格雷没有双层锭，所以我的想法是使用MI模组内（非CTMI）原双层锭制作一个白模并使用每个双层锭对应材料的格雷锭的配色进行上色`）
- 实测 MI 是 **25** 个 `*_double_ingot`（第 26 个 `packer_double_ingot_template.png` 是打包机模板贴图，不是物品）；25 张 alpha 掩码**逐字节相同**；相互明暗相关系数 0.82–0.98（copper 0.82、gold 0.859 最低，electrum 0.984）。
- 新建 `tools/port-double-ingots.ps1`：白模 = 25 张**逐像素归一化亮度的平均值**（避免挑某一张把它自己的高光强加给全部）；上色 = 该材料格雷**锭**调色板（8 色调）按白模亮度线性映射，无锭退**粉**，再退材料主/副色；格雷无 `superconductor` 材料 → keep。
- 首轮 24 tint + 1 keep 已落盘，MD5 见当时输出（aluminum 521 B 0884CF5F…、steel 512 B E1C3C193…、tungsten 438 B D5970263… 等）。已加进 `[post]`。
- **但白模取自 `.refer/Modern-Industrialization-1.21.x/.../textures/item/*_double_ingot.png`，用户随即指出这批不是 MI 原始贴图，白模要重做。**


---

## b261  2026-11-11 12:34  (tier 1, seq 13385-13394)

**主题**：改为从 MI 模组 jar 取原始贴图（当前任务）

【用户 m14765】`对不起，是我的错误，目前D:\IdeaProjects\SMF-core\.refer\Modern-Industrialization-1.21.x\src\main\resources\assets\modern_industrialization中并不是原始的MI纹理资源，请从MI模组中解包获取原始材质，整体换色是没问题的，白模需要重新制作一下`
已定位真正的模组 jar（`D:\.env\.gradle` 才是缓存根，`D:\.env\gradle` 不存在）：
```
D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar   7129076 B
D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\532d3bfb1649c2934907e1113bc79313165b06c0\Modern-Industrialization-2.5.6-sources.jar   9018968 B（源码，无 assets）
```
用 `System.IO.Compression.ZipFile` 打开，正则 `^assets/modern_industrialization/textures/item/.*_double_ingot\.png$` 命中 **25** 个条目。
**未完成**：那一次比对因为 `[System.Security.Cryptography.MD5]::HashData` 在 PS 5.1（.NET Framework）里不存在而全部报错，所以「jar 与 .refer 是否逐字节不同」尚未真正证实 —— 但用户已明确 .refer 非原始，直接以 jar 为准重建白模。

PS 5.1 坑（本轮新增）：
- `[System.Drawing.Color]::FromArgb($alpha[$x, $y], …)` 里的二维索引逗号会被当成**参数分隔符** → 报 `数组索引表达式后面缺少"]"`；必须先 `$a = $alpha[$x, $y]`。
- `[System.Security.Cryptography.MD5]::HashData(...)` 不存在（那是 .NET 5+），要用 `$md5 = [System.Security.Cryptography.MD5]::Create(); [System.BitConverter]::ToString($md5.ComputeHash($bytes)).Replace('-','')`。
- `-f` 的参数里不能写 `(if(...){…}else{…})`（PowerShell 把 `if` 当命令），要先算出变量。

Open objectives:
1. 改 `tools/port-double-ingots.ps1`：白模改为**直接从 MI jar 解包**的 25 张 `*_double_ingot.png`（用 `ZipFile` 读进内存，不落临时文件），整体上色逻辑不变；重跑 24 tint + 1 keep（m14765）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（基线 `Files 1622 / PNGs 1223 / JSONs 247`）。


---

## b262  2026-11-11 13:46  (tier 1, seq 13401-13486)

**主题**：双层锭白模改为从 MI 模组 jar 解包 + superconductor 别名

【用户 m14765】`对不起，是我的错误，目前D:\IdeaProjects\SMF-core\.refer\Modern-Industrialization-1.21.x\src\main\resources\assets\modern_industrialization中并不是原始的MI纹理资源，请从MI模组中解包获取原始材质，整体换色是没问题的，白模需要重新制作一下`
## 取证：`.refer` 与 jar 完全不同
```
                 jar 2.5.6        .refer 副本
aluminum_double_ingot    393 B          26654 B
copper_double_ingot      420 B          26698 B
invar_double_ingot       374 B          28531 B      → 25/25 全部不同
```
模组 jar 在 `D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar`（7129076 B）；同目录还有 `532d3bfb…\Modern-Industrialization-2.5.6-sources.jar`（9018968 B，无 assets）。
## `tools/port-double-ingots.ps1` 改动
- 删掉 `$MiSourceDir`（原来指向 `.refer`），新增两个函数：
```powershell
function Resolve-ModJar {
    $roots = @()
    if ($env:GRADLE_USER_HOME) { $roots += $env:GRADLE_USER_HOME }
    $roots += 'D:\.env\.gradle'
    $roots += (Join-Path $env:USERPROFILE '.gradle')
    foreach ($root in ($roots | Select-Object -Unique)) {
        $modules = Join-Path $root 'caches/modules-2/files-2.1/aztech/Modern-Industrialization'
        if (-not (Test-Path -LiteralPath $modules)) { continue }
        $jar = Get-ChildItem -LiteralPath $modules -Recurse -Filter 'Modern-Industrialization-*.jar' -File |
            Where-Object { $_.Name -notlike '*-sources.jar' } |
            Sort-Object -Property Length -Descending | Select-Object -First 1
        if ($jar) { return $jar.FullName } }
    throw "Modern Industrialization's jar was not found under any gradle cache ($($roots -join ', '))" }

function Expand-MiDoubleIngotTextures {
    param([string] $Jar)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $scratch = Join-Path $env:TEMP 'mi-double-ingots'
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Recurse -Force }
    New-Item -ItemType Directory -Path $scratch -Force | Out-Null
    $zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
    try { $paths = @()
        $entries = @($zip.Entries | Where-Object {
            $_.FullName -match '^assets/modern_industrialization/textures/item/[a-z0-9_]+_double_ingot\.png$' })
        foreach ($entry in $entries) {
            $out = Join-Path $scratch (Split-Path $entry.FullName -Leaf)
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $out, $true)
            $paths += $out } }
    finally { $zip.Dispose() }
    return @($paths | Sort-Object) }
```
- 主流程改成 `$modJar = Resolve-ModJar; $whiteSources = @(Expand-MiDoubleIngotTextures $modJar)`；`-List` 打印 `white model averaged from {n} texture(s) in {jar 文件名}`；文件头注释改写为「白模取自 jar，`.refer` 是另一套重绘」。
- 上色逻辑一字未改（逐像素归一化亮度均值 → 锭色阶，无锭退粉、再退材料色）。
## 首次重跑（24 tint + 1 keep）
```
aluminum 353 B 99D412CA…   annealed_copper 368 B 7E72C243…   battery_alloy 370 B 4303298F…
beryllium 363 B FB1E55DF…  bronze 368 B 93C61E85…             cadmium 361 B 371515B8…  ← 粉
chromium 356 B C9D5955F…   copper 366 B CF69346A…  ← 粉        cupronickel 372 B 2B307FCE…
electrum 354 B A2B5E727…   gold 362 B 2ACBA0B2…  ← 粉          invar 363 B 1F003AED…
iron 334 B 9AA89187…  ← 粉 kanthal 372 B FFCBF2E1…              lead 363 B AAEA0624…
nickel 372 B 46963C6C…     platinum 360 B 9B799D82…            silicon 361 B 0CCF4E35…
silver 345 B 3C5C4901…     stainless_steel 339 B 9CA3E0F5…     steel 350 B B7F1EC7A…
tin 365 B C14EBC6C…        titanium 369 B 4D385D53…            tungsten 336 B BBBFA739…
superconductor → keep（格雷无此材料）
```
alpha 掩码与 jar 原画逐像素对比 **mask drift 0**。copper/gold/iron/cadmium 走粉是**有据**的：转储里 188 张 `*_ingot.png` 不含这四者（它们的锭由 `material_sets/metallic/ingot.png` 运行时染色），粉是最接近的代理。
## superconductor 别名（用户 m14824：`由于格雷科技的gtceu:superconducting_coil使用的材料是gtceu:niobium_titanium_ingot所以MI的superconductor映射到niobium_titanium材料`）
`tools/material-alias.ps1`：
```powershell
$MaterialAliases = @{
    # MI id          = GregTech id
    'aluminum'       = 'aluminium'
    # Not a spelling variant: GregTech's superconducting coil is built from niobium-titanium
    # (GTBlocks.SUPERCONDUCTING_COIL, casings/fusion/superconducting_coil), so MI's generic
    # `superconductor` material has exactly one GregTech counterpart to borrow colours from.
    'superconductor' = 'niobium_titanium'
}
```
头部注释从「只放拼写差异」改成两类（拼写变体 + 同名异构材料）。`gtceu:niobium_titanium` = `.ingot() .liquid(2345) .color(0xd2d9f9).secondaryColor(0x262528).iconSet(METALLIC)`，转储有 `niobium_titanium_ingot.png` 1095 B。
重跑：`superconductor_double_ingot` **372 B / MD5 `4CC2BDA2D958FDCB53A33E6857BF7254` / 23 tone(s)**；`DOUBLE INGOT PORT DONE: 25 ingot(s) recoloured (25 tint), 0 kept on MI art`；其余 24 件 MD5 不变。色阶 `9,9,10 → 224,228,248` 冷银蓝。`VALIDATION PASSED`。


---

## b263  2026-11-11 13:46  (tier 1, seq 13487-13545)

**主题**：钻头（`*_drill_head`）七件移植

【用户 m14853】`接下来要处理钻头modern_industrialization:*_drill_head，依旧取gtceu:*_drill_head白模，匹配则移植，无匹配则匹配对应材料格雷锭配色上色`
## 机制
格雷钻头两层（`models/item/material_sets/dull/tool_head_drill.json`）：`layer0 = tool_head_drill`（tint0 主色）、`layer1 = tool_head_drill_secondary`（tint1 副色）；MI 单层 `minecraft:item/generated` ⇒ 只换贴图。
遮罩实测：`tool_head_drill.png` 16×16、**88 不透明 / 0 半透明**；`tool_head_drill_secondary.png` 16×16、**9 不透明 + 70 半透明**。
## 新建 `tools/port-drill-heads.ps1`（`-Name` / `-WhatIf` / `-List`）
- `gt`：读 `.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/<material>_drill_head.png`（128×128），先**逐块证明 8×8 内同色**，否则 `throw "$Source is hand art: the 8x8 block at ($x,$y) is not uniform, refusing to resample"`，再按 `(x*8,y*8)` 采样回 16×16。
- `tint`：两张遮罩按 layer0→layer1 source-over 合成白模，按亮度归一化映射到该材料色阶（锭 → 粉）。
- 校验：16×16；非透明 ≥40；gt 逐像素等同采样点；tint 的 alpha 掩码必须与白模一致。
## 结果
```
aluminum_drill_head         262 B  3DC122920E373608B4633D6EBE834D3B  8 色（aluminium_drill_head.png）
bronze_drill_head           265 B  75AC2CDB48523BFA12AF29ECEEE4DFE6  8
stainless_steel_drill_head  245 B  5E74D49C5068FD618ABE84848D37A10E  6
steel_drill_head            262 B  50809BEED86DDB32934692C3BE8F315D  8
titanium_drill_head         266 B  4B63D15D0B07C5B2EA58CAD874E891B2  8
copper_drill_head           266 B  C44B434393AA15B4CE156CCA54AC6880  8  ← 铜粉色阶
gold_drill_head             267 B  A7AE85F1274CA16AB51FEBE404EDE09E  7  ← 金粉色阶
DRILL HEAD PORT DONE: 7 head(s) rebuilt
```
色阶：steel `5,8,16 → 148,148,148`；gold `122,44,26 → 251,248,193`；copper `115,52,31 → 243,204,190`。
## PS 坑（新增）
主循环里 `$size = (Get-Item -LiteralPath $scratch).Length` 与脚本级 `$Size = 16` **大小写不敏感撞名**，`$Size` 被改成文件字节数 → `Get-ToneCount` 循环越界 `Exception calling "GetPixel" with "2" argument(s): "Parameter must be positive and < Width. Parameter name: x"`。改名 `$byteSize`。
已加进 `tools/build-gt-pack.ps1` 的 `[post]`（`'port-double-ingots.ps1'` 之后）。`VALIDATION PASSED`。


---

## b264  2026-11-11 13:46  (tier 1, seq 13546-13556)

**主题**：`aluminum_drill` 回退到 MI 原版

【用户 m14912】`接下来要处理钻modern_industrialization:*_drill（排除modern_industrialization:*_mining_drill），由于格雷的钻是一个可手持工具，所以目前没想参考格雷，请你先将modern_industrialization:aluminum_drill回退到MI原版纹理，我看一下要怎么改比较好`
- 包内 `aluminum_drill.png` = **CTMI 重绘**：26629 B `5AD327F6D7C6A32AF1B9F3CD8D10A3C4`；MI jar 原版 **553 B `181C04402B3ACD41E8436A56B08C5A8F`**。
- 已删除包内那份（备份 `%TEMP%\aluminum-drill-before\modern_industrialization\textures\item\`），并把路径写进 `tools/build-gt-pack.ps1`：
```powershell
$script:DroppedFromCtmi = @(
    # The drill is being redesigned from Modern Industrialization's own art first: keeping CTMI's
    # repaint here would hide the jar texture the redesign is supposed to start from. Drop it from
    # the CTMI mirror so the pack falls back to the mod's own 553 B sprite.
    'modern_industrialization/textures/item/aluminum_drill.png'
)
```
- MI 原版造型：**斜置麻花钻，钻尖朝右上、柄在左下**，1 px 轮廓、无外框；两族色 = 钢灰 `68,67,66 → 223,221,216` + 青蓝镀层 `0,79,102 → 212,235,250`；手绘 + 抗锯齿，整张 **80 多个色调**（不是 8 档调色板结构）。
- 其余 6 把仍是 CTMI 重绘：bronze 26628 / copper 26666 / gold 26643 / stainless_steel 26618 / steel 26598 / titanium 26625 B；`diesel_mining_drill` 26746 B、`steam_mining_drill` 26810 B 按用户要求排除。
`VALIDATION PASSED`。

Open objectives:
1. **钻的改法（用户 m14927，当前任务）**：`将MI原始钻纹理进行左右镜像，并将钻头部分制作白模，匹配各自的钻头modern_industrialization:*_drill_head进行上色即可` —— 已从 jar 解出 7 张 `*_drill.png` 到 `%TEMP%\mi-drills\`（aluminum 553 / bronze 571 / copper 554 / gold 570 / stainless_steel 569 / steel 500 / titanium 581 B），7 张 **alpha 掩码完全相同**；按彩度 >25 分类出「钻头（C）/ 刀柄（G）」：aluminum/bronze/copper/titanium 均 **69 C + 32 G**，gold **68 + 33**，stainless_steel **45 + 56**，`steel_drill` **0 + 101（整把无镀层，全中性灰）**。下一步：用同一套空间掩码（而不是彩度判据）切出钻头区，镜像后对钻头区做白模 + 用对应 `*_drill_head.png` 的色阶上色，刀柄保持 MI 原色。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（唯一警告恒为 `modern_industrialization:item/gravichestplate`）。


---

## b265  2026-11-11 14:13  (tier 1, seq 13384-13397)

**主题**：双层锭白模改为从 MI 模组 jar 解包

【用户 m14765】`对不起，是我的错误，目前D:\IdeaProjects\SMF-core\.refer\Modern-Industrialization-1.21.x\src\main\resources\assets\modern_industrialization中并不是原始的MI纹理资源，请从MI模组中解包获取原始材质，整体换色是没问题的，白模需要重新制作一下`
- 模组 jar：`D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar`（7129076 B；同目录 `532d3bfb…` 是 sources jar）。注意缓存根是 `D:\.env\.gradle`（不是 `D:\.env\gradle`）。
- `.refer` 那批是另一套重绘：`aluminum_double_ingot` jar 393 B vs `.refer` 26654 B；`copper` 420 vs 26698；`invar` 374 vs 28531 —— 25/25 全不同。
- `tools/port-double-ingots.ps1` 里 `$MiSourceDir` 删除，改为 `Resolve-ModJar`（依次试 `$env:GRADLE_USER_HOME`、`D:\.env\.gradle`、`$env:USERPROFILE\.gradle`，取最大的非 sources jar）+ `Expand-MiDoubleIngotTextures`（`ZipFile` 读 `^assets/modern_industrialization/textures/item/[a-z0-9_]+_double_ingot\.png$` 解到 `%TEMP%\mi-double-ingots`）；上色逻辑未改。
- 重跑：24 tint + 1 keep；随后用户 m14824 要求 `superconductor → niobium_titanium`（格雷 superconducting_coil 就是 NbTi），加进 `tools/material-alias.ps1` 后 25 tint / 0 keep，`superconductor_double_ingot` 372 B `4CC2BDA2D958FDCB53A33E6857BF7254`。


---

## b266  2026-11-11 14:13  (tier 1, seq 13557-13573)

**主题**：`aluminum_drill` 回退 MI 原版 + 钻任务下达

- 包内 `aluminum_drill.png` 是 CTMI 重绘 26629 B `5AD327F6D7C6A32AF1B9F3CD8D10A3C4`；MI jar 原版 **553 B `181C04402B3ACD41E8436A56B08C5A8F`**。删除包内那份（备份 `%TEMP%\aluminum-drill-before\…`）并写进 `tools/build-gt-pack.ps1` 的 `$script:DroppedFromCtmi`（注释说明「先回到 MI 原画再重设计，留着 CTMI 重绘会挡住起点」）。
- 【用户 m14927 原话】`将MI原始钻纹理进行左右镜像，并将钻头部分制作白模，匹配各自的钻头modern_industrialization:*_drill_head进行上色即可`
- 从 jar 解出 7 张 `*_drill.png` 到 `%TEMP%\mi-drills\`（aluminum 553 / bronze 571 / copper 554 / gold 570 / stainless_steel 569 / steel 500 / titanium 581 B），排除 2 个 `*_mining_drill`。


---

## b267  2026-11-11 14:13  (tier 1, seq 13577-13619)

**主题**：新建 `tools/port-drills.ps1`：镜像 + 钻头白模重上色（已交付）

- **钻头掩码是算出来的，不是写死的**：7 张原图 alpha 掩码**完全相同**；把每张「彩度 > 25」的像素取并集，正好得到 69 px 的钻尖舌形区（`steel_drill` 整把无镀层，靠并集才对上）。
```
   0 ..............##
   1 ............####     上右 = 刃部（69 px）
   2 ..........######     下左 = 刀柄（32 px）
   3 ........#######.
   4 ......########..     5 .....#########..
   6 .....########...     7 .....########...
   8 .....#######....     9 ......######....
  10 .......####.....
```
- 关键 bug：**掩码也要跟着镜像**。第一版只翻转了图像而没翻转掩码，`-WhatIf` 报 `40 bit / 61 shank`（掩码落到光秃的刀柄上）；修复是预先建 `$bitMaskM[$x,$y] = $bitMask[($Size - 1 - $x), $y]`，之后所有判定都用 `$bitMaskM`。
- 上色：刃部按原图亮度归一化（`lo/hi` 取刃部 min/max），映射到 `*_drill_head.png` 的色阶（`Get-Palette` 取不透明色按 `Lum` 排序，`Get-RampColour` 线性插值）；刀柄保留 MI 灰。
- 三路自检全 0 漂移：alpha == 镜像原图、刀柄 32 px 逐字节相同、刃部 69 px 落在头部色阶亮度区间内。
```
aluminum_drill        491 B A6EEACBEABA134B85159FCC3D948602E   49 色
bronze_drill          506 B DF181D935750632759CC7CC7DFF0545B   51
copper_drill          438 B 56A66D02EF3E226ED64FE729EBB0C444   30
gold_drill            513 B BBF9DA2BDE72A848A52968C6E2621491   53
stainless_steel_drill 508 B A8092C38DD23588E9F1DB57C7D13AC8D   51
steel_drill           463 B DF629CA32E26ACEB4A1BEF94679B140A   31
titanium_drill        506 B 4FB731FBACC540CFE97A3F79AF040321   51
```
铝合金刃部色阶 `25,51,46 → 41,77,73 → 46,81,81 → 57,97,101 → 71,115,124 → 86,133,150 → 101,150,175 → 111,164,192`。
已挂进 `tools/build-gt-pack.ps1` 的 `[post]`（L315 `'port-drill-heads.ps1'`、L316 `'port-drills.ps1'`）。`VALIDATION PASSED`。两个 `*_mining_drill` 仍为 CTMI 版本。


---

## b268  2026-11-11 14:13  (tier 1, seq 13621-13674)

**主题**：粉（`*_dust`）批量移植：机制 + 新工具 + 46 件落地（当前任务）

【用户 m14984 原话】`接下来，要处理粉modern_industrialization:*_dust（排除modern_industrialization:*_tiny_dust与modern_industrialization:*_crushed_dust），老规矩，先侦察格雷渲染方式，取格雷白模，对比材料制作映射照抄格雷上色方式渲染方式即可`
## 格雷粉尘渲染（源码 + 逐像素核实）
```json
// models/item/material_sets/dull/dust.json  (167 B)
{ "parent": "item/generated",
  "textures": { "layer0": "gtceu:item/material_sets/dull/dust",
                "layer1": "gtceu:item/material_sets/dull/dust_secondary" } }
```
⇒ 两层 `item/generated`：layer0 = tintindex 0（主色，mask 全不透明）、layer1 = tintindex 1（副色，自带 alpha 42–255），source-over 叠出颗粒感。
遮罩（`textures/item/material_sets/dull/`）：`dust.png` **326 B / `99AE14C0EA0AF8D6DEBA91AB5AC900F7`**，8 档灰（76/96/119/141/164/187/209/229），**88 个不透明像素**、菱形；`dust_secondary.png` **392 B / `5794BB0D96AC74F451824739A66786AF`**，6 档灰、alpha 42/85/128/170/213/255。
## 关键判断：不能用「格雷有没有 DUST 属性」当门槛
`Material.java`：`.dust()` / `.dust(int)` 显式设 DUST（L807、L839）；`.ingot(int)` 与 `.gem(int)` **会自动补 DUST**（L946、L1011，注释 "Will automatically add a DustProperty … if it does not already have one"）；`cableProperties(...)` 也 `ensureSet(DUST)`（L1763、L1782）；而 `.ingot()` / `.gem()` 无参版本**不补**（L905、L971 只有 `ensureSet(INGOT/GEM)`）。按 DUST 属性过滤会把 bronze/steel 这类全判掉（它们只写 `.ingot()`），所以**放弃该门槛**，只按「格雷有这个材料 + 有主色」来配对 —— 目标是 MI 的粉，掩码与色阶都来自格雷，材料缺失才保留 MI 原画。
## `tools/port-dusts.ps1`（新，`-Name` / `-Discover` / `-All` / `-WhatIf`）
- dot-source `tools/material-alias.ps1`；`Get-MaterialTable` 与 port-storage-blocks 同源（653 材料，`{6,8}` 颜色 + `ConvertTo-GtColour` + iconSet 缺省 dull）。
- `Get-MiDusts` 扫 `models/item/*_dust.json` 并剔除 `_(tiny|crushed)_dust`；`Split-DustId` 去掉 `_dust` 后缀；`Get-MaskPaths` 按 iconSet 找 `dust.png`/`dust_secondary.png`，缺则回落 dull。
- `Convert-Tint` / `Blend-Over` / `New-DustTexture`：mask0 × 主色（alpha 255）→ mask1 × 副色按 alpha source-over；`Save-Bitmap` 先写 `%TEMP%` 再 `Move-Item`；备份 `%TEMP%\dusts-before\modern_industrialization\textures\item\`。
- 校验：重建一遍逐像素比对、不透明 ≥40、色调 ≥2。
## 结果
```
materials parsed : 653      MI dust items : 56
discovered 46 dust(s) with a GregTech counterpart
kept on MI art (10): fire_clay / he_mox / he_uranium / le_mox / le_uranium /
                     lignite_coal / plutonium / quartz / uncooked_steel / uranium  （格雷无同名材料）
DUST PORT DONE: 46 dust(s) rebuilt from GregTech's dust + dust_secondary masks
```
每件 **244–256 B、88 个不透明像素、8 色调**；抽样 MD5：`steel_dust` 255 B `73995D1AC6CE721F1586D1B00EFDFB1E`（A7A7A7/121C37）、`bronze_dust` 255 B `55FA4A6AE457E277E4598F6F3112FFA9`（FFC370/806752）、`aluminum_dust` 255 B `F168C406151FED277C2B8207D2F45918`（7DB9D8/56AC9C，副色已是 `0x756ac9c` 的低 24 位）、`diamond_dust` 255 B `399B185FC183686C32309749721FB907`（C8FFFF 单色）。

Open objectives:
1. 把 `'port-dusts.ps1'` 加进 `tools/build-gt-pack.ps1` 的 `[post]`，跑 `tools/validate-gt-pack.ps1`，向用户汇报 46 件与 10 件保持原画的原因（m14984）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（唯一警告恒为 `modern_industrialization:item/gravichestplate`）。


---

## b269  2026-11-11 14:58  (tier 1, seq 13620-13695)

**主题**：粉（`*_dust`）批量移植：机制 + 新工具 + 46 件落地

【用户 m14984 原话】`接下来，要处理粉modern_industrialization:*_dust（排除modern_industrialization:*_tiny_dust与modern_industrialization:*_crushed_dust），老规矩，先侦察格雷渲染方式，取格雷白模，对比材料制作映射照抄格雷上色方式渲染方式即可`
## 格雷粉尘渲染（源码 + 逐像素核实）
```json
// models/item/material_sets/dull/dust.json  (167 B)
{ "parent": "item/generated",
  "textures": { "layer0": "gtceu:item/material_sets/dull/dust",
                "layer1": "gtceu:item/material_sets/dull/dust_secondary" } }
```
⇒ 两层 `item/generated`：layer0 = tintindex 0（主色，mask 全不透明）、layer1 = tintindex 1（副色，自带 alpha 42–255），source-over 叠出颗粒感。
遮罩（`textures/item/material_sets/dull/`）：`dust.png` **326 B / `99AE14C0EA0AF8D6DEBA91AB5AC900F7`**，8 档灰（76/96/119/141/164/187/209/229），**88 个不透明像素**、菱形；`dust_secondary.png` **392 B / `5794BB0D96AC74F451824739A66786AF`**，6 档灰、alpha 42/85/128/170/213/255。
## 关键判断：不能用「格雷有没有 DUST 属性」当门槛
`Material.java`：`.dust()` / `.dust(int)` 显式设 DUST（L807、L839）；`.ingot(int)` 与 `.gem(int)` **会自动补 DUST**（L946、L1011）；`cableProperties(...)` 也 `ensureSet(DUST)`（L1763、L1782）；而 `.ingot()` / `.gem()` 无参版本**不补**（L905、L971 只有 `ensureSet(INGOT/GEM)`）。按 DUST 属性过滤会把 bronze/steel 之类只写 `.ingot()` 的材料全判掉 ⇒ 门槛改成「格雷有这个材料 + 有主色」。
## `tools/port-dusts.ps1`（新，`-Kind` / `-Name` / `-Discover` / `-All` / `-WhatIf`）
- dot-source `tools/material-alias.ps1`；`Get-MaterialTable` 与 port-storage-blocks 同源（653 材料，`{6,8}` 颜色 + `ConvertTo-GtColour` + iconSet 缺省 dull + `HasDust`/`HasOre`）。
- 合成 `New-DustTexture`：mask0 × 主色（alpha 255）→ mask1 × 副色按 alpha source-over；`Save-Bitmap` 先写 `%TEMP%` 再 `Move-Item`；备份 `%TEMP%\dusts-before\modern_industrialization\textures\item\`。
- 校验：重建一遍逐像素比对、不透明 ≥40、色调 ≥2。
## 结果
```
materials parsed : 653      MI dust items : 56
discovered 46 dust(s) with a GregTech counterpart
kept on MI art (10): fire_clay / he_mox / he_uranium / le_mox / le_uranium /
                     lignite_coal / plutonium / quartz / uncooked_steel / uranium
DUST PORT DONE: 46 dust(s) rebuilt from GregTech's dust + dust_secondary masks
```
每件 **244–256 B、88 个不透明像素、8 色调**。抽样：`steel_dust` 255 B `73995D1AC6CE721F1586D1B00EFDFB1E`（A7A7A7/121C37）、`bronze_dust` 255 B `55FA4A6AE457E277E4598F6F3112FFA9`（FFC370/806752）、`aluminum_dust` 255 B `F168C406151FED277C2B8207D2F45918`（7DB9D8/56AC9C）、`diamond_dust` 255 B `399B185FC183686C32309749721FB907`（C8FFFF 单色）。


---

## b270  2026-11-11 14:58  (tier 1, seq 13699-13798)

**主题**：小堆粉（`*_tiny_dust`）批量移植

【用户 m15078 原话】`接下来要处理的是小堆粉modern_industrialization:*_tiny_dust，原则同上`
- 格雷把小堆粉叫 **`dust_tiny`**（词序与 MI 的 `tiny_dust` 相反）：`models/item/material_sets/dull/dust_tiny.json` → `layer0 = dust_tiny`（tint0 主色）、`layer1 = dust_tiny_secondary`（tint1 副色）。
- 遮罩：`dust_tiny.png` **245 B / `165E6F3DD868C1C5B69C505A2B6BB2EC`**，**38 不透明 / 0 半透明 / 8 档灰**；`dust_tiny_secondary.png` **280 B / `4059A6DBFD3E5850C84164424A921993`**，10 不透明 + 26 半透明。
- `tools/port-dusts.ps1` 扩成 `-Kind dust|tiny`，把后缀 / 遮罩名 / 备份目录 / 不透明下限参数化：
```powershell
$KindSpec = if ($Kind -eq 'tiny') {
    @{ Suffix = '_tiny_dust'; MaskBase = 'dust_tiny.png'; MaskSec = 'dust_tiny_secondary.png'
       Label = 'tiny dust'; Backup = 'tiny-dusts-before'; MinOpaque = 30 } }
```
  `Get-MiDusts` 除按 `*<_suffix>.json` 过滤外还要 `EndsWith($Suffix)` —— 否则 `*_dust.json` 会把 `*_tiny_dust.json` 一并吞进来。
- 结果：`MI tiny dust items : 54` → **46 移植、8 原画**（`he_mox` / `he_uranium` / `le_mox` / `le_uranium` / `lignite_coal` / `plutonium` / `quartz` / `uranium`；比普通粉少 `fire_clay` 与 `uncooked_steel`，MI 本来就没做这两者的碎粉版）。每件 **201–205 B、38 px、8 色调**；抽样 `steel_tiny_dust` 204 B `B8BA38BFF6AD3D0042B09CF55EADBE24`、`bronze_tiny_dust` 204 B `E34CF7F954A46B9FAD6C83F54E229057`。
## 顺手修掉的真 bug（重建管线）
`port-ores / port-raw-blocks / port-storage-blocks / port-dusts` 这几个**必须带 `-All`** 才写盘，而 `[post]` 列表里写的是裸脚本名 ⇒ `build-gt-pack.ps1 -Clean` 重建时这四类（矿石 13 + 粗矿块 5 + 金属块 30 + 粉 46+46）会全部退回 MI 原画。
第一版修法也错：`@builderArgs` 用数组 splat 是**按位置**传参，实测报
`无法对参数"Kind"执行参数验证。参数"-All"不属于 ValidateSet 属性指定的集合"dust,tiny"`。
最终改成把条目写成 `'port-dusts.ps1 -Kind tiny -All'` 这种形式，循环里解析成 hashtable 再 splat：
```powershell
$builderArgs[$paramName] = if ($null -ne $next -and -not $next.StartsWith('-')) { $next; $i++ } else { [switch]$true }
...
& $builderPath @builderArgs | Out-Host
```
并用真实调用路径回放过三条（普通粉 / 小堆粉 / 叶片），全部按预期执行。


---

## b271  2026-11-11 14:58  (tier 1, seq 13799-13856)

**主题**：碎粉（`*_crushed_dust`）批量移植：目标 `gtceu:purified_*_ore`

【用户 m15161 原话】`下一个要处理的是碎粉modern_industrialization:*_crushed_dust，要求匹配格雷目标纹理集gtceu:purified_*_ore，其中星号部分保持一致（如modern_industrialization:salt_crushed_dust - gtceu:purified_salt_ore），其他原则同上`
## 目标渲染（以运行中的 jar 为准）
`TagPrefix.java:227-236`：`crushedPurified = new TagPrefix(GTCEu.id("purified_ore")).idPattern("purified_%s_ore").materialIconType(MaterialIconType.crushedPurified).generationCondition(hasOreProperty)`。
模型 `models/item/material_sets/dull/crushed_purified.json`（从 `run/mods/gtceu-1.21.1-8.0.0-SNAPSHOT+20261028-203457-a373c6e.jar` 读出，17162026 B）：
```json
{ "parent": "item/generated",
  "textures": { "layer0": "gtceu:item/material_sets/dull/crushed",
                "layer1": "gtceu:item/material_sets/dull/crushed_secondary" } }
```
⇒ 引的是 **`crushed` / `crushed_secondary`**，不是 `crushed_purified*`。jar 里的 `crushed_purified.png`（351 B）与 `crushed.png`（5934 B）**逐像素 0 差异**（只是编码不同），`crushed_purified_secondary.png`（358 B）同理 ⇒ 取 `crushed` 才是模型真正用的。
遮罩：`crushed.png` **107 不透明 / 8 档灰**；`crushed_secondary.png` 16 不透明 + 74 半透明 / 1 档。
## 第一版（带 hasOreProperty 门槛）
`-Kind crushed` 表项：`RequireOre = $true`、`MaskBase='crushed.png'`、`MinOpaque=90`、备份 `%TEMP%\crushed-dusts-before\`。
结果 12 件里 **8 移植、4 原画**：
```
chromium_crushed_dust  : 格雷 chromium 无 .ore()（只有 dust/ingot 链）
manganese_crushed_dust : 格雷 manganese 无 .ore()
lignite_coal_…         : 格雷叫 lignite，不同名
quartz_…               : 格雷无 quartz 材料（只有 nether_quartz / certus_quartz）
```
## 用户追加（m15219 原话：`格雷好像这个能取白模，老规矩那四个原画取白模上色，比如说那个铬肯定是有铬粉，读配色上色`）
改法两处：
1. `crushed` 档 `RequireOre = $false`（遮罩是共享的，没有矿的材料照样能用白模 + 自身颜色）。
2. 新增 `Get-MiPalette`：格雷根本没有该材料时，仍用格雷白模，但两个 tint 从**MI 自己那张原画**里读 —— 主张色 = 不透明像素中出现次数最多的色调，副色 = 最暗四分之一像素的均值。
```powershell
$mode = ($counts.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 1).Key
$sorted = @($samples | Sort-Object -Property Lum)
$take = [math]::Max(1, [int][math]::Floor($sorted.Count / 4))
$dark = $sorted[0..($take - 1)]
```
读源时**优先读备份**（`%TEMP%\crushed-dusts-before\modern_industrialization\textures\item\<id>.png`），否则第二次运行会读到自己上次的输出而漂移。
## 最终结果（12/12 全部落地）
```
bauxite_crushed_dust          272 B  C9DBAC2CF26E5F4C6A383257B99561B6  107 px, 8 tone(s)
chromium_crushed_dust         272 B  108FEF3D05B434564D1E4D902F798696  107 px, 8 tone(s)
coal_crushed_dust             263 B  17DBD3AF94D660C14F9E2A8A822DE3ED  107 px, 8 tone(s)
diamond_crushed_dust          266 B  942393905CA2C678267E91861A5DBFF8  107 px
emerald_crushed_dust          267 B  E02916F6A1265F2D657FB24F0041D38F  107 px
lapis_crushed_dust            272 B  A03353D3197E8D99844F8F3BDA036177  107 px
lignite_coal_crushed_dust     260 B  8B63C2980555AC15508756D97DDCC8EA  107 px
manganese_crushed_dust        266 B  BF9C0C4C713DE4BA5325742AD9C11D16  107 px
monazite_crushed_dust         272 B  F1C91633B68AAA939BF22669709665DE  107 px
quartz_crushed_dust           267 B  22FED3D071C4C3642FEF05E546D7897D  107 px
redstone_crushed_dust         256 B  24A01C0F586F6F6DACC06E28CBB209E6  107 px
salt_crushed_dust             255 B  BF8ABDE681176923054DD30A947A96FF  107 px
DUST PORT DONE: 12 crushed dust(s) rebuilt from GregTech's crushed masks
```
**幂等性已验证**：连跑两次，12 件 MD5 **0 处变化**（因为派生调色板读的是备份里的 MI 原画）。
`tools/build-gt-pack.ps1` 的 `[post]` 现为三条：
```powershell
'port-dusts.ps1 -All',
'port-dusts.ps1 -Kind tiny -All',
'port-dusts.ps1 -Kind crushed -All'
```

Open objectives:
1. 跑 `tools/validate-gt-pack.ps1` 并汇报碎粉 12/12（含 4 件走 MI 原画调色板）与幂等性结论（m15219）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（唯一警告恒为 `modern_industrialization:item/gravichestplate`）。


---

## b272  2026-11-11 15:07  (tier 1, seq 13858-13879)

**主题**：碎粉改口径：去掉 hasOre 门槛，改「白模 + 自身配色」

【用户原话（m15219）】`格雷好像这个能取白模，老规矩那四个原画取白模上色，比如说那个铬肯定是有铬粉，读配色上色`
- 背景：`-Kind crushed` 第一版带 `RequireOre = $true`（格雷 `purified_ore` 前缀的 `generationCondition(hasOreProperty)`），结果 12 件里 8 移植 / 4 原画 —— `chromium`、`manganese` 没有 `.ore()`，`lignite_coal`、`quartz` 格雷没有同名材料。
- 改动一：`tools/port-dusts.ps1` 的 crushed 表项 `RequireOre = $true` → `$false`，注释写明「遮罩是共享的，没有矿的材料照样能用白模 + 自身颜色」。
- 改动二：新增 `Get-MiPalette`（放在 `Split-DustId` 之后、`Get-MaskPaths` 之前）：格雷根本没有该材料时，仍用格雷白模，两个 tint 从 MI 自己那张原画里读 —— 主张色 = 不透明像素中出现次数最多的色调（`$counts.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 1`），副色 = 最暗四分之一像素的均值（`$sorted = @($samples | Sort-Object -Property Lum)`、`$take = Max(1, floor(count/4))`）。
- 改动三：发现循环里原来的两条 `continue`（无材料 / 无主色）改成走派生调色板分支；`$plan` 表项新增 `Derived` 标记，`$iconSet` 在派生时固定 `dull`；日志里材料名写成 `"$material (palette from MI art)"`。
- 改动四（幂等）：派生分支读源时**优先读备份** ——
```powershell
$relative = 'modern_industrialization/textures/item/' + $dust + '.png'
$backupCopy = Join-Path $BackupRoot $relative
$source = if (Test-Path -LiteralPath $backupCopy) { $backupCopy } else { Join-Path $PackItemDir ($dust + '.png') }
```
  否则第二次运行会读到上一次的输出而漂移。
- 首次跑：12/12 全部落地，但 `chromium` 出 59,44,50（MI 原 146,86,96）、`quartz` 出 60,52,50（原 137,123,115）—— 明显偏暗，引出下一轮的亮度拟合。


---

## b273  2026-11-11 15:07  (tier 1, seq 13883-13906)

**主题**：碎粉调色板按遮罩反算 + 全 12 件定稿

## 问题
直接把 MI 原画的颜色当 tint 会给出一片暗：遮罩本身是 76–229 的灰（0.3–0.9），再叠一层半透明副色，合成平均亮度只有原画的 ~40%。
## 修法（`tools/port-dusts.ps1` 新增两个函数）
1. `Get-MiPalette -Path -MaskPath`：主色除以**遮罩出现最多的灰**（`$factor = $maskMode / 255.0`）、副色除以**遮罩平均灰**（`$secondaryFactor = $mean / 255.0`），两者下限 0.15 防爆；新增内部闭包 `$lift` 做除后取整与 0..255 夹紧。
2. `Get-MeanLum`（不透明像素平均亮度）与 `Scale-Hex`（逐通道缩放后夹 0..255）。
3. `Fit-Palette -Palette -MaskBase -MaskSec -Source`：真正合成一次、量平均亮度，按 `target/actual` 逐轮缩放两个 tint，**最多 8 轮、差 <2 就停**：
```powershell
for ($pass = 0; $pass -lt 8; $pass++) {
    $trial = New-DustTexture -MaskBase $MaskBase -MaskSecondary $MaskSec -Primary $primary -Secondary $secondary
    try { $actual = Get-MeanLum $trial } finally { $trial.Dispose() }
    if ($actual -le 0.01) { break }
    if ([math]::Abs($actual - $target) -lt 2.0) { break }
    $scale = $target / $actual
    $primary = Scale-Hex $primary $scale
    $secondary = Scale-Hex $secondary $scale }
```
   调用点：`$palette = Get-MiPalette $source $dullMask` 之后取 `$dullSec`，用 `Fit-Palette $palette $dullMask $dullSec $art`（`$art` 用完 `Dispose`）。
## 踩的坑
- 函数参数名写错（`-MaskSec` vs 实参 `-MaskSecondary`）**不报错**，只会静默传 `$null` → `New-DustTexture` 走「无副色」分支，产物少一层。
- 改参数后必须把 `%TEMP%\crushed-dusts-before\…` 里的四份 MI 原画**回拷到包内**再重跑，否则派生调色板读到的是上一轮的输出。
- `quartz` 拟合停在 137.8（原 167.3）：遮罩灰上限 229/255 加上副色压暗，物理上到不了原画那种手绘亮斑；`chromium`（78.1 vs 133.4）与 `manganese`（97.2 vs 101.3）用的是格雷自己的材料色，本来就不该跟 MI 对齐。


---

## b274  2026-11-11 16:21  (tier 1, seq 13907-13927)

**主题**：碎粉调色板收敛与交付

- `Fit-Palette` 的迭代从 4 轮提到 8 轮；`lignite_coal_crushed_dust` 平均亮度 **72.9 → 72.9**（完全对齐 MI 原画），`quartz_crushed_dust` 停在 **137.8**（原 167.3）。
- 结论：`quartz` 到不了原画亮度是**几何上限** —— GT `crushed.png` 遮罩最亮只有 229/255，再叠一层半透明副色必然压暗；要继续提亮只能改遮罩本身，那就不是「照抄格雷渲染」了。`chromium`（78.1 vs 133.4）与 `manganese`（97.2 vs 101.3）用的是格雷自己的材料色，本就不该跟 MI 对齐。
- 幂等性复核：连跑两次 12 件 MD5 **0 处变化**。最终 12 件 MD5 与 `DUST PORT DONE: 12 crushed dust(s)` 见 b273。
- `VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。


---

## b275  2026-11-11 16:21  (tier 1, seq 13935-14064)

**主题**：格雷的多套白模（用户质疑 → 定位 → 修复 → 齿轮落地）

【用户 m15292】`我注意到目前gtceu:monazite_block与modern_industrialization:monazite_block纹理不一致，我怀疑格雷应当不只有一种白模`
## A. 结论：格雷确实有十几套方块白模，按图标集分
`MaterialIconSet.java`（`.refer\GregTech-Modern-1.21\src\main\java\com\gregtechceu\gtceu\api\data\chemical\material\info\MaterialIconSet.java`）L13-36 是一棵继承树：
```java
DULL      = new MaterialIconSet(GTCEu.id("dull"), null, true);
METALLIC  = new MaterialIconSet(GTCEu.id("metallic"));
MAGNETIC  = new MaterialIconSet(GTCEu.id("magnetic"), METALLIC);
SHINY     = new MaterialIconSet(GTCEu.id("shiny"), METALLIC);
BRIGHT    = new MaterialIconSet(GTCEu.id("bright"), SHINY);
DIAMOND   = new MaterialIconSet(GTCEu.id("diamond"), SHINY);
EMERALD   = new MaterialIconSet(GTCEu.id("emerald"), DIAMOND);
... GEM_HORIZONTAL/GEM_VERTICAL → EMERALD；RUBY → EMERALD；OPAL → RUBY；GLASS → RUBY；
    NETHERSTAR → GLASS；FINE（root）；SAND/WOOD/ROUGH → FINE；FLINT/LIGNITE/QUARTZ → ROUGH；
    CERTUS/LAPIS → QUARTZ；FLUID（root）；RADIOACTIVE → METALLIC
```
`MaterialIconType.getBlockModelPath(set, true)` 会**沿父链**找 `models/block/material_sets/<set>/<iconType>.json`，直到命中（`while (iconSet != null && !iconSet.isRootIconset)` + `GTUtil.resourceExists`）。
- 实际带 `block.json` 的：dull / emerald / fine / glass / lapis / lignite / netherstar / opal / paper / powder / quartz / radioactive / rough / sand / shiny / wood（每套配 `block.png` + `block_secondary.png`，尺寸差别很大：dull 307 B、emerald 2554 B、shiny 598 B…）。
- `monazite` 定义（`SecondDegreeMaterials.java:248`）：`.gem(1).ore(4, 2, true).color(0xd0ee98).secondaryColor(0x520505).iconSet(DIAMOND)` ⇒ **DIAMOND → 父 SHINY**，实机用的是 `shiny/block.{png,json}`，不是 `dull`。
## B. 根因：四个移植工具的正则要求 `MaterialIconSet.` 前缀，而源码是静态导入写法
```powershell
$im = [regex]::Match($body, '\.iconSet\(MaterialIconSet\.([A-Z0-9_]+)\)')      # 旧的，永远不匹配
```
GT 里写的是 `.iconSet(DIAMOND)` ⇒ 653 个材料**全部**被判成 `dull`。
## C. 修复（`tools/material-alias.ps1` 新增共用件）
```powershell
$IconSetParents = @{ 'metallic' = $null; 'magnetic' = 'metallic'; 'shiny' = 'metallic'; 'bright' = 'shiny'
  'diamond' = 'shiny'; 'emerald' = 'diamond'; 'gem_horizontal' = 'emerald'; 'gem_vertical' = 'emerald'
  'ruby' = 'emerald'; 'opal' = 'ruby'; 'glass' = 'ruby'; 'netherstar' = 'glass'; 'fine' = $null
  'sand' = 'fine'; 'wood' = 'fine'; 'rough' = 'fine'; 'flint' = 'rough'; 'lignite' = 'rough'
  'quartz' = 'rough'; 'certus' = 'quartz'; 'lapis' = 'quartz'; 'fluid' = $null
  'radioactive' = 'metallic'; 'dull' = $null }

function Get-MaterialIconSet {           # .iconSet(DIAMOND) —— 前缀可选
    param([string] $Body)
    $m = [regex]::Match($Body, '\.iconSet\(\s*(?:MaterialIconSet\.)?([A-Z0-9_]+)\s*\)')
    if ($m.Success) { return $m.Groups[1].Value.ToLowerInvariant() }
    return 'dull' }

function Resolve-IconSet {               # 沿父链找第一个真的带 $MaskName 的图标集
    param([string] $IconSet, [string] $MaskName, [string[]] $Roots)
    $set = $IconSet
    for ($i = 0; $i -lt 12 -and $set; $i++) {
        foreach ($root in $Roots) {
            if (Test-Path -LiteralPath (Join-Path (Join-Path $root $set) $MaskName)) { return $set } }
        $set = $IconSetParents[$set] }
    return $null }
```
四个工具（`port-ores.ps1` / `port-raw-blocks.ps1` / `port-storage-blocks.ps1` / `port-dusts.ps1`）全部改用它；`port-storage-blocks.ps1` 的 `Resolve-BlockTemplate` 也改成 `Resolve-IconSet $IconSet 'block.json' @($GtModelRoot)` 再回落 dull。
## D. 重新落地结果
- 金属块 10 件：monazite(shiny) salt(fine) antimony/platinum/silver/chromium/electrum/annealed_copper/stainless_steel(shiny) coke(lignite)。
- 矿石 4 件：`monazite_ore` / `deepslate_monazite_ore`（shiny）、`salt_ore` / `deepslate_salt_ore`（fine）。
- 粗矿块 3 件：`raw_nickel_block`(metallic) / `raw_platinum_block` / `raw_silver_block`(shiny)。
- 粉 92 件（46 + 46）改用各自图标集遮罩；碎粉仍全 dull（只有 dull 有 `crushed.png`）。
- `steel_block` / `nickel_block` 等 `metallic` 材料**不变** —— metallic 整条父链没有 `block.json`，游戏同样走空后回落 dull。
- 实测：`monazite_block` 690 B / 83 色调（旧 dull 版 839 B）、`salt_block` 487 B / 31 色调、`antimony_block` 651 B / 74 色调。
- 事故与收口：为碎粉打开「无格雷材料→派生 MI 调色板」的分支一度也作用于普通粉/小堆粉（多改 18 件），已加 `KindSpec.DeriveFromArt`（只有 `-Kind crushed` 为 `$true`）并从 `%TEMP%\dusts-before` / `tiny-dusts-before` 还原那 18 张。
- `VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。
## E. 齿轮（`*_gear`）10 件 —— 已交付
【用户 m15398】`接下来是齿轮，MI一共10个齿轮modern_industrialization:*_gear，取白模gtceu:*_gear，对照移植，未能匹配就取色上色`
- 格雷齿轮三层：`gear`（tint0 主色）/ `gear_secondary`（tint1 副色）/ `gear_overlay`（tint2 白）；MI 单层 `item/generated` ⇒ 只换贴图。
- 新建 `tools\port-gears.ps1`（`-Name` / `-WhatIf` / `-List`，dot-source `material-alias.ps1`）：`gt` 模式读 `.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/<material>_gear.png`（128×128，先逐块证明 8×8 内同色否则 throw，再 `(x*8,y*8)` 采样）；`tint` 模式按 tintindex 数学逐层上色（layer0×主色、layer1×副色、layer2 原样）——用 `Resolve-IconSet` 找 `<icon>/gear.png`。
- 7 件 gt：aluminum(→aluminium) / bronze / invar / iron / stainless_steel / steel / titanium，与源采样点 **0 差异**，产物 286–302 B、144 px、6–7 色调。
- 3 件 tint：`copper`（bright 遮罩，#E77C56/#E4673E）310 B `487580DA…`、`gold`（shiny 遮罩，#FDF55F/#F25833）309 B `FAD4D467…`、`tin`（dull 遮罩，#FAFEFF/#4E676C）297 B `9B9E65CA…`。
- 十件轮廓同源（144 个不透明像素），只是亮度层次不同。已挂进 `tools/build-gt-pack.ps1` 的 `[post]`（L328 `'port-gears.ps1'`）。`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。

Open objectives:
1. **锭（`*_ingot`）移植（用户 m15433，当前任务）**：`接下来就是锭modern_industrialization:*_ingot，锭大体分为两种，普通锭以及热锭，你需要先定位格雷的渲染方式，可能需要制作多种白模（与格雷一致即可）然后进行上色，遮罩等，如果有拿不定的锭可以在本次会话询问我，我会给你指引，然后进行落地`
   - 已查明：GT 普通锭三层 `ingot` / `ingot_secondary` / `ingot_overlay`（`models/item/material_sets/dull/ingot.json` 230 B）；**热锭** `ingot_hot.json` 316 B = `parent: gtceu:item/material_sets/dull/ingot` + `layer3 = item/material_sets/dull/ingot_hot_overlay`（`ingot_hot.png` 303 B `084DCEDE…`、`ingot_hot_secondary.png` 339 B、**`ingot_hot_overlay.png` 5876 B `F5E40014…`**）。
   - `dull` 遮罩尺寸/MD5：`ingot.png` 341 B `F9142C236CB3CB6BF2F720C20E07BB37`、`ingot_secondary.png` 340 B `9F865C2503AB7958916E216160FE3285`、`ingot_overlay.png` 232 B `B3F79399368A2885607FB2A9B5E6E407`、`ingot_double*` 392/409/238 B。
   - 转储里有 **188** 张 `<material>_ingot.png`（128×128）以及 `<material>_hot_ingot.png` 形态的热锭渲染（如 `hot_black_bronze_ingot.png`）。
   - GT 的图层着色统一走 `Material.getLayerARGB(index)`（`Material.java:386`，被 `TagPrefixItem.java:51`、`GTMaterialItems.java:247` 等调用）。
   - MI 侧共 **68** 个 ingot 类模型：普通锭 + 7 个 `*_hot_ingot`（annealed_copper / chromium / kanthal / platinum / stainless_steel / superconductor / titanium）+ 25 个 `*_double_ingot`（已完成）+ `mixed_ingot_blastproof` / `mixed_ingot_iridium` / `packer_double_ingot_template`（非普通锭，需用户指引）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（唯一警告恒为 `modern_industrialization:item/gravichestplate`）。


---

## b276  2026-11-11 16:58  (tier 1, seq 14065-14087)

**主题**：齿轮交付 + 锭任务下达

- 齿轮 10 件已交付（7 gt + 3 tint），`GEAR PORT DONE`，`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`；`tools/build-gt-pack.ps1` 的 `[post]` L328 加 `'port-gears.ps1'`。
【用户 m15433 原话】`接下来就是锭modern_industrialization:*_ingot，锭大体分为两种，普通锭以及热锭，你需要先定位格雷的渲染方式，可能需要制作多种白模（与格雷一致即可）然后进行上色，遮罩等，如果有拿不定的锭可以在本次会话询问我，我会给你指引，然后进行落地`
- 从 `run\mods\gtceu-1.21.1-8.0.0-SNAPSHOT+20261028-203457-a373c6e.jar` 读出格雷的锭模型：
```
material_sets/dull/ingot.json    230 B  item/generated
  layer0 = material_sets/dull/ingot            （tint0 主色）
  layer1 = material_sets/dull/ingot_secondary  （tint1 副色）
  layer2 = material_sets/dull/ingot_overlay    （getLayerARGB(2) 越界 → -1 = 白，不着色）
material_sets/dull/ingot_hot.json 316 B  parent = gtceu:item/material_sets/dull/ingot
  layer3 = material_sets/dull/ingot_hot_overlay （同样不着色，预着色的橙红辉光）
material_sets/dull/ingot_double.json 251 B（MI 双层锭已完成，不再处理）
```
- 热锭的辉光层写死在 `dull` 下（parent 就是 dull/ingot），与图标集无关。
- `TagPrefix.java:250` `ingotHot = new TagPrefix(GTCEu.id("hot_ingot"))`。
- 各图标集锭遮罩的**形状不一样**（决定成品像素数）：dull 114 opaque、metallic 135、shiny 136、bright 135、rough 113；其余集无 `ingot.png`，沿父链回落。
- 转储里 188 张 `<material>_ingot.png`（128×128）+ 少量 `hot_<material>_ingot.png`；两层 `getLayerARGB` 走 `Material.java:386`。


---

## b277  2026-11-11 16:58  (tier 1, seq 14091-14115)

**主题**：锭首轮落地 + 需要指引的清单

- 新建 `tools/port-ingots.ps1`（`-Kind plain|hot`、`-Name`、`-Discover`、`-All`、`-WhatIf`；dot-source `material-alias.ps1`）：`gt` 模式读 `<gtId>_ingot.png` / `hot_<gtId>_ingot.png`（128×128，先逐块证明 8×8 内同色否则抛 "is hand art … refusing to resample"，再 `(x*8,y*8)` 采样）；`tint` 模式按三层 tintindex 数学合成（layer0×主色、layer1×副色、layer2 白）。
- 首轮：普通锭 33 件 → 25 gt + 1 tint（cadmium，shiny 遮罩）+ 7 keep；热锭 7 件 → 3 gt（kanthal/superconductor(→niobium_titanium)/titanium）+ 4 tint。
- 7 件 keep（格雷无此材料）：`blastproof_alloy` / `he_mox` / `he_uranium` / `le_mox` / `le_uranium` / `plutonium` / `uranium`；另有三件非普通锭：`mixed_ingot_blastproof` / `mixed_ingot_iridium` / `packer_double_ingot_template`。
- 已向用户列出清单并请指引；随后收到 m15470 的 9 点指示（见下一条）。


---

## b278  2026-11-11 16:58  (tier 1, seq 14117-14210)

**主题**：锭九点指示全部落地（当前任务）

【用户 m15470 的 9 点，逐条落实】
1. `mixed_ingot_blastproof`：用 MI 原画做**三层锭白模**，按 钨-钛-不锈钢 上中下上色 → 已建 `tools/port-mixed-ingots.ps1`。
2. `blastproof_alloy_ingot`：白模取格雷普通锭，配色取 `blastproof_casing`（已移植的 `textures/block/blastproof_casing.png` 333 B）。
3. `he_uranium_ingot`：2×U238 : 1×U235 的混合色。
4. `le_uranium_ingot`：8:1。
5. `uranium_ingot`：99:1。
6. `plutonium` → `plutonium_239`，锭/粉/小堆粉都要移植。
7. `he_mox_ingot`：2×U238 : 1×plutonium。
8. `le_mox_ingot`：8:1。
9. `mixed_ingot_iridium`：三层锭白模，blastproof_alloy（casing 配色）- 铱 - blastproof_alloy。

## A. `tools/port-ingots.ps1` 扩展
- 新增共用件：`Get-WhiteComposite`（三层遮罩不带 tint 合成成灰度白模）、`Get-RampFromBitmap` / `Get-RampFromTexture`（按亮度排序去重后等分成 8 阶）、`Get-RampFromGtIngot`（读格雷 128×128 锭渲染 → 采样成 16×16 → 取 ramp）、`Mix-Ramp`（按权重逐通道混合）、`New-RampTexture`（把灰度白模按亮度映射到 ramp，保留 alpha）。
- 新增 `$RampOverrides` 表（`IconSet = 'metallic'`）：
```powershell
'blastproof_alloy_ingot' = @{ Source = 'texture'; IconSet = 'metallic'; Value = (… '/textures/block/blastproof_casing.png') }
'uranium_ingot'          = @{ Source = 'mix'; IconSet = 'metallic'; Parts = @(@('uranium_238', 99), @('uranium_235', 1)) }
'he_uranium_ingot'       = @{ Source = 'mix'; IconSet = 'metallic'; Parts = @(@('uranium_238', 2), @('uranium_235', 1)) }
'le_uranium_ingot'       = @{ Source = 'mix'; IconSet = 'metallic'; Parts = @(@('uranium_238', 8), @('uranium_235', 1)) }
'he_mox_ingot'           = @{ Source = 'mix'; IconSet = 'metallic'; Parts = @(@('uranium_238', 2), @('plutonium_239', 1)) }
'le_mox_ingot'           = @{ Source = 'mix'; IconSet = 'metallic'; Parts = @(@('uranium_238', 8), @('plutonium_239', 1)) }
```
  选 `metallic` 是因为 GT 的 U238/U235/钚239 都是 RADIOACTIVE → 父链无 `ingot.png` → 实机等价 metallic（135 px），与邻座的 gt 锭同形；最初误用 `dull`（114 px）造成形状不一致，已改。
- 结果（`INGOT DONE: 33 ingot(s) rebuilt, 0 kept on MI art`）：
```
blastproof_alloy_ingot 271 B BA28719E7A2C5B26BA1BAC2EBC653D96 135 px ramp
uranium_ingot          260 B C7D91B5DA8E5BA81A2490DF5CF349165 135 px ramp
he_uranium_ingot       266 B 0ECA5D47F3D1E9BF36997C1004C19049 135 px ramp
le_uranium_ingot       263 B 0172B8BF2F3F19228A30960AF1E05D56 135 px ramp
he_mox_ingot           267 B 9C93FD9EF94ADF65738E9AA41DA136A7 135 px ramp
le_mox_ingot           267 B 809003FFCC4BE8E0C9F3AFDF5986D5B4  135 px ramp
plutonium_ingot        414 B 4681EC7548C3A25C45B8E7E779A4E276 135 px gt（plutonium_239 的 51 色渲染）
```
- 热锭：3 gt（kanthal / superconductor→niobium_titanium / titanium）+ 4 tint（annealed_copper bright / chromium shiny / platinum shiny / stainless_steel shiny），产物 428–448 B、49–52 色。

## B. `plutonium` → `plutonium_239` 别名
`tools/material-alias.ps1` 增加（注释说明 239 是 MI 配方建模的裂变同位素）。连带重跑：
- `port-dusts.ps1 -All` → 47 件（新增 `plutonium_dust` 254 B `0E4EFF93C66AD30A9D46C477ED56F891`，88 px 8 色）。
- `-Kind tiny -All` → `plutonium_tiny_dust` 204 B `B09F73C08C54C3AF86543387DC5A19B6`，38 px。
- `port-storage-blocks.ps1 -All` → 31 件（新增 `plutonium_block` 665 B `16C29DD21FED95E427CFF0E1661CEE6D`）。
  **踩坑**：`radioactive` 图标集的 `block_secondary.png` 是 **16×256 动画**，脚本按设计拒绝压平 → 整批中断。修法：新增 `Resolve-SecondaryMask`（在 `Resolve-BlockTemplate` 之后），副遮罩不是 16×16 时回落 `<BaseSet>/block_secondary.png` 并打印 `note : radioactive/block_secondary.png is animated; using dull/block_secondary.png`。

## C. `tools/port-mixed-ingots.ps1`（新建）
- 从 MI jar 解出 `mixed_ingot_blastproof.png` / `mixed_ingot_iridium.png`（482 / 442 B，16×16，199 opaque），用 **blastproof 那张**做形状基准。
- 三层分band（来自 MI 原画的行剖面：0–8 暖色、9–13 亮灰、14–15 暗暖）：
```powershell
$Bands = @(@{ First = 0; Last = 8 }, @{ First = 9; Last = 13 }, @{ First = 14; Last = 15 })
```
- `New-WhiteModel`：alpha 照抄；每带内亮度归一化到 0..1 → 灰度白模；同时返回**每带原画平均亮度** `Means`。
- `New-MixedIngot`：每带按自己的 ramp 上色后，再乘 `scale = Means[b]*count/sum`（夹 0.25–1.6），保证三带的相对明暗与 MI 原画一致（首版没做这一步，底带被提得比顶带还亮）。
- 两个目标：`mixed_ingot_blastproof` = tungsten_ingot / titanium_ingot / stainless_steel_ingot；`mixed_ingot_iridium` = blastproof_casing / iridium_ingot / blastproof_casing（ramp 全部从**已移植的包内贴图**读）。
- 产物：`mixed_ingot_blastproof` **390 B `DE4171470D7CF3E0B3D16C3AFD85E3A9` 199 px 29 色**、`mixed_ingot_iridium` **386 B `E4321F7B0300BEB770211C05109C693F` 199 px 28 色**；`MIXED INGOT DONE: 2 ingot(s) rebuilt`。
- 三带平均亮度（成品）：blastproof 65.7 / 88.4 / 93.0；iridium 91.2 / 88.3 / 92.7。

## D. 管线
`tools/build-gt-pack.ps1` 的 `[post]` 现含：`'port-ingots.ps1 -All'`、`'port-ingots.ps1 -Kind hot -All'`、`'port-mixed-ingots.ps1'`（L335）。
`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`（唯一警告 `modern_industrialization:item/gravichestplate`）。

## E. 未完成的一步（下一步就做）
`powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-double-ingots.ps1 -All` 报
`A parameter cannot be found that matches parameter name 'All'.`
—— 该脚本**没有 `-All` 参数**（它总是处理全部 25 件）。去掉 `-All` 重跑即可，目的是让 `plutonium_double_ingot` 用上 `plutonium_239` 的颜色（别名新加）。

Open objectives:
1. 重跑 `tools\port-double-ingots.ps1`（不带 `-All`）→ 再跑 `tools\validate-gt-pack.ps1` → 向用户汇报锭 33 件 + 热锭 7 件 + 两件三层锭的最终结果（m15470）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b279  2026-11-11 17:34  (tier 1, seq 14116-14220)

**主题**：锭九点指示落地（33 普通锭 + 7 热锭 + 2 三层混锭）

【用户 m15470 九条】1) `mixed_ingot_blastproof` 用 MI 三层锭白模按 钨-钛-不锈钢 上中下上色；2) `blastproof_alloy_ingot` 取格雷普通锭白模 + `blastproof_casing` 配色；3) `he_uranium_ingot` = 2 U238 : 1 U235；4) `le_uranium_ingot` = 8:1；5) `uranium_ingot` = 99:1；6) `plutonium` → `plutonium_239`（锭/粉/小堆粉都要移）；7) `he_mox_ingot` = 2 U238 : 1 Pu；8) `le_mox_ingot` = 8:1；9) `mixed_ingot_iridium` = blastproof(casing 配色)-铱-blastproof。
- `tools/port-ingots.ps1` 扩展：`Get-WhiteComposite`（三层遮罩不带 tint 合成灰度白模）、`Get-RampFromBitmap`/`Get-RampFromTexture`/`Get-RampFromGtIngot`/`Mix-Ramp`/`New-RampTexture`；`$RampOverrides`（`IconSet='metallic'`）覆盖上述 6 件（`blastproof_alloy_ingot` 走 `textures/block/blastproof_casing.png`，其余走 `Parts` 权重混色）。选 `metallic` 是因为 GT 的 U238/U235/钚239 都是 RADIOACTIVE → 父链无 `ingot.png` → 实机等价 metallic（135 px）；最初误用 dull（114 px）形状不一致，已改。
- 结果 `INGOT DONE: 33 ingot(s) rebuilt, 0 kept`：`blastproof_alloy_ingot` 271 B `BA28719E…`、`uranium_ingot` 260 B `C7D91B5D…`、`he_uranium_ingot` 266 B `0ECA5D47…`、`le_uranium_ingot` 263 B `0172B8BF…`、`he_mox_ingot` 267 B `9C93FD9E…`、`le_mox_ingot` 267 B `809003FF…`、`plutonium_ingot` 414 B `4681EC75…`（plutonium_239 的 51 色渲染）。热锭 7 件 = 3 gt（kanthal / superconductor→niobium_titanium / titanium）+ 4 tint（annealed_copper bright / chromium shiny / platinum shiny / stainless_steel shiny），428–448 B。
- `plutonium → plutonium_239` 别名连带重跑：`port-dusts.ps1 -All` 47 件（新增 `plutonium_dust` 254 B `0E4EFF93…`）、`-Kind tiny -All`（`plutonium_tiny_dust` 204 B `B09F73C0…`）、`port-storage-blocks.ps1 -All` 31 件（`plutonium_block` 665 B `16C29DD2…`）。踩坑：`radioactive` 的 `block_secondary.png` 是 16×256 动画 → 新增 `Resolve-SecondaryMask` 回落 `dull/block_secondary.png` 并打印提示。
- `tools/port-mixed-ingots.ps1`（新建）：从 MI jar 解 `mixed_ingot_blastproof.png` / `mixed_ingot_iridium.png`（482/442 B，16×16，199 opaque），以 blastproof 那张为形状基准；三带按 MI 原画行剖分（0–8 / 9–13 / 14–15），带内归一化 + 按原画带均值缩放。产物 `mixed_ingot_blastproof` 390 B `DE417147…`、`mixed_ingot_iridium` 386 B `E4321F7B…`。
- `build-gt-pack.ps1` 的 `[post]` 增加 `'port-ingots.ps1 -All'`、`'port-ingots.ps1 -Kind hot -All'`、`'port-mixed-ingots.ps1'`（L335）。`VALIDATION PASSED`。
- `port-double-ingots.ps1` 没有 `-All` 参数（总是全量），带 `-All` 会报 `A parameter cannot be found that matches parameter name 'All'.`


---

## b280  2026-11-11 17:34  (tier 1, seq 14224-14300)

**主题**：三层混锭两次返工：横向 → 斜向 → 上锭 + 两个 L

【用户 m15581 原话】`三层锭的上色有问题，请先使用MI原版modern_industrialization:mixed_ingot_blastproof或modern_industrialization:mixed_ingot_iridium制作三层锭白模，然后你现在的上色是横着上中下三层上色，这是错的，因为锭是斜着的，你应该斜着上中下上色，按照三层去分别上色`
【用户 m15628 再次纠正】`上色还是有问题，你要知道这个三层锭上色完全不是一个规整的条带，而是上面一个锭，中间一个L底下一个L能明白吗`
## 最终定案（`tools/port-mixed-ingots.ps1`）
- **缝的位置**：沿 `u = x + 3y` 量原画亮度剖面，`u≤39` 是上面那个完整锭（自己的受光顶面 + 背光立面，成对），`u 40..46` 是中层露出的 L（洋红那圈），`u≥47` 是底层露出的 L（灰那圈）。计数 146 / 33 / 20 px = 199 ✓。早前把缝放在 28/40，正好把上面锭的立面切给了中层 → 看着像三条斜带。
```powershell
$SlabWeight = 3
$Slabs = @(
    @{ Min = -1000; Max = 39 },
    @{ Min = 40;    Max = 46 },
    @{ Min = 47;    Max = 1000 }
)
function Get-SlabIndex { param([int] $X, [int] $Y) $u = $X + ($SlabWeight * $Y) … }
```
- **白模改全局亮度归一化**（不再逐层拉伸）：逐层拉伸会把中层的暗面也拉满，三层一样亮就看不出叠放。现在整张图一个 `$globalMin/$globalMax`，每层保有自己的受光面与背光面。
- **不再逐层 rescale**（`$scale = 1.0`）。
- 成品：`mixed_ingot_blastproof.png` **366 B `2304E65F190D383C7F21519EA6022510`**、`mixed_ingot_iridium.png` **362 B `F72E46817E887B4D4B62928C9193AEC2`**，各 199 px / 26 色调。各层主色：blastproof `72,70,52`(钨) / `95,42,77`(钛) / `53,53,57`(不锈钢)；iridium `125,102,119`(机壳) / `39,73,69`(铱) / `78,61,73`(机壳)。`VALIDATION PASSED`。
- 分层掩码（0=上锭 / 1=中 L / 2=底 L）：
```
 0  ..........00....      9  ...00000000000111
 3  .00000000000000.     11  ...00000111111122
 5  0000000000000000     13  .111111122222...
 7  0000000000000000     15  ...2222.........
```


---

## b281  2026-11-11 17:34  (tier 1, seq 14302-14320)

**主题**：Blockbench MCP 打通（用户 m15653：`我给blockbench打开了，你试试能不能用mcp编辑像素点`）

- DSH 侧 `json-blockbench` 连接器（stdio，`command: cmd`）报 **Host 尚未注册该 stdio Server 的工具**；`mcp_connector_tools_list` 说连接器不可见；`health_check` 说「尚未保存连接」。
- 真实链路已查明：Blockbench（4 个 Electron 进程，渲染进程 PID 14668 = `E:\Program Files\Blockbench\Blockbench.exe --type=renderer`）监听 **127.0.0.1:3000**；桥接是 `npx -y mcp-remote http://localhost:3000/bb-mcp`（PID 2468 npx / 12072 proxy.js）。
- **可直接走 HTTP**：`POST http://127.0.0.1:3000/bb-mcp`，头 `Accept: application/json, text/event-stream`，`initialize` 返回 `mcp-session-id`（本轮为 `ce132917-30d3-41de-990a-56b9453fa8c8`），`serverInfo` = `Blockbench MCP 1.10.1`。只有 `/health` 和 `/bb-mcp` 存在，`/`、`/mcp`、`/sse` 全 404。
- 调用封装（PowerShell，已实测拿到工具列表）：
```powershell
$script:McpUri = 'http://127.0.0.1:3000/bb-mcp'
$script:McpSid = '<session-id>'
function Invoke-BbMcp { param([string]$Method, [hashtable]$Params, [int]$Id = 2)
    $payload = @{ jsonrpc='2.0'; id=$Id; method=$Method; params=$Params } | ConvertTo-Json -Depth 12 -Compress
    $headers = @{ Accept='application/json, text/event-stream'; 'Mcp-Session-Id'=$script:McpSid }
    $r = Invoke-WebRequest -Uri $script:McpUri -Method Post -Body $payload -ContentType 'application/json' -Headers $headers -TimeoutSec 15 -UseBasicParsing
    $text = $r.Content
    if ($text -match '^\s*event:') { $text = (($text -split "`n") | Where-Object { $_ -like 'data:*' } | ForEach-Object { $_.Substring(5) }) -join '' }
    return $text | ConvertFrom-Json }
```
- 可用工具（19 个，节选）：`capture_app_screenshot`、`get_capabilities`、`list_modes`、`set_mode`、`list_views`、`create_offscreen_view` / `delete_offscreen_view` / `resize_offscreen_view`、`list_export_formats`、`create_project`、`trigger_action`、`emulate_clicks`、`risky_eval`（**可执行任意 JS，含画布像素操作**）、`create_brush_preset`、`list_particle_presets`、`geckolib_list_easings`、`get_average_fps`。
- ⇒ 想真正"在 Blockbench 里改像素"就走 `risky_eval`（`Canvas`/`Painter` API），或让用户手动编辑后我读回 `canvas.toDataURL()`。

Open objectives:
1. 用 Blockbench MCP（`risky_eval`）把三层混锭的像素再调一遍，或按用户下一步指示在 Blockbench 内编辑（m15653）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（唯一警告恒为 `modern_industrialization:item/gravichestplate`）。


---

## b282  2026-11-12 14:04  (tier 1, seq 14301-14338)

**主题**：Blockbench MCP 打通（用户 m15653：`我给blockbench打开了，你试试能不能用mcp编辑像素点`）

- DSH 侧 `json-blockbench` 连接器（stdio，`command: cmd`）报 **Host 尚未注册该 stdio Server 的工具**；`mcp_connector_tools_list` 说连接器不可见；`health_check` 说「尚未保存连接」。
- 真实链路：Blockbench 5.2.2（渲染进程 PID 14668，`E:\Program Files\Blockbench\Blockbench.exe --type=renderer`）监听 **127.0.0.1:3000**；桥接是 `npx -y mcp-remote http://localhost:3000/bb-mcp`（PID 2468 npx / 12072 proxy.js）。
- **可直接走 HTTP**：`POST http://127.0.0.1:3000/bb-mcp`，头 `Accept: application/json, text/event-stream`，`initialize` 返回 `mcp-session-id`（本轮 `ce132917-30d3-41de-990a-56b9453fa8c8`），`serverInfo` = `Blockbench MCP 1.10.1`。只有 `/health` 与 `/bb-mcp` 存在，`/`、`/mcp`、`/sse` 全 404。
- 19 个工具，能改像素的只有 `risky_eval`（跑任意 JS）。可用封装：
```powershell
$script:McpUri = 'http://127.0.0.1:3000/bb-mcp'
$script:McpSid = '<session-id>'
function Invoke-BbMcp { param([string]$Method, [hashtable]$Params, [int]$Id = 2)
    $payload = @{ jsonrpc='2.0'; id=$Id; method=$Method; params=$Params } | ConvertTo-Json -Depth 12 -Compress
    $headers = @{ Accept='application/json, text/event-stream'; 'Mcp-Session-Id'=$script:McpSid }
    $r = Invoke-WebRequest -Uri $script:McpUri -Method Post -Body $payload -ContentType 'application/json' -Headers $headers -TimeoutSec 15 -UseBasicParsing
    $text = $r.Content
    if ($text -match '^\s*event:') { $text = (($text -split "`n") | Where-Object { $_ -like 'data:*' } | ForEach-Object { $_.Substring(5) }) -join '' }
    return $text | ConvertFrom-Json }
```


---

## b283  2026-11-12 14:04  (tier 1, seq 14345-14487)

**主题**：Blockbench 桥落地 + 锭/热锭/混锭 + 板批量移植（本块结束时已交付）

## A. Blockbench 像素往返（用户 m15653）
- 两个坑：① 服务端**禁止代码里出现 `//` 与 `console.`**，base64 载荷含 `/` 会被随机拒绝 → 改用 **hex** 传输；② 脚本新建的 `Texture` 在下一次调用会被占位图覆盖 → 必须 `tex.source = tex.canvas.toDataURL('image/png'); if (tex.img) { tex.img.src = url; }` 把内容钉住。
- 落成 `tools/blockbench-bridge.ps1`（`-Action status|send|pull`、`-Path`、`-Name`）：`Get-PngRgbaHex`（GDI+ → RGBA → hex）、`Send-PngToBlockbench`（putImageData + 钉 source）、`Receive-BbTexture`（`canvas.toDataURL()` → 先写 `%TEMP%` 再 Move）。
- 实测往返 **diff pixels: 0 / 256**（PNG 字节从 366 B 变 540 B，像素完全一致）。两张混锭已推进 Blockbench 的 `ingot_probe` 工程：`mixed_ingot_blastproof` / `mixed_ingot_iridium`。

## B. 三层混锭定稿（用户 m15581 / m15628 两次纠正）
- 不是横条也不是规整斜带：**上面一个完整锭 + 中间一个 L + 底下一个 L**。沿 `u = x + 3y` 分缝：`u≤39` 上锭（146 px）、`40..46` 中 L（33 px）、`≥47` 底 L（20 px），合计 199 ✓。
- 白模用**全局**亮度归一化（逐层拉伸会把中层暗面拉满，三层一样亮就看不出叠放），且不再逐层 rescale。
- 成品 `mixed_ingot_blastproof.png` 366 B `2304E65F190D383C7F21519EA6022510`、`mixed_ingot_iridium.png` 362 B `F72E46817E887B4D4B62928C9193AEC2`，各 199 px / 26 色调。

## C. 板（`*_plate`）批量移植（用户 m15781，已完成 31 块）
- 格雷板同样是三层：`plate`（tint0 主色）/ `plate_secondary`（tint1 副色）/ `plate_overlay`（tint2 越界 = 不染色）；MI 单层 `item/generated` ⇒ 只换贴图。
- 新建 `tools/port-plates.ps1`（`-Name`/`-List`/`-WhatIf`；dot-source `material-alias.ps1`；自带 `Get-MaterialTable` 扫 653 个材料）：`gt`（128×128 先逐块证明干净 8× 再采样）、`tint`（按图标集三张遮罩逐层 tint）、`ramp`（白模 → 从已移植贴图取 8 阶色阶）。
- 结果 `PLATE PORT DONE: 31 plate(s) rebuilt`：27 件 `gt` 直连、2 件 `tint`（`cadmium` shiny `#636377`、`carbon` dull `#333030`——格雷有材料但没生成板）、2 件 `ramp`（`blastproof_alloy` ← `textures/block/blastproof_casing.png`；`nuclear_alloy` ← `textures/block/pipe_casing/nuclear_alloy_all.png`）。
- 别名生效：`aluminum→aluminium`、`superconductor→niobium_titanium`。形状是格雷那只宽扁平板（与 MI 的窄菱形不同）；每件 85–87 个不透明像素（初版阈值 100 误判全失败，已改 60）。
- 已挂进 `tools/build-gt-pack.ps1` 的 `[post]`（L336，`'port-mixed-ingots.ps1'` 之后）。`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。

## D. 用户对三块特殊板的回复（m15829，当前任务）
1. `mixed_plate_nuclear` —— `我已手绘，这个不用管了`（脚本表里本就没有它，需确认 `-Clean` 不会用 CTMI 覆盖用户手绘件）。
2. `silicon_n_doped_plate` 与 `silicon_p_doped_plate` —— `在原版MI中只有左上角不一样，一个是N一个是P，在移植好的modern_industrialization:silicon_plate基础上分别添加左上角的标注即可`。
3. `mixed_plate_nuclear` 之外的 `cadmium`/`carbon`/`blastproof_alloy`/`nuclear_alloy` 口径用户未反对。

## E. 已取到的掺杂硅原始数据（下一步就用它）
MI jar（`D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar`）里三张已解到 `%TEMP%\mi-silicon\`：
```
silicon_n_doped_plate.png  480 B
silicon_p_doped_plate.png  479 B
silicon_plate.png          568 B（MI 原版，可作参照）
```
两张掺杂版**只差 15 个像素**，全部落在 x1..4 / y1..5：
```
N（蓝 0,0,255）        P（红 255,0,0）
y1  .B..B...            y1  .RRR....
y2  .BB.B...            y2  .R..R...
y3  .B.BB...            y3  .RRR....
y4  .B..B...            y4  .R......
y5  .B..B...            y5  .R......
```
即 N 是 4×5 的「N」字形、P 是同尺寸的「P」字形，其余像素都是 MI 原画的板身。
**障碍**：已移植的 `silicon_plate.png`（格雷版，237 B）板体只占 y4..12，左上角 y0..3 是空的 —— 直接盖在 (1..4, 1..5) 会让标注**飘在空白处**。需要把字形挪到格雷板身自己的左上角（例如沿 45° 贴合斜边的 (1..4, 5..9) 之类），保持 1 px 内缩。

Open objectives:
1. 给 `silicon_n_doped_plate` / `silicon_p_doped_plate` 在已移植的 `silicon_plate` 上添加左上角 N/P 标注（m15829）。
2. 确认 `mixed_plate_nuclear` 不会被 `build-gt-pack.ps1 -Clean` 用 CTMI 覆盖用户手绘件（必要时加进 `$script:DroppedFromCtmi`）。
3. `plasma_turbine` 特化面等用户验收。
4. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（唯一警告恒为 `modern_industrialization:item/gravichestplate`）。


---

## b284  2026-11-12 15:00  (tier 1, seq 14488-14509)

**主题**：板批量移植收尾 + 三块特殊板的问答

- 31 块普通板已落地（27 `gt` 直连 / 2 `tint` / 2 `ramp`），`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`；`tools/build-gt-pack.ps1` 的 `[post]` 加了 `'port-plates.ps1'`。
- 用户 m15829 回复：`mixed_plate_nuclear`「我已手绘，这个不用管了」；`silicon_n_doped_plate` / `silicon_p_doped_plate` 要求「在移植好的 modern_industrialization:silicon_plate 基础上分别添加左上角的标注」。
- 查到 `mixed_plate_nuclear` 包内 455 B `95E8F834314A235708F955DC3D4D4C94`，而 CTMI/.refer 那份是 26821 B `D30243A404462D4A77BE469B2162E753` ⇒ `-Clean` 会覆盖手绘件。


---

## b285  2026-11-12 15:00  (tier 1, seq 14513-14637)

**主题**：掺杂硅标注 + 大型板批量移植（均已交付）

## A. `mixed_plate_nuclear` 加保护（`tools/build-gt-pack.ps1`）
原有 `$script:DroppedFromCtmi` 语义是「不拷 CTMI + 删掉包内旧文件」，对手绘件不能用。新增一份**只跳过、不删除**的名单：
```powershell
# Textures the pack supplies itself and CTMI must never touch. Unlike DroppedFromCtmi these are not
# deleted from the pack either -- the file already sitting there is the deliverable. The nuclear mixed
# plate is hand painted, so copying CTMI's 26821 B repaint over it (or removing it) would throw the
# work away.
$script:KeptFromCtmi = @(
    'modern_industrialization/textures/item/mixed_plate_nuclear.png'
)
```
纹理复制循环里加 `if ($script:KeptFromCtmi -contains ($t + '/' + ($rel -replace '\\', '/'))) { continue }`。

## B. `silicon_n_doped_plate` / `silicon_p_doped_plate`
新建 `tools/port-doped-silicon.ps1`（`-WhatIf`）：
- 字形从 MI jar 原版逐像素抠出（N 判据 `B≥180 且 R,G≤80`、P 判据 `R≥180 且 B,G≤80`），颜色原样保留（纯蓝 `0,0,255` / 纯红 `255,0,0`）；实测 **N 12 px、P 10 px**，包围盒都是 4×5。
- 位置：用户第一版要求「左上角」，我先做了「找板体实心 4×5 窗口」落在 `(2,6)`，用户 m15897 纠正 `不，N和P标注应当忽略板体，覆盖在整个16*16（或去边15*15）的左上角部分` ⇒ 改成**画布锚定 MI 原坐标 `(1,1)..(4,5)`**，删掉 `Find-Window` 函数，`Get-Glyph` 额外返回 `OriginX/OriginY`，并加两条守卫（N/P 原点必须一致、包围盒不得越出 16×16）。
- 产物：`silicon_n_doped_plate` **261 B `8CB4B27B6F3704658D42C6047D341DB4`**、`silicon_p_doped_plate` **259 B** `588C7EDF6FFFE37C3F550637665AC3F0`；自检 `12 px stamped, 0 drift outside`。
- `[post]` 里紧跟 `'port-plates.ps1'`（依赖它产出的 `silicon_plate.png` 当画布）。

## C. 大型板 `*_large_plate` ← 格雷致密板（用户 m15927：`取gtceu:dense_*_plate也就是格雷致密板的纹理白模并对照上色即可`）
- 实测 MI 2.5.6 只有 **11** 个 `*_large_plate`（用户说 13；`.refer` 主资源目录里那 17 张贴图里有 6 张是上游死图，jar 只带 11 个模型 + 11 张贴图）。
- 格雷致密板机制：`TagPrefix.plateDense` = `idPattern("dense_%s_plate")`、`defaultTagPath("dense_plates/%s")`、`generationCondition(mat -> mat.hasFlag(GENERATE_DENSE))`；模型 `assets/gtceu/models/item/material_sets/<set>/plate_dense.json` 三层：`plate_dense`（tint0 主色）/ `plate_dense_secondary`（tint1 副色）/ `plate_dense_overlay`（tint2 越界 = -1 = 白）。转储里只有 7 张渲染（darmstadtium / magnetic_steel / naquadah_alloy / obsidian / rhodium_plated_palladium / **steel** / tungsten_steel）。
- 新建 `tools/port-large-plates.ps1`（`-List` / `-Name` / `-WhatIf`；dot-source `material-alias.ps1`；复用 port-plates 的 `Assert-Clean8x` / `Get-SampledRender` / `Get-TintedDense` / `Get-WhiteDense` / `Get-RampFromTexture` / `Get-RampedDense` 形状，遮罩换成 `plate_dense*.png`）：三模式 `gt`（转储渲染）/ `tint`（图标集 dense 遮罩 + 材料双色）/ `ramp`（MI 独有合金，用已移植机壳色阶）。
- `-List` 结果：`gt 1 / tint 8 / ramp 2 / skip 0`
```
aluminum_large_plate        tint  aluminium        dull
blastproof_alloy_large_plate ramp -                dull   ← textures/block/blastproof_casing.png
carbon_large_plate          tint  carbon           dull
diamond_large_plate         tint  diamond          diamond
invar_large_plate           tint  invar            metallic
iron_large_plate            tint  iron             metallic
nuclear_alloy_large_plate   ramp  -                dull   ← textures/block/pipe_casing/nuclear_alloy_all.png
stainless_steel_large_plate tint  stainless_steel  shiny
steel_large_plate           gt    steel            metallic
titanium_large_plate        tint  titanium         metallic
tungsten_large_plate        tint  tungsten         metallic
```
- 产物 11 件、每件 **97 个不透明像素、247–260 B**；`LARGE PLATE PORT DONE: 11 plate(s) rebuilt from GregTech's dense plate`；主色抽样 steel `31,34,42`、iron `82,82,82`、titanium `114,52,93`、tungsten `22,21,8`、diamond `143,182,182`、stainless `93,93,101`、carbon `19,16,16`、aluminum `46,82,82`、invar `57,64,61`、blastproof `74,58,70`、nuclear `60,60,43`。
- 形状确认为格雷那块「带斜切边的厚板」（与 MI 原版的平行四边形明显不同）。
- 原件备份 `%TEMP%\large-plates-before\modern_industrialization\textures\item\`；`VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`。**尚未挂进 `[post]`**（已问用户是否现在挂）。

## D. 本轮踩的 PS 5.1 坑
- `param([string] $PackRoot = (Join-Path $PSScriptRoot '...'))` 里 `$PSScriptRoot` 在参数绑定阶段是空的 → 默认值改成 `''`，在函数体外用 `if ([string]::IsNullOrEmpty($PackRoot)) { $PackRoot = Join-Path $PSScriptRoot '...' }` 补。
- `Measure-Object -Property X` 对 **hashtable 数组** 无效（`The property "X" cannot be found in the input for any objects`）→ 在扫描循环里直接维护 min/max。
- 又一次 `$size` 撞 `$Size`（大小写不敏感）→ `GetPixel` 报 `Parameter must be positive and < Width`；改名 `$byteSize`，与 `port-drill-heads.ps1` 同一教训。


---

## b286  2026-11-12 15:00  (tier 1, seq 14639-14645)

**主题**：粒（`*_nugget`）任务：勘察结论（当前任务）

【用户 m15966】`接下来要处理粒modern_industrialization:*_nugget，我看格雷有好几种粒的白模，你自己决定`
- MI jar 里 **32** 个 `*_nugget` 贴图（aluminum / annealed_copper / antimony / battery_alloy / beryllium / bronze / chromium / copper / cupronickel / electrum / he_mox / he_uranium / invar / iridium / kanthal / le_mox / le_uranium / lead / nickel / platinum / plutonium / silicon / silver / stainless_steel / steel / superconductor / tin / titanium / tungsten / uranium_235 / uranium_238 / uranium），各 177–207 B。
- 格雷转储里有 **133** 张 `<material>_nugget.png`（128×128，如 `aluminium_nugget.png` 933 B）。
- 格雷粒的图标集差异（这就是用户说的「好几种白模」）：
```
metallic / dull    layer0 nugget（主色）   layer1 nugget_secondary（副色）
shiny              同上 + layer2 nugget_overlay（不染色）
bright             parent shiny，layer2 换成 bright/nugget_overlay
magnetic           parent metallic，layer2 = magnetic/magnetic_overlay
radioactive        parent metallic，layer1 换成 radioactive/nugget_secondary（16xN 动画）
```
- `TagPrefix.nugget`：`defaultTagPath("nuggets/%s")`、`unformattedTagPath("nuggets")`、`materialIconType(MaterialIconType.nugget)`。
- 32 件里 **27 件**在转储里有同名渲染（别名生效：`aluminum→aluminium`、`superconductor→niobium_titanium`、`plutonium→plutonium_239`）；**5 件没有**：`he_mox`、`he_uranium`、`le_mox`、`le_uranium`、`uranium`。
- 已写好 `tools/port-nuggets.ps1`（`-List` / `-Name` / `-WhatIf`）：`gt` 模式（干净 8× 校验 + 采样）、`mix` 模式（metallic 白模 + 从**已移植**的粒读色阶按 MI 配比混合：uranium 99:1、he_uranium 2:1、le_uranium 8:1、he_mox 2 U238 : 1 Pu、le_mox 8:1）；`Get-WhiteNugget` 两层不染色合成、`Mix-Ramp` 按权重逐通道混合。**尚未运行**。

Open objectives:
1. 跑 `tools\port-nuggets.ps1 -List` → `-WhatIf` → 实跑 → `tools\validate-gt-pack.ps1`，把 `'port-nuggets.ps1'` 挂进 `[post]`，向用户汇报 32 件（27 gt + 5 mix）（m15966）。
2. 确认是否把 `'port-large-plates.ps1'` 挂进 `[post]`（用户尚未回复）。
3. `plasma_turbine` 特化面等用户验收。
4. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（唯一警告恒为 `modern_industrialization:item/gravichestplate`）。


---

## b287  2026-11-13 05:22  (tier 1, seq 14638-14785)

**主题**：粒 / 环 / 杆 / 转子 / 电感：五批物品移植全部落地

## A. 粒（`*_nugget`）32 件（用户 m15966：`接下来要处理粒modern_industrialization:*_nugget，我看格雷有好几种粒的白模，你自己决定`）
- 格雷粒按图标集分四种形状：`dull` 46 px（layer0 nugget + layer1 nugget_secondary）、`metallic` 41 px（同两层）、`shiny` 37 px（+ layer2 nugget_overlay，`getLayerARGB(2)` 越界 = 不染色）、`bright` 37 px（parent shiny）、`radioactive` 41 px（parent metallic，layer1 换 `radioactive/nugget_secondary`，16×N 动画）。
- 新建 `tools/port-nuggets.ps1`（`-List` / `-Name` / `-WhatIf`）：`gt` = 转储 `<material>_nugget.png` 128×128 干净 8× 校验后采样；`mix` = metallic 白模 + 从**已移植的粒**按 MI 配比混色（uranium 99:1、he_uranium 2:1、le_uranium 8:1、he_mox 2 U238 : 1 Pu、le_mox 8:1）。
- 执行顺序在脚本里强制 `gt` 先于 `mix`（否则混色读到未换的 MI 原画）：`$plan = @(@($plan | Where-Object { $_.Mode -eq 'gt' }) + @($plan | Where-Object { $_.Mode -ne 'gt' }))`。
- 结果 27 gt + 5 mix；gt drift 0 px；mix 的 alpha 掩码与 MI 原画 0 mismatch；每件 8 色调、37/41/46 px；连跑两次 0 变化。抽样：`steel_nugget` 209 B、`uranium_nugget` 208 B（`10,42,10` 族）、`he_uranium_nugget` 209 B（`38,157,38`）、`he_mox_nugget` 208 B（`74,94,29`）。

## B. 环（`*_ring`）10 件（用户 m16031 之前：`下一个要处理的是环modern_industrialization:*_ring，白模取gtceu:*_ring，应该是10个`）
- 格雷环三层且**交叉继承**（照模型抄成 `$LayerPlan`，不按父链猜）：`dull` = dull/dull/dull；`shiny` = shiny/shiny/**dull**（layer2 借 dull）；`metallic` = **dull/dull/shiny**（parent dull，layer2 覆成 shiny）；`bright` = shiny/shiny/**bright**。
- 新建 `tools/port-rings.ps1`：9 件 `gt`（都有渲染）+ 1 件 `tint`（**`invar` 是唯一没有渲染的**，metallic 目录本来就没有 `ring.png`），invar 双色 `#E2E8E1` / `#495D57`。
- 结果：10 件全 46 opaque / 7–9 色调；gt drift 0；连跑两次 0 变化。`invar_ring` 216 B。

## C. 杆（`*_rod`）18 件（用户 m16090：`下一个要处理的是杆modern_industrialization:*_rod，共18个，杆分为一般的杆以及磁化杆（modern_industrialization:stainless_steel_rod_magnetic与modern_industrialization:steel_rod_magnetic），磁化杆实际上是普通杆纹理添加一个标记（格雷的在左上角，是一个小磁铁标志），参见gtceu:magnetic_iron_rod，取白模gtceu:*_rod，可以进行了`）
- 格雷杆三层：`dull`/`metallic` 各两层（rod + rod_secondary），`shiny` 三层（+ rod_overlay），`bright` parent shiny + bright/rod_overlay，`magnetic` parent metallic + `magnetic/magnetic_overlay`。
- 磁铁标 `magnetic/magnetic_overlay.png`：16×16、**20 个不透明像素**、5 色（`216,3,3` 红 / `168,0,0` 暗红 + 灰阶）；`getLayerARGB(2) = -1` 故**永不着色**。
- 新建 `tools/port-rods.ps1`，五种模式：`gt` 10 件、`gtMag` 1 件（`magnetic_steel_rod.png` 格雷自带磁化渲染）、`stampMag` 1 件（不锈钢没有磁化渲染 → 拿**已移植的 `stainless_steel_rod.png`** 再叠标）、`tint` 1 件（`cadmium_rod`，shiny 遮罩 + `#636377` / `#431A34`）、`blend` 5 件（uranium 99:1 / he_uranium 2:1 / le_uranium 8:1 / he_mox 2:1 / le_mox 8:1，颜色从**材料定义**直接混，不依赖别的物品）。
- **踩坑**：第一版给不锈钢走 `tintMag`（shiny 遮罩 + 颜色 + 叠标），与旁边的 `stainless_steel_rod`（采样自格雷渲染）整根对不上（**56 px 全杆漂移**）→ 改成 `stampMag` 后差异收敛到正好 20 px。
- 验收：gt/gtMag 11 件 drift 0；磁化对差异 steel 20 px、stainless 20 px，bbox 都是 x0..4 / y0..4；像素数 metallic/dull 42、shiny 44、磁化版 62/64（= 42/44 + 20）；连跑两次 0 变化。

## D. 转子（`*_rotor`）6 件（用户 m16091：`下一个要处理的是转子modern_industrialization:*_rotor，取白模gtceu:*_rotor（但不要取gtceu:turbine_rotor），一共6个可以开始了`）
- 格雷小 `rotor` 三层，但**只有 dull / shiny 有完整模型**：dull 三层、shiny 三层、`bright` parent shiny + bright/rotor_overlay、`metallic` **没有 rotor.json** → 落回 dull 的三张。`bright/rotor.png` 与 `bright/rotor_secondary.png` 虽存在但模型不引用（父 shiny 提供 layer0/1）。
- 新建 `tools/port-rotors.ps1`：5 件 `gt`（bronze/copper/stainless_steel/tin/titanium 都有渲染）+ 1 件 `tint`（**`aluminium` 没有 `aluminium_rotor.png`**，dull 三层 + `#7DB9D8` / `#56AC9C`）。
- 结果：6 件全 106 opaque / 8 色调；gt drift 0；连跑 0 变化。

## E. 电感（`inductor`）直连（用户 m16112：`modern_industrialization:inductor纹理应变为gtceu:inductor`）
- 两侧模型结构一致（`minecraft:item/generated` + 单 layer0，无 tint、无 overlay）⇒ **纯字节复制**。
- **取模组源而不是转储**：`GregTech-Modern-1.21/.../textures/item/inductor.png` 16×16 **2451 B** `AB578ADD9F6E348B9A55DBC1AB80710D`；转储根 `assets/gtceu/inductor.png` 是 128×128 1113 B 的**另一套手绘**（抽样 112/256 不同，不是 8× 放大）。
- 挂进 `tools/build-plain-faces.ps1` 的 `$Table` 新条目 `'inductor'`（`Ns='modern_industrialization'`、`OutDir='textures/item'`、`Md5`/`Size` 钉死）；旧件（早期 `tools/recolor-inductor.ps1` 产出的 255 B 材料配色版）备份在 `%TEMP%\plain-faces-before\modern_industrialization\textures\item\inductor.png`。`recolor-inductor.ps1` 本来就没挂进 `[post]`，不会覆盖。
- 验收：diff 0 / 256 px，112 opaque，13 色调。

## F. `tools/build-gt-pack.ps1` 的 `[post]` 末尾现状
```powershell
'port-doped-silicon.ps1',
'port-large-plates.ps1',
'port-nuggets.ps1',
'port-rings.ps1',
'port-rods.ps1',
'port-rotors.ps1'
```
每批都单独跑过 `tools/validate-gt-pack.ps1`，恒为 `VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247`（唯一警告 `modern_industrialization:item/gravichestplate`）。

Open objectives:
1. **线（当前任务，用户 m16113）**：`接下来要处理线，线分为两种，分别映射为：线modern_industrialization:*_wire - gtceu:*_voltage_coil和细线modern_industrialization:*_fine_wire - gtceu:fine_*_wire，依旧是分别取格雷白模并对照材料移植或上色，需要注意的是对于线来说，因为格雷是按照电压分的，所以如果你想做的精细一点你可以去获取格雷电压对应的制作材料，并尝试映射到MI的材料进行移植，因为根据我的观察，线的格雷白模，中间的线体和棒轴是分开上色的，可以从源码角度看看怎么上的色，然后进行移植` —— 未开始。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`。


---

## b288  2026-11-13 09:35  (tier 1, seq 14786-14789)

**主题**：线任务下达

【用户 m16113 原话】`接下来要处理线，线分为两种，分别映射为：线modern_industrialization:*_wire - gtceu:*_voltage_coil和细线modern_industrialization:*_fine_wire - gtceu:fine_*_wire，依旧是分别取格雷白模并对照材料移植或上色，需要注意的是对于线来说，因为格雷是按照电压分的，所以如果你想做的精细一点你可以去获取格雷电压对应的制作材料，并尝试映射到MI的材料进行移植，因为根据我的观察，线的格雷白模，中间的线体和棒轴是分开上色的，可以从源码角度看看怎么上色的，然后进行移植`
（同轮附带 `.dsh/AGENTS.md` 的完整更新，规则未变。）


---

## b289  2026-11-13 09:35  (tier 1, seq 14793-14876)

**主题**：线（`*_wire` / `*_fine_wire`）移植完成

## A. 机制取证
- 格雷**没有 wire 物品**：对应物是电压线圈 `*_voltage_coil`，按电压分 9 档（`ulv/lv/mv/hv/ev/iv/luv/zpm/uv`），每档一张手绘 16×16（`GTItems.java:2255-2300`；模型 `src/generated/resources/assets/gtceu/models/item/<tier>_voltage_coil.json` 106 B = 纯 `item/generated` + `layer0`，**全程无 tintindex** ⇒ 没有运行时染色，两个色族是画进去的）。
- 两个色族的配比来自 `AssemblerRecipeLoader.java:168-230`（棒轴磁体 + 16×细线）：
```
ulv IronMagnetic+Lead   lv IronMagnetic+Steel      mv SteelMagnetic+Aluminium  hv SteelMagnetic+BlackSteel
ev  NeodymiumMagnetic+Platinum  iv NeodymiumMagnetic+Iridium  luv SamariumMagnetic+Osmiridium
zpm SamariumMagnetic+Europium   uv SamariumMagnetic+Tritanium
```
- 磁体材料的真实 id 与颜色（`FirstDegreeMaterials.java:1102` 起）：`magnetic_iron` `0xeeeeee`/`0x979797`、`magnetic_neodymium` `0x9a8b94`/`0x2c2c2c`、`magnetic_samarium` `0xc5c5b3`/`0x183e3f`（`magnetic_steel` 由脚本按同表兜底取 `steel`）。
- MI 侧的导线表直接解析 `MIMaterials.java`（`new MaterialBuilder("Name","id")` 块里取 `MEAN_RGB` 与 `CABLE.of(CableTier.X)`）：
```
aluminum 3fcaff HV | annealed_copper ff924f EV | copper e77c56 LV | cupronickel E39681 MV | electrum FFFF64 MV
kanthal cfcb00 HV | platinum ffe5ba EV | silver DCDCFF LV | superconductor 86e3ec SUPERCONDUCTOR | tin c0bcd0 LV
```
- 档位映射 `LV→lv / MV→mv / HV→hv / EV→ev / SUPERCONDUCTOR→uv`（MI 没有更高档，借 uv）。
- 线圈的 alpha 掩码：`ulv..luv` 八档**逐字节相同**（88 px），`zpm/uv` 92 px；`lv` 是唯一把棒轴画成精确 R=G=B 灰的档 ⇒ 用它的 26 px 作**棒轴几何掩码**，其余档复用，多出的 4 px 落在掩码外按绕组处理。
## B. 新脚本 `tools/port-wires.ps1`
`-Kind wire|fine`、`-Name`、`-List`、`-WhatIf`（`[switch] $WhatIf`，**不要** `SupportsShouldProcess`，否则 `$WhatIf` 未定义会报 `The variable '$WhatIf' cannot be retrieved because it has not been set`）；dot-source `tools/material-alias.ps1`。
- `Get-MiWireTable`（解析 MIMaterials）、`Get-GtMaterialTable`（解析格雷磁体色）、`Get-RodMask`（从 `lv_voltage_coil.png` 取 chroma==0 的 26 px）、`Convert-CoilToWire`（按掩码分族 → 各自按亮度映射 ramp：绕组 `MI色×0.35..×1.30`，棒轴 `磁体色×0.45..×1.15`）、`Assert-Clean8x` + `Get-Sampled`（细线用）。
## C. 结果（13 件）
```
copper_wire          261 B  85DE1B8F299D4DCCEA4C67400A594474    rod 5 tone / coil 6 tone
silver_wire          255 B  A6271A80405311F3741E3EAF3A6ABC3A
tin_wire             263 B  3A644033A048AA5C676B1DEA95B3DB83
cupronickel_wire     264 B  E29EF533A0ABF711A1463B67926B3ED7
electrum_wire        262 B  5425AB475220631CA399A9616752B201
aluminum_wire        264 B  D64E0998C7E5C7F2093A61D917164AA5
kanthal_wire         254 B  63077F683E540C99015746B1A32571CE
annealed_copper_wire 263 B  170A373F60CD44455DD77F57A2FE92E6
platinum_wire        264 B  921C4EB5B3AB5D7E37BF6861531CC00F
superconductor_wire  266 B  1884F4906B6C5AA23777723BADF3AA57
copper_fine_wire     344 B  D1B791917D3203EA7792368AA30765AC   （细线只有这 3 件）
electrum_fine_wire   336 B  5C07206EDBE3628FC5ABF4566CA84EA6
platinum_fine_wire   344 B  C3E865CC9F80E553FB3338DEF57F8A21
```
细线走 `material_sets/<icon>/wire_fine(. _secondary/._overlay)` 三层，但转储有现成渲染且**干净 8×**（256 个 8×8 块零差异）⇒ 直接采样，与源 0 漂移。
`copper_wire` 抽样色阶：绕组 `116,67,46 → 255,161,112`（铜），棒轴 `107,107,107 / 144,144,144 / 218,218,218`（磁铁灰）。
## D. 验证
```
alpha 掩码 vs 格雷线圈：copper/lv、aluminum/hv、superconductor/uv 全部 0 处不符
WhatIf 复算 MD5 与落盘 MD5：13 / 13 完全一致（幂等）
VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247（唯一警告 gravichestplate）
```
`tools/build-gt-pack.ps1` 的 `[post]` 末尾（L365 起）加了两条：`'port-wires.ps1'`、`'port-wires.ps1 -Kind fine'`。
另外 17 个 `*_me_wire`（MI 的 ME 网络彩色线缆）未动。

Open objectives:
1. **`modern_industrialization:cupronickel_wire_magnetic`（用户 m16220，当前任务）**：`它应该是modern_industrialization:cupronickel_wire加一个磁化的标记，参见modern_industrialization:stainless_steel_rod_magnetic` —— 需要把磁铁标 `magnetic/magnetic_overlay.png`（16×16，20 个不透明像素，落在 x0..4 / y0..4）叠到已移植的 `cupronickel_wire.png` 上；参考实现是 `tools/port-rods.ps1` 的 `stampMag` 模式（`$MagneticOverlay = @('magnetic', 'magnetic_overlay.png')`、`L231-232` 读掩码逐像素叠）。MI jar 里该物品存在：`assets/modern_industrialization/models/item/cupronickel_wire_magnetic.json` 135 B（纯 `item/generated` + 单 layer0）、`textures/item/cupronickel_wire_magnetic.png` 671 B（原画）。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（唯一警告恒为 `modern_industrialization:item/gravichestplate`）。


---

## b290  2026-11-13 11:49  (tier 1, seq 14877-14900)

**主题**：磁化线 `cupronickel_wire_magnetic`

- 磁铁标记 = `material_sets/magnetic/magnetic_overlay.png`（GregTech-Modern 树，`4164 B`，MD5 `318D29391C1675E717FC45A8983C31A6`，16×16，**20 个不透明像素**全在 x0..4 / y0..4：灰尖 `180,180,180` / `224,224,224`，红体 `216,3,3` / `168,0,0` / `135,0,0`）。模型给它 tint 索引 2，`Material.getLayerARGB(2)` 越界返回 `-1`（白）⇒ 永不着色。
- `tools/port-wires.ps1` 新增 `$GtItemMasks`、`$MagneticOverlay`、`$MagneticWires = [ordered]@{ 'cupronickel_wire_magnetic' = 'cupronickel_wire' }`，计划里 `coil` 先于 `stamp`；`stamp` 模式从包内读刚写出的普通线再逐像素盖章。
- 产物 `cupronickel_wire_magnetic.png` **314 B / `44CFF7BF89A245CFE9D227AADA3776CD`**；与基线差 **正好 20 px**，全在标记位置、颜色全等、无遗漏；`VALIDATION PASSED`。`[post]` 无需新增（`'port-wires.ps1'` 已覆盖全计划）。


---

## b291  2026-11-13 11:49  (tier 1, seq 14904-15036)

**主题**：粉的多层遮罩（用户报 `cadmium_dust` 缺高光噪点）

【用户 m16265】`我注意到一点，modern_industrialization:cadmium_dust与gtceu:cadmium_dust有明显差异就是格雷的粉有亮色高光噪点，去查一下这是不是额外的遮罩`
## 结论：是第三层，按图标集不同
```
dull / metallic / fine / quartz / rough   dust.json 两层（dust + dust_secondary）
shiny  ←  cadmium 用的就是这个            dust.json 230 B 三层，layer2 = shiny/dust_overlay.png（5119 B）
sand                                     三层，layer2 = sand/dust_overlay.png（143 B）
bright                                   没有自己的 dust.json，继承 shiny ⇒ 实机用 shiny 那张 5119 B
magnetic                                 parent metallic + layer2 = magnetic/magnetic_overlay
radioactive                              parent metallic + 自己的 secondary
crushed_purified                         两层（无 overlay）
```
`cadmium` 定义：`.color(0x636377).secondaryColor(0x431a34).iconSet(SHINY)`。layer2 的 tint 索引 2 越界 = 白 ⇒ 原样叠加。
## 改动（`tools/port-dusts.ps1`）
- 新增 `$GtModelDir = '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/models/item/material_sets'`。
- 新增 `Get-OverlayMask -IconSet -ModelName`：**沿父链读模型 JSON 取 `layer2` 路径**，不按目录探文件 —— 因为 `bright` 自己有 154 B 的 `dust_overlay.png` 残档但模型继承 shiny，探文件会取错。
- `KindSpec` 增 `ModelName`（`dust` / `dust_tiny` / `crushed_purified`）；`Get-MaskPaths` 返回 `Overlay`；`New-DustTexture` 增第 5 参 `-MaskOverlay`（最后 source-over，RGB 与 alpha 都用遮罩自己的）；`Fit-Palette` 也带上 overlay 参与亮度拟合；计划/写盘/复核三处都传 `$spec.Overlay`。
- **顺带修掉校验 bug**：原先写死 `MinOpaque 30`，而 lignite / rough 的小堆粉遮罩只有 **22 px** ⇒ `brick_tiny_dust` / `coal_tiny_dust` / `redstone_tiny_dust` 一直报 `only 22 opaque pixel(s), the mask did not land`。改成与遮罩自身比：
```powershell
    $maskOpaque = 0
    $maskBmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $spec.Base).Path)
    try {
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                if ($maskBmp.GetPixel($x, $y).A -gt 0) { $maskOpaque++ }
            }
        }
    } finally { $maskBmp.Dispose() }
    if ($opaque -ne $maskOpaque) { $errors += "== $dust : $opaque opaque pixel(s) but the mask covers $maskOpaque" }
```
## 结果
```
普通粉 14 件变化（其余 33 件完全不变）
小堆粉 14 件变化
碎粉   0 件（crushed_purified 无 overlay）
变化的 14 个 = shiny/bright/sand 那批：cadmium gold silver platinum electrum copper
                annealed_copper chromium antimony diamond emerald ruby monazite stainless_steel
cadmium_dust : maxLum 136.7 -> 197.8，亮度>=170 的像素 0 -> 3，色调 7 -> 8
               256 B  C1E3648254BB2CA40358D162CE11F99F
gold_dust    : maxLum 250.3 -> 245.5，亮像素 50 -> 35（overlay 也含暗坑，格雷实机同此）
overlay 在 cadmium 上：8 个不透明像素，全落在粉轮廓内
DUST PORT DONE: 47 dust(s) / 47 tiny dust(s) / 12 crushed dust(s)
VALIDATION PASSED — Files 1622 / PNGs 1223 / JSONs 247
```
PS 坑（本轮）：用 `-split "`r?`n"` 把 here-string 塞进 `List<string>` 会**整体当成一行**写回，`#` 注释把后续代码全吞掉（语法检查仍通过）→ 必须用 `[string[]]` 数组 + `InsertRange`；`$lines.InsertRange($idx, $block)` 传 `Object[]` 会报类型转换错，需 `[string[]]` 强转。


---

## b292  2026-11-13 11:49  (tier 1, seq 15038-15047)

**主题**：电池任务下达 + 取证（当前任务）

【用户 m16359 原话】`下一个要处理的是电池modern_industrialization:*_battery，MI一共有五个电池，你需要分别记录它们每个制作材料中的粉的配色，然后取gtceu:mv_cadmium_battery，这次不是整体做白模了，你只需要将gtceu:mv_cadmium_battery中间颜色最深的深紫色部分换成上面它们每个制作材料的粉的配色即可，其他都不需要做修改`
## MI 五个电池（`assets/modern_industrialization/textures/item/`，模型都是纯 `item/generated` + 单 layer0）
```
cadmium_battery    356 B    plutonium_battery  359 B    redstone_battery   357 B
silicon_battery    350 B    sodium_battery     352 B
```
## 配方实测（`data/modern_industrialization/recipe/assembler_generated/electric_age/battery/*.json`，`c:dusts/<material>` 2 份）
| 电池 | 粉材料 | 线缆 |
|---|---|---|
| cadmium_battery | `c:dusts/cadmium` | annealed_copper_cable |
| redstone_battery | `minecraft:redstone`（配方写的是原版红石物品，不是 `c:dusts/redstone`） | tin_cable |
| plutonium_battery | `c:dusts/plutonium` | superconductor_cable |
| silicon_battery | `c:dusts/silicon` | electrum_cable |
| sodium_battery | `c:dusts/sodium` | aluminum_cable |
## GT 侧
- `assets/gtceu/textures/item/mv_cadmium_battery.png` **600 B / 16×16 / 152 个不透明像素**（另有 `mv_cadmium_battery/{0..8}.png` 各 415–463 B 的充能状态图）。
- 600 B 这张的构成：**深紫主体 72 px**（`15,13,40` … `49,48,119`，R≈G 且 B 明显更高，亮度 16.7–56.4）、灰壳 68 px（`62..239` 的 R=G=B）、暖白触点 **12 px**（x9..10 / y6..11，`176,150,150` … `224,203,203`）。
- 形状 ASCII（P=紫、#=灰、.=透明）：
```
 1 ....##....##....
 2 ...##########...
 3 ..############..
 4 ..P##########P..
 5 ..PP########PP..
 6 ..PPPPPPPooPPP..      o = 暖白触点（12 px）
 7 ..PPPPPPPooPPP..
 8 ..PPPPPPPooPPP..
 9 ..PPPPPPPooPPP..
10 ..PPPPPPPooPPP..
11 ..#PPPPPPooPP#..
12 ..##PPPPPPPP##..
13 ...##########...
14 ....########....
```
- 注意：`models/item/mv_cadmium_battery.json`（1107 B）的 `layer0` 指向 `gtceu:item/mv_cadmium_battery/1`，即游戏里实际显示的是斜置的充能状态图（`{N}.png`，112 px，紫色 `91,73,102`/`110,95,128`/`131,121,160` 共 32 px，另有暗红 `18,1,10`/`41,18,34` 与灰阶），600 B 那张正面电池图在模型链里**没有被引用** —— 但用户明确说的是「`gtceu:mv_cadmium_battery` 中间颜色最深的深紫色部分」，与 600 B 那张完全对应，故以它为底图。
## 粉调色板就绪情况（包内 `textures/item/`）
```
cadmium_dust 256 B    sodium_dust 255 B    silicon_dust 255 B    plutonium_dust 254 B
redstone_dust —— 包内**不存在**（MI 没有 redstone_dust 这个物品，配方用的是原版红石）
```

Open objectives:
1. **写 `tools/port-batteries.ps1` 并落地五件电池**（m16359）：以 GT `mv_cadmium_battery.png` 为底，**只**把 72 px 深紫主体按各材料粉的色阶重上色（保持亮度单调、灰壳与 12 px 暖白触点一字不动），输出 `cadmium/plutonium/redstone/silicon/sodium_battery.png`。redstone 那件需要单独取色（原版红石 `textures/item/redstone.png` 或 MI 的 `redstone_crushed_dust`），并在汇报里说明取色来源。
2. `plasma_turbine` 特化面等用户验收。
3. 其余仍走 athena 的 blockstate 只剩 EI 8 个（6 根 `*_tesla_winding`、`large_configurable_chest`、`polished_silver_machine_casing`、`steel_plated_bricks`），等用户逐个点名，绝不批量（m06163）。
硬约束：AGENT.md 只允许 `./gradlew.bat build`，**绝不 runClient**；`$env:GRADLE_USER_HOME='D:\.env\.gradle'`；收尾恒跑 `tools/validate-gt-pack.ps1`（唯一警告恒为 `modern_industrialization:item/gravichestplate`）。


---
