---
name: smf-gt-machine-faces
description: 给 SMF-core 的机器前面板换格雷贴图、改 coils/active 状态、emissive 发光层或 bloom 光晕时使用。覆盖 MI 无 emissive 路径的绕过、coils 的 lit/bloom 双层与 mcmeta、GtBloomStaleHaloMixin 的陈旧光晕修复、三台 gcym 面板脚本的逐帧配对 bug、冰箱/等离子涡轮/裂变炉面板口径。
---

# 机器前面板、发光层与 bloom

这台模组有六台机器的外观是「穿格雷衣服」：线圈（coils）、制冷机面板、等离子涡轮面板、
裂变炉面板、合金高炉面板（fritting furnace）、大型化学浴面板、深冷分馏塔面板。
它们共享同一套底层约束，**先读「三条底层约束」，再读具体机器**。

## 三条底层约束

1. **MI 没有 overlay 的 emissive 路径。** `ModelHelper.bakeSprite` 写四个白顶点并调用
   `setLight(0)`，所以第二张自发光 quad 无法表达。`_emissive` 层必须**source-over 进 sprite**，
   不能声明成第二层。
2. **`overlay_front_active.png` 在格雷里是 16×48 的三帧条带**，`overlay_front_active_emissive.png`
   也是。合成时**每一帧必须配它自己那一帧的底图**，见本文末「逐帧配对 bug」。
3. **MI 的 `OverlaysJson` 没有 paused 槽位。** 它的 27 个 sprite 是：0 front / 1 front_active /
   2 left / 3 left_active / 4 back / 5 back_active / 6 right / 7 right_active /
   8..15 top_s|w|n|e(_active) / 16..23 bottom_s|w|n|e(_active) / 24 output / 25 item_auto /
   26 fluid_auto。所以格雷的 `overlay_front_paused(_emissive)` **一律不移植**。

## Coils 与 `active` 状态

格雷线圈在机器运行时发光。MI 把线圈建成普通 `Block`，所以 `smfcore` 补上这个状态：

- `com.smf.core.blocks.ActiveCasingBlock` 声明 `active` 并实现 `ActiveBlock`。它是每一个
  「机器运行时亮起来」的方块的共用类：MI 线圈（通过下面的 mixin）、`smfcore:electrolytic_cell`，
  以及 Kotlin 版的 `HeatVentBlock`。
- `MIBlockCoilMixin` 换掉以 `_coil` 结尾的 MI id 的 block 构造器。它必须跑在 `MIBlock#block` 里：
  `Block#createBlockStateDefinition` 在构造器期间触发，那时还没人知道这个方块是线圈。
- `CraftingMultiblockActiveMembersMixin`（热排风口已在用）在控制器处理期间给每个成员翻 `active`。
- blockstate **两层都要出**：包内那份赢、游戏加载的是它；模组那份让线圈在没有资源包时也能工作。
  两份都由 `tools/build-gt-ctm-coil.ps1` 生成。

`tools/build-gt-ctm-coil.ps1` 每个线圈写四样东西：

1. `<id>_lit.png` / `<id>_lit_ctm.png` —— 格雷 bloom 按 straight alpha 合成到机壳上。这是
   **看起来像闲置**的那张：图像编辑器里看到的样子。
2. 亮态模型的 `textures.emissive` / `textures.emissive_ctm`，指向格雷自己的
   `<id>_bloom.png` / `<id>_bloom_ctm.png`，**逐字节**复制进包；
3. 那两张 bloom 图旁边各写一个 `{"gtceu": {"bloom": true}}` 的 `.png.mcmeta`；
4. item model 与闲置模型。

去掉合成层，线圈未发光的 88 个骨架像素就留在机壳色上；去掉 emissive 层，方块光低时绕组就变黑。
线圈**不在** `tools/build-gt-ctm-casing.ps1` 也不在 `tools/gt-mapping.ps1` 里 —— 进任何一个都会
在两态线圈上重建一套 athena 与单变体 blockstate。

### 为什么用第二层而不是格雷的 `GTRenderTypes.bloom()`

格雷的 bloom render type 绑定它自己的 render target 与后处理链
（`BloomShaderManager.BLOOM_TARGET`），资源包挂不上去。无需 shader 的等价物是一个共面 quad，
顶点在 uv2 里带 `LightTexture.pack(15, 15)` —— 与 `neoforge_data: {block_light: 15, sky_light: 15}`
经 `QuadTransformers.applyingLightmap` 的产物逐字节相同。NeoForge 的
`IVertexConsumerExtension.applyBakedLighting` 取 baked 光与世界光的 `Math.max`
（`bl = Math.max(bl, blBaked)`），所以满亮 quad 在任何地方都保持满亮。

### emissive 层必须是格雷的 bloom 原文件，逐字节，绝不重绘

两个消费者同时读那个文件，必须同时满足：

- **主 pass。** 格雷在 **cutout** 层、无混合地画 `cube_2_layer` 的第二个 element，而
  `rendertype_cutout` 保留所有 alpha >= 0.1 的像素、RGB 原样写出。底下的机壳图是 256/256 不透明，
  bloom 只盖住绕组（cupronickel/kanthal 是 256 里的 168 px，superconductor 是全部 256），
  所以绕组上最后一次写赢，屏幕显示的正好是 `bloom.rgb`。**因此 RGB 必须原封不动** ——
  不是提亮、不是合成、不是逐通道 clamp：
  - 向白色提亮（第一次尝试，朝 255 加 30%）会去饱和中间调、只留高光。cupronickel `(136,54,13)`
    在 90% 饱和度变成 50% 的 `(172,114,86)` —— 玩家一眼看到的「半透明白膜」。
  - 拿合成后的 `_lit` 当发光底色（第二次尝试）会把颜色拖向机壳的去饱和棕，因为 `_lit` 是 bloom
    按 alpha 混在机壳上的结果，那是图像编辑器的产物，不是帧缓冲状态。
  - 自己生成 `<id>_glow.png`（第三次尝试）会把 alpha 拍平成 0/255、丢掉 128/192 的分级光晕权重。
    那个文件已不存在。
- **格雷的 bloom pass。** 模糊加光晕**不在这里重实现**。格雷的后处理链本来就在跑
  （`run/config/gtceu.yaml` 里 `bloom.type: UNREAL`），它靠 `TextureMetadataHelper.hasBloom`
  读每张贴图 `.png.mcmeta` 里的 `gtceu.bloom` 标志决定谁发光。所以脚本在两张 bloom 图旁写
  `{"gtceu": {"bloom": true}}`，格雷替我们做模糊。这也是文件必须保留格雷原始 128/192 alpha 的
  原因 —— 它们**就是**光晕权重。

那个 `.mcmeta` 有两件事，脚本都会断言：

- **里面没有 `connection_texture`。** 只有 `{"gtceu": {"bloom": true}}`，别无其它。加上连接纹理
  会让格雷去找一张 32×32 的 CTM 表来切那张 16×16 的发光层；没有那样的表。
- 它是承重的、不是装饰：`run/config/gtceu.yaml` 里 `emissiveTexturesHaveBloom: false`，
  关掉了格雷的兜底规则（「任何带满亮 lightmap 的都发光」）。没有这个显式标志，线圈会亮但不模糊。

注意由此带来的包装风险。`ModelEventHelper.onModifyBakingResult` 只要模型的**任何**贴图解析出一个
`GTTextureMetadata` 段就整个换成格雷的 `CTMBakedModel` —— 即使那一段只带 `bloom`。
对我们无害：`CTMMeshBuilder.buildCTMQuads` 把 sprite 在 `CTM_SPRITE_CACHE` 里没有条目的 quad
原样放过，而那个缓存只收声明了 `connection_texture` 的 sprite。线圈也从不走格雷自己的贴图注册
—— `smfcore:gt_ctm` 用自己的 `spriteGetter`，所以 `SCRAPED_TEXTURES` 保持空、`shouldWrap` 为假。
**保持这样：不要给 smfcore 的贴图加 `connection_texture`。**

实测（2026-11-14）：六张 bloom 图与格雷原件 MD5 相同（cupronickel 2341 B / 2907 B，
kanthal 2346 / 2856，superconductor 2410 / 2929），alpha 直方图逐档保留
（`a128=49 a192=38 a255=81`、`a128=27 a192=22 a255=119`、`a255=256`），每个 mcmeta 44 B，
亮态模型的 `emissive` 指向 `modern_industrialization:block/<id>_bloom`。
主 pass 颜色此前已逐像素验证：底图 + bloom（格雷）对 `_lit` + emissive（我们）在 cutout 规则下
三个线圈 **0 differing pixels, maxDelta 0**。

emissive 层必须满足两条：

- **分级 alpha 必须保留。** 128/192 是格雷模糊 pass 读的光晕权重，拍平就毁掉衰减。
  脚本比对直方图，任何漂移即失败。
- **亮态模型必须声明 `render_type: minecraft:cutout_mipped`。** 默认 solid 层上的 0-alpha 像素
  会被画成黑色，那会给光晕描一圈黑边。闲置模型**不能**声明 —— 它是 256/256 不透明的，
  属于默认层；脚本两条都断言。

`smfcore:electrolytic_cell` 用同一套模式但换成真动画：格雷把 `electrolytic_cell_active.png`
出成 16×32 两帧条带、带 `{"interpolate": true, "frametime": 20}`，所以
`tools/build-electrolytic-cell.ps1` 把两张贴图和格雷自己的 `.mcmeta` 逐字节复制。
**永不手写那个 `.mcmeta`** —— 时序就是原画。它只出在模组侧；包内故意没有电解池资源。

## 陈旧光晕：`GtBloomStaleHaloMixin`

格雷有个 bug，严重到看起来像我们的线圈坏了：用 debug stick 关掉一个 `active` 方块，
它的光晕可能继续悬在空中、底下没有方块。F3+T 不消失、破坏方块不消失，只有 level 卸载才清
—— 而同一 chunk section 里别的方块一发光，旧光晕就消失、新的顶替。**每个 section 同时只能有
一个光晕可见。** 格雷自己的线圈 bloom 行为一样。

机制在 safe-mode bloom 后端：

- `BloomRenderer.SafeMode.BLOOM_BUFFERS` 每个 chunk section 存一个已上传的 `VertexBuffer`，
  `drawBlockBloom` 无条件画每一条 —— 只跳过 `isInvalid()` 和没格式的。没有视锥检查、
  没有「这个 section 还有没有 bloom」的检查。
- 这张表只由 `SafeMode.bakeBloomChunkBuffers` 刷新，它在每次 section 重建的尾部跑，
  **在重建没产出 bloom 几何时直接 return**：
  `BufferBuilder builder = BLOOM_BUFFER_BUILDERS.get(sectionPos); if (builder == null ||
  !((BufferBuilderAccessor) builder).isBuilding()) return;`，两行后 `MeshData mesh = builder.build();
  if (mesh == null) return;` —— `BufferBuilder.storeMesh()` 对零顶点返回 null。
  于是空重建把上一次的 buffer 留在表里，而那个 buffer 就是继续被画的东西。
- blockstate 变化时没有任何失效。`invalidateSectionData` 只由 `ChunkEvent.Unload` 调、
  `invalidateLevelData` 只由 `LevelEvent.Unload` 调；`BloomShaderManager.deinitPostShaders`
  在 F3+T 时丢 `BLOOM_CHAIN` / `BLOOM_TARGET`，根本不碰这两张表。

`client.bloom.safe_mode` 看着像出路，其实不是。`run/mods` 里的格雷 jar
（`gtceu-1.21.1-8.0.0-SNAPSHOT+20261028-203457`）把 `SectionCompilerMixin` 的 normal-mode 分支
**编译掉了**：supplier 体就是 `SafeMode.getOrStartBloomBuffer`，没有 `SafeMode.enabled()` 调用、
没有 `getOrBeginLayer`，尾部无条件调 `bakeBloomChunkBuffers`。`normal/RenderTypeMixin` 有类文件
但不在那个 jar 的 `gtceu.mixins.json` 里。把 `run/config/gtceu-early.properties` 翻成
`client.bloom.safe_mode=false` 是正确的事务性清理（这个文件出厂是 `true`、默认是 `false`，
本实例没有模组需要它），但**在这里观察不到任何变化。不要靠追这个开关「修」这个 bug。**

我们的修法：`GtBloomStaleHaloMixin` 注入 `SafeMode.bakeBloomChunkBuffers` 的头部，
对任何重建没产出的 section 丢掉缓存的 bloom 状态。「没产出」读自 `BLOOM_BUFFER_BUILDERS`，
正是 bake 路径自己检查的那个条件，而且站得住：`getOrStartBloomBuffer` 的唯一调用者是
`SectionCompilerMixin` 装的那个 supplier，只对 `copyBloomQuad` 判为 emissive 的 quad 跑。

四条承重细节：

- **格雷不是依赖，也绝不能变成依赖。** mixin 目标是个带 `@Pseudo` 的字符串，所以纯 MI 安装
  永远解析不到 `BloomRenderer$SafeMode`，会静默跳过。三张表通过反射在 `GtBloomSafeModeAccess`
  里取，不用 `@Shadow` —— 在这些 `public static` 字段上用 `@Shadow` 会触发 Mixin 的
  「non-private static field」规则，且将来一改名就硬失败而不是优雅降级。
- **注入用 `require = 0`。** 这是在修别人的渲染器；格雷更新改了方法名时守卫应该安静，不该中断客户端。
- **移除动作排在 render 线程上**，绝不在原地做：它跑在 chunk worker 上，而 `VertexBuffer.close()`
  会下发 GL 删除。
- **排入前不检查 buffer 是否存在。** `finishBloomBuffer` 会从同一个 worker 通过
  `RenderSystem.recordRenderCall` 排入刚烘好的 section 的上传，而 `replayQueue` 是 FIFO，
  所以上一次重建的上传先跑、这次移除后跑。开一下再立刻关掉正是这个序列，也是常见情况。
  一个廉价预检让绝大多数从不持有 bloom 的 section 免于排队：只有 `BLOOM_BUFFER_SORT_STATES`
  或 `BLOOM_BUFFERS` 已有该 section 时才排。

守卫解析成功时打一条 `[SMF] GregTech bloom stale-halo guard active`，字段搬走时打一条 `warn`。
纯 MI 安装下什么都不打。

## 逐帧配对 bug（三台 gcym 面板脚本都中过；某些机器上观测不到）

`build-fritting-face.ps1`、`build-chemical-bath-face.ps1`、`build-cryo-tower-face.ps1`
在第三台暴露之前**都带着同一个真 bug**，编辑任何一个时这是最该保住的东西。

`overlay_front_active.png` 是 **16×48 三帧条带**，`overlay_front_active_emissive.png` 也是。
天真的 source-over 对每个帧索引都读 `$Plate.GetPixel($x, $y)`（**第一帧**）。结果是一条
「帧 1 和帧 2 都是帧 0 的面板 + 帧 1 / 帧 2 的辉光」，即**只有五个像素在动**，
而截图看上去仍像一张动的脸。实测：与正确重算差 **48 像素，maxDelta 93**；按「底图用自己那帧」
分解是 `[0, 22, 26]`，按「底图用帧 0」是 `[0, 0, 0]`。

修法是行索引 + 运动下限：

```powershell
if ($Plate.Height -ne $Size -and $Plate.Height -ne ($Size * $Frames)) {
    throw "composite plate is 16x$($Plate.Height); expected 16x16 or 16x$($Size * $Frames)"
}
$plateRow = if ($Plate.Height -eq $Size) { $y } else { ($FrameIndex * $Size) + $y }
$under = $Plate.GetPixel($x, $plateRow)
```

`$MinFrameDelta = 20` 然后拒绝写盘，除非每帧与帧 0 差至少这么多像素（格雷真条带是
**27 / 31 px**）。没有这个下限，这个 bug 对其他所有检查都不可见：alpha 剪影对、颜色对、
文件更小 —— 它只是几乎不动。`build-fusion-reactor.ps1` 从没有这个 bug，因为它的底图是 16×16、
它的 *emissive* 才是 16×64 条带，两层从不同时是条带。

字节级后果：三台机器的亮态条带修前全是 **530 B `CED0DDD0…`**、修后全是 **666 B `508C884E…`**，
因为格雷在全部 24 台 gcym 多元块上复用一套面板、输入完全相同。闲置面板（448 B `E955E207…`）
与 mcmeta（45 B `BB3E74F4…`）从未受影响。逐帧彩色数 **65 / 67 / 66**（闲置面板是 52）。

**运动下限不是常数，要按机器实测。** 上面那个 20 是 16×48 gcym 面板的值（格雷真条带 27 / 31 px）。
`build-reactor-face.ps1` 那台是 16×96 六帧、帧间只动 **7 / 11 / 10 / 9 / 8 px**，它的下限是
**6**；照抄 20 会直接误报。而且那台的辉光与底图同色，配对 bug 在它身上根本不可观测（详见该节），
所以下限在那台只防「整条冻住」，不是防「底板没跟着走」。定这个数之前先量原件的帧间差异。

同一个底板也可能在新脚本里**从一开始就没有**这个 bug：
`build-processing-array-face.ps1`（装配线面板）的 `New-Composite` 从第一版就带
`$plateRow = ($FrameIndex * 16) + $y`，因为它是从修好后的
`build-cryo-tower-face.ps1` 抄的。它的验证方式正是那一条：**故意用 buggy 配对重算**得
`differing = [0, 22, 26]`（非零 ⇒ 产物确实跟自己那帧走）。新脚本也要这么反证一次，
不要只正向对一下字节数就算完。

## gcym 面板复用：一个面板服务 24 台机器

对 `textures/block/multiblock/gcym/` 下每个子目录的 `overlay_front.png`、`_emissive`、`_active`、
`_active_emissive`、`_paused`、`_paused_emissive` 做哈希，每个文件名**恰好只有一个**不同哈希：
5718 B `5BA676BE…` 面板、219 B `74613D1A…` 辉光、10058 B `457B96DB…` 条带、
312 B `B4F324B0…` 辉光条带、571 B `CD68D4E0…` 暂停面板、569 B `FF79D391…` 暂停辉光。
所以三台机器的脚本钉**同一组**四个 MD5、产出**逐字节相同**的文件。
脚本保持分开是因为它们拥有不同的路径（一个脚本一套文件），不是因为美术不同。

**源在 `GregTech-Modern` 源码树，不在 Refreshed 转储里** —— 转储里根本没有
`block/multiblock/gcym/` 任何目录。源目录形如
`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/multiblock/gcym/<machine>/`。

## 具体机器

### 制冷机面板：`tools/build-freezer-overlays.ps1`

两台制冷机（`modern_industrialization:vacuum_freezer`、`smfcore:large_vacuum_freezer`）共用一张
前面板：MI 自己的 `overlay_front.png` / `overlay_front_active.png`（两棵树里字节相同，
md5 `367E97EA...` / `003ED62A...`）。两张都画在机壳之上，所以机壳换格雷防霜图后，旧蓝灰面板就对不上了。

那张面板里只保留一个**居中正方形**，且是重画的：x/y 3..12 的 10×10 方块（**偶数是硬要求** ——
奇数宽无法坐在 16 px 面的中心，早先 7×7 就看着偏心）。外面全是 alpha 0，
所以透出防霜机壳而不是 MI 的蓝灰板：

- 1 px 边框，用机壳自己的缝线色，取自
  `gtceu/block/casings/solid/machine_casing_frost_proof_ctm.png`：**row 23** 是横向连接格里那条
  横缝、**column 21** 是纵向连接格里那条竖缝（位于它们中心的左边）。两者都不是单色 ——
  会走过 `68,98,101` / `82,110,115` / `99,130,139`。每条缝都比一条边长，所以脚本从中间切一个窗口
  （`Select-SeamWindow`），把边的第 *k* 像素映到第 *k* 个采样：不重采样、不造色。
  上下都从左到右读 row 23；左右都从上到下读 column 21，所以框对称、横边连续；
- 边框内，光从面中心径向衰减：权重 `1 - distance / $GlowRadius`，归一化到最靠近中心的四个像素
  达到 1.0。内方块的四个角落在内切圆外、降到 0，这才让亮区读成圆而不是方；
- 闲置：边框 + 一块平暗屏（边框朝黑推 45%）；
- 运行：同一个场在呼吸 —— 48 帧、`frametime` 1、每游戏刻一帧、2.4 s 周期。颜色从权重 0 的屏幕色
  到权重 1 的强调色峰值，所以圆朝边缘淡出。升余弦，帧 0 最暗。动画只活在
  `overlay_front_active.png` 里，因为 MI 按运行标志换这两张贴图。

改尺寸就改脚本里的 `$SquareFirst` / `$SquareLast` —— **保持和为 15**（面宽 16 px），
否则运行直接报错退出。`$BezelWidth` 与 `$GlowRadius` 跟着走。

脚本每次跑验证五件事：方块外无任何不透明像素、方块内每个像素全不透明、边框跨帧不变色、
峰值帧中心比边缘亮 20 以上、辉光真的在动（帧 0 与帧 24 亮度差 25 以上）。

强调色：真空制冷机用 MI 自己的蓝（`123,184,210` → 峰值 `212,255,255`），
大型那台用格雷钛色（`0xED8EEA` → 峰值 `255,214,250`）。脚本顶部那张表是唯一改动处。
**不要加别的机器**：每台机器有自己的前面板设计，这个脚本只拥有这两台制冷机。

它跑在 `build-gt-pack.ps1` 的 `[post]` 里，因为 `-Clean` 会抹掉 `assets/`、把包内覆盖全丢掉。

### 等离子涡轮面板：`tools/build-plasma-turbine-face.ps1`

`modern_industrialization:plasma_turbine` 是**唯一一台前面板不是从格雷的相似机器移植**的。
它取格雷 `gtceu:steam_large_turbine` 的屏幕
（`multiblock/generator/large_steam_turbine/overlay_front.png`，md5 `E0028442…`；四帧条带
`overlay_front_active.png`，md5 `EBDDFA0D…`）**只重新着色** —— 美术从不重画、从不阈值化。
像素分类按这个顺序判定（**标记在黑色窗口内部，先测窗口会把它们冻住**）：

1. **标记** —— 格雷的三档绿阶 `30,102,0` / `53,178,0` / `76,255,0`。这是屏幕上唯一会动的部分。
   它变成色轮，每档拖尾保留亮色的份额（0.40 / 0.70 / 1.00），拖尾比例因而保住。
2. **雪佛带** —— y11..12 的金带。棕色填充 `59,55,32` 取 `plasma_handling_iridium_machine_casing`
   色集的暗端，金色（闲置 `204,170,0` / 运行 `255,216,0`）取亮端。于是这条带与机壳的动画部分
   同步变色。
3. **受保护** —— 上方黑色窗口 `x3..12, y3..7`，原样拷出。
4. **框** —— 其余全部，用机壳调色板重画。格雷的八个色调保序，所以框的明暗读起来和原来一样。
   色阶从机壳最暗调到**第六档**、不是最亮档：停到顶会把框洗成近白。

时序：闲置一帧；亮态 50 帧、`frametime` 2，即 **100 tick**，正好是机壳的 5 帧 × `frametime` 20
—— 周期对齐才让两者同步亮而不是各漂各的。色相滑移**烘进帧里**，不交给 mcmeta 的 `interpolate`：
插值条带会把四个转子相位糊掉。转子本身保留格雷自己的速度（源四帧、每帧推进）。

脚本每次跑验证：受保护窗口内没有像素变化、重绘类之外没有像素与格雷原图不同、三档拖尾都出现、
标记至少扫过 20 个色相、雪佛带至少经过 20 种颜色、框正好落在八个源色调上、闲置带停在机壳的静息色。

`@( @(3,3,12,7) )` 必须写成一元逗号 `,@(3,3,12,7)`；否则 PowerShell 会把它摊平成四个 Int32，
索引时报 `Unable to index into an object of type System.Int32`。

**状态（2026-11-14 03:21）**：用户已接受产出的面板并确认**暂时不需要改动**。
它不再是待办项，静静待在「可能重画」里等明确请求。**不要为了「改进」重跑脚本** ——
每次运行都会重写那两张包内 PNG 与 mcmeta。

### 合金高炉面板穿在裂变炉上：`tools/build-fritting-face.ps1`

`smfcore:electric_fritting_furnace` 穿格雷 `gtceu:alloy_blast_smelter` 的**前面板**
—— 机壳保持我们自己的。三件事一起动、必须一起动：面板、结构要求的机壳、控制器自身的机壳。

**源**在 GregTech-Modern 源码树，不在 Refreshed 转储里（转储里没有
`block/multiblock/gcym/blast_alloy_smelter` 目录）。四个文件同时钉 md5 **与字节数**：
`overlay_front.png`（5718 B，`5BA676BE…`，134 opaque / 52 colours）、
`overlay_front_emissive.png`（219 B，`74613D1A…`，18 opaque）、
`overlay_front_active.png`（16×48，10058 B，`457B96DB…`，402 opaque = 134 每帧）、
`overlay_front_active_emissive.png`（16×48，312 B，`B4F324B0…`，69 opaque = 23 每帧）。

**shell 换装，三处协同编辑：**

1. `ElectricFrittingFurnaceBlockEntity.shapeForCoil` —— 成员 `'a'` 从
   `SimpleMember.forBlockId(MI.id("heatproof_machine_casing"))` 换成
   `SimpleMember.forBlock(SMFBlocks.HIGH_TEMPERATURE_SMELTING_MACHINE_CASING)`，同一个
   `ShapeTemplate.LayeredBuilder` 的 `MachineCasings.get(SMFCore.id(CASING_ID))` 取代
   `MachineCasings.HEATPROOF`。模板的 casing 只决定成型仓报出的 casing
   （`ShapeMatcher.java:215 hatch.link(template.hatchCasing)`），从不参与成员匹配 ——
   但仓面板必须和周围的墙同材质。
2. `assets/smfcore/models/block/electric_fritting_furnace.json` —— `"casing"` 换成**带命名空间**的
   `smfcore:high_temperature_smelting_machine_casing`。`MachineCasings.get(String)` 是
   `get(ResourceLocation.isValidPath(name) ? MI.id(name) : ResourceLocation.parse(name))`，
   所以完整 id 可以当 casing 名用。
3. `assets/smfcore/models/machine_casing/<path>.json` —— **新文件，且必需**：MI 在
   `casing.key.withPath(p -> "machine_casing/" + p)`（`MachineBakedModel.getCasingModelId`）解析外壳，
   缺了就抛 `Machine casing model "…" does not exist.`。它和 MI 自己 datagen 用的
   `use_block_model` 间接同款 —— 121 B，指向 block，而 block 的 blockstate 模型已经是
   `smfcore:gt_ctm`。经由 block 而不是直接声明 `smfcore:gt_ctm`，能让外壳与它嵌在其中的墙**构造上**
   完全一致，且 `BakedModelWrapper` 转发每个方法（`getQuads`、`getModelData`、`getRenderTypes`…），
   所以 CTM 与 MI 的 `MachineModelClientData` 照样穿过。

**仿制品必须在第一个形状建出来之前就存在。** `MachineCasings.get` 对没人注册过的 key 会抛，
而 `ShapeTemplate` 在 `SHAPE_VARIANTS` 初始化时就把 `MachineCasing` 捕获下来 ——
所以两处 `createBlockImitation`（这个 casing 与既有的 `nonconducting_casing`）放在
`SMFMachines.init()` 顶部、第一个 `shapeForCoil` 之上。

两个配方（`data/smfcore/recipe/electric_fritting_furnace{,_assembler}.json`）仍写
`heatproof_machine_casing`；用户只要求结构成员与外壳美术，所以**没有动**。

运行结果：闲置 **448 B `E955E2074CD08596C360094CFFF39137`**、亮态 **666 B
`508C884E3DD4241381CD7CBBFFA65D01`**（3 帧，mcmeta `{"animation":{"frametime":16}}` 45 B ——
格雷自己的 16 tick 时序）、控制器模型 521 B、casing 模型 121 B。幂等（连跑两次 `changed=0`）。

**备份必须记住「不存在」。** 第一版按需复制，静默破坏了 `-Restore`：三个包内文件首次运行前不存在，
什么都没复制，于是**第二次**运行把脚本刚产出的美术「备份」了 —— restore 变成保留新面板的空操作。
现在 `Initialize-Backup` 在第一个字节出去之前跑一次，写
`%TEMP%\fritting-face-before\manifest.tsv`（`root <TAB> rel <TAB> present|absent <TAB> md5`）；
`-Restore` 删掉记作 absent 的、拷回记作 present 的。`-WhatIf` 完全不碰备份根。

它坐在 `[post]` 里（`-Clean` 抹掉那三个包内文件，`src/` 下两个模型活下来）。
`build-gt-ctm-casing.ps1` **不需要**改表：它的 `high_temperature_smelting_machine_casing` 条目是
`IsMachineCasing = $false`，那个标志只门控**它自己**是否写/期望 `models/machine_casing/<id>.json`
—— 这个文件归本脚本拥有。

### 同一个面板穿在大型化学浴上：`tools/build-chemical-bath-face.ps1`

`smfcore:large_chemical_bath` 穿格雷 `gtceu:large_chemical_bath` 的前面板，
**别的都不动**：控制器模型已经声明
`"casing": "modern_industrialization:clean_stainless_steel_machine_casing"` 且
`default_overlays.front` / `front_active` 指向
`smfcore:block/machines/large_chemical_bath/overlay_front(_active)`。所以只要把这两张 sprite
放进包里就完成了移植，**本脚本一个 JSON 都不写** —— 裂变炉需要两处模型编辑，这台需要零处。
模型以只读方式打开，检查它仍然点名这两张 sprite、仍然在我们自己的 casing 上跑
`modern_industrialization:machine` loader，写完后重读证明字节完全相同。

**模组自己的回退美术保持不动，它本身就是坏的 —— 不要在这里「修」它。**
`src/main/resources/assets/smfcore/textures/block/machines/large_chemical_bath/` 里
`overlay_front.png` 是 265 B / 120 opaque 的平涂 12×12 方块，
`overlay_front_active.png` 是 **16×96 六帧且没有 `.mcmeta`** —— MI 把一个槽位当一张 sprite 采样，
那六帧会被压进一个 16×16 面里。替换那个文件是另一件事；包内覆盖完全遮住它，所以移植在不碰它时
就是正确的。

`-Restore` 时脚本会剪掉它建的包内目录：只删三个文件会留下空的 `large_chemical_bath/` 壳，
让还原后的树与原始树不同。备份清单在 `%TEMP%\chemical-bath-face-before\manifest.tsv`，
在第一个字节前写一次，未存在过的文件记 `absent` —— 与裂变炉同一条教训。

### 格雷大型蒸馏塔面板穿在深冷分馏塔上：`tools/build-cryo-tower-face.ps1`

`smfcore:cryogenic_fractionation_tower` 穿 `gtceu:large_distillery` 的前面板。
移植本身不碰任何 JSON：`src/main/resources/assets/smfcore/models/block/
cryogenic_fractionation_tower.json` 已经带 `"loader": "modern_industrialization:machine"`
和指向 `smfcore:block/machines/cryogenic_fractionation_tower/overlay_front(_active)` 的
`front` / `front_active`，所以把两张 sprite 放进包里就是全部，和化学浴一样、和裂变炉不同。

**控制器机壳随后换成了 `frostproof_machine_casing`**（530 B，MD5
`AD40CDE3C68A8AACF1B591AD486E444A`；原来是 `solid_titanium_machine_casing`，534 B
`6D749251894CA1DA76CD5C2115038C16`）。那是这台机器唯一一次 JSON 编辑，也是让控制器外壳与墙
一致的东西：`CryogenicFractionationTowerBlockEntity` 一直用 `MachineCasings.FROSTPROOF`
当仓 casing、用 `SimpleMember.forBlockId(MI.id("frostproof_machine_casing"))` 建成员 `'a'` 与 `'d'`，
所以模型跟上之前，控制器是结构里唯一穿不同面板的方块。
`MachineCasings.FROSTPROOF` 是
`createBlockImitation(MI.id("frostproof_machine_casing"), () -> MIMaterials.ALUMINUM.getPart(
MIParts.MACHINE_CASING_SPECIAL).asBlock())`，而外壳模型
`assets/modern_industrialization/models/machine_casing/frostproof_machine_casing.json`（321 B，
`smfcore:gt_ctm`）本来就存在 —— 由 `build-gt-ctm-casing.ps1` 写出，其表条目钉
`GtBase = block/casings/solid/machine_casing_frost_proof`、
`BaseMd5 = 1873DE110DCBC985EBE3317842EFADF2`、`SheetMd5 = C3FC864A3619B8B648750B93D36BC482`、
`IsMachineCasing = $true`。别的都没动：两个配方仍列 `turbo_machine_hull` / `distillery`，
没有数据文件提到这两个 casing。

**这个脚本也守卫模组自己的回退美术。** `src/main/resources/assets/smfcore/textures/block/
machines/cryogenic_fractionation_tower/` 里 `overlay_front.png`（**26886 B**，其中 26 488 B 是
`iTXt` 块 —— 像素是 156 px 平涂块、14 色）与 `overlay_front_active.png`（433 B，156 px，15 色，
**无 mcmeta**）。它们是包覆盖掉的那份回退，所以脚本写前写后各取 MD5
（`8B73487AB76B` 与 `43DBF6B57883`），动了就失败。与化学浴同姿态：回退不是这份活。

`-Restore` 删三个包内文件后剪掉空掉的 `cryogenic_fractionation_tower/` 目录；
`%TEMP%\cryo-tower-face-before\manifest.tsv` 把三个都记 `absent`，因为首次运行前目录不存在。

### 格雷大型化学反应器面板穿在超压反应堆上：`tools/build-reactor-face.ps1`

`smfcore:hyper_pressure_reactor` 穿 `gtceu:large_chemical_reactor` 的前面板。同样是零 JSON 编辑：
`models/block/hyper_pressure_reactor.json`（503 B）已经带 `"loader": "modern_industrialization:machine"`、
`"casing": "clean_stainless_steel_machine_casing"` 与指向 `smfcore:block/machines/hyper_pressure_reactor/
overlay_front(_active)` 的 `front` / `front_active`。

**这台的面板和前三个不是同一套字节，两处都不同：**

| | 前三个（gcym 面板） | 大型化学反应器 |
|---|---|---|
| 亮态帧数 | 3（16×48） | **6（16×96）** |
| frametime | 16 | **2** |
| 闲置面板 | 5718 B `5BA676BE…`，134 px / 52 色 | 2006 B `FB5C85BB…`，**196 px / 14 色** |
| 闲置辉光 | 219 B `74613D1A…`，18 px / 9 色 | 150 B `D0A215EE…`，20 px / **1 色 `(25,25,25)`** |
| 亮态条带 | 10058 B `457B96DB…`，每帧 134 px | 2260 B `5325A0A2…`，每帧 196 px / 20 色 |
| 亮态辉光 | 312 B `B4F324B0…`，每帧 23 px | 393 B `373956C5…`，每帧 **44 px** |
| mcmeta | 87 B `{"animation":{"frametime":16,"frames":[0,1,2]}}` | 43 B **无 frames 字段** |

**它在 `block/multiblock/large_chemical_reactor/`，不在 `gcym/` 下** —— 24 个 gcym 多方块之外还有
直属目录。`GregTech_Refreshed_v0.7_Modern` 也没有这套图（转储里的
`block/machines/chemical_reactor/` 是单方块机器的另一套美术），只能读 Modern 源码树。

**在这台机器上「逐帧配对」那个 bug 观测不到，说清楚原因再写闸。** 它的辉光颜色与底图逐像素相同：
闲置 `glow != plate` 是 **0 / 20**，亮态六帧全是 **0 / 44**。source-over 因此是恒等变换 ——
`correct`（底板用自己那帧）与 `buggy`（底板一律用第 0 帧）产出的像素**完全相同**
（`differing = [0,0,0,0,0,0]`），两者的帧间运动也都是 `[7,11,10,9,8]`。所以：

- 行索引仍然照写（`$plateRow = ($FrameIndex * 16) + $y`），这是唯一正确的写法，换一台机器就立刻生效；
- **`$MinFrameDelta` 必须降到 6**。格雷这台自己的底板帧间只动 **7 / 11 / 10 / 9 / 8 px**，
  沿用前三个脚本的 20 会直接误报 `active frame 1 differs from frame 0 in only 7 pixel(s)`；
- 脚本多打一行 `glow : recolours the plate in 0 px idle / [0,0,0,0,0,0] px active`，把「这层只为格雷的
  bloom 而存在、压平是恒等」这件事写进输出，不然下一个人会以为运动闸在保护什么。

实测产物：闲置 **283 B `D508D887…`**（196 px / 14 色）、亮态 **459 B `BB52DE1D…`**（每帧 196 px，
色数 `20/20/20/20/20/19`）、mcmeta **44 B** `{\n  "animation": {\n    "frametime": 2\n  }\n}\n`
（44 而不是 43，因为多了一个换行符；格雷原件末尾没有换行）。Pillow 独立复算：闲置与六帧
`differing = 0`、alpha `mismatch = 0`、`buggy vs correct = [0,0,0,0,0,0]`。

#### 色调：格雷的浅灰重映射到 `electric_blast_furnace` 的七档（2026-11-19，最终口径）

**移植不改色**是前三台的默认口径，**这台是例外**：格雷那套面板的灰是「亮机壳」，`#B2B2B2` 一路到
`#4C4C4C`，132 个面色像素里 57 个是 `#999999`；摆在 `clean_stainless_steel_machine_casing` 上读起来几乎发白。

**参考源最终定为 `modern_industrialization:electric_blast_furnace`。** 第一版按用户当时的说法参考了
`large_chemical_bath`（压到 `#2F2F2F` 近黑），被用户否掉 —— **「太深了」**。EBF 才是对的参照，三条理由：

1. 它是**同一份资源包里**的机器前面板（`build-machine-skins.ps1` 的产物），不是格雷的，所以天然属于本包的机器色族；
2. 本体是**中性机壳**灰族（`max-min` 只有 4..6 的暖灰），不是 bath 那种带黄铜/绿液的有色族；
3. 它**恰好七档**灰阶梯，而格雷这台存活下来的灰也**恰好七档** —— 于是 1:1 位置对应，
   不用凭空发明台阶、也不用把格雷两档并成一档。

```powershell
$BezelLevels = @(47, 53, 62, 69, 77, 78)     # 框线灰：清成 alpha 0（这一层用户认可，保持）
$ToneRamp    = @{ 25=#191919; 76=#312E29; 102=#3D3934; 127=#4A4641; 153=#595652;
                  178=#6B6762; 204=#79756F; 255=#85807B }   # EBF 七档暖灰
$BezelPerFrame = 64      # 每帧清掉多少；196 -> $FaceOpaque = 132
```

EBF 的阶梯（写进脚本注释，可逐字对回原图）：
`#312E29` → `#3D3934` → `#4A4641` → `#595652` → `#6B6762` → `#79756F` → `#85807B`（luma 46 → 129）。
格雷的 `#4C4C4C #666666 #7F7F7F #999999 #B2B2B2 #CCCCCC #FFFFFF` 按序对应上去；
本体 `#999999` 落 `#595652`（普通机器灰，不是近黑）。

- **必须用暖灰，不要用严格中性灰。** EBF 的七档是 `R > G > B`；换成 `#595959` 这类中性灰会比旁边的机器显冷。
- **第一段不是「只清外圈」。** 六档框线灰同时也是面内分隔线：`row 8` 横贯整块面板、`column 6` 竖分
  表盘与屏幕。清成透明由机器自己的 casing 收口 —— 这层用户两轮都认可。
- **`#191919` 必须是恒等条目**，它就是 emissive 的屏幕底色（20 个亮像素全是这一色），保持不动才让
  source-over 仍是恒等变换；它进表同时意味着**任何别的未映射灰照样 throw**。
- **两段都不碰彩度非零色**：动画紫/绿带 144 像素逐像素未变（`0 changed`），帧间运动仍是 7/11/10/9/8 px。

实测：闲置 **255 B `876E8FA2…`**（132 px / 8 色，均值亮度 **67.2**）、
亮态 **591 B `BD77768F…`**（每帧 132 px，色数 `14/14/14/14/14/13`）、mcmeta **44 B 未变**。
亮度三个参照点：格雷原图 **111.8** → 被否掉的 bath 版 **41.7** → 现在 **67.2**；
EBF 参考图本身 196 px 全幅均值 87.2（含它自己的屏幕与彩色仪表，不是同口径，只看量级）。

**四处闸，缺任何一个都会静默走回头路：**

- 每帧清掉的框线数必须**恰好等于** `$BezelPerFrame = 64`（196 → 132）。首版写成
  `$SrcIdle.Opaque - $BezelPerFrame` 算出 132，实测 64，当场 FAILED —— 减法方向别猜，先量；
- `Ramped > 0`，否则报 `the tone ramp matched nothing; the face is still GregTech grey`；
- 恒等屏像素与非恒等重映射**分开计数**（`Identity` / `Ramped`），报告行才不会把 132 混成一个数；
- **`Test-ToneReference`：七个目标色必须真的出现在 EBF 那两张图里。** 这是「参考某台机器的色号」
  唯一可验证的落地方式：md5 钉死 `3B135F94BE98` / `A7A27CA61BA1`，逐色查存在性，缺一个就 throw。
  两张图按**并集**判定 —— 运行帧把仪表画成绿/橙动画，所以 idle 有的色在 active 里可以不存在。
  剪影闸另换方向正确的一条：**面色像素必须是格雷底图的子集**，外加六帧剪影两两一致。

**`Byte -shl` 的坑（这条会静默毁掉整个校验）：** `$c.R` 是 `Byte`，`Byte -shl 16` 会把结果**掩回 8 位**，
于是 25 种颜色全部塌进自己的蓝通道 —— 症状是 `contains 0x79756F = False`，打印出来的集合全是
`0x0000xx`。必须先转 `[int]` 再移位：`([int]$c.R -shl 16) -bor ([int]$c.G -shl 8) -bor [int]$c.B`。

换任何一台新面板时先问一句：**这台要不要跟 EBF 对齐？** 要对齐就把这两段抄过去，但要**重新量**
`$BezelLevels`（每套美术的框线灰不同，抄数值必错），`$ToneRamp` 可以照抄这七档 ——
只要新机器的存活灰也是七档且升序。档数不同就得重新配对，不能硬套。

**它守卫的模组回退是三件而不是两件**，因为回退目录里连 mcmeta 都有：
`overlay_front.png` **27931 B `E7F602EDAB78`**（同样带巨型 `iTXt`，像素是 168 px 平涂块）、
`overlay_front_active.png` **767 B `9C42C1897A2E`**（16×96）、
`overlay_front_active.png.mcmeta` **43 B `BB803E645E37`**。三件写前写后各取 MD5，动了就失败。

`-Restore` 删三件后剪掉空掉的 `hyper_pressure_reactor/` 目录；
`%TEMP%\reactor-face-before\manifest.tsv` 三行全 `absent`。幂等实测 `changed = 0`。
色调那一轮改前的包内三件备份在 `%TEMP%\reactor-face-tone-before\`（302 B / 698 B / 44 B）。

### 格雷装配线面板穿在批处理阵列上：`tools/build-processing-array-face.ps1`

`extended_industrialization:processing_array` 穿 `gtceu:assembly_line` 的前面板。
**这台的目标命名空间是 `extended_industrialization`，不是 `smfcore`**，而且
EI 的 controller model **不在磁盘上**：它在
`run/mods/[扩展工业化] extended-industrialization-1.15.45-1.21.1.jar` 里的
`assets/extended_industrialization/models/block/processing_array.json`（528 B），
内容是 `"casing": "clean_stainless_steel_machine_casing"` + `default_overlays`
（`front` / `front_active` 指 `extended_industrialization:block/machines/processing_array/
overlay_front(_active)`）+ `"loader": "modern_industrialization:machine"`。
所以包内**不需要** blockstate / model / item model（包内这三者也确实不存在）。

**守卫要读 jar，不能读磁盘。** 脚本用
`Get-EiJarPath`（在 `run/mods` 匹配 `extended-industrialization.*\.jar$`）+
`Read-ZipEntryText`（`ZipFile::OpenRead` + `GetEntry` + `StreamReader`）把那份
model 读进来验四件事，少一件就拒绝写盘：

- `"front"` 仍指 `extended_industrialization:block/machines/processing_array/overlay_front`；
- `"front_active"` 仍指同目录 `_active`；
- `"loader"` 仍是 `modern_industrialization:machine`；
- `"casing"` 仍是 `clean_stainless_steel_machine_casing`，且全文**不得出现 `gtceu:`**（出现了就说明有人开始连壳一起抄）。

写盘后重读一次那份 528 B 证明逐字节未变。

**这两张面本来就已经在包里，但它们是另一个脚本的产物。** 包内
`assets/extended_industrialization/textures/block/machines/processing_array/` 的
`overlay_front.png`（26658 B `6EDA2F8C2621`）与 `overlay_front_active.png`
（26674 B `E3C552693542`）是 `build-gt-pack.ps1` 第 3 步从 `CTMI.zip`
拷来的 EI 平涂面（两张都带巨型 `iTXt`，像素只是 `x2..13/y2..13`
的 144 px 实心块）。所以这个脚本多了一道别人没有的闸
`$PriorSprite`：已存在的两张图必须要么是那两个钉死的 CTMI 哈希，
要么是**本脚本自己的输出**（逐像素比对），否则报
`someone repainted it by hand`。这样既幂等，又不会静默覆盖手改。

**还要把路径写进 `build-gt-pack.ps1` 的 `$script:KeptFromCtmi`。** 那个数组的
CTMI 拷贝发生在 `[post]` **之前**，不加这两条的话，每次增量重建都会把 EI
的平涂面盖回植入结果。

面板本身就是 gcym 那套：源目录
`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/multiblock/assembly_line/`
（**直属 `multiblock/`，不在 `gcym/` 下**，与大型化学反应器同命运），
六张图与 24 个 gcym 多方块**哈希全等**，因此产物与
`electric_fritting_furnace` / `large_chemical_bath` / `cryogenic_fractionation_tower` 逐字节相同：

| 文件 | 字节 | md5 |
|---|---|---|
| `overlay_front.png` | 448 B | `E955E2074CD08596C360094CFFF39137` |
| `overlay_front_active.png` | 666 B | `508C884E3DD4241381CD7CBBFFA65D01` |
| `overlay_front_active.png.mcmeta` | 45 B | `BB3E74F463FB005B83D58D75B27FA856` |

`16×48` 三帧、frametime 16（**不是** 超压反应堆那套 16×96 / frametime 2）。
逐帧严格对配已经写进 `New-Composite`（`$plateRow = ($FrameIndex * 16) + $y`），
所以这台**从一开始就没有**那个逐帧配对 bug；`$MinFrameDelta` 用 gcym 的
**20**。Pillow 独立复算：闲置 `differing = 0`、三帧逐帧 `[0,0,0]`，而
**故意用 buggy 配对重算得 `[0, 22, 26]`**——这就是底板确实跟着自己那帧走的
证据（与前三台当初那 48 px 同级）。帧间运动 `27 / 31 px`。

模组侧没有回退美术要守（`src/main/resources/assets/extended_industrialization`
根本不存在，面就是直接盖在 EI 自带的那张上），所以这个脚本没有
`$ModFallbackLeaves`。`-Restore` 按 `%TEMP%\processing-array-face-before\manifest.tsv`
回滚（两张 `present` + mcmeta `absent`）并剪掉空掉的目录。

## 归属一览（谁写哪个目录，防止互相覆盖）

| 脚本 | 拥有的输出 |
|---|---|
| `build-gt-ctm-casing.ps1` | `models/machine_casing/<id>.json` 与对应 blockstate/CTM 图（表驱动，`IsMachineCasing` 门控） |
| `build-gt-ctm-coil.ps1` | 线圈的 `<id>_lit(_ctm).png`、bloom 图与 mcmeta、亮态/闲置模型、item model（模组 + 包两层） |
| `build-electrolytic-cell.ps1` | 电解池两张贴图与格雷的 mcmeta（仅模组侧） |
| `build-freezer-overlays.ps1` | 两台制冷机的 `overlay_front(_active).png`（仅包内） |
| `build-plasma-turbine-face.ps1` | 等离子涡轮两张 PNG + mcmeta |
| `build-fritting-face.ps1` | 裂变炉面板三件（包）+ `models/machine_casing/<id>.json`（模组） |
| `build-chemical-bath-face.ps1` | 大型化学浴面板三件（仅包内，零 JSON） |
| `build-cryo-tower-face.ps1` | 深冷分馏塔面板三件（仅包内） |
| `build-reactor-face.ps1` | 超压反应堆面板三件（仅包内；六帧、frametime 2；**唯一做色调压暗的脚本**，见该节 `$BezelLevels` / `$ToneRamp`） |
| `build-processing-array-face.ps1` | EI 批处理阵列面板三件（仅包内；且负责 `build-gt-pack.ps1` 的 `$script:KeptFromCtmi` 两条） |

改任何一件之前先确认它归谁 —— 两个脚本写同一个文件就是历史上丢贴图的那条路。

一个归属可以跨命名空间：`build-processing-array-face.ps1` 写的是
`assets/extended_industrialization/`，不是 `assets/smfcore/`。判断标准不是命名空间，而是
「这个文件谁写」。
