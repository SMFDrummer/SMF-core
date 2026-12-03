# 工作日志

流水账。规则在 `AGENT.md`，这里只记「什么变了、为什么变、验证数字」。
每完成一个可验收的单元就追加一条，不写过程。

---

## 2026-11-14

- 01:53 `tools/port-batteries.ps1` 改为第 8 帧口径（用户 11-13 22:40 与 22:48 两次重述）：
  底图从 600 B 的正面图 `mv_cadmium_battery.png` 换成八帧动画的 `mv_cadmium_battery/8.png`
  （442 B，MD5 `C713BDF910CBA79C3390438039432E0F`）；只重绘中间 13 px 充能缺口，不做动画。
  上色方式从「拉伸整条粉调色板」改为「亮度模板」：粉最亮色 = 缺口最亮档，另两档按亮度比例缩放。
  原因：拉伸会让缺口最暗档落到 `34,13,27`（镉，亮度 21），比紫色机体（81.7..128.4）还暗，
  缺口看起来是个洞。硬校验：缺口 13 px / 保留 99 px（57 壳 + 32 机体 + 10 暗栗边）/ 单调。
  5 个电池全部重跑，`glow 13 px / kept 99 px ok`。
- 01:54 `tools/build-gt-pack.ps1` 的 `[post]` 里 `port-batteries.ps1` 的注释同步改为第 8 帧口径。
- 01:55 `tools/validate-gt-pack.ps1` 全绿：`VALIDATION PASSED`，Files 1622 / PNGs 1223 / JSONs 247，
  1 条已知良性警告（`gravichestplate` 不在包内）。
- 01:56 `AGENT.md` 补齐「物品批量移植（`tools/port-*.ps1`）」整节：三种移植模式（gt / tint / keep）、
  `material-alias.ps1` 的四件共享逻辑、24 个脚本的参数契约、`[post]` 数组的 26 条重建顺序、
  电池的第 8 帧口径、EI 剩余 8 个 athena blockstate。
- 01:56 `AGENT.md` 新增「任务收尾：`docs/worklog.md` 是必写项」与「新会话开场」两小节，
  并补充两条 PowerShell 5.1 陷阱（`New-Object Bitmap` 的逗号结合、多行字符串里的 `''`）。
- 03:12 `tools/quarantine-oneoffs.ps1` 落地（默认干跑 / `-List` / `-Apply`）：把 11 个一次性探针 +
  被取代的 `_cleanup-oneoffs.ps1` 存根搬进 `tools/.ignore/`，先备份到
  `%TEMP%\quarantine-oneoffs-before\tools\` 再 SHA256 双比对，最后才 `Remove-Item`；只认 `$OneOffs`
  名单、不做通配扫描，所以 `build-*` / `port-*` 不会被顺手带走。移动前把 tools/ 其余 114 个脚本读一遍
  查入向引用（0 命中），再按寻址方式给出复活条件：2 个 `$PSScriptRoot` 失效（`_probe-raw`、`_diag`，
  改成 `Split-Path -Parent $PSScriptRoot` 即可）、1 个要重给参数（`_probe-wall -Base`）、2 个绝对路径
  免疫（`_probe-hull`、`_verify-jetpack`）、6 个 cwd 相对（从仓库根跑照旧）、1 个存根无路径访问。
  原因：用户 11-14 裁定这些探针可以删除、建议忽略，但它们存着当初量出来的坐标与色阶，改「只移不删」。
  资源包零改动，validate 口径不变。
- 03:12 `AGENT.md` 同步：隔离区工具改名 `quarantine-oneoffs.ps1`、备份路径 `quarantine-oneoffs-before`、
  新增 `-List`、五种寻址判定、`_ref_and_gate_frame0.png` / `_ref_or_gate_frame0.png` 补进绝不能搬清单。
- 03:21 用户逐条裁定四项未收口，只更新文档、不碰资源包：`plasma_turbine` 特化面验收通过，
  当前不需任何修改，转「可能重绘」待指令；EI 8 个 athena 排在 MI 移植之后等点名；git 暂缓
  （预期以后把资源包直接内置进 smfcore 模组，现在不做）；11 个 `_probe-*` / `_diag*` / `_read-*`
  可忽略，由 `quarantine-oneoffs.ps1` 移入 `tools/.ignore/`，不删。同时确认授权边界：
  build 与 `validate-gt-pack.ps1` 可自由跑，tools 内任何脚本可自由调用，只有 runClient / runServer
  这类直接启动 MC 的动作需要用户自己做。
- 03:23 `quarantine-oneoffs.ps1` 首次干跑通过：`scanned 114 live script(s)`、12 条 plan 全为 `move`、
  0 条 `skip`（即无入向引用），五档判定逐条命中预期 —— `_probe-raw` / `_diag` 标 BROKEN、
  `_probe-wall` 要求重给 `-Base`、`_probe-hull` / `_verify-jetpack` 绝对路径免疫、6 条 cwd 相对、
  存根无路径访问。备份目标 `%TEMP%\quarantine-oneoffs-before\tools\`。尚未 `-Apply`，文件仍在原地。
- 04:13 `quarantine-oneoffs.ps1 -Apply` 实跑完成：12 个文件全部迁入 `tools/.ignore/`（合计 23 538 B），
  备份 `%TEMP%\quarantine-oneoffs-before\tools\` 12 个文件逐条 SHA256 比对 `identical=12 mismatch=0`；
  幂等复跑 12 条全 `done`、`DRY RUN: 0 file(s)`；`-List` 在 StrictMode 下正常打印两份名单。
  `tools/` 下 `.ps1` 从 127 降到 115（`.ignore/` 内 12），剩余下划线条目只剩 `_mi_class/`、`_vanilla/`、
  19 个 `_palette_*` / `_analog_circuit_palette.png`、3 个 `_ref_*_gate_frame0.png`、`_src_qubit.png`、
  `_jetpack_gt16.png`、3 个 `_mi_*` javap 转储，全部按约定留在原地。
  资源包零改动（最新 mtime 仍是 01:53:44 的五个电池），`validate-gt-pack.ps1` 复跑
  `VALIDATION PASSED`，Files 1622 / PNGs 1223 / JSONs 247，1 条 `gravichestplate` 良性警告。
- 04:13 环境事实：本会话拿到 `pwsh` 工具（PowerShell 5.1.22621.5624），执行能力已具备；
  此前 `bash` / `ops_bash` 均报 `unknown tool` 是工具名不对，不是没有执行能力。
  授权边界仍是 `AGENT.md:25-32`：build、`tools/` 下任何脚本、读写文件放行，禁 runClient / runServer / runData。
- 04:44 新增 `tools/port-buckets.ps1`，补齐 MI 的 **72 张流体桶**（包内原本 0 张）：
  格雷把 434 张桶**平铺在 `.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/` 根目录**
  （不在 `textures/item/`，早先按后者的结论「格雷没有桶」是查错目录），全部 128×128 且逐块
  干净 8× 放大，可无损降采样。两侧 alpha 掩码**逐格相同**（格雷 83 gas / 351 fluid == MI 18 / 54），
  每桶 146 opaque = 118 桶身 + 28 液体；但格雷的 118 桶身格与 MI **逐格 RGB 全不同**
  （4152 格 0 命中），是同一 luminance skeleton 的两种画法 ⇒ **桶身不移植、保留 MI 原画**，
  只移植液体。MI 只画 24 个液体格，格雷多 4 格沿内壁下滴（`5,6 5,8 5,9 6,9` / `9,6 10,6 10,7 10,9`），
  这 4 格是本次真正多出来的信息。格雷液体不是固定亮度秩（low 10 种排序 / high 61 种），
  故用**白模**（各桶除自身峰值后按组取均值）着色，色相取 **MI 自己该桶的最亮彩色像素**
  （同名同掩码 34 对里 14 对色相冲突，照搬会丢材料色族）；`steam` 等四件全灰回落到最亮液体格。
- 04:45 桶移植实跑：72 桶全部重绘，包内 item PNG 490 → **562**，桶合计 22 856 B（均 317.4 B），
  mtime 04:45:05..04:45:07。硬校验全过（opaque=146 / liquid=28 / body 未变=118 / 彩色液体不变灰），
  `problems=0`；幂等复跑 72/72 逐字节相同；`-Restore` 从 jar 原字节写回，`port → restore → re-port`
  MD5 完全还原（diesel `483AD73538DA852DB21AD327CE7D381A` ← `8E813CD5B597CE2D992A7B29FF65809E`）。
  备份 `%TEMP%\port-buckets-before\modern_industrialization\textures\item\` 72 个，
  与产物逐条 MD5 比对 `identical=72 differ=0`。
- 04:46 `tools/build-gt-pack.ps1` 的 `[post]` 追加第 30 条 `port-buckets.ps1`（`-Clean` 后需重建，
  它读 MI jar 自身原画取色相，与前面 29 条无依赖，放最后）；`AGENT.md` 新增「桶：`port-buckets.ps1`」
  整节（含模板 MD5、两侧掩码与白模口径、4 个多余液体格坐标），并把「22 个脚本 / 26 条」更新为
  「23 个脚本 / 30 条」、参数契约标题同步。
- 04:47 收尾验证：`gradlew.bat build` `BUILD SUCCESSFUL`（6 tasks up-to-date，无代码改动）；
  `validate-gt-pack.ps1` `VALIDATION PASSED`，Files **1694** / PNGs **1295** / JSONs 247，
  496 item texture checked，唯一警告仍是 `gravichestplate` 良性项（与桶无关）。
- 04:50 桶取证脚本收尾：17 个 `_probe-bucket-*.ps1` / `_probe-buckets-2.ps1` 加进
  `quarantine-oneoffs.ps1` 的 `$OneOffs`（第二波，只加名单不做通配），`-Apply` 全部迁入
  `tools/.ignore/`，合计 88 146 B；备份 `%TEMP%\quarantine-oneoffs-before\tools\` 三次抽检
  SHA256 全 identical；幂等复跑 `DRY RUN: 0 file(s)`；`tools/.ignore/README.md` 仍是首版
  （`manifest kept as-is`）。`tools/` 根 `.ps1` 116 个、`.ignore` 内 29 个；
  根目录剩余下划线条目 25 个，全是 `_vanilla/`、`_mi_class/`、19 个 `_palette_*`、
  3 个 `_ref_*`、`_src_qubit.png`、`_jetpack_gt16.png`、3 个 `_mi_*` 转储。
  `AGENT.md` 的隔离区条目补「两波已搬」与本波说明，并写明「再建新探针时顺手把名字加进 `$OneOffs`」。
  资源包零改动，validate 复跑仍 `VALIDATION PASSED`（1694 / 1295 / 247）。
- 13:38 线圈 active 态补发光层（用户 11-14 提「格雷方块 active 时明显比 MI 更亮更好看」）。
  根因两条：①旧 `_lit` 只是色相偏移（cupronickel 168 px 全变，brighter 81 / darker 0，
  ΣΔL=81，avgRGB 108.1→105.4 反降），根本没提亮；②`gt_ctm` 的 quad 里
  `builder.setUv2(0,0)` 不带 lightmap，只能吃世界光照，暗处不发光。
  GT 的 `GTRenderTypes.bloom()` 绑自己的 render target + 后处理（`BloomShaderManager.BLOOM_TARGET`），
  资源包无法复用，所以改用**满亮 uv2 的第二 coincident quad 层** = `cube_2_layer` 第二 element
  的等价物：`LightTexture.pack(15,15)` 写进 uv2，NeoForge
  `IVertexConsumerExtension.applyBakedLighting` 取 `Math.max(bl, blBaked)` 所以永不衰减。
- 13:38 Java：`GtCtmBakedModel` 加 `BakedQuad[][][] emissiveQuads` 字段与构造参数（插在
  `activeQuads` 之后）；`buildQuads` / `buildQuad` 加 `boolean emissive` 重载，emissive 时
  `setShade(false)`（对齐 GT 的 `"shade": false`）+ `setUv2(0xF0, 0xF0)`；`getQuads` 先放底面
  再放同 index 的发光 quad，容量 4→8。顺手删掉两个无人调用的单 sprite 重载。
  `GtCtmGeometry` 加 `emissiveMaterial` / `emissiveCtmMaterial` 与 `textures.emissive` /
  `emissive_ctm` 解析，`bake` 里 `buildQuads(..., true)` 作为第三个参数传给 baked model。
- 13:39 脚本：`tools/build-gt-ctm-coil.ps1` 新增 `Write-GlowSheet` / `Get-GlowStats` /
  `Get-BloomFootprint`，产出 `<id>_glow.png` + `<id>_glow_ctm.png`；lit 模型加
  `render_type: minecraft:cutout_mipped` 与 emissive 双键，idle 模型**必须无** emissive、
  **无** render_type（两条都写成断言）。glow 的 alpha 必须二值：GT bloom 的 alpha=128/192 像素
  RGB 是预乘过的暗值（cupronickel `150,50,0`），照抄会在 cutout 层画成暗斑，所以取 bloom 的
  footprint + `_lit` 的颜色、朝白抬 30%、alpha 强制 255。
- 13:40 实跑 `GT CTM COIL DONE: 3 coil(s)`，`problems=0`，幂等 `changed=0`：
  cupronickel glow 253 B / 168 px / lum **132 → 169**；kanthal 253 B / 168 px / **145 → 178**；
  superconductor 317 B / 256 px / **165 → 192**。三张 glow 与 glow_ctm 的半透明像素均为 **0**
  （cupronickel/kanthal `_glow` 直方图 `0=88 255=168`，`_glow_ctm` `0=104 255=920`；
  superconductor 全 255：`256` / `1024`）。lit 模型 505 / 485 / 520 B。
- 13:41 收尾：`gradlew.bat build` `BUILD SUCCESSFUL in 2s`（`:compileJava` 实跑，仅一条
  良性「使用或覆盖了已过时的 API」）；`validate-gt-pack.ps1` **`VALIDATION PASSED`**，
  Files **1700** / PNGs **1301** / JSONs 247，496 item texture 全保色，唯一警告仍是
  `gravichestplate` 良性项。`AGENT.md` 的 `gt_ctm` 契约补可选键说明，线圈小节补发光层原理与
  两条硬约束（alpha 二值、lit 必须 cutout_mipped 且 idle 不能有）。
- 14:17 **返工：13:41 那版颜色是错的，玩家一眼看出「像加了半透明白」**（用户 m01622 实测）。
  根因是 `Write-GlowSheet` 拿 `_lit`（bloom 以 alpha 合成到机壳上）当发光层底色、再朝白抬 30%：
  cupronickel `(136,54,13)` 饱和度 0.90 被抬成 `(172,114,86)` 的 0.50，而高光像素几乎不动 ——
  正好是「糊一层白膜」。**GT 根本不合成**：主渲染通道把 bloom 画在 cutout 层、blending off，
  `rendertype_cutout` 保留 alpha≥0.1 的像素并原样写入 RGB，机壳底图 256/256 全不透明、bloom 只
  盖绕组（cupronickel/kanthal 168 px，superconductor 全 256），所以最后写入者获胜，
  **屏幕上绕组就是 `bloom.rgb`**。⇒ 改为 `glow.rgb = bloom.rgb` 逐像素照抄、alpha 拍平 0/255，
  不抬亮、不合成、不逐通道 clamp。`-Gain` 保留为可选（`1 + alpha*Gain*Get-BloomGain`，
  转写自 `unreal_composite.fsh` 的加色项），默认 **0**，因为 GT 那边
  `ConfigHolder.BloomOptions.type` 默认 `DISABLED`，且后处理 blur 资源包无法复刻。
  `Get-GlowStats` 加 `Delta`（与 bloom 的 r+g+b 最大差），旧断言「glow 必须比 lit 亮」删掉，
  换成 `Delta -ne 0` 即报错。
- 14:17 返工实测：三张 glow 全部 `Delta=0`（`maxDelta=0`）；**逐像素模拟最终画面
  （base+bloom vs `_lit`+`_glow`，按 cutout 规则 alpha≥0.1 覆盖）→ differing px 0 / maxDelta 0**。
  cupronickel glow 252 B / 168 px / lum 132→132、kanthal 253 B / 145→146、
  superconductor 323 B / 256 px / 165→165（亮度不再升高，这是正确的：发光层不是提亮器）。
  饱和度原样保留（cupronickel bloom 0.843 → glow 0.843）。glow_ctm 510/511/589 B。
  幂等 `changed=0`；`build` `BUILD SUCCESSFUL`；`validate-gt-pack.ps1` **`VALIDATION PASSED`**
  Files 1700 / PNGs 1301 / JSONs 247 / 496 item / 56 animation，唯一警告 `gravichestplate`。
  `AGENT.md` 线圈小节改写：删掉「lift toward white by 30%」，补「为什么必须是 bloom 原色」
  与两次错误尝试的记录。
- 14:52 **第三次口径：不再自造 glow 副本，发光层直接引用格雷 bloom 原文件 + 写 mcmeta 让格雷自己做模糊**
  （用户 m01802 问「格雷那个模糊光晕是怎么实现的，可以移植吗」）。14:17 那版把 alpha 拍平成 0/255，
  丢掉的 128/192 正是光晕权重 —— 模糊光晕不可能靠"再画一张亮图"实现。查证：格雷后处理链由
  `BloomShaderManager.BLOOM_CHAIN` 驱动，`copyBloomQuad` 用 `TextureMetadataHelper.hasBloom` 决定
  哪些 quad 进 bloom，而它读的是 sprite 名下 `.png.mcmeta` 的 `gtceu.bloom`；本机
  `run/config/gtceu.yaml` 里 `bloom.type: UNREAL`（开着）但 `emissiveTexturesHaveBloom: false`
  （关掉了「满亮 lightmap 自动 bloom」的兜底）⇒ **必须显式写 mcmeta**。且 `build.gradle` 里
  没有任何 gregtech 依赖，Java 侧碰不到 `GTRenderTypes.bloom()`，资源包是唯一路径。
  改法：lit 模型 `textures.emissive` 直接指 `modern_industrialization:block/<id>_bloom`
  （`emissive_ctm` 按约定自动推导为 `<id>_bloom_ctm`），两张 bloom 逐字节从
  `.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/casings/` 复制，
  各写 44 B 的 `{"gtceu": {"bloom": true}}`，**不写 connection_texture**（写了格雷会去找 32×32 的
  CTM 表来切 16×16 的发光层，没有那张表）。主通道颜色不变（上一轮已证逐像素 = bloom.rgb）。
- 14:52 脚本 `tools/build-gt-ctm-coil.ps1` 569 → 534 行：删 `Get-BloomGain` / `Write-GlowSheet` /
  `Get-GlowStats` / `Get-BloomFootprint`，新增 `Write-BloomMcmeta` / `Read-BloomSection` /
  `Get-BloomProfile`；`-WhatIf` 文案改为 would-wire / would-write / would-delete；备份清单扩到 15 项。
  断言换成：bloom 与格雷原文件 MD5 逐字节相同、mcmeta 存在且 `gtceu.bloom=true`、
  **`connection_texture` 必须为空**、alpha 直方图逐档与格雷一致（"graded halo weights must survive
  verbatim"）、lit 模型 emissive 必须指 `<id>_bloom`、`_glow` 残留必须为 0。
- 14:52 实跑 `GT CTM COIL DONE: 3 coil(s)`：cupronickel model 294 / lit **507** / item 131 B，
  bloom 2341 B `[a128=49 a192=38 a255=81]`、sheet 2907 B `[a128=151 a192=235 a255=534]`；
  kanthal 282 / **487** / 127 B，2346 B `[a128=27 a192=22 a255=119]`、2856 B `[a128=72 a192=79 a255=769]`；
  superconductor 303 / **522** / 134 B，2410 B `[a255=256]`、2929 B `[a255=1024]`。
  6 个 mcmeta 全 44 B；lit 168/168/168 px 与 sheet 920 B 不变；`_glow` 残留 count=0；
  六张 bloom MD5 与格雷原文件一致（`3E69422C…` / `C75FB228…` / `F4F7E3A7…` / `EA9DFE4E…` /
  `8E4FD3E0…` / `C0C65B95…`）。幂等 `idempotent: YES (0 changed)`。
- 14:53 收尾：`gradlew.bat build` `BUILD SUCCESSFUL in 3s`（零 Java 改动，6 tasks up-to-date）；
  `validate-gt-pack.ps1` **`VALIDATION PASSED`**，Files 1700 / PNGs **1295** / JSONs 247 /
  496 item texture / 56 animation，唯一警告 `gravichestplate`（良性）。
  `AGENT.md` 线圈小节整段按新口径重写：发光层 = 格雷 bloom 原文件、两个消费者（主通道 cutout
  原样写 RGB + 格雷 bloom pass 读 mcmeta）、mcmeta 不能带 connection_texture、
  `emissiveTexturesHaveBloom: false` 使显式 flag 成为 load-bearing、wrap 风险无害的原因
  （`CTM_SPRITE_CACHE` 只填有 connection_texture 的 sprite，`CTMSpriteBuilder` 原样透传）。
  **注意 PNGs 从 1301 掉到 1295 = 删掉 6 张 `_glow`/`_glow_ctm`，不是丢件。**

### 本轮取证得到的事实（后续可直接用）

- 八帧动画之间**恰好 13 个像素变化**，坐标固定：
  `(7,7) (8,7) (6,8) (7,8) (8,8) (5,9) (6,9) (7,9) (4,10) (5,10) (6,10) (4,11) (5,11)`。
  1.png 全是暗栗色 `18,1,10`；8.png 是 `174,151,140`×6 / `199,172,168`×5 / `227,215,213`×2。
- 8.png 像素构成：灰壳 57 px、紫色机体 32 px（亮度 81.7..128.4）、暗栗边 10 px、缺口 13 px，
  共 112 opaque。
- MI 的 `models/item/<battery>.json` 是纯 `minecraft:item/generated` + 单个 `layer0`，
  **没有充能谓词**，所以画第几帧玩家就一直看到第几帧。这是「取第 8 帧」的依据。
- GT 的 `mv_cadmium_battery.json`（在 `src/generated/`）才带 `overrides`：`gtceu:battery`
  谓词 0.0~0.07 映射到 `item/mv_cadmium_battery/0..7`。这套谓词 MI 不认。
- 五个粉调色板（升序）：cadmium 8 色 `34,13,27 → 197,197,204`；plutonium 8 色
  `8,10,12 → 186,39,39`；silicon 8 色 `4,10,15 → 112,112,120`；sodium 8 色
  `11,12,40 → 124,128,255`；redstone（`tools/_vanilla/redstone.png`）7 色 `45,0,0 → 255,0,0`。
- 资源包与 `CTMI.zip` 的差异：MI item PNG 490 个，其中 435 个已被移植改动、54 个与 CTMI 相同、
  1 个仅包内（`qubit.png`）。按后缀统计：dust 122、ingot 65、plate 62、tiny_dust 54、
  nugget 32、double_ingot 25、rod 23、large_plate 17、wire 13、crushed_dust 12、
  curved_plate 11、ring/bolt/gear 各 10、drill 9、blade/drill_head/hot_ingot 各 7、
  rotor 6、battery/fine_wire 各 5/3。
- 仍走 athena 的 blockstate 恰好 8 个，全在 `extended_industrialization/blockstates/`：
  `aluminum_tesla_winding`、`annealed_copper_tesla_winding`、`copper_tesla_winding`、
  `electrum_tesla_winding`、`superconductor_tesla_winding`、`large_configurable_chest`、
  `polished_silver_machine_casing`、`steel_plated_bricks`。等用户逐个点名，不批量。

- 02:32 归档前抢救历史：旧会话 `session-3bff05fe`（2026-10-11 → 2026-11-14，357 轮、6737 步、
  16490 个 zstd 帧、解压 152.6 MB）里 bili 的 183 个 tier-1 压缩块导成
  `docs/history-3bff05fe-blocks.md`（642 KB）。覆盖 2026-11-05 20:45 到 11-13 11:49 这段
  **AGENT.md 完全没写、worklog 也没写**的日子，就是「物品批量移植」整条线的原始记录。
  它和现有两份文档的分工：`AGENT.md` 放规则、`docs/worklog.md` 放流水账、这个放取证底本。
- 02:32 会话原文件备份到 `C:\Users\XOS\.dsh\session-archive-backup-20261114\`
  （`session.v4.jsonl.zstd` 27579703 B `E047801233C6BDD1E265BC81872F8BFE` +
  `session.jsonl.zstd` 6621181 B `7391F19A0CDE50090B8BE798B52CC26C`），合计 178.2 MB。
- 02:32 顺手证实旧会话卡死的最后一条真实用户消息是 seq 40852 `继续`（2026-11-13 16:57），
  之后 `test request don't thinking and respond ok` ×4 全是 413 排查用的探针。

### 未收口

- `plasma_turbine` 特化面 11-14 验收通过，**当前不需要任何修改**，转入「可能重绘」
  等后续指令（脚本 `tools/build-plasma-turbine-face.ps1`，产物在 `[post]` 里、validate 全绿，
  口径见 AGENT.md 的 `## Machine specialty faces: plasma_turbine`）。
- EI 的 8 个 athena blockstate 排在 MI 物品移植之后，等用户点名再动。
- 用户预期：资源包构建无明显问题后**直接内置进 smfcore 模组**，所以现在既不做内置、
  也先不 `git add`。`tools/` 与 `docs/` 从未入库（现 167 个文件），`AGENT.md` 相对 HEAD 未提交。
- 桶已铺满（11-14 04:45，72/72），但 `gravichestplate` 仍是包内唯一缺失的 item 贴图
  （`models/armor/gravichestplate.json` + `textures/models/armor/gravichestplate_layer_1.png` 都在，
  缺 `textures/item/gravichestplate.png`），要不要补、补成什么样等用户点名。
- 桶取证的第二波探针已由 `quarantine-oneoffs.ps1` 搬进 `tools/.ignore/`（04:50 `-Apply`，
  17 个 / 88 146 B），本项收口。搬后 `_probe-raw.ps1` / `_diag.ps1` 的 `$PSScriptRoot`
  复活改法仍成立。
- 线圈发光层：11-14 14:52 最终口径 = **发光层直接引用格雷 `_bloom` 原文件（逐字节）+ 写
  `{"gtceu":{"bloom":true}}` 的 mcmeta，让格雷自己的 UNREAL 后处理链去模糊**；不再自造 glow 副本
  （14:17 那版把 128/192 两档 alpha 拍平，光晕权重丢失）。代码+脚本+文档全收口，包内零 `_glow` 残留。
  但依然**没进游戏**（用户自己测）。若实测觉得光晕过强/过弱，调 `run/config/gtceu.yaml` 的
  `bloom.strength`（现 1.5）/ `maxBrightness`（0.5），不要再回来改纹理 —— 纹理已是格雷原画。
- 18:52 `GtBloomStaleHaloMixin` + `client/bloom/GtBloomSafeModeAccess` 修掉格雷的安全模式 bloom 残留：
  用户 18:44 实测「调试棒改 active 后可见面外发光留在空中，F3+T / 打碎都不消失，只有退出存档重进才没，
  且右键别的 active 方块会让别人的残留消失而它自己留下，格雷线圈也共享同一上限」。
  根因：`SafeMode.BLOOM_BUFFERS` 每 section 一个 `VertexBuffer`，`drawBlockBloom` 无门控全画；
  唯一刷新它的 `bakeBloomChunkBuffers` 在 `BLOOM_BUFFER_BUILDERS` 无该 section 时**先 return**，
  连 `mesh == null` 都到不了，于是空重建保留旧 buffer；`invalidateSectionData` 只挂在 `ChunkEvent.Unload`，
  `deinitPostShaders` 不碰这些 map，所以 F3+T 无效。修法：mixin 注入 `bakeBloomChunkBuffers` HEAD，
  该 section 本轮未产出 bloom 就丢弃其缓存；三张表走反射（GT 是 public static 字段，`@Shadow` 会触发
  Mixin 的 non-private static 检查），`@Pseudo` + 字符串 target + `require = 0`，无格雷环境静默跳过。
  移除排队到渲染线程、且不预检 buffer 是否存在（`finishBloomBuffer` 的 upload 与本移除同为 FIFO 录制
  调用，上一轮 upload 必须先跑，否则「开了又马上关」这类最常见序列会漏）。
  顺手把 `run/config/gtceu-early.properties` 的 `client.bloom.safe_mode` 从 true 改回默认 false（用户
  确认不是他开的）——但该 jar 的 `SectionCompilerMixin` 已把 normal 分支编译掉（supplier 只调
  `getOrStartBloomBuffer`，零 `SafeMode.enabled()` 调用，tail 无条件 bake），所以这个 flag 在此实例
  无任何可观察差异，别把它当修复手段。验证：`gradlew.bat build` BUILD SUCCESSFUL；
  `validate-gt-pack.ps1` VALIDATION PASSED，Files 1700 / PNGs 1295 / JSONs 247，唯一警告 gravichestplate。
  备份 `%TEMP%\gt-bloom-stale-halo-before\`（smfcore.mixins.json 1033 B + gtceu-early.properties 1025 B）。
  游戏内行为待用户自测（禁 runClient）。

- 21:55 `tools/port-fluids.ps1` 落地：MI 的 72 张流体 still 里 44 张改由格雷口径重绘，
  28 张保留 MI 原画。动机是 MI 的流体**没有**运行期着色 —— `MITextures.registerFluidTextures`
  在 datagen 时就把 `textures/fluid/template/<family>.png` 用 `TabulatedColoramp` 上色、
  `setAlpha(opacity)` 拍平写进 jar，`MIFluidType` 只覆写 `getStillTexture()`（懒算
  `fluid/<id>_still`）和 `getFlowingTexture()`（永远返回水的 flowing），**不覆写 `getTintColor`**
  ⇒ 颜色只能在 PNG 里。格雷相反：`FluidBuilder.determineTextures` 沿 `MaterialIconSet` 父链取
  `material_sets/<set>/<liquid|gas|plasma|molten>.png` 白模，`determineColor` 把
  `material.getMaterialRGB()` 写进 tint；**`.customStill()` 会让 `textures(true)` 顺手把
  `isColorEnabled` 置 false**，tint 恒 `INFER_COLOR` 且纹理原样画 —— 这一条决定了 44 张里
  23 张是「逐字节复制 `textures/block/fluids/fluid.<name>.png`」、21 张是「白模 × 材料色」。
  匹配三条：同名 exact 37 / `$Alias` 6（`crude_oil→oil`、`biodiesel→bio_diesel`、
  `boosted_diesel→cetane_boosted_diesel`、`plant_oil→seed_oil`、`nylon→polycaprolactam`、
  `molten_redstone→redstone`）/ 存储键 1（`helium_plasma` 反查 helium 的 plasma 键）。
  帧数沿用 MI 自己的（32 / steam 家族 16 / soldering_alloy 20），源帧数不同时按
  `sf = floor(f*src/mi)` 重采样，**脚本绝不写 `.mcmeta`**（包内 70 个 `frametime:2`、
  helium_plasma 是 `frametime:1`、soldering_alloy 是 426 B 的 40 帧 ping-pong，全部继续匹配）。
  只写 `assets/modern_industrialization/textures/fluid/*.png` 一个目录，item 目录复核仍是 628 文件。
  两个易错点已写进 AGENT.md：白模 `fluid/` 下只有 `liquid.png`，所以 gas/plasma/molten 全回落 dull；
  `FluidBuilder` 自带的 `.color()` 不是材料色（`liquid_oxygen` 是 0x6688DD，oxygen 材料色是
  0x4CC3FF），脚本用 `Remove-FluidBuilderChains` 先整条抹成 `<FB>` 再找 `.color(0x…)`。
  验证：实跑 `FLUID PORT DONE: 44 still texture(s)`，合计 213 969 B，逐像素与「tint(白模) 重采样」
  比对 mismatch=0；幂等复跑 `same=44 changed=0`；`-Restore` 删 44 个后重跑逐文件 MD5 还原；
  `gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files 1744 / PNGs 1339 / JSONs 247 / 496 item texture / 56 animation，唯一警告仍是 gravichestplate。
  `port-fluids.ps1` 已作为 `[post]` 第 31 条接在 `port-buckets.ps1` 之后。
  备份 `%TEMP%\port-fluids-before\`（121 文件：44 张首轮产物（第二次跑前备份的）+ 72 张桶 +
  `tools` 3 个脚本 + `AGENT.md` + `docs\worklog.md`）。注意 fluid 目录首次运行前**不存在**，
  所以那里没有 MI 原始纹理可备 —— MI 原画只存在 jar 里，`-Restore` 是删除而非还原。
  游戏内观感待用户自测（禁 runClient）。
- 21:58 流体移植补正与收尾：`molten_redstone` 实际是 **PORT**（redstone 走 ROUGH→FINE→DULL，
  父链终点的 DULL 上确实有 `liquid.png`，所以它拿到 dull/liquid × `FF0000`），早先「ROUGH 链没有
  liquid 白模」的结论是错的；SKIP 因此是 26 条「格雷无此材料」+ 2 条「有材料无流体」
  （`caprolactam`、`sodium_hydroxide`）。8 个流体探针（`_probe-fluid-{map,tpl,tpl-similarity,theme,
  table,plan,decisions,final}.ps1`）已由 `quarantine-oneoffs.ps1 -Apply` 搬进 `tools/.ignore/`
  （8 个 / 60 317 B，备份 SHA256 逐条 identical=8 mismatch=0，幂等复跑 `nothing to move`），
  搬后 `tools/*.ps1` 118、`.ignore` 38 文件；八个都用 `$PSScriptRoot`，复活改法仍是
  `(Split-Path -Parent $PSScriptRoot)`。`port-fluids.ps1` 顺手去掉一个 `Set-Content` 带进来的 BOM
  （现 23 526 B / 纯 LF / 纯 ASCII / 536 行）并把 `$row.StilName` 拼写改正为 `StillName`。
  AGENT.md 同步：新增 `## 流体 still：port-fluids.ps1（2026-11-14 口径）` 整节；port 脚本数
  23→24、`[post]` 30 条→50 条（22 条 `build-*` + 28 条 `port-*`，后者 24 个脚本）；参数契约补
  `-Restore` / `-UseGtBody` 与「`-List` 是纯报告」。收尾验证：`gradlew.bat build` BUILD SUCCESSFUL；
  `validate-gt-pack.ps1` **VALIDATION PASSED**，Files 1744 / PNGs 1339 / JSONs 247，唯一警告
  gravichestplate；流体 44 张幂等复跑 `same=44 changed=0`。

## 2026-11-15

- 01:41 `tools/port-smfcore-cobalt.ps1` 落地并实跑（第 25 个 port 脚本，也是唯一写**模组**而非资源包
  的一个）：smfcore 的 12 件钴纹理全部按格雷口径重出，产物落
  `src/main/resources/assets/smfcore/textures/{item,block}`，资源包零改动、JSON 零改动
  （4 个 blockstate + 8 个 item model 本来就齐）。动机是这些 id 在 MI/包内都没有格雷风格原画。
  **口径翻案**：`.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/` 根目录那 9210 张 128×128 平铺
  是格雷的**预览渲染图（等轴测球面）**，不是 sprite —— 所有 block/ore 图共用同一张圆形 alpha 掩码
  （`cobalt_block`/`cobalt_ore`/`almandine_ore`/`raw_cobalt_block` 逐字符相同）、`cobalt_block.png` 沿
  y=64 的 R 值先升后降（`18 50 47 35 35 41 40 48 42 38 32 39 37 38 10 23 …`）、而格雷源码
  `MaterialBlockModelGenerator` + `GTDynamicResourcePack` 在运行时按 `MaterialIconType` 造
  blockstate/model，纹理只有 `material_sets/<set>/` 的灰阶掩码，**根本没有每材料的 ore/block PNG**。
  所以早先按 tile 3,3 切图的 `Tile` 模式整段删除，改为五种 Mode（归成三类源）：`Down`（6 件 item，预览图对 item
  恰好是干净的 8× 最近邻放大，`Test-Clean8x` 逐像素证明后按 `(x*8,y*8)` 无损降采样）、
  `Ore`/`Block`/`Raw`（4 件 block，重放格雷运行期合成公式
  `石底 + tint(dull/ore,P) → Blend-Over(tint(ore_layer2,S))`，与 `port-ores`/`port-storage-blocks`/
  `port-raw-blocks` 已烘进包里的配方同源，重放 tin/nickel/lead 等 12 件 `differing=0/256`）、
  `Ramp`（2 件，保留 smfcore 自己的轮廓，映射到 `cobalt_ingot`/`cobalt_plate` 读出的 8 色/7 色阶）。
  材料色每次从 `ElementMaterials.java` 重读并与硬编码 `0x5050FA`/`0x2D2D7A` 比对，漂移即 throw；
  `METALLIC` 的父是 `DULL`（单参构造器 `this(id, DULL)`），metallic 只带 `raw_ore_block{,_secondary}`，
  故 ore/storage-block 走父链落 dull。修掉一个幂等 bug：`Ramp` 的轮廓必须从备份读，否则二次运行会把
  已上色图当轮廓再压一次（`changed=2/91` → 修后 `0/91`）。
  验证：12 件 0 problems、合计 3 792 B（备份 12 文件 3 848 B）；连跑三次 SHA256 `same=12 changed=0`；
  并排对比新 `cobalt_ore` 是 `grey=193px(4 色 top 127x92/116x57/143x35) + 彩点 63px`，与
  `fluorite_ore`/`silver_ore` 逐项相同，
  `deepslate_cobalt_ore` 是 `grey=122px(3 色 81x56/100x45/121x21) + 彩点 134px`，与
  `deepslate_fluorite_ore` 相同；12 个 id 逐 id grep 确认无第二个脚本碰（符合「一脚本一产物」）。
  `gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files 1744 / PNGs 1339 / JSONs 247，唯一警告仍是 gravichestplate。
  备份 `%TEMP%\port-smfcore-cobalt-before\`（12 文件 3 848 B，带 `src\main\resources\...` 来源根），
  `-Restore` 可回滚。**不进 `[post]`**：`-Clean` 只删 `$PackRoot/assets`（`tools/gt-pack-port.ps1:36-40`），
  碰不到 `src/`，塞进重建链路只会无谓重写模组文件。AGENT.md 同步：新增
  `## smfcore 自家 cobalt：port-smfcore-cobalt.ps1（2026-11-15 口径）` 整节，port 脚本数 24→25、
  参数契约补第三种 `-Restore` 语义、`[post]` 节加「不在此数组里是对的」的判定标准，并把此前
  笼统写成「22 条 build-*」的条目数正名为 **20 build + 2 其它 builder（`tint-casings.ps1`、
  `recolor-replicator.ps1`）+ 28 port = 50**（脚本按行首字符串条目重数）。
  游戏内观感待用户自测（禁 runClient）。
- 02:26 `cobalt_double_ingot` / `cobalt_large_plate` 两件改走**白模口径**，推翻 01:41 那版的 `Ramp`：
  旧版保留 smfcore 自己的轮廓（199 / 142 个不透明像素）再按**亮度秩**压进钴色阶，不是白模 ——
  它保留了 smfcore 手绘的明暗、只换色相，读起来像一层平涂。新 `White` 模式：白模 = **包自己的**
  `modern_industrialization:aluminum_double_ingot` / `aluminum_large_plate`（玩家实际看到的那张，
  包覆盖了 MI 原画；22 色 / 8 色，只读不写，归 `port-double-ingots` / `port-large-plates` 管），
  色阶 = `gtceu:cobalt_ingot.png` 8 色 `0B0B1E 15153C 19194A 232368 2E2E8C 3A3AB4 4747DF 8F8FF9` /
  `cobalt_plate.png` 7 色（少 `19194A`），白模亮度归一化后**线性插值**（`Get-WhiteModelled`）。
  为什么必须插值：白模 22 / 8 档、钴色阶只有 8 / 7 档，取秩会把明暗量化成平档（实测秩索引双锭 7 色 /
  大板 7 色，插值 19 色 / 8 色，后者才与包内 `tin_double_ingot`(23 色) / `steel_double_ingot`(22 色) 同风格）。
  大板白模不重放掩码：重放格雷 `dull/plate_dense{,_secondary,_overlay}` × aluminium `0x7db9d8`/`0x56ac9c`
  能逐字节复现包内 `aluminum_large_plate.png`（260 B，MD5 `0A33C66FED0C1BCF89D3DB07C79685A9`），等价且只留一个真源。
  脚本顺带修掉 `Save-Png` 的 `Move-Item -Force` 同目录覆盖偶发 IOException（改走 `File.Copy(...,$true)`）。
  验证：`cobalt_double_ingot` 341 B / 199 px / 19 色 MD5 `B5F5AA0A828301ED2B2B15D4AAAB4906`，
  `cobalt_large_plate` 256 B / 97 px / 8 色 MD5 `2CF2FA24997BA6A8340945D113F6244E`（与探针预演一致）；
  两件 alpha 掩码与白模**逐字符相同**；映射严格成函数（22 / 8 个白模色阶 → 输出 0 conflicts）、
  零逆序、输出亮度覆盖钴色阶首尾 12.37..150.65；12 件全量复跑幂等 `0 changed`，合计 3 858 B；
  `gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files 1744 / PNGs 1339 / JSONs 247，唯一警告仍是 gravichestplate。
  AGENT.md 的 `cobalt` 小节把 `Ramp` 段整段换成 `White`（含「为什么必须插值」「早期版本为什么错」）。
  游戏内观感待用户自测（禁 runClient）。
- 02:41 `tools/port-smfcore-annealed-copper.ps1` 落地并实跑（第 26 个 port 脚本，与 cobalt 那支同性质：
  写模组 `src/main/resources/assets/smfcore/textures/item`、不进 `[post]`），只管 2 件
  `annealed_copper_rod` / `annealed_copper_large_plate`，与 cobalt 的 12 个 id 零交集、在 `tools/`
  里除本脚本外零命中、item model 都是单 `layer0` 的 `minecraft:item/generated`，**JSON 零改动**。
  `rod` 走 `Down`：`gtceu:annealed_copper_rod.png` 是 128×128 干净 8× 最近邻放大（942 B，8 色
  `732B1A 8C4329 A6613D BF8453 DBAD6D EFBE78 F3D1A1 F7E5CB`），`Test-Clean8x` 逐像素证明后按
  `(x*8,y*8)` 采样，与降采样**逐像素相同**（`differing=0/256`、`maxDelta=0`；轮廓 52→44 px 是映射本意）。
  `large_plate` 走 `White`：格雷没有 16×16 大板成品（"大板"是 `material_sets/<set>/plate_dense{,_secondary,
  _overlay}.png` 三层遮罩、运行时 tintindex 上色），所以白模 = **包自己的**
  `modern_industrialization:aluminum_large_plate.png`（玩家实际看到的那张，包覆盖 MI 原画；只读不写，
  归 `port-large-plates` 管）、色阶 = `modern_industrialization:annealed_copper_plate.png` 8 色
  `692718 823F27 8F5435 9C6C44 C29A61 EFBE78 F3D1A1 F7E5CB`，亮度归一化后**线性插值**
  （`Get-WhiteModelled`）。仍然必须插值不取秩：白模虽也是 8 档，但亮度分布不均匀，实测插值 8 色 /
  取秩 7 色，包内既有大板全是插值后 8 色。**两个独立见证互相校验**：`annealed_copper_plate` 在包内与
  格雷 `gtceu` 源里是两份文件却逐色相同，脚本每轮对两者都跑 `Test-Palette` 并比对硬编码
  `$ExpectPalette`，漂移即 throw。验证：2 件 0 problems、合计 453 B（备份 2 原件 472 B）；
  `rod` 193 B / 44 px / 8 色 MD5 `90FC980A9A7700F182ED0921376D1CD5`（调色板与格雷 8 色逐色相同）、
  `large_plate` 260 B / 97 px / 8 色 MD5 `FB8B1E8502FCC803FBFCBDDF189C78D3`；大板 alpha 与白模
  **逐字符相同**，白模 8 色 → 输出 `conflicts=0` / `inversions=0`，输出亮度覆盖色阶首尾
  `51.95..230.95`；幂等 `same=2 changed=0`，`-Restore` 往返还原 196 B / 276 B 后重跑结果一致；
  `gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files 1744 / PNGs 1339 / JSONs 247，唯一警告仍是 gravichestplate。
  备份 `%TEMP%\port-smfcore-annealed-copper-before\`（带 `src\main\resources\...` 来源根），`-Restore` 可回滚。
  AGENT.md 同步：新增 `## smfcore 自家 annealed copper：port-smfcore-annealed-copper.ps1（2026-11-15 口径）`
  整节，port 脚本数 25→26，参数契约/`[post]` 判定/三种 Mode 的例外说明都改成「两个 `port-smfcore-*`」。
  游戏内观感待用户自测（禁 runClient）。
- 03:05 `tools/port-smfcore-items.ps1` 新建并实跑（第 27 个 port 脚本，模组自有散件的收口点：
  cobalt 12 件 / annealed copper 2 件各自成家后，剩下的散件不再各开一支，`$Table` 一行一件、
  显式列表无通配）。首行 `tungsten_carbide_dust` 走 `Down`：`gtceu:tungsten_carbide_dust.png`
  是 128×128 干净 8× 最近邻放大（1060 B / 8 色 `0E0B11 1B1621 201B28 2C2437 393049 483D5C 584B72
  62537E`），`Test-Clean8x` 逐像素证明后按 `(x*8,y*8)` 采样。**这件轮廓不变**：GT 降采样的 alpha
  掩码与 smfcore 原画逐像素相同（88 px，`mismatch=0/256`），所以只换明暗 —— 手绘 50 色 → GT
  烘好的 8 色，421 B → 255 B，与 rod / large plate「形状也跟着换」是不同情形，别一概而论。
  产物 255 B / 88 px / 8 色 MD5 `88E8770446E5EE836385C3D11F16E51F`，与 GT 降采样逐像素
  **`differing=0/256`、`maxDelta=0`**、调色板逐色相同；备份原件 421 B MD5
  `B1C0A718BD1CABA33FAEBD227F993505`。幂等 `same=2 changed=0`，`-Restore` 往返还原 421 B 后
  重跑一致。**归属互斥做成机器检查**：`$FamilyScripts` 列出 cobalt / annealed copper 两支，
  `Assert-NoSharedOwnership` 把 `$Table` 每个 id 到两份脚本正文里搜一遍，命中即 throw——
  「一个脚本只管理它自己产出的文件」不再靠人记得 grep。这个 id 在 `tools/` 里此前零命中，
  与 cobalt 12 件 / annealed copper 2 件零重叠；item model 是单 `layer0` 的
  `minecraft:item/generated`，JSON 零改动。验证：`gradlew.bat build` BUILD SUCCESSFUL；
  `validate-gt-pack.ps1` **VALIDATION PASSED**，Files 1744 / PNGs 1339 / JSONs 247，唯一警告仍是
  gravichestplate。备份 `%TEMP%\port-smfcore-items-before\`（带 `src\main\resources\...` 来源根）。
  AGENT.md 同步：新增 `## smfcore 自家单品：port-smfcore-items.ps1（2026-11-15 口径，散件收口点）`
  整节并写明「新增散件请在这里加一行，不要新建脚本」；port 脚本数 26→27，参数契约 / `[post]` 判定 /
  `-Restore` 第三种语义 / 三种 Mode 的例外说明统一改成「三个 `port-smfcore-*`」。
  游戏内观感待用户自测（禁 runClient）。
- 03:26 `smfcore:silicon_carbide_dust` 配色改为 `modern_industrialization:carbon_dust` +
  `silicon_dust` 的 1:1 融合（用户 m04037）。**不新建脚本**：在 `tools/port-smfcore-items.ps1`
  里加 `Blend` 模式（第 28 个 port 脚本仍是那一个，表项 1→2 行）。新闸 `Assert-SameMask` 要求两份源
  的不透明像素逐一对应，否则 throw —— 没有这道闸，1:1 平均会把一张图的边缘混进另一张的形状、
  产出第三种轮廓。**这次三份掩码（碳粉/硅粉/原画）都是同一块 88 px 灰尘形状**，所以轮廓不动。
  先验证了「1:1」没有口径歧义：碳粉与硅粉把 88 个不透明像素排成**完全相同的亮度序**、8 个色阶
  **一一配对**（`distinct per-pixel pairs = 8`、`carbon shade -> silicon partners all 1:1 = True`），
  因此「逐像素平均」与「色阶逐档平均」是同一个运算 —— 不存在选哪种的解释空间。
  源色阶：碳粉 `0A0808 100E0E 131010 171515 1D1B1B 232121 2A2727 2E2B2B`、硅粉
  `040A0F 0C161D 161E24 242B33 363C44 4C5057 65656C 707078`；产物 8 色
  `07090C 0E1216 14171A 1E2024 2A2C30 38383C 48464A 4F4E52`，亮度 `8.79 .. 78.50`
  （碳粉 `8.43 .. 43.64`、硅粉 `9.09 .. 112.58`），比原手绘 9 色 `161C19 .. A7B8A8` 明显更暗更冷。
  264 B / 9 色 → **255 B / 8 色 MD5 `C9D6BD8AB26F4E6AB31968CA957CACC6`**；用 Pillow 独立复算
  `round((c+s)/2)` 逐像素 **`differing=0/256`、`maxDelta=0`**，alpha 与备份原件
  **`mismatch=0/256`**。顺手把两件的打印改成按 Mode 分支（`from` / `sources` 行），旧版把 `Gt`
  硬写在输出里，`Blend` 行会崩。**踩了一次 AGENT.md L466 记过的坑**：`Get-Blended` 里
  `$b = round(...)`（蓝色通道）覆盖了 `[Bitmap] $B` 参数（变量名大小写不敏感），下一轮
  `GetPixel` 抛 `无法将值"22"转换为类型"System.Drawing.Bitmap"`；参数改名 `$BmpA/$BmpB`、
  局部变量改名 `$rMid/$gMid/$bMid/$aMid` 后正常，已把这条陷阱写进函数注释。
  验证：实跑 2 件 0 problems 各 255 B（`tungsten_carbide_dust` 未变，MD5
  `88E8770446E5EE836385C3D11F16E51F`）；幂等 `same=2 changed=0`；`-Restore -Name silicon_carbide_dust`
  往返还原 264 B 后重跑一致；`gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1`
  **VALIDATION PASSED**，Files 1744 / PNGs 1339 / JSONs 247，唯一警告仍是 gravichestplate。
  AGENT.md 的「smfcore 自家单品」小节补 `Blend` 口径、两行表与「轮廓都不变」的更正。
  游戏内观感待用户自测（禁 runClient）。
- 03:47 `smfcore:silicon_carbide_plate` 重绘为「`modern_industrialization:cadmium_plate` 白模 +
  `smfcore:silicon_carbide_dust` 配色」（用户 m04133）。**不新建脚本**：`tools/port-smfcore-items.ps1`
  加 `White` 模式（表项 2→3 行），与 cobalt / annealed copper 两支同一口径 —— 白模供 alpha 与
  明暗，逐像素亮度在白模内归一化后**线性插值**进色阶；白模 8 档与色阶 8 档不重合，取秩会把
  明暗压平。**白模取包内那张，不是 MI 原画也不是 `.refer`**：`cadmium_plate` 四个版本并存 ——
  包内 86 px / 8 色（`tools/port-plates.ps1` 已重排到格雷 icon-set 板形）、`.refer` 源 97 px /
  7 色（MI 自己的菱形）、MI jar 124 px / 66 色（另一套手绘）、GT `shiny` 掩码 86 px；玩家看到的是
  包内那张。**这次轮廓是动的**：原画 97 px 菱形 → 白模 86 px 板形，逐格 `33 / 256` 变更，与
  tungsten_carbide_dust / silicon_carbide_dust「只换色、轮廓不动」是相反情形。色阶从
  `silicon_carbide_dust` 读，也就是**本脚本自己写的另一行产物**，所以加了两道新闸：
  `Test-Palette` 逐档比对硬编码 `$ExpectPalette`（`07090C 0E1216 14171A 1E2024 2A2C30 38383C
  48464A 4F4E52`），`$ExpectWhite` 钉死白模的 86 opaque / 8 色 —— 后者是别人（`port-plates.ps1`）
  拥有的文件，它若换了板形这里立刻 abort 而不是悄悄画到另一个轮廓上。
  252 B / 97 px / 7 色 → **242 B / 86 px / 8 色 MD5 `B475CC68741497EC021FE599F1757C0E`**，调色板
  `07090C 0B0E11 0F1317 14171A 1D1F23 202226 3A393D 4F4E52`，亮度 `8.79 .. 78.50`。
  用 Pillow 独立复算 White()：**`differing=0/256`**、alpha 对白模 **`mismatch=0/256`**、
  输出亮度序 **`inversions=0`**。**踩了新坑并写进 AGENT.md**：PowerShell 的 `continue` 在
  `switch` 里只跳出 `switch`、不是跳出外层 `foreach`，旧版每个错误分支都写 `$problems++; continue`
  于是「源缺失」的行会继续往下写文件；改成 `$failed`/`$why` + `break` 出 `switch`、循环顶部统一
  `if ($failed) { ...; continue }`。验证：全表 3 件 0 problems 合计 752 B，幂等 `same=3 changed=0`，
  `-Restore -Name silicon_carbide_plate` 往返还原 252 B 后重跑一致；`gradlew.bat build`
  BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，Files 1744 / PNGs 1339 /
  JSONs 247，唯一警告仍是 gravichestplate（本件写 `src/`，不进包内统计，故数字不动）。
  AGENT.md 的「smfcore 自家单品」小节补 `White` 口径、三行表、白模四版本辨析与 `switch`/`continue`
  陷阱，并把 Mode 清单从五种改成六种。
  游戏内观感待用户自测（禁 runClient）。
- 03:58 `smfcore:silicon_carbide_slab` 按 aluminum 白模 + silicon_carbide_plate 色阶重绘
  用户原话（m04277）：“smfcore:silicon_carbide_slab - modern_industrialization:aluminum_plate白模
  smfcore:silicon_carbide_plate配色”。走 `port-smfcore-items.ps1` 的 `White` 模式，`$Table` 加第四行
  `'silicon_carbide_slab' = @{ Mode='White'; White='aluminum_plate.png'; Palette='silicon_carbide_plate.png'; Dir='item' }`。
  这是第一次把**本脚本自己上一行的产物**当色阶源，于是把单个 `$ExpectPalette` 换成 `$ExpectRamps`
  两张表（dust 与 plate 各一张），`Test-Palette` 改成按 `Palette` 文件名剥扩展名后查表 —— 查不到即
  throw（`@($null).Count == 1`，不先判定就会把「查不到」误报成「期望 1 档」）。
  取证要点：`aluminum_plate` 与 `cadmium_plate` **都是 86 px / 8 色**，只比计数分不出谁是谁；实测
  两者掩码差 `6 / 256` 格（只有 aluminum 有的 `(8,12) (9,12) (11,11)`，只有 cadmium 有的
  `(5,5) (6,5) (8,4)`，全在右上尖与左上肩）。分别对应格雷 `dull/plate.png`（md5 `9C75C736…`）与
  `shiny/plate.png`（md5 `464F36C1…`）。所以 `$ExpectWhite` 从「一组计数」改成「按文件名给
  Opaque/Colours/Mask 三件」，写错白模立刻 abort。
  结果：原画 381 B / 124 px 居中八边形 / 7 色 → **234 B / 86 px / 8 色 MD5
  `FB6C87A9A635AC4B2271DBE112CC000A`**，色阶 `07090C 0C1013 0D1114 111518 171A1D 1E2024 27282C
  4F4E52`（只有首尾两档等于 plate 的端点，中间 6 档由 aluminum 白模自身明暗插值而来），亮度
  `8.79 .. 78.50`，轮廓逐格变 `42 / 256`。
  验证：全表 4 件 0 problems 合计 986 B，幂等 `same=4 changed=0`；`-Restore -Name silicon_carbide_slab`
  往返还原 381 B / MD5 `18FFED88…` 后重跑一致；Pillow 独立复算 `differing=0/86` / `maxDelta=0` /
  alpha 对白模 `mismatch=0/256` / `inversions=0`；`gradlew.bat build` BUILD SUCCESSFUL；
  `validate-gt-pack.ps1` **VALIDATION PASSED**，Files 1744 / PNGs 1339 / JSONs 247，唯一警告仍是
  gravichestplate（本件写 `src/`，不进包内统计，故数字不动）。
  slab 与 plate 掩码只差 6 格（`dull` vs `shiny`），两者不同形是两次请求各自点名白模的结果，不是笔误。
  游戏内观感待用户自测（禁 runClient）。
- 04:38 `smfcore:talonite_dust` 1:1:1 融合（`tools/port-smfcore-items.ps1` 的 Blend 从二源改成 N 源）
  口径：用户点名 `smfcore:tungsten_carbide_dust + smfcore:cobalt_dust + modern_industrialization:nickel_dust`
  等份融合。三源分处两棵树（smfcore 自己的 item 目录 / 包内 MI 目录），所以 Blend 的输入从 `A`/`B` 两个
  固定槽改成 `Sources` 数组，每项写 `root:file`（`mi` = 包内 MI，`mod` = smfcore 自己的），配套
  `Resolve-SourcePath` / `ConvertTo-SourceLabel` 两个解析器；`Assert-SameMask` 与 `Get-Blended` 都从
  「两个 Bitmap 参数」改成「一个 Bitmap 数组」，1:1 与 1:1:1 走同一条代码路径（`silicon_carbide_dust`
  的产物字节未变，见下）。三源与 talonite 原画**共用同一张 88 px 灰尘掩码**（md5 `0EBD2C06…`），所以
  轮廓不动只换色；三源亮度秩 `mismatches=0/88`、8 档一一配对且每档像素数相同（17/14/19/3/9/18/5/3），
  逐像素平均 ≡ 色阶逐档平均，没有口径歧义。
  结果：428 B / 88 px / **48 色手绘紫红** → **255 B / 88 px / 8 色 MD5 `435B9FBEF710053ECD39281A0A0EFD28`**，
  色阶 `100E14x17 1F1D2Bx14 272538x19 363552x3 484871x9 5C5D93x18 7274BAx5 7F80CEx3`。
  新增闸：`$ExpectRamps` 从 2 条扩到 6 条（补 `tungsten_carbide_dust` / `cobalt_dust` / `nickel_dust` /
  `carbon_dust` / `silicon_dust`），Blend 的**每个**输入写盘前都过 `Test-Palette` —— `cobalt_dust` 归
  `port-smfcore-cobalt.ps1`、`nickel_dust` 归 `port-dusts.ps1`，上游被重绘要在这里炸掉而不是悄悄挪色。
  同时把 `Test-Palette` 的报错从「the silicon carbide ramp drifted」改成按 key 拼（「the 'nickel_dust'
  ramp drifted」），否则 talonite 报错时会指向无关的图。
  验证：全表 5 件 0 problems 合计 1241 B；幂等 `changed=0`（连跑两次 SHA256 全等）；Pillow 独立复算
  `differing=0/256` / `maxDelta=0` / `unexpected-opaque=0` / 四掩码全等；备份
  `%TEMP%\port-smfcore-items-before\src\main\resources\assets\smfcore\textures\item\`（428 B）；
  `gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，Files 1744 / PNGs
  1339 / JSONs 247，唯一警告仍是 gravichestplate（本件写 `src/`，不进包内统计）。
  游戏内观感待用户自测（禁 runClient）。
- 04:53 `smfcore:talonite_plate` 按 cobalt_plate 白模 + talonite_dust 色阶重绘（`tools/port-smfcore-items.ps1`
  的第六行，`White` 模式；不新建脚本）。用户原话（m04511）：“smfcore:talonite_plate -
  smfcore:cobalt_plate白模smfcore:talonite_dust配色”。**这是第一个两头都在模组自己树里的 `White`**
  —— 白模 `mod:cobalt_plate.png`（`port-smfcore-cobalt.ps1` 的 `Down` 产物，237 B / 87 px / 7 色
  `0B0B1E 15153C 232368 2E2E8C 3A3AB4 4747DF 8F8FF9`，掩码 md5 `D066D5EF…`），色阶
  `mod:talonite_dust.png`（上一轮 Blend 产物，8 色 `100E14 1F1D2B 272538 363552 484871 5C5D93
  7274BA 7F80CE`），两边都是本树文件，所以 `root:` 前缀不是 Blend 专用、White 也照写。
  `$ExpectWhite` 每条除 `Opaque`/`Colours`/`Mask` 外**新增 `Ramp`**：白模同时供明暗，它若被重绘
  （形状一像素不变、只换色阶）会悄悄重排下游明暗，掩码检查看不出来 —— 现在三张白模的色阶都逐档钉住；
  表 key 改成**带 `root:` 前缀的完整 spec**，`mi:cobalt_plate.png` 与 `mod:cobalt_plate.png` 若并存也分得清。
  结果：288 B / 97 px 菱形 / 7 色 → **236 B / 87 px / 7 色 MD5 `EEBC2E6F48EEB6A82E4BC83C98C9F321`**，
  色阶 `100E14x9 191721x20 222030x5 282639x11 32314Cx19 3F3F62x12 7F80CEx11`，亮度 `12.37 .. 150.65`
  （与白模同范围）；只有首尾 `100E14` / `7F80CE` 与 dust 端点重合，中间 5 档由白模明暗**线性插值**而来
  —— 取秩会把明暗量化成平档，这是本脚本一贯口径。轮廓是动的（97 px 菱形 → 87 px 格雷板形；
  `mod:cobalt_plate` 的 87 px 掩码与包内 `iron_plate` 逐字符相同，与 silicon carbide 那两件 86 px
  差 6–7 格，是白模点名的结果不是笔误）。
  验证：全表 6 件 0 problems 合计 1477 B；幂等 `changed=0`；`-Restore -Name talonite_plate` 往返还原
  288 B 后重跑回到 236 B / `EEBC2E6F…`；Pillow 独立复算 `differing=0/256` / `maxDelta=0` /
  alpha 对白模 `mismatch=0/256` / `unexpected-opaque=0` / 白模 7 色阶 → 输出 `conflicts=0`；
  备份 `%TEMP%\port-smfcore-items-before\src\main\resources\assets\smfcore\textures\item\`（6 件）；
  `gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，Files 1744 /
  PNGs 1339 / JSONs 247，唯一警告仍是 gravichestplate（本件写 `src/`，不进包内统计，故数字不动）。
  AGENT.md 的「smfcore 自家单品」小节改六行表、`$ExpectRamps` 八张表、`$ExpectWhite` 带 `Ramp` 的理由、
  「白模优先取包内那张、talonite 反过来点名 mod:cobalt_plate」、以及 `switch`/`continue` 与
  `@($null).Count == 1` 两条陷阱的实测引用。
  游戏内观感待用户自测（禁 runClient）。
- 05:02 `smfcore:talonite_drill_head` 按 aluminum_drill_head 白模 + talonite_dust 色阶重绘
  （`tools/port-smfcore-items.ps1` 第七行，`White` 模式；不新建脚本、不新建颜色表）。
  用户原话（m04613）：“smfcore:talonite_drill_head - modern_industrialization:aluminum_drill_head
  白模smfcore:talonite_dust配色”。白模 = 包内 `mi:aluminum_drill_head.png`（262 B / 88 px 斜立尖楔 /
  8 色 `19332E 294D49 2E5151 396165 47737C 568596 6596AF 6FA4C0` / 掩码 md5 `AF9EFD36…`，
  是 `port-drill-heads.ps1` 的 `gt` 模式产物，源自 `.refer/.../gtceu/aluminium_drill_head.png`
  1071 B 干净 8× 放大，本脚本只读）；色阶 = `mod:talonite_dust.png` 8 色
  `100E14 1F1D2B 272538 363552 484871 5C5D93 7274BA 7F80CE`（上一轮 Blend 产物，复用 `$ExpectRamps`
  里已钉的那条，八张表不变）。
  **必须单列一条 `$ExpectWhite`，不能借 aluminum_plate 那条**：同是铝合金、同是 8 档、前 7 档逐档相同，
  但末档不同（钻头 `6FA4C0` / 板 `8CB4C9`），轮廓也不同（88 px `AF9EFD36…` vs 86 px `9C75C736…`）
  —— 借了会把板的末档明暗和轮廓一起带错，而掩码 md5 与 Ramp 两道闸正是为此存在。
  结果：264 B / 86 px **横躺**平口楔 / 7 色 → **265 B / 88 px / 8 色 MD5 `E126DE49DCFEFF9E621C05D69CEEE0BC`**，
  色阶 `100E14x9 232132x13 262436x17 33324Cx15 46466Ex14 5D5E95x11 7476BDx7 7F80CEx2`，
  亮度 `14.86 .. 133.42`（白模 `45.11 .. 154.75`）。**轮廓这次动得最多**：原画是横躺平口楔
  （`...############.` 起、左边齐平），格雷钻头是斜立尖楔（`..###...` 起、左上尖右上斜），
  逐格差 `60 / 256`（前几件是 33 / 42）。白模 8 档与色阶 8 档按亮度单调插值、不合并档位，
  所以输出的每档像素数与白模**逐档相同**（9/13/17/15/14/11/7/2）。
  验证：全表 7 件 0 problems 合计 1742 B；幂等连跑两次 `changed=0`；`-Restore -Name talonite_drill_head`
  往返还原 264 B 后重跑回到 265 B / `E126DE49…`；Pillow 独立复算 `differing=0/256`、`maxDelta=0`、
  alpha 对白模 `mismatch=0/256`、`unexpected-opaque=0`、亮度序 `inversions=0`；
  item model `src/main/resources/assets/smfcore/models/item/talonite_drill_head.json` 是单 `layer0`
  的 `minecraft:item/generated`（113 B），JSON 零改动；备份
  `%TEMP%\port-smfcore-items-before\src\main\resources\assets\smfcore\textures\item\`（现 7 件）；
  `gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files 1744 / PNGs 1339 / JSONs 247，唯一警告仍是 gravichestplate（本件写 `src/`，不进包内统计）。
  AGENT.md 的「smfcore 自家单品」小节改七行表、「同一个材料、不同轮廓就要分开钉」、
  「白模优先取包内那张」补 drill_head 与 `port-drill-heads.ps1` 的出处、四张白模的 `Ramp` 清单、
  轮廓变更清单加钻头的 `60 / 256`、实跑段 7 件与全部 MD5。
  游戏内观感待用户自测（禁 runClient）。
- 06:05 `smfcore:talonite_drill` 按 aluminum_drill 白模 + talonite_drill_head 刀头配色重绘
  （`tools/port-smfcore-items.ps1` 第八行，**新增 `Bit` 模式**；不新建脚本）。
  用户原话（m04670）：“smfcore:talonite_drill - modern_industrialization:aluminum_drill
  白模smfcore:talonite_drill_head钻头部分配色”。
  **为什么必须新开一种 Mode**（本脚本内第四种：`Down`/`Blend`/`White`/**`Bit`**）：`White` 会把整张白模染成一种色相，而钻头的 32 px 钢制杆身
  本来就该保持 MI 自己的灰 —— 用户点名的是「钻头部分配色」，也就是 `port-drills.ps1`
  对包内 7 把 MI 钻头做的那件事（只换尖端刀头）。`Bit` = `White` 的局部版：
  刀头（lobe）内按白模明暗插值重绘，lobe 外逐字节照抄（连 alpha）。
  白模 = 包内 `mi:aluminum_drill.png`（491 B / 101 px / 77 色 / 掩码 `76404F5CE0AFEC4B23DDD9315AC9C26B`，
  是 `port-drills.ps1` 的产物，已被它镜像成朝左上，本脚本**不再额外镜像**）。
  刀头掩码现算：`chroma = max-min > 25` ⇒ **69 px / mask `138411783855192AF43D0D0D27E025E9`**
  （复刻 `port-drills.ps1` 的 chroma 口径；那把脚本对 7 张 jar 源取并集建 lobe，
  实测 aluminum/bronze/copper/titanium 4/7 与并集口径逐字节 EXACT，
  gold 68 px / stainless_steel 45 px / steel 0 px 因各自 chroma 分布不同而不等 ——
  并集抹平的正是这种差异，所以单张图只能现算，不能抄那个 69 的常数）。
  色阶 = `mod:talonite_drill_head.png` 8 色 `100E14 232132 262436 33324C 46466E 5D5E95 7476BD 7F80CE`
  （上一轮 `White` 产物，复用 `$ExpectRamps` 里已钉的那条）。
  两个非显然的细节：① lobe 内 alpha **用白模自己的 `$c.A` 而非 255** —— lobe 里有一个
  alpha=27 的软边像素 `(0,2)`，涂成 255 会多一块硬角；② 杆身那 32 px 里有 alpha=253 的，
  照抄时 alpha 也要一起抄。
  结果：321 B / 100 px **竖条** / 11 色手绘紫（`1D1323 … DACDE3`，与钻头形状毫无关系）→
  **448 B / 101 px / 59 色 MD5 `16DB805222A905B5E3A84F45175ABCFD`**；59 色 = 69 px lobe 插值出的
  27 个紫档（`100E14 … 7F80CE` 区间内） + 32 px 杆身原封不动的 28 个铝灰。
  lobe 亮度在 lobe 区间内归一化，`45.1114 .. 154.7538`（由 `$ExpectBit` 钉住，漂移即 abort），
  白模 77 档完整 `Ramp` 也钉在 `$ExpectWhite`（77 档亮度无并列，min gap 0.0066，
  所以整张表就是一份指纹；它与 `mi:aluminum_plate` 的 8 档同属铝色系但绝不互借）。
  验证：全表 8 件 0 problems 合计 2190 B；幂等连跑三次 SHA256
  `AC3D5C846F2102E09E4456B926AF8DC4A6D2169D662EED02D100492C36E8F20C`；
  `-Restore -Name talonite_drill` 往返还原 321 B / `B23A14B443407D51B75D5D3EB990761A`
  后重跑回到 448 B / `16DB8052…`；Pillow 独立复算（`%TEMP%\port-smfcore-drill\verify.py`）
  `alpha identical to white -> True`、`shank byte-identical -> True (32 px)`、
  `shank alpha kept -> [253, 255]`、`lobe alpha preserved -> True [27, 255]`、
  `lobe px still carrying alu colour: 0`、`lobe luminance inversions 0`
  （lobe 与杆身色相不重叠，这条是独立证据不是自证）；
  item model `models/item/talonite_drill.json` 是单 `layer0` 的 `minecraft:item/generated`（108 B），
  JSON 零改动；备份 `%TEMP%\port-smfcore-items-before\src\main\resources\assets\smfcore\textures\item\`
  （现 8 件）+ 额外留一份 `%TEMP%\port-smfcore-drill-before\...\talonite_drill.png`（321 B）；
  `gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files 1744 / PNGs 1339 / JSONs 247，唯一警告仍是 gravichestplate（本件写 `src/`，不进包内统计）。
  AGENT.md 改：Mode 清单六种→**七种**（加 `Bit`）、八行表、`$ExpectRamps` 九张、`$ExpectWhite` 补
  `mi:aluminum_drill` 77 档、新增「`Bit` 是 `White` 的局部版」整段、陷阱节加
  「函数返回多值要返回 hashtable 不要返回数组」（`Get-BitMask` 的 `Count` 会被数组展开吃掉）。
  游戏内观感待用户自测（禁 runClient）。
- 13:25 `smfcore:electric_fritting_furnace` 换装格雷合金高炉特化面 + 换壳（用户 m04835 三件事，
  新建 `tools/build-fritting-face.ps1`，不改任何已有 port 脚本）：
  ①**只移植机器特化面，不移植格雷机壳**——源取 `.refer/GregTech-Modern-1.21/src/main/resources/
  assets/gtceu/textures/block/multiblock/gcym/blast_alloy_smelter/`（`GregTech_Refreshed_v0.7_Modern`
  里**没有这套图**，MISSING）：`overlay_front.png` 5718 B `5BA676BE…` 134 px / 52 色 +
  `overlay_front_emissive.png` 219 B `74613D1A…` 18 px，`overlay_front_active.png` 16×48 10058 B
  `457B96DB…` 三帧各 134 px + `overlay_front_active_emissive.png` 312 B `B4F324B0…` 每帧 23 px。
  `overlay_front_paused(_emissive)` **不移植**：MI 的 `MachineUnbakedModel$OverlaysJson` 27 个槽位里
  根本没有 paused 字段（0 front / 1 front_active / … / 24 output / 25 item_auto / 26 fluid_auto）。
  ②**MI 的 overlay 没有自发光通路**：`ModelHelper.bakeSprite` 四顶点恒白 + `setLight(0)`，所以格雷的
  `_emissive` 第二层只能**合成进贴图**（与 `build-fusion-reactor.ps1` 同一手法），idle 18 px、
  active 每帧 23 px 全部落在 plate 轮廓内（越界 0），且**这 18/69 个发光像素的 RGB 与底下 plate
  逐像素相同**（identical=18/18、23/23 ×3、differs=0）⇒ 合成不新增颜色：idle 输出仍是 52 色，
  三帧仍各 65 色。这与「发光靠自己变亮」的直觉相反，是格雷把亮色直接烘进 plate 的结果。
  ③**结构成员 `a` 换壳**：`ElectricFrittingFurnaceBlockEntity.shapeForCoil` 的
  `SimpleMember.forBlockId(MI.id("heatproof_machine_casing"))` → `SimpleMember.forBlock(
  SMFBlocks.HIGH_TEMPERATURE_SMELTING_MACHINE_CASING)`；同一处 `ShapeTemplate.LayeredBuilder` 的
  hatch casing 也从 `MachineCasings.HEATPROOF` 换成 `MachineCasings.get(SMFCore.id(CASING_ID))`
  （casing 只决定成型后 hatch 的 `link` casing，不影响成员匹配，但 hatch 面板要与墙同材质）。
  ④**控制器底壳改尊重新外壳**：`models/block/electric_fritting_furnace.json` 的
  `"casing": "heatproof_machine_casing"` → `"casing": "smfcore:high_temperature_smelting_machine_casing"`
  （`MachineCasings.get(String)` 走 `ResourceLocation.parse`，带命名空间的全 id 可直接当 casing 名），
  并新建 `src/main/resources/assets/smfcore/models/machine_casing/high_temperature_smelting_machine_casing.json`
  = `{"block":"smfcore:high_temperature_smelting_machine_casing","loader":"modern_industrialization:use_block_model"}`
  —— MI 按 `casing.key.withPath(p -> "machine_casing/" + p)` 找壳模型，**没有这个文件就
  `Machine casing model "…" does not exist.` 崩**。用 `use_block_model` 而非直声明 `smfcore:gt_ctm`，
  是为了让壳走该方块自己的 blockstate 模型（已是 gt_ctm），且 `BakedModelWrapper` 逐方法转发，
  CTM 与 ModelData 都照传。
  **必须先注册 imitation**：`MachineCasings.get` 对未注册 key 直接抛，所以
  `SMFMachines.init()` 里两个 `createBlockImitation`（本件 + 原有 nonconducting）上移到
  第一个 shape 构建之前；`ShapeTemplate` 在 `SHAPE_VARIANTS` 初始化时就持有 `MachineCasing`。
  配方两处（`data/smfcore/recipe/electric_fritting_furnace{,_assembler}.json`）用户未点名，**未动**。
  实跑：idle **448 B md5 `E955E2074CD08596C360094CFFF39137`**、active **530 B
  `CED0DDD032E8F6C06F77F96DE562EC2D`**（3 帧×16 行，mcmeta `{"animation":{"frametime":16}}` 45 B，
  沿用格雷自己的 16 tick）、控制器 model 521 B、壳 model 121 B；写进包内新目录
  `assets/smfcore/textures/block/machines/electric_fritting_furnace/`（脚本自建，原不存在）。
  幂等 `changed=0`（连跑两次 SHA256）；`-Restore` 往返：三个 pack 文件与壳 model **被删除**
  （manifest 记 absent）、控制器 model 还原 497 B / `7F56440F…`，重跑后字节完全一致。
  **备份逻辑这轮返工过**：原来按需 `Copy-Item` 备份，可 pack 那三个文件首跑前并不存在 ⇒ 什么都不备份，
  第二次运行反而把脚本刚产出的新图当「原件」存下，`-Restore` 变成空转。现在改成首跑前落
  `%TEMP%\fritting-face-before\manifest.tsv`（`root<TAB>rel<TAB>present|absent<TAB>md5`），
  `-Restore` 按 manifest 决定「还原」还是「删除」；`-WhatIf` 不碰备份根。
  `gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files **1747** / PNGs **1341** / JSONs 247（+3 文件 +2 PNG，均来自本件），唯一警告仍是 gravichestplate。
  另：`tools/build-gt-pack.ps1` 的 `[post]` 追加 `build-fritting-face.ps1`（`-Clean` 会抹掉那三个
  pack 文件；两个 model 在 `src/` 下不受影响）⇒ 数组 50 → **51 条**（21 build-* + 2 其它 + 28 port-*）。
  `build-gt-ctm-casing.ps1` 的 `high_temperature_smelting_machine_casing` 表项**不需要改**：
  它只在 `IsMachineCasing = $true` 时才写/校验 `models/machine_casing`，本件是 `$false` 且由本脚本
  自己写那一份，单独跑 `-Name high_temperature_smelting_machine_casing` 实测通过（blockstate 107 B /
  model 315 B / 贴图 2283 B `5ED54955…` / 0 文件删除）。
  游戏内观感待用户自测（禁 runClient）。
- 14:27 `smfcore:large_chemical_bath` 换装格雷大型化学浸洗机特化面（用户 m05505「仅特化面」，
  新建 `tools/build-chemical-bath-face.ps1`，不改任何已有脚本）：
  **取证关键点：格雷 24 个 gcym 多方块共用同一套 6 张特化面**——把 `.refer/GregTech-Modern-1.21/
  src/main/resources/assets/gtceu/textures/block/multiblock/gcym/` 下 24 个目录的
  `overlay_front.png` / `_emissive` / `_active` / `_active_emissive` / `_paused` / `_paused_emissive`
  逐文件取 MD5，**每一张都只有 1 个不同哈希**（5718 B `5BA676BE…` / 219 B `74613D1A…` /
  10058 B `457B96DB…` / 312 B `B4F324B0…` / 571 B `CD68D4E0…` / 569 B `FF79D391…`），
  也就是格雷把这套控制面板复用到整个 gcym 系列；因此本件与我上一轮给烧结炉移植的是**同一批字节**，
  产出 PNG 与 mcmeta 与 `electric_fritting_furnace` **逐一字节相同**（448 B `E955E207…` /
  530 B `CED0DDD0…` / 45 B `BB3E74F4…`），两脚本仍分开各管自己的目录。
  **本件不需要改任何 JSON**：`models/block/large_chemical_bath.json` 早已声明
  `"casing": "modern_industrialization:clean_stainless_steel_machine_casing"` +
  `default_overlays.front`/`front_active` → `smfcore:block/machines/large_chemical_bath/overlay_front(_active)`，
  所以只要在包里供上这两张 sprite，移植就完成了。脚本**只读**该 model（校验它仍指这两张、
  `loader` 仍 `modern_industrialization:machine`、casing 仍是 MI 的 clean stainless、且不含任何
  `gtceu:` 字样——含了就说明有人开始连壳一起抄），写完再读一次证明**逐字节未变**。
  与烧结炉的差别只在这一点：烧结炉那次要把 `"casing"` 从 `heatproof_machine_casing` 换成
  `smfcore:high_temperature_smelting_machine_casing` 并新建 machine_casing 模型，本件**只换面**。
  口径照旧：MI 的 `ModelHelper.bakeSprite` 恒白顶点 + `setLight(0)`，没有自发光通路，
  `_emissive` 只能 source-over 合进贴图；这套图 18/23×3 个发光像素 RGB 与底下 plate 逐像素相同
  （differs=0），故合成不新增颜色（idle 52 色、三帧各 65 色）；`overlay_front_paused` 不移植
  （MI 的 27 个 overlay 槽位无 paused）；mcmeta 只写 `frametime: 16`（格雷原帧序 `[0,1,2]` 是恒等序）。
  实跑：idle **448 B `E955E2074CD08596C360094CFFF39137`**（134 px / 52 色）、active **530 B
  `CED0DDD032E8F6C06F77F96DE562EC2D`**（16×48，三帧 134 px / 65 色）、mcmeta 45 B，写进包内新目录
  `assets/smfcore/textures/block/machines/large_chemical_bath/`；model 521 B 未变。
  幂等 `idempotent over 3: YES (0 changed)`（连跑两次 SHA256）；`-Restore` 往返：三件 **被删除**
  （manifest 记 absent）且**空目录一并清掉**（第一版只删文件留下空 husk，实测后补了 pruning）。
  备份 `%TEMP%\chemical-bath-face-before\manifest.tsv`（首跑前落盘，`-WhatIf` 不碰备份根）。
  Pillow 独立复算：idle 与三帧 `differing=0 / maxDelta=0`；silhouette `plate=134 output=134 symdiff=0`。
  **未动 mod 自带的旧面**（`src/.../large_chemical_bath/overlay_front.png` 265 B / 120 px，
  `overlay_front_active.png` 744 B / 16×96 **且无 mcmeta** —— 六帧被 MI 当成一张压扁的 sprite 采样，
  是这个回退面自身早就存在的缺陷；本件走包覆盖，与该缺陷无关，故不触碰）。
  `gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files **1750** / PNGs **1343** / JSONs 247（较上轮 1747/1341 各 +3 文件 +2 PNG，均来自本件；
  translucency 检查数 9 → **11**、animation metadata 仍 56 条），唯一警告仍是 gravichestplate。
  `tools/build-gt-pack.ps1` 的 `[post]` 追加 `build-chemical-bath-face.ps1`（`-Clean` 会抹掉那三件）
  ⇒ 数组 51 → **52 条**（22 build-* + 2 其它 + 28 port-*）。
  游戏内观感待用户自测（禁 runClient）。

## 2026-11-16

- 19:40 `smfcore:cryogenic_fractionation_tower` 换装格雷大型蒸馏塔特化面（用户 m05595「仅特化面」，
  新建 `tools/build-cryo-tower-face.ps1`），并由此发现并修掉 fritting / bath 两个脚本里同一个**真 bug**：
  **两层都动，每一帧必须配自己那一帧的底板**。
  ①面移植本身不改任何 JSON：`models/block/cryogenic_fractionation_tower.json` 早已声明 `"loader":
  "modern_industrialization:machine"` + `front`/`front_active` → 包内两张 sprite，供上图即完成
  （与 chemical bath 同型，与 fritting 不同型）。该 model 随后在 19:52 那条里被单独改过壳体，
  534 B `6D749251894CA1DA76CD5C2115038C16` → 530 B `AD40CDE3C68A8AACF1B591AD486E444A`。
  源取 `.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/multiblock/gcym/
  large_distillery/`，六张图与 alloy blast smelter 那套**哈希全等**（GT 24 个 gcym 多方块共用一块面板）；
  `.refer/GregTech_Refreshed_v0.7_Modern` 里没有 gcym 面，MISSING。
  ②**帧配对 bug（本任务核心发现）**：`overlay_front_active.png` 是 **16×48 三帧条**，
  `overlay_front_active_emissive.png` 也是。旧 `New-Composite` 一律取 `$Plate.GetPixel($x,$y)`（第 0 帧）
  去合成每一帧的发光 ⇒ 第 1、2 帧变成「第 0 帧的底板 + 第 1、2 帧的光」，**只有 5 个像素在动**，
  截图看不出、其它所有校验都过得去。Pillow 实测：产物与正确复算差 **48 px / maxDelta 93**；
  逐帧分解「底板用自己那帧」= `[0, 22, 26]`，而实际发出的「底板用第 0 帧」= `[0, 0, 0]`。
  修法：`$plateRow = if ($Plate.Height -eq 16) { $y } else { ($FrameIndex * 16) + $y }`，
  并把「三帧不得相同」的弱闸换成**运动下限 `$MinFrameDelta = 20`**（GT 真实值 27/31 px 不同），
  低于即 throw。对照：`build-fusion-reactor.ps1` 无此 bug —— 它底板 16×16、只有 emissive 是 16×64 条。
  三个脚本同步改（`build-fritting-face.ps1` / `build-chemical-bath-face.ps1` / `build-cryo-tower-face.ps1`），
  头部注释都加了同一段说明。
  ③**三台机器的 active 条从 530 B `CED0DDD0…` 全部变成 666 B `508C884E…`**（上两条 13:25 与 14:27 记的
  530 B 已被本条取代；idle 448 B `E955E207…` 与 mcmeta 45 B `BB3E74F4…` 不受影响）；三目录
  `distinct md5 = 1`。Pillow 独立复算三机：idle `differing=0`、active `differing=0`、
  motion `[27, 31]`（与 GT 底板逐像素一致）；色数 idle 52 / 三帧 **65、67、66**。
  ④本件额外守 mod 自己的回退面：`src/.../cryogenic_fractionation_tower/overlay_front.png`
  （**26886 B，其中 26488 B 是 iTXt 元数据**，像素只是 156 px 实心块 / 14 色）与
  `overlay_front_active.png`（433 B / 156 px / 15 色 / **无 mcmeta**），写盘前后取 MD5
  `8B73487AB76B`、`43DBF6B57883` 比对，变了即报错——那是包覆盖掉的回退面，不是本件的活。
  ⑤幂等：三个脚本各 `idempotent=True`；`-Restore` 往返：三件 removed（manifest 记 absent）+
  **空目录 pruning**（`dir exists after restore: False`），manifest
  `%TEMP%\cryo-tower-face-before\manifest.tsv`。脚本 613 行 / 31 777 B / 纯 ASCII / 无 BOM / 纯 LF。
  ⑥`[post]` 追加 `build-cryo-tower-face.ps1`（`-Clean` 会抹掉那三件）⇒ 数组 52 → **53 条**
  （23 build-* + 2 其它 + 28 port-*）。
  收尾：`gradlew.bat build` BUILD SUCCESSFUL；`validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files **1753** / PNGs **1345** / JSONs 247（较上轮 1750/1343 各 +3 文件 +2 PNG），
  translucency 检查 11 → **13**、animation metadata 仍 56 条，唯一警告仍是 gravichestplate。
  游戏内观感待用户自测（禁 runClient）。


- 19:52 `smfcore:cryogenic_fractionation_tower` 控制器外壳从 `solid_titanium_machine_casing` 改为
  **`modern_industrialization:frostproof_machine_casing`**（用户 m05875）：
  改 `src/main/resources/assets/smfcore/models/block/cryogenic_fractionation_tower.json` 的
  `"casing"` 一行，534 B `6D749251894CA1DA76CD5C2115038C16` → **530 B
  `AD40CDE3C68A8AACF1B591AD486E444A`**；`default_overlays` 五个键与 `"loader"` 逐字节不变。
  **动机（结构一致性）**：`CryogenicFractionationTowerBlockEntity` 一直用
  `MachineCasings.FROSTPROOF` 当 hatch casing、并用
  `SimpleMember.forBlockId(MI.id("frostproof_machine_casing"))` 匹配成员 `'a'`/`'d'`，
  所以本件改之前控制器是全塔唯一穿别的面板的那块。`MachineCasings.FROSTPROOF` =
  `createBlockImitation(MI.id("frostproof_machine_casing"), () -> MIMaterials.ALUMINUM
  .getPart(MIParts.MACHINE_CASING_SPECIAL).asBlock())`（`MachineCasings.java:64-65`），
  壳体模型 `assets/modern_industrialization/models/machine_casing/frostproof_machine_casing.json`
  （321 B / `smfcore:gt_ctm`）**本来就存在**——由 `build-gt-ctm-casing.ps1` 产出，其表项已钉
  `GtBase = block/casings/solid/machine_casing_frost_proof`、`BaseMd5 = 1873DE11…`、
  `SheetMd5 = C3FC864A…`、`IsMachineCasing = $true`，故**无需新建任何 JSON**；
  重跑 `build-gt-ctm-casing.ps1 -Name frostproof_machine_casing` 复验通过（machine 321 B /
  blockstate 109 B / fallback 395 B `1873DE11…` / 删除 0 文件）。
  `tools/build-cryo-tower-face.ps1` 同步改 `$ModelCasing` 常量与头部注释，它的只读守卫继续钉住
  这一行（casing 被改回去或改成 `gtceu:` 都会 throw）；再跑一次：三件 PNG/mcmeta
  `448 B E955E207…` / `666 B 508C884E…` / `45 B BB3E74F4…` 全部不变，
  `model 530 B unchanged`，mod 回退面 `8B73487AB76B` / `43DBF6B57883` 未动。
  未动：两个配方仍用 `turbo_machine_hull` / `distillery`，`data/` 下无任何文件提到这两种 casing。
  收尾：`gradlew.bat build` BUILD SUCCESSFUL（新 casing 已进 `build/resources` 与
  `smfcore-1.0.0.jar` 的 `assets/smfcore/models/block/cryogenic_fractionation_tower.json`）；
  `validate-gt-pack.ps1` **VALIDATION PASSED**，Files 1753 / PNGs 1345 / JSONs 247（本件写 `src/`，
  不进包内统计，故数字与上条一致），唯一警告仍是 gravichestplate。
  游戏内观感待用户自测（禁 runClient）。


## 2026-11-17

- 08:09 `AGENT.md` 新增「多方块结构参考」整节（第 77-165 行）并在 `.refer 文件夹说明` 补两行：
  `.refer/GT5-Unofficial-5.09.54.265`（GT tag 5.09.54.265 完整源码解包，3375 java / 15224 resources /
  75.8 MB）与 `.refer/gt-multiblock-structures`（350 个结构定义 + 62 份手工文档）。
  用户 m01905 要求「把引用加入 AGENT.md 并说明使用方法」，故整节按「两个目录各管什么 →
  归档目录怎么读 → 查一台机器的标准四步 → 三条必须记住的坑 → 重新生成命令」组织。
  同轮还改了「新会话开场」模板（加一行指向 INDEX.md 与源码目录）。
  **动机**：此前 GT 结构语义（`[c][b][a]` 下标序、tooltip 只影响显示）只在 `.refer` 内部 README 里，
  新会话不读就必然凭直觉猜错，最典型的是 `MTELargeBoiler` 与 `MTELargeBoilerBase` 的 a/c 互换。
- 08:04 修掉 `tools/extract_structures.py` 的 `--src` 分支缺陷：它只有一遍扫描，没有像 `--zip` 分支那样
  先建跨类 `String[][]` 常量索引，导致形状引用了别的类的常量时退化成 0×0×0 —— 实测 **17 条**受影响
  （`MTEForgeOfGods` 8 个 piece 全为 0、`MTELargeHadronCollider` 5 个、`AntimatterForge` /
  `AntimatterGenerator` / `MTENanochipAssemblyComplex` / `MTEPurificationPlant` 各 1）。
  改为与 zip 分支同一套两遍扫描（先收集 `(abs_path, rel, stem)` 再建 `globals_index` 再解析）。
  修后 `--src` 与 `--zip` 的 `structures.json` **逐条完全一致**（350/350，diff 为 0），耗时 19.7 秒。
- 08:06 `tools/verify_orientation.py` 加 `--src` 参数（原来只收 `--zip`）。`--src` 按 `st["source"]`
  相对路径直接拼；找不到时退化到按文件名在 src_root 下找。--zip 仍按文件名索引。
  `--src` 下重跑：**✓ 偏移吻合 75 条 ✗ 不吻合 0 条 跳过 235 条**，与 `--zip` 结果一致。
  动机：`.refer/_gt_src/GT5-5.09.54.265.zip` 已删除，只剩解包目录，原命令不可用。
- 08:08 `INDEX.md` 的 §七 工具命令块与 `README.md` 的「重新生成这套归档」小节同步改成 `--src` 版本
  （保留 `--zip` / `--download` 作备选），并写明 PATH 里的 `python` 是 WindowsApps 存根（退出码 9009）、
  必须显式调 `C:\Users\XOS\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe`。
  `INDEX.md` 989 → **997 行**（§七 命令块加长，其余不变）；`README.md` 232 → **251 行**。
  四脚本最终全绿：extract 350 结构 / build_index 997 行 350 结构 62 手工文档 /
  verify_archive 问题 0 条 / verify_orientation ✗ 不吻合 0 条。
- 08:09 归档目录未进构建也不需要 `gradlew`（`.refer/` 在 `.gitignore:41`）。本轮**没有改动任何 src/ 下的代码**，
  故未跑 gradlew.bat build。
- 08:12 探测到 DSH 会自动发现项目根 `.dsh/skills/<name>/SKILL.md`（建探针目录后 skill 列表立即刷新，
  删除后消失）。格式 = YAML frontmatter 两字段（`name` / `description`）+ markdown 正文；
  `skill` 工具不接受下划线开头的名字。据此决定用 skill 承接 AGENT.md 的技术细节。
- 08:16 建 5 个 skill（原计划 4 个，「项目约定 + PowerShell 陷阱」不属于任何一条业务线，单独成篇）：
  `smf-project-conventions` 15346 B / 196 行、`smf-gt-item-port` 30701 B / 381 行、
  `smf-gt-machine-faces` 30251 B / 402 行、`smf-gt-multiblock-structures` 13752 B / 211 行、
  `smf-gt-texture-pipeline` 10744 B / 165 行。后半段英文机器面板章节一并翻译成中文术语，保留
  `overlay_front_active`、`bloom`、`emissive` 等不能译的标识符原样。
  覆盖面核查：AGENT.md 尾部 167-1291 行的 23 个 MD5 里有 8 个未进 skill（全是 `port-smfcore-items`
  八件产物的指纹）、68 个 6 位色值里有 40 个未进（该节色阶实测值）。判定为可选细节，不补。
- 08:26 `AGENT.md` 备份为 `AGENT.md.bak-20261117-before-slim`（104 047 B / 1291 行 / 纯 CRLF / 无 BOM）。
- 08:28 重写 `.refer 文件夹说明` 整节：删掉两条**不存在**的错记（`.refer/Create-mc1.21.1-dev`、
  `.refer/miviewer`，`Test-Path` 均 False、全盘搜不到、`src/` 与 `tools/` 里只被这两行自身引用）；
  补上四条漏记：`GregTech_Refreshed_v0.7_Modern`（被 77 个脚本引用）、`GTNH-core-mods-1.7.10`、
  `Modern REIndustrialization`（1 个）、`.ignored`；
  把 15 个目录改成「是什么 + 引用它的 tools 脚本数」两列表；明确 `CTMI` 是**完整资源包**
  （`pack_format 34`、3 个命名空间、1327 png、31 个 athena blockstate、**无 `smfcore`**）
  而不是「贴图集」，且与 `run/resourcepacks/CTMI.zip` 同源；明确 GT5（1.7.10 / StructureLib）与
  GTCEu（1.21 / `StructureDefinition.addShape`）不是一回事、不可互相套用。
- 08:30 `AGENT.md` 瘦身 **1291 → 257 行 / 104 047 → 21 121 B**。保留结构：项目说明 / `.refer` 全表 /
  Agent 验证与上下文约束（含 worklog 必写、三文档分工、新会话开场模板）/ **Skill 索引表** /
  六节「最短铁律」（多方块结构、`smfcore:gt_ctm`、资源包工具约定、物品批量移植、PowerShell 陷阱、
  机器前面板与 bloom），每节只留会致命的 3-6 条 + 一句「细节见 skill X」。
  原第 785-1291 行那 500 行英文机器面板小节约 500 行全部下沉到 `smf-gt-machine-faces`。
- 08:31 顺手订正一处实测错值：`build-gt-pack.ps1` 的 `[post]` 数组是 **53 条**（正则剥掉注释后
  `'([^']+\.ps1[^']*)'` 命中 53），不是此前记的 54。构成 = 23 条 `build-*` + `tint-casings.ps1` +
  `recolor-replicator.ps1` + 28 条 `port-*` 调用（24 个不同 port 脚本，dust 跑 3 次、ingot/wire 各 2 次）。
  AGENT.md 与新 skill 同步改成 53。
- 08:32 本轮**没有改动 `src/` 与 `tools/` 下任何脚本**（只改文档与新增 `.dsh/skills/`），
  故未跑 `gradlew.bat build`。`AGENT.md` 与 `docs/worklog.md` 均已保纯 CRLF/纯 LF、无 BOM，
  控制字符扫描为 0。
- 10:58 数据侧全量审计后补四处真缺陷（都不是贴图问题，是「放了挖不下来 / 拿不到」）：
  ①`data/minecraft/tags/block/mineable/pickaxe.json` 从 19 条补到 **30 条**：`titanium_scaffolding`、
  `titanium_machine_pipe_casing`、`fusion_casing`、`large_electrolyzer`、`large_gas_generator`、
  `cryogenic_fractionation_tower`、`large_chemical_bath`、`large_autoclave`、`large_vacuum_freezer`、
  `hyper_pressure_reactor`、`rotating_glass_reactor` 共 11 个方块带 `requiresCorrectToolForDrops()`
  却不在任何 `mineable/*` 里 —— 挖了什么都不掉。`heat_vent` / `adamantine_debris` / `adamantine_block`
  是 `ofFullCopy` 继承的，本来就在，不用动。MI jar 的同一份 tag（232 条）里机器方块全在，所以是本模组疏漏。
  ②补 3 份 `loot_table`：`fusion_casing` / `large_electrolyzer` / `hyper_pressure_reactor`
  （现 31 份，与 31 个注册方块一一对应）。
  ③`lang/en_us.json` 补 `block.smfcore.steel_machine_pipe_casing`（zh_cn 早就有），两文件现均 **140 键**、
  `en−zh` 与 `zh−en` 均为空集。
  ④两处**没配方**的方块：`high_temperature_smelting_machine_casing` 从无产出路径，而烧结炉多方块
  （`SHAPE_LAYERS` 五行）要 **41 格** `a` 型外壳 ⇒ 整台机器不可合成；新增
  `recipe/high_temperature_smelting_machine_casing_assembler.json`（assembler，8 EU / 200 t，
  `talonite_plate`×2 + `cobalt_large_plate`×1 + `titanium_scaffolding`×1 → 外壳×2，
  对应 GT `casing_high_temperature_smelting` 的 TiC×4 + HSLA×2 + WC frame×1 三槽）。
  `adamantine_block` 只有掉落表没有配方 ⇒ 新增 `materials/adamantine/craft/` 两件
  （9 锭↔1 块，照 cobalt 的写法），并补 `c:ingots/adamantine` / `c:storage_blocks/adamantine`
  两个标签与它们的父列表两条。
  **可达性复核**：从配方图沿 `item_inputs`/`key`/`ingredients` 与 `c:` 标签展开，
  三个新原料（`talonite_plate` / `cobalt_large_plate` / `titanium_scaffolding`）都不经过多方块，
  新外壳配方本身 `open`；反例验证探针能正确把 `talonite_drill_head` 与 `silicon_carbide_plate` 标成 `gated`。
  ⑤`tools/validate-gt-pack.ps1` 改成 **PS 7 / 5.1 双通**：7 下原本崩在
  `Could not load type 'System.Web.UI.WebResourceAttribute'`（`System.Web.Extensions` 的类型转发在
  .NET Core 上断裂）；现在按 `$PSVersionTable.PSVersion.Major -ge 6` 分支，高版本走
  `ConvertFrom-Json -AsHashtable -Depth 128`，低版本保留 `JavaScriptSerializer`（5.1 的
  `ConvertFrom-Json` 不接受 `"athena:loader"` 这类含冒号的键）。两版本实跑均 `VALIDATION PASSED`。
  ⑥删掉仓库根误建的字面量 `%TEMP%` 目录（`%TEMP%\smf-fritting-face\a.py`）；探针已挪到真
  `%TEMP%`，`git status` 不再有该条目。
  **验证**：`gradlew.bat build` BUILD SUCCESSFUL；新数据确认进 `build/resources/main`（pickaxe 30 条）；
  `validate-gt-pack.ps1`（PS 7 与 PS 5.1 各一次）**VALIDATION PASSED**，Files 1753 / PNGs 1345 /
  JSONs 247，唯一警告仍是 `gravichestplate`；`src/` 下 466 份 JSON 全部可解析。
  备份 `%TEMP%\data-fixes-before\`（pickaxe / needs_iron_tool / en_us / validate 四件的原件）。
- 12:04 `smfcore:hyper_pressure_reactor` 的多方块结构换成格雷 **Industrial Autoclave** 样式（用户 m06252）。沿用只改 `HyperPressureReactorBlockEntity.kt` 一个文件：3135 B → 6776 B，九层、7 行、每行 7 字符。
  ①定位：`Industrial Autoclave` 只在 **GT5-Unofficial 5.09.54.265**（`.refer/GT5-Unofficial-5.09.54.265/src/main/java/gregtech/common/tileentities/machines/multi/MTEMultiAutoclave.java`，381 行），GTCEu 1.21 里只有单方块 `AUTOCLAVE`（`GTMachines.java:212`）不是这台；归档 `.refer/gt-multiblock-structures/auto/gregtech_common_tileentities_machines_multi/MTEMultiAutoclave__main.md`。形状 7 宽 × 7 高 × 9 深，控制器 `(a=3,b=6,c=0)`。
  ②字母映射（GT → 本模组，即刻进类头 KDoc）：`A` Pressure Containment Casing 152 格 → `modern_industrialization:clean_stainless_steel_machine_casing`（**唯一带仓的字母**，flag 从原来的 `ITEM_IN/OUT + FLUID_IN + ENERGY_IN` 补上 `FLUID_OUT`，对齐 GT 的 `OutputHatch`，原 `fluidOutputHatchFlags` 已删）；`B` 玻璃 42 → `smfcore:tempered_glass`；`C` PTFE 框架 42 → `smfcore:stainless_steel_scaffolding`；`D` 流体管 14 → `smfcore:stainless_steel_machine_pipe_casing`；`E` 物品管 7 → `smfcore:titanium_machine_pipe_casing`；`F` 线圈 7 → `modern_industrialization:cupronickel_coil`。**除 `A` 外全是 `HatchFlags.NO_HATCH` 占位**——GT 分级管壳与线圈给的并行/ EU 效率加成在 MI 无对应物，故刻意惰性化。
  ③坐标换算（本任务最容易错的一步）：GT 的 `transpose` 数组是 `[c][b][a]`（`b=0` 顶层、`c=0` 最靠玩家），MI 的 `ShapeTemplate.LayeredBuilder` 在 `ShapeTemplate.java:194` 写 `innerBuilder.add(kAdjusted, jAdjusted, -iAdjusted, ...)`，即 `x = k-kController`、`y = j-jController`、`z = -(i-iController)` ⇒ 换算式 **`i = 8-c`（控制器落最后一层）、`j = 6-b`（row 0 = 控制器所在地面层）、`k = a`**。
  ④逐格验证：Python 探针把 Kotlin 源里的九层字面量解析成 MI 模板空间（`x=k-3, y=j-0, z=-(i-8)`），与 GT `(a-3, 6-b, c)` 逐单元格比对：**265 vs 265 格，missing 0 / extra 0 / letter mismatches 0，`IDENTICAL: True`**；bbox `x -3..3, y 0..6, z 0..8`；字面量计数 `A=152 B=42 C=42 D=14 E=7 F=7 #=1`（含控制器 265）。
  ⑤占位方块存在性（全部实测 True）：`smfcore:{tempered_glass, stainless_steel_scaffolding, titanium_scaffolding, steel_scaffolding, stainless_steel_machine_pipe_casing, titanium_machine_pipe_casing, steel_machine_pipe_casing}` 均有 blockstate；`modern_industrialization:{clean_stainless_steel_machine_casing, stainless_steel_machine_casing_pipe, titanium_machine_casing_pipe, cupronickel_coil, kanthal_coil, superconductor_coil}` 均在 MI jar 内。**MI 没有玻璃 / 脚手架方块**（jar 里 307 个 blockstate，`glass` / `scaffold` 子串 0 命中），故 `B`/`C` 必须用 smfcore 自家的。
  ⑥MI 侧无体积 / 方块数上限：multiblock 路径下只有 `maxDistillationTowerHeight`（配置项）与 `maxMultiblockHighlightOverlayRange`（客户端高亮 32），**没有对 265 格这种规模设限**。
  没动：配方 `data/smfcore/recipe/hyper_pressure_reactor{,_assembler}.json`、模型 `assets/smfcore/models/block/hyper_pressure_reactor.json`（casing 仍 `clean_stainless_steel_machine_casing`，与新结构一致）、`SMFMachines.kt:254-278` 的 REI 注册（形状对象换内容但仍是同一个 `SHAPE`）。
  验证：`gradlew.bat build` **BUILD SUCCESSFUL**；`tools\validate-gt-pack.ps1` **VALIDATION PASSED**，Files 1753 / PNGs 1345 / JSONs 247，唯一警告 `gravichestplate`（良性）。本件只改 Kotlin，不进包内统计，故数字未动。
  备份 `%TEMP%\hyper-pressure-autoclave-before\`：`src\main\kotlin\com\smf\core\machines\HyperPressureReactorBlockEntity.kt`（3135 B / MD5 `E4AF1BA35C70C01E3C44CE43DE4C6B79`）、`AGENT.md` 21922 B、`worklog.md` 85340 B。
  待玩家在游戏内确认新形状，再按反馈修正（m06252 第 3 点）。
- 12:29 `smfcore:hyper_pressure_reactor` 前面板换成格雷 `gtceu:large_chemical_reactor` 的特化面（用户 m06511「仅特化面」）。
  新建 `tools/build-reactor-face.ps1`（648 行 / 33729 B / 纯 ASCII / 无 BOM / 纯 LF / parse errors 0），沿用
  fritting / bath / cryo 三台的既定口径：**只移面、不碰壳**（格雷那台的外壳是
  `gtceu:block/casings/solid/machine_casing_inert_ptfe`，本机继续穿自己的
  `clean_stainless_steel_machine_casing`），**零 JSON 写入** ——
  `models/block/hyper_pressure_reactor.json`（503 B）早已带 `"loader": "modern_industrialization:machine"`
  与指向 `smfcore:block/machines/hyper_pressure_reactor/overlay_front(_active)` 的 `front` / `front_active`，
  脚本只读它、写完再逐字节比对证明未变。
  ①源位置：**不在 `block/multiblock/gcym/` 下**，是 `block/multiblock/large_chemical_reactor/` 直属目录；
  `GregTech_Refreshed_v0.7_Modern` 里没有这套图（转储里的 `block/machines/chemical_reactor/` 是单方块
  机器的另一套美术），只能读 `GregTech-Modern-1.21` 源码树。
  ②面板与前三个脚本**不是同一套字节**：亮态 **6 帧 16×96**（前三个是 3 帧 16×48）、mcmeta
  `{"animation":{"frametime":2}}` **43 B 无 frames 字段**（前三个是 frametime 16 / 87 B 带 [0,1,2]）。
  源图四条钉死：`overlay_front.png` 2006 B `FB5C85BB6021AC36965265DE1FEB8B09`（196 px / 14 色）、
  `_emissive` 150 B `D0A215EE65BF143B53A7A44A8D528EC9`（20 px / **1 色 `(25,25,25)`**）、
  `_active` 2260 B `5325A0A28DE509695710C11027D8DC29`（每帧 196 px / 20 色）、
  `_active_emissive` 393 B `373956C5BAECF6CFAEC2E1163D412A97`（每帧 44 px）。
  ③**逐帧配对 bug 在这台机器上观测不到，写进注释与输出而不是假装闸在干活**：辉光颜色与底图逐像素相同
  （闲置 `glow != plate` = **0 / 20**，亮态六帧全是 **0 / 44**），source-over 是恒等变换，
  `correct`（底板用自己那帧）与 `buggy`（底板一律用第 0 帧）产出**逐像素相同**
  （`differing = [0,0,0,0,0,0]`），两者帧间运动都是 `[7,11,10,9,8]`。因此仍照写行索引
  `$plateRow = ($FrameIndex * 16) + $y`（唯一正确写法，换台机器立刻生效），但
  **`$MinFrameDelta` 从 20 降到 6** —— 格雷这台底板帧间只动 7/11/10/9/8 px，沿用 20 会直接误报
  `active frame 1 differs from frame 0 in only 7 pixel(s)`。另加一行 provenance
  `glow : recolours the plate in 0 px idle / [0,0,0,0,0,0] px active`。
  ④产物（包内新目录 `assets/smfcore/textures/block/machines/hyper_pressure_reactor/`）：
  闲置 **283 B `D508D8874402A102B48C7067D804E7A0`**（196 px / 14 色）、
  亮态 **459 B `BB52DE1D12FD3F35587775DBC2159E8D`**（16×96，每帧 196 px，色数 `20/20/20/20/20/19`）、
  mcmeta **44 B**（比格雷原件多一个末尾换行）。
  ⑤Pillow 独立复算：闲置 `differing = 0 / alpha mismatch = 0`；六帧逐帧 `differing = [0,0,0,0,0,0]`；
  `buggy vs correct = [0,0,0,0,0,0]`；`idle composite == idle plate` 恒等。
  ⑥只读守卫：控制器 model 必含两条 sprite 路径 + `"loader"` + `"casing"`，且**不得含 `gtceu:`**
  （含了就说明开始连壳一起抄）；模组回退 **三件**（连 mcmeta 都有）写前写后取 MD5 ——
  `overlay_front.png` 27931 B `E7F602EDAB78`（巨型 `iTXt`，像素只是 168 px 平涂块）、
  `overlay_front_active.png` 767 B `9C42C1897A2E`（16×96）、`overlay_front_active.png.mcmeta` 43 B
  `BB803E645E37`，实测全部 `unchanged`。回退不是这份活。
  ⑦`[post]` 注册：`tools/build-gt-pack.ps1` 数组在 `'build-cryo-tower-face.ps1',` 之后插入三行注释 +
  `'build-reactor-face.ps1',`，数组从 **53 条变 54 条**（24 条 `build-*` + `tint-casings` +
  `recolor-replicator` + 28 条 `port-*` / 24 个 port 脚本），无重复、`parse errors = 0`。
  幂等 `changed = 0`；`-Restore` 往返三件 removed + 剪掉空目录（`dir exists after restore: False`），
  manifest 三行全 `absent`。
  **验证**：`gradlew.bat build` **BUILD SUCCESSFUL**；`tools\validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files 1753→**1756** / PNGs 1345→**1347** / JSONs 247，translucency 15、animation metadata 仍 56，
  唯一警告仍是 `modern_industrialization:item/gravichestplate`（良性）。
  文档同步：`AGENT.md` 的两处 `[post]` 计数 53→54（23→24 条 `build-*`）；
  skill `smf-gt-item-port` 的数组计数 53→54 / 23→24；
  skill `smf-gt-machine-faces` 新增「格雷大型化学反应器面板穿在超压反应堆上」整节 + 归属表一行 +
  在「逐帧配对 bug」节后补「运动下限不是常数，要按机器实测」一段。
  备份 `%TEMP%\reactor-face-before\`：`manifest.tsv`（三行 `absent`）与 `post-edit\` 下五件改后快照
  （`AGENT.md` 22480 B `CAD323366224`、`worklog.md` 89417 B `B5A658BA2B7E`、
  `skills-smf-gt-item-port-SKILL.md` 30701 B `A9E5F9CB23B5`、
  `skills-smf-gt-machine-faces-SKILL.md` 34410 B `84B77B624D57`、`build-gt-pack.ps1` 24178 B `D4BEB4989235`）。
  没动：配方 `data/smfcore/recipe/hyper_pressure_reactor{,_assembler}.json`、
  `assets/smfcore/models/block/hyper_pressure_reactor.json`、`SMFMachines.kt` 的 REI 注册。
  游戏内观感待用户自测（禁 runClient）。
- 18:47 `extended_industrialization:processing_array` 前面板换成格雷 `gtceu:assembly_line` 的特化面（用户 m06621「仅特化面」）。
  新建 `tools/build-processing-array-face.ps1`（666 行 / 34655 B / 纯 ASCII / 无 BOM / 纯 LF / parse errors 0），
  沿用 fritting / bath / cryo / reactor 四台的既定口径：**只移面、不碰壳**（格雷那台的外壳是
  `gtceu:block/casings/solid/machine_casing_solid_steel`，EI 继续穿自己的
  `clean_stainless_steel_machine_casing`），**零 JSON 写入**。
  ①**目标命名空间是 `extended_industrialization`，而它的 controller model 不在磁盘上**：在
  `run/mods/[扩展工业化] extended-industrialization-1.15.45-1.21.1.jar` 内的
  `assets/extended_industrialization/models/block/processing_array.json`（**528 B
  `010805CF4FAC4632656854E2473CDAE6`**），内容 `"casing": "clean_stainless_steel_machine_casing"` +
  `default_overlays`（`front` / `front_active` 指
  `extended_industrialization:block/machines/processing_array/overlay_front(_active)`）+ 
  `"loader": "modern_industrialization:machine"` ⇒ 包内**不需要** blockstate / model / item model
  （包内这三者也不存在）。脚本因此多了 `Get-EiJarPath`（在 `run/mods` 匹配
  `extended-industrialization.*\.jar$`）+ `Read-ZipEntryText`（`ZipFile::OpenRead` + `GetEntry` +
  `StreamReader`），守卫读的是 **jar 内那份 model**：四条 sprite/loader/casing 断言 + 全文不得含
  `gtceu:`，写盘后重读 528 B 证明逐字节未变。
  ②**这两张面本来就在包里，但是另一个脚本的产物**：`build-gt-pack.ps1` 第 3 步从 `CTMI.zip` 拷来的
  EI 平涂面 —— `overlay_front.png` 26658 B `6EDA2F8C2621EF74B7E96FAA316C5A1D`、
  `overlay_front_active.png` 26674 B `E3C55269354202C381D69C67A2673219`（两张都带巨型 `iTXt`，
  像素只是 `x2..13/y2..13` 的 144 px 实心块）。于是本脚本多一道别处没有的闸 `$PriorSprite`：
  已存在的两张图必须是要么那两个钉死的 CTMI 哈希、要么是**本脚本自己的输出**（逐像素比对），
  否则报 `someone repainted it by hand` —— 既幂等，又不静默覆盖手改。
  ③**`tools/build-gt-pack.ps1` 两处编辑**（该文件 CRLF / 446 行 / 25180 B / 无 BOM / parse 0）：
  把上面两条路径加进 `$script:KeptFromCtmi`（CTMI 拷贝发生在 `[post]` **之前**，不加就每次增量重建
  都会把 EI 的平涂面盖回移植结果）；在 `'build-reactor-face.ps1',` 之后插入三行注释 +
  `'build-processing-array-face.ps1',`，`[post]` 数组 **54 → 55 条**（25 条 `build-*` +
  `tint-casings` + `recolor-replicator` + 28 条 `port-*` / 24 个 port 脚本），无重复。
  ④源位置：`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/multiblock/assembly_line/`
  —— **直属 `multiblock/`，不在 `gcym/` 下**（与大型化学反应器同命运）；`GregTech_Refreshed_v0.7_Modern`
  里 MISSING。六张图与 24 个 gcym 多方块那套**哈希全等**，所以面板还是 16×48 三帧 / frametime 16。
  ⑤产物与前三台**逐字节相同**（`all-same=True`）：闲置 **448 B
  `E955E2074CD08596C360094CFFF39137`**（134 px / 52 色）、亮态 **666 B
  `508C884E3DD4241381CD7CBBFFA65D01`**（每帧 134 px，色数 `65/67/66`）、mcmeta **45 B
  `BB3E74F463FB005B83D58D75B27FA856`**。`$MinFrameDelta` 用 gcym 的 **20**（帧间 27/31 px）。
  ⑥**逐帧配对从第一版就是对的，并用反证证明**：`New-Composite` 带
  `$plateRow = ($FrameIndex * 16) + $y`（从修好的 cryo 抄的），Pillow 正向复算闲置/三帧
  `differing = 0`，**故意用 buggy 配对（底板一律第 0 帧）重算得 `[0, 22, 26]`** —— 非零即产物确实
  跟自己对那帧走（与前三台当初那 48 px 同级证据）。新面板脚本一律要这么反证一次。
  ⑦模组侧无回退美术要守（`src/main/resources/assets/extended_industrialization` 根本不存在），
  所以没有 `$ModFallbackLeaves`。`-Restore` 按 `%TEMP%\processing-array-face-before\manifest.tsv`
  回滚（两张 `present` + mcmeta `absent`）并剪掉空掉的目录。幂等复跑 `changed = 0`。
  **验证**：`gradlew.bat build` **BUILD SUCCESSFUL**；`tools\validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files 1756→**1757** / PNGs **1347** / JSONs 247，translucency 15、65 CTM tile、496 item texture、
  animation metadata 56，唯一警告仍是 `modern_industrialization:item/gravichestplate`（良性）。
  文档同步：`AGENT.md` 两处 `[post]` 计数 54→55（24→25 条 `build-*`）、machine-faces 口径 六台→八台；
  skill `smf-gt-item-port` 数组计数 54→55 / 24→25；
  skill `smf-gt-machine-faces` 新增「格雷装配线面板穿在批处理阵列上」整节 + 归属表一行 +
  归属表尾补「一个归属可以跨命名空间」+ 「逐帧配对 bug」节补「新脚本从一开始就没有该 bug、要反证」一段。
  备份 `%TEMP%\processing-array-face-before\`：`manifest.tsv` + 两张 CTMI 原件（26658 / 26674 B）。
  没动：EI jar、`data/`、任何 blockstate/model；包内新增目录
  `assets/extended_industrialization/textures/block/machines/processing_array/`。
  游戏内观感待用户自测（禁 runClient）。

## 2026-11-19

- 12:43 `smfcore:hyper_pressure_reactor` 特化面 idle / active 的非动画部分（灰色框）加深，色号取自 `smfcore:large_chemical_bath`（用户 m06788「最起码要到浅黑或者说深灰」）。
  沿用 `tools/build-reactor-face.ps1`，把两件新工序写进脚本而不是手改贴图，所以重建不会再退回格雷的浅灰：
  ①`$BezelLevels = @(47,53,62,69,77,78)` —— 格雷那六档框线灰**清成 alpha 0**（不止外圈：同一组灰还画了
  面内的一像素分隔，row 8 横贯面板、column 6 竖分表盘与屏幕），由机器自己的 casing 收口。
  这正是包内自 2026-11-19 12:02 起的既有状态（当时是手改），现在归脚本拥有，脚本与出货美术不会再漂开。
  ②`$ToneRamp` —— 剩下的灰按 bath 自己的色阶重映射：`#2F2F2F` 本体、`#383837` 起脊、
  `#2B2B2B`/`#2C2C2C`/`#2D2D2D` 内层台阶、`#797979`/`#BDBDBD` 两档高光。
  `#191919` 是**恒等条目**（不是漏写）：它就是 emissive 的屏幕底色，20 个亮像素全是这一色，
  保持不动才让 source-over 仍是恒等变换；写成恒等同时让任何别的未映射灰照样 throw。
  两个工序都不动像素位置、不碰彩度非零色：动画紫/绿带 144 像素**逐像素未变（0 changed）**，
  帧间运动仍是 7/11/10/9/8 px（下限 6）。
  **实测数字**：闲置 **244 B `35DDC345C9A38A486B64424C9ED83ACD`**（132 px / 8 色，均值亮度 111.8 → 41.7）、
  亮态 **579 B `BF9C77A07A4D3670398BC03BBF8A3F81`**（16×96 六帧，每帧 132 px，色数 `14/14/14/14/14/13`）、
  mcmeta **44 B `F583F365148F8DC868B694F245F7572E` 未变**。
  对照 bath：本体 `#2F2F2F` 与 reactor 本体同值，bath 中性色均值 58.9 / 中位 45，reactor 现在 41.7 / 47。
  **脚本新增三处闸**：每帧清掉的框线数必须等于 `$BezelPerFrame = 64`（196 → `$FaceOpaque = 132`）；
  `$ToneRamp` 必须真的命中（`Ramped > 0`，否则报「face is still GregTech grey」）；
  非恒等重映射必须是 `Ramped` 而恒等屏像素单独计 `Identity`（报告行因此拆成
  `86 px ramped + 46 px screen identity`，不再像首版那样把 132 混成一个数）。
  另把原「合成不得改剪影」的闸改成方向正确的两条：**面色像素必须是格雷底图的子集**（工序不许凭空造面），
  且清空数必须**恰好** 64（首版写成 `$SrcIdle.Opaque - $BezelPerFrame` 得 132，实测 64，当场 FAILED，已订正）。
  另加六个帧的剪影必须两两一致（工序是逐像素调色，不改轮廓）。
  **验证**：`gradlew.bat build` **BUILD SUCCESSFUL**（无输出即成功）；`tools\validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files **1757** / PNGs **1347** / JSONs **247**，translucency 15、65 CTM tile、496 item texture、animation metadata 56，
  唯一警告仍是 `modern_industrialization:item/gravichestplate`（良性）。幂等复跑 `changed = 0`。
  脚本 904 行 / 48430 B / 纯 ASCII / 无 BOM / 纯 LF / parse errors 0。
  **没动**：`models/block/hyper_pressure_reactor.json`（503 B，读前后逐字节相同）、
  模组回退三件（27931 B `E7F602EDAB78` / 767 B `9C42C1897A2E` / 43 B `BB803E645E37`，全 unchanged）、
  配方、`SMFMachines.kt`、别的机器的面。
  备份 `%TEMP%\reactor-face-tone-before\`：`manifest.tsv` + 改前包内三件（302 B `A79310FF4E5C` /
  698 B `193E68F5A2FF` / 44 B `F583F365148F`）、`build-reactor-face.ps1`（33729 B）、`worklog.md`、
  `skills-smf-gt-machine-faces-SKILL.md`（39370 B）。
  脚本自带的 `%TEMP%\reactor-face-before\manifest.tsv` 这一轮首次生成，三行**全 present**
  （改前 302 B / 698 B / 44 B，与手改状态一致），所以 `-Restore` 会回到手改版而不是删文件。
  `-Restore` 实测往返：三件 removed/restored 后回到手改状态（302 B `A79310FF4E5C` / 698 B `193E68F5A2FF` / 44 B `F583F365148F`），
  再跑一次回到加深版（244 B / 579 B），两次都 `changed = 0` 幂等。
  游戏内观感待用户自测（禁 runClient）。
- 22:35 `smfcore:hyper_pressure_reactor` 面板调色**改口径**：改用 `modern_industrialization:electric_blast_furnace` 的色号，
  上一版按 bath 压到 `#2F2F2F` 被用户判为**太深**（用户 m06840「太深了，参考 electric_blast_furnace 色号」）。
  机器特化面**方向本来就是对的**，这一轮没碰朝向、没碰 model/blockstate。
  仍走 `tools/build-reactor-face.ps1`，只换 `$ToneRamp` 与它的来源守卫，两段工序的**结构**不变：
  ①第一段 `$BezelLevels` 保持原样 —— 六档框线灰清 alpha 0、交给 casing 收口，这是 12:02 手改里对的部分，
  用户这轮也说「方向对」，所以不动。变了的是它**下面**的色调。
  ②第二段 `$ToneRamp` 换成 EBF 自己那七档暖灰阶梯：
  `#312E29` `#3D3934` `#4A4641` `#595652` `#6B6762` `#79756F` `#85807B`。
  选 EBF 而不是 bath 的三条理由写进脚注：它是**同一份资源包里的机器面板**（不是格雷的）、
  本体属**中性机壳**色族而非有色族、而且**恰好七档**（格雷本机的存活灰也是七档 `#4C4C4C`..`#FFFFFF`），
  于是 1:1 位置对应，不用凭空发明或压并任何明暗关系。本体 `#999999` 落 `#595652`（普通机器灰，不是近黑）。
  ③**新增来源守卫 `Test-ToneReference`**：打开 EBF 两张图（md5 钉死 `3B135F94BE98` / `A7A27CA61BA1`，
  即 `build-machine-skins.ps1` 自己的源哈希）把七个目标色**逐个验证确实存在于那份调色板里**，
  缺一个就 throw「it is not a colour of the reference」。这是「参考某台机器的色号」这句话唯一可验证的落地方式。
  两张图按**并集**判定：运行帧把仪表盘画成绿/橙动画，所以 idle 有的色在 active 里可以不存在。
  **踩到一个 PowerShell 坑**：`$c.R` 是 `Byte`，`Byte -shl 16` 会把结果**掩回 8 位**，
  25 种颜色全部塌进自己的蓝通道（实测 `contains 0x79756F = False`，而列表里全是 `0x0000xx`）。
  必须先 `[int]` 再移位：`([int]$c.R -shl 16) -bor ([int]$c.G -shl 8) -bor [int]$c.B`。
  **实测数字**：闲置 **255 B `876E8FA2609ED45125AB1AA9A659A0DE`**（132 px / 8 色，均值亮度 **67.2**，
  上一版 41.7、格雷原图 111.8）、亮态 **591 B `BD77768F471A7B226D17AE6729487156`**
  （16×96 六帧，每帧 132 px，色数 `14/14/14/14/14/13`）、mcmeta **44 B 未变**。
  写出的八种色里除恒等条目 `#191919`（emissive 屏幕底色，故意保留）**全部是 EBF 的色**——独立脚本复核 `tones NOT from EBF: none`。
  ④不变量全部保持：彩度非零色 144 像素 **0 changed**；帧间运动 7/11/10/9/8 px（下限 6）；
  每帧清 64 色面留 132；alpha 全 0/255；Pillow 独立复算闲置与六帧 `differing = 0`；
  `buggy vs correct = [0,0,0,0,0,0]`（这台底板帧差本就小，反证照跑）。
  **验证**：`gradlew.bat build` **BUILD SUCCESSFUL**；`tools\validate-gt-pack.ps1` **VALIDATION PASSED**，
  Files **1757** / PNGs **1347** / JSONs **247**，唯一警告仍是 `gravichestplate`（良性）。幂等 `changed = 0`。
  **没动**：EBF 的两张参考图（哈希复核与参考守卫一致）、`models/block/hyper_pressure_reactor.json`（503 B）、
  `blockstates/hyper_pressure_reactor.json`（朝向）、模组回退三件、配方、别的机器的面。
  备份 `%TEMP%\reactor-face-tone-before\` 记的是**第一版之前**的手改状态；这一版的上一状态
  （244 B `35DDC345…` / 579 B `BF9C77A0…`）已在 worklog 上一条里留档，重跑脚本即可复现任何一版。
  游戏内观感待用户自测（禁 runClient）。
- 23:45 MI 依赖 2.5.6 → **2.5.14**（`gradle.properties` 的 `modern_industrialization_version` 与范围 `[2.5.14-, 2.6-)`），modmaven 实测 latest=2.5.14。附带 `mi_tweaks_version` 1.9.3-1.21.1 → **1.9.8-1.21.1**：1.9.3 的 POM 按 MI 2.5.0 编译（只声明 `[2.5.0-, 2.6-)`），1.9.8 的 POM 才对上 2.5.6。SMF 源码零引用 mi-tweaks，纯 localRuntime，不影响编译。
- 23:45 兼容性修复共 **3 处代码**（其余为 0，逐条证据见下）。① `SMFCore.kt:182` 的 `MITooltips.TooltipAttachment.ofMultilines` 的 provider 由 `BiFunction<ItemStack,Item,List>` 改成新的 `Provider(Item.TooltipContext,ItemStack,Item)`，lambda 由 `{ _, item -> }` 改 `{ _, _, item -> }`。② `LargeGasGeneratorBlockEntity.java:239` 的 `getTooltips()` 改签名 `getTooltips(Item.TooltipContext)` —— 2.5.14 把 `MachineBlockEntity` 与 `GeneratorMultiblockBlockEntity` 的同名方法全部加了 context 参数，旧签名连 `@Override` 都过不了（compileJava 报「方法不会覆盖或实现超类型的方法」）。
- 23:45 ③ `CrafterComponentMixin` **语义**修复（2.5.14 新增契约，编译期完全看不出）：2.5.14 给 `CrafterComponent` 加了 `finishedRecipe` 字段 + `resetFinishedState()`，`getProgress()` 在 `finishedRecipe` 为真时返回 1。驱动它的唯一位置是 `tickRecipe()` 开头，而本 mixin 在 HEAD 处 `cancellable=true` 整体替换了 tickRecipe，于是：完工那一 tick 进度条读不到 100%（`usedEnergy` 已归零），输出槽的 machine lock 也永不释放。修法：`@Shadow` 这两个成员，在 `smfcore$tickPersistentImpl()` 开头调 `resetFinishedState()`、完工处置 `finishedRecipe=true`，并**删掉原先的 `clearLocks()` 调用**（2.5.14 已把它并入 `resetFinishedState`，提前清锁正是「进度条闪空」的原因）；局部变量 `finishedRecipe` 改名 `craftFinished` 避免遮蔽字段。
- 23:45 升级面**全量核验结果**（`tools/check-mi-compat.ps1`，可复跑）：MI 2.5.14 中被删除/改签名、但 SMF 有引用的成员只有 `getTooltips` 一族 + `MITooltips.attachTooltip` + `MIText.ConfigCardHelpItems1/2/3` + `MIText.DoubleFluidFuelEfficiency` + `FluidItemConsumerComponent.ofFluidFuels(long)`；后四者**源码零调用**（逐个 grep 确认），实际需要改的只有 `getTooltips`。mixin 28 个注入点、30 个 `@Shadow`、1 个 `@Accessor("activeShape")`、6 个目标类方法**全部在位**，`fusionReactor` 的 8 个 `ShapeTemplate$Builder.add` 字节偏移 457/471/487/504/527/541/557/574 逐字节相同。
- 23:45 数据与资产侧**零破坏**：MI 2.5.14 的 `data/` 只增不删（3837→4041 文件，删除 0），25 个配方类型与 `MIMachineRecipeTypes` 的 24 个注册 id 全在，`smfcore` 引用的 `modern_industrialization:fluid_pipes` / `item_pipes` 两个 tag 仍是 item tag 且在。本项目覆盖的 16 个 MI blockstate/model（8 储罐 + 5 线圈 + 5 机壳）在 2.5.14 内**逐字节未变**（MD5 全等），所以资源包不用重建。
- 23:45 新增 `tools/check-mi-compat.ps1`（一键体检）+ 6 个 `_mi-*.ps1` 探针。**为什么必须有**：NeoForge 1.20.2+ 不再生成 refmap，`gradlew build` 对 `@Shadow` / `@At` 的 INVOKE 描述符 / 硬编码方法名**完全不校验** —— 这次 3 处里只有 1 处是编译错误，另 1 处（`ofMultilines`）是 Kotlin 类型错，最要命的 `finishedRecipe` 那处编译毫无提示。探针用 javap 对着 jar 逐项对表，`PROBLEMS: none` 才算过。
- 23:45 **探针自身踩过的坑**（都已修，别再犯）：① 脚本用 `Write-Host` 输出，聚合器用 `2>&1` 抓不到，必须 `*>&1`；② 成功串 `PROBLEMS: none` 被否定前瞻判反，写成 `(?!none)\S` 才对；③ `javap` 不带 `-s` 时不输出描述符，用它核对 `method = "name(desc)ret"` 会 5 条全误报；④ `@Shadow` 正则漏了「注解单独一行」的写法，导致 4 处 shadow 静默漏检 —— 用注入假 shadow / 改名 `@Accessor` 做反向对照才验出来（反向对照必须真改文件，改检查脚本自己是假对照）；⑤ `TankFacingMixin` 的目标是 `Block.class` 不是 `TankBlock`，`TankBlock` 只是 `instanceof` 白名单。
- 23:45 验证：`gradlew build` **BUILD SUCCESSFUL**（含 `--rerun-tasks` 全量重跑）；`tools/validate-gt-pack.ps1` **VALIDATION PASSED**（Files 1757 / PNGs 1347 / JSONs 247，唯一警告仍为良性的 `gravichestplate`）；jar 内 `neoforge.mods.toml` 实测 `versionRange="[2.5.14-, 2.6-)"` 已生效；`dependencyInsight` 确认 runtimeClasspath 解析到 `Modern-Industrialization:2.5.14` 与 `mi-tweaks:1.9.8-1.21.1`。**未做**：runClient（按约定禁跑），游戏内观感与多方块实机行为待用户自测。
- 00:20 **资源包合入模组资源**：`run/resourcepacks/GregTech-Refreshed-SMF/assets` 全量复制进 `src/main/resources/assets`，1755 个文件（`pack.mcmeta` 与 `README.md` 在 `assets` 外，未搬）。合入后 src 资源 340 → 2076 文件、6.56 MB；jar 从 748 KB 涨到 3.73 MB、2453 条目。**逐字节复核 1755/1755 全部 identical**，jar 内无重复路径。
- 00:20 合入口径（用户三项决定）：① 资源包目录**原样保留不动**，仅复制——`run/` 已被 `.gitignore` 覆盖所以不进仓库，`run/options.txt` 仍引用 `file/GregTech-Refreshed-SMF`，游戏里是「模组内置 + 资源包叠加」，因为内容一致所以叠加幂等；② 67 个重合文件**一律以资源包为准覆盖**；③ `.gitignore` **不改**，`git check-ignore` 实测 `/assets/` `/data/` `/net/` 三条前导斜杠规则与 `run/` 均未误伤 `src/main/resources/assets`。
- 00:20 覆盖前备份：`%TEMP%\gt-pack-merge-before\src\main\resources\assets\` 存了 **67 个**将被覆盖的 src 侧原文件 + `manifest.tsv`（md5/字节/相对路径），备份路径带 `src` 来源根。31 个内容不同者实测**全部是资源包侧更新**（pack mtime 11-01~11-19，src 侧固定 08-26 / 09-14），因此覆盖方向无歧义。
- 00:20 **尺寸差异是版本差异不是损坏**：pack 侧机器面板 `overlay_front_active.png` 是 16×48 / 16×96 / 16×768 多帧动画，src 侧旧文件是 16×16 单帧。src 侧 `overlay_front.png` 显示 26~29 KB 但视觉只有 16×16，原因是 PNG 里嵌了 `iTXt(27615)` 元数据块（pack 侧无此块），不是多帧。
- 00:20 合入后对 `src` 的**独立验收**（`validate-gt-pack.ps1` 只看资源包目录，不覆盖 src，所以另做）：425 个 JSON 用 python `json.loads` 全通过（PowerShell `ConvertFrom-Json` 报的 79 条是 `"athena:loader"` 这类含冒号键的已知限制，非真错）；1456 个 PNG 全部可解码；191 个 mcmeta 全部可解析；`textures` 块内 470 条贴图引用**零未解析**；379 条 blockstate/model 引用只有 3 条指向 EI/MI 模组自身模型（`steel_plated_bricks` / `configurable_tank` / `fusion_chamber`），属正常回退。
- 00:20 **CTM 不需要 mcmeta**：32 个 `*_ctm` 贴图里 28 个没有 `.mcmeta` 是**正确的** —— `smfcore:gt_ctm` 的 `ctm` 是 32×32 连接大图，直接读像素，只有 bloom/动画才要 mcmeta（现有 4 个：3 个 `{"gtceu":{"bloom":true}}` + 1 个 `plasma_handling_iridium..._active_ctm` 的 animation 5 帧 32×160）。
- 00:20 遗留观察（**本次未动，属历史状态**）：`git status` 里 22 个 `deleted`（`nonconducting_casing/ctm/0..14.png`、`tempered_glass/ctm/0..4.png`、`nonconducting_casing_top/bottom.png`）在本次合入前就已删除，`manifest` 零命中，是先前 athena 五块方案迁到 `smfcore:gt_ctm` 大图时留下的，当前资源里**无任何 JSON 引用它们**，自洽。
- 00:20 **待决**：117 个 `tools/*.ps1` 硬编码 `run/resourcepacks/GregTech-Refreshed-SMF`。因为用户选择「资源包原样保留」，这些脚本**当前全部仍可用**，无需改动；若将来要删资源包目录，必须先改这 117 个脚本的目标路径，否则纹理流水线整体失效。
- 00:20 验证：`gradlew build` **BUILD SUCCESSFUL**（含 `--rerun-tasks`）；资源包目录 1757 文件 / 6 289 608 B **零改动**（近 1 小时被改文件数 0）。**未做**：runClient（按约定禁跑）、git commit / push（按约定需用户明确要求）。
- 00:30 **推送完成**：两个提交已推到 origin/main，`56dfdd6..acba982`。① `ccf3fca` build: bump Modern Industrialization to 2.5.14（代码 3 处 + tools/_mi-*.ps1 探针 + AGENT.md + worklog）；② `acba982` assets: inline GregTech-Refreshed-SMF into the mod resources（2050 新增 / 78 修改 / 23 删除）。工作区 clean，本地 HEAD 与远端 refs/heads/main 均为 `acba9828518c775db24384cfd0648aa603cb0c72`。
- 00:30 **CI 可行性已实测**（不是推断）。做法：`git clone` 本地仓库到 %TEMP% 得到与 CI checkout 等价的工作树，清空 build 后冷构建。结果：干净检出 **BUILD SUCCESSFUL**，`compileKotlin` + `compileJava` 实际执行；产物 `smfcore-1.0.0.jar` **3 730 509 B**、2076 个 assets 条目、`META-INF/neoforge.mods.toml` 与 `smfcore.mixins.json` 各 1 份。`upload-artifact` 的 pattern `build/libs/*.jar` 命中 1 个文件，**不会触发 if-no-files-found: error**。
- 00:30 **JDK 21 专测**（CI 与本地默认 JDK 不同，这是唯一真风险）：本机默认 java 是 **Zulu 25**，而 workflow 用 temurin **21**。`org.gradle.jvmargs` 里挂着 5 条 `--add-exports jdk.compiler/com.sun.tools.javac.*`，这些包在 JDK 25 上已被收窄。用 `JAVA_HOME=C:\Program Files\Zulu\zulu-21` 清 build 后冷构建：**BUILD SUCCESSFUL**，`--add-exports` 在 21 上全部有效。**注意**：`D:\.env\gradle` 的配置缓存会掩盖问题，测试必须 `Remove-Item build` + `--rerun-tasks`，否则得到假的 `UP-TO-DATE` 成功。
- 00:30 **Linux 侧三个特有问题逐个排查，全部未命中**：jar 内 2712 条目**零大小写冲突**（Windows 上会静默覆盖，Linux 会并存）；**零非法字符**（尖括号/冒号/引号/反斜杠/竖线/问号/星号全部为 0）；**零反斜杠路径**（构建脚本没用 Windows 分隔符拼资源路径）。仓库路径 2669 条也无大小写冲突与非 ASCII。仓库总大小 10.37 MB，无超过 50 MB 的文件；clone 后 .git 仅 5.04 MB。
- 00:30 **推前发现并修掉的真问题**：`src/main/resources/assets` 下的 `modern_industrialization`(1432) / `extended_industrialization`(266) / `industrialization_overdrive`(4) / `minecraft`(4) 四个命名空间共 **1706 个文件从未被 git 跟踪**（`git ls-files` 仅 340，全在 smfcore/ldlib2）。若直接 push 而不 `git add`，CI 拿到的 jar 会缺这批覆盖文件，而本地因为文件在磁盘上照样能过。现已全部入库。
- 00:30 `core.autocrlf=true` 的行尾现象（**不影响功能，记录备查**）：工作区 97 个 JSON 是 CRLF（92 个来自资源包本身，资源包内 247 个 JSON 里 92 个是 CRLF）。入库时被规范成 LF，Linux CI 检出得 LF，两边最终一致；Minecraft 的 Gson 把 CRLF 当空白，不影响加载。`.gitattributes` 未改（用户决定），仅 `src/generated/**` 有 eol=lf 规则。
- 00:30 workflow 本身无需改动：`.github/workflows/build.yml` 的 checkout(fetch-depth 0) / setup-java 21 temurin / setup-gradle / `./gradlew build` / upload-artifact 五步全部验证可行。`mod_version=1.0.0` 是静态值，不依赖 git tag 或 `git describe`，所以 `fetch-depth: 0` + `fetch-tags: true` 只是冗余不会失败（仓库当前 0 个 tag、13 个 commit）。
- 00:30 仓库是**私有**（匿名 `GET /repos/...` 返回 403，Actions 页面需登录），所以无法从本机直接读 CI 结论；以上结论来自本地等价复现。真实 CI 结果请到 https://github.com/SMFDrummer/SMF-core/actions 查看。
- 01:10 **CI 实际状态：passing**（不是推断）。GitHub Actions 徽章端点 `https://github.com/SMFDrummer/SMF-core/actions/workflows/build.yml/badge.svg?branch=main` 返回 `Build - passing`。该端点不消耗速率限制，可随时复查。REST API（`/actions/runs`）当时返回 403，原因是**本机出口 IP 的匿名限额 60/小时用尽**（`remaining=0`，`reset=01:53`），不是仓库私有 —— 上一轮把它误判成私有仓库，记录在此纠正。匿名访问 Actions 页面时页面里必然出现 "Sign in"，那是 GitHub 全站导航的登录入口，**不能作为私有仓库的证据**。
- 01:10 **CI 产物 2.68 MB 是正常值**，它对应的是 **artifact zip**，不是 jar：jar 本身 3 729 284 B = **3.56 MiB**；`upload-artifact` 把 jar 装进 zip 再上传，zip = **2 807 764 B = 2.68 MiB**，与用户所见完全吻合。GitHub 的 artifact 大小按 MiB 计算但标作 "MB"，所以显示 2.68。本地用 `ZipFile.CreateFromDirectory(SmallestSize)` 复现得 2 807 764 B，误差 0。若某天 artifact 显示 3.56 MB，说明 GitHub 改了打包方式或上传了未压缩内容。
- 01:10 **jar 体积构成**（2717 条目 / 原始 7 194 KB / 压缩 3 089 KB / 文件 3 642 KB）：`modern_industrialization` 1835 KB、`extended_industrialization` 719 KB、classes 270 KB、`smfcore` 199 KB、其余 65 KB。最大的单个条目是 `MachineUIs.class` 93 994 B，然后是 `slot_atlas.png` 36 968 B（256×256）。1456 个 PNG 里 1379 个是 DEFLATED、77 个 STORED。贴图分辨率分布 16×16 占 1169 个，最大边长 256，**无异常放大**。
- 01:10 **发现一项可优化点（本次未动）：84.9% 的 PNG 体积是 Adobe XMP 元数据**。1456 个 PNG 总体积 6206 KB，其中 `iTXt/tEXt/zTXt` 元数据合计 **5248 KB**；含 >5KB 元数据的文件 197 个。这些是移植时从格雷原图**逐字节复制**带过来的 Photoshop XMP（`xmp:CreatorTool="Adobe Photoshop 21.0 (Windows)"`）。极端例子：`textures/block/overlays/output_iridium.png` 图像数据只有 **156 B**，元数据 **28 478 B**；`casings/titanium/side.png` 图像 335 B / 元数据 28 130 B。剥离这些块是**无损**的（像素逐字节不变），估算可让 PNG 从 6206 KB 降到 958 KB、jar 从 3.56 MiB 降到约 1.2 MiB。**没做**，因为用户明确要求资源包文件不改动、且合入时要求原样搬运；这属于后续独立决定，需要时用 `optimize_asset`（mc-asset 的 `ancillary=strip`）或一次性脚本逐文件处理，处理前必须备份并跑 `validate-gt-pack.ps1` 复核 1347 张 PNG 仍全部可解码。
