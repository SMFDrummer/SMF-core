# SMF-core 交接文档（上一会话上下文总结）

> 用途：给接手的新会话 Agent 作为起始上下文。写于一次系统重装前。
> 读者假定：完全不了解本仓库与本次会话历史，但熟悉 Minecraft 模组开发。

---

## 1. 项目与环境（先读这段，含硬性约束）

- 仓库：`D:\IdeaProjects\SMF-core`（工作目录）
- 技术栈：**NeoForge 1.21.1 + Kotlin 2.0.0 + Java 21**，Modern Industrialization（MI）2.5.6 的附属模组，ModDevGradle，Gradle 9.2.1 wrapper
- **验证方式只有一种：`./gradlew.bat build`**。项目 `AGENT.md` 明确要求**永远不要运行 `runClient`** —— 所有渲染/视觉结论必须来自静态分析或像素级检查，最终由用户在游戏内确认。
- `.refer/` 是参考源码目录（不可提交的内容）。当前有：
  - `.refer/Modern-Industrialization-1.21.x/`（MI 源码，含 `src/generated` 数据生成产物 —— 查 MI 的模型/配方/标签/语言都在这里）
  - `.refer/GregTech-Modern-1.21/`（GTCEu 源码，`src/generated` 同理）
  - `.refer/GTNH-core-mods-1.7.10/`（5 个 GTNH 老 jar，只作多方块结构风格参考）
  - `.refer/tsassembly-1.0.5.jar`（连接纹理模组，仅调研过）
- git：用户名 SMFDrummer，邮箱 1323152000@qq.com，远端 `https://github.com/SMFDrummer/SMF-core.git`，分支 `main`。`gh` CLI 未安装。推送偶尔失败（`Failed to connect to github.com port 443`），重试即可。
- PowerShell 环境注意：`git commit -m` 的引号在 harness 下会出问题，请用 `git commit -F <file>`；`ConvertFrom-Json` 对含冒号的键（如 `athena:loader`）会报错，改用 node 解析 JSON。

---

## 2. 用户的工作方式（必须遵守，吃过教训）

1. **中文交流**，风格直接、要求证据。汇报时要写"我实测/我读到"，不要写没验证的断言。
2. **用户给的 KubeJS 形状里，`noHatch()` 是导出工具的默认值，不是规格**。真正的规格写在**注释**里（例：`// 物品输入输出能量输入` → 该角色要允许 `hatchOf(item in/out + energy)`）。看到 `noHatch()` 不要照抄，也不要为此提问，按注释办。
3. **形状里的空格是有意义的，绝对不要"填实"**。典型案例：`" aaa "` 这种切角是**故意**的，五层叠起来是**伪圆柱**（八边形轮廓）；那些角是盲槽（两侧被外壳夹住，不通内腔）。曾经我把它填满，被明确批评。
4. **不要为省事去反编译 jar**，会撑爆上下文。优先读：jar 元数据（`neoforge.mods.toml`）、类/包名、mixin 配置、jar 内的文本资源（json/lang）。需要看具体类时**只请求单个类**。`jadx` MCP 曾两次尝试：`jadx-headless-mcp` 无法索引 jar 内 class；`jadx-mcp-server` 需要 JADX-GUI + AI MCP 插件监听 `127.0.0.1:8650`（写此文档时不可用）。
5. **用户会自己重绘贴图**。覆写他们的贴图前先备份（本会话用 `<file>.png.user-redraw` 这种非 `.png` 后缀，游戏不会加载）。
6. 贴图要求：**精细、有层次感、有美感**，明确反对"一种颜色的像素画横线"。
7. 参考素材：MI/GT 的 `.refer` 源码与贴图**可以**参考乃至照搬（用户明确同意过一次照搬 GT 贴图，并表示许可证由他负责、之后会自行重绘）。
8. 用户经常一次给多条任务（编号列出），逐条做完再汇报，并如实标注副作用与取舍。

---

## 3. 本次会话完成的工作

### 3.1 散热器 `smfcore:heat_vent`
- 方块：`HeatVentBlock`（`blocks/HeatVentBlock.kt`）实现 `ActiveBlock`（`active` 布尔属性）；`SMFBlocks.HEAT_VENT` 用 `BlockBehaviour.Properties.ofFullCopy(Blocks.IRON_BLOCK)`
- **`active` 由"所在多方块机器是否正在跑配方"驱动**（不是红石）：`mixin/CraftingMultiblockActiveMembersMixin.java` 注入 `AbstractCraftingMultiblockBlockEntity.tick()` 尾部，扫描结构成员位置，凡是 `ActiveBlock` 就点亮；`SMFMemberStateRestore.kt` 负责区块卸载/拆除时的延迟还原（避免在 `setRemoved` 里访问世界导致存档死锁）；`MultiblockMachineRemovalMixin.java` 处理 MI/KubeJS 控制器的拆除
- CTM：Athena `athena:ctm`，5 角色 `textures/block/casings/heat_vent/ctm/{0..4}.png`，另有 `heat_vent_active/` 一套（烧红配色）
- 配方：工作台 `ABA/BCB/ABA` → **2 个**（A=MI 铝板、B=`annealed_copper_large_plate`、C=`annealed_copper_rod`）；装配机 4+4+1 → 2 个，`eu 8`、`duration 200`（=10 秒）

### 3.2 电力烧结炉 `smfcore:electric_fritting_furnace`（改动最大）
- **结构按用户给的 KubeJS 逐字实现**（5×5×5 伪圆柱），五片（depth 0→4，每片 7…实际上每片 5 行）如下，**空格必须保留**：
  ```
  [" aaa ", " bbb ", " ccc ", " bbb ", " aaa "]
  ["aaaaa", "b   b", "c   c", "b   b", "aaaaa"]
  ["aaaaa", "b   b", "c   c", "b   b", "aaaaa"]
  ["aaaaa", "b   b", "c   c", "b   b", "aaaaa"]
  [" a#a ", " bbb ", " ccc ", " bbb ", " aaa "]
  ```
  `a`=热防护外壳（**可放 hatch**）、`b`=线圈、`c`=散热器、`#`=控制器（第 5 片底行中央）
- **坐标系（重要）**：`ShapeTemplate.LayeredBuilder#build` 映射为 `add(kAdjusted, jAdjusted, -iAdjusted, ...)` → **外层数组=深度、层内行=高度、字符=宽度**；**控制器必须写在最后一个切片**（机体在 +z 侧；MI 自己的机器用 `add3by3` 把机体放在 z=0..2，`build()` 会移除控制器自身位置）
- **线圈分档（完全看结构，无螺丝刀）**：`CoilTier` 枚举 cupronickel 32 / kanthal 128 / superconductor 512；机器持有**三个形状**（`SHAPE_VARIANTS`，每档一个具体线圈）；`AbstractElectricCraftingMultiblockBlockEntity` 接收 `ShapeTemplate[]`；档位读 `activeShape.activeShapeIndex`；`banRecipe(recipe) = recipe.eu > 档位上限`（MI 的 `CrafterComponent.getRecipes` 会跳过被 ban 的配方）；`getMaxRecipeEu = max(继承值, 档位上限)`（否则 512 档会被 MI 的多方块档 128 卡死）
- **GUI 等级选择**：注册 MI 的 `ShapeSelection` 组件（客户端渲染器 MI 已全局注册，无需写客户端代码），显示 `fritting_tier.smfcore.<线圈>` 三个名字
- **REI**：三档各一个类别 `smfcore:electric_fritting_furnace_<线圈>`，`extraTest` 用 `previousMax < eu <= 当前档上限`（首档下界 4），并注册本档及更高档的线圈为 workstation；点击机器 info 可翻三页（`MachineUIs#openMachineRecipes` 已支持多类别）
- 相关 lang：`rei_categories.smfcore.electric_fritting_furnace_*`（**REI 类别标题只能靠 lang 键 `rei_categories.<ns>.<path>`，构造参数里的名字不是标题**）、`fritting_tier.smfcore.*`

### 3.3 MI 原版 EBF 新增超导级
- `mixinutil/SMFEbfTiers.java` + `mixin/EbfTierKubeJSProxyMixin.java` + `mixin/EbfTierLoadedKubeJSProxyMixin.java`：MI 在 EBF 静态初始化里通过 `KubeJSProxy.instance.fireAddEbfTiersEvent(consumer)` 开放档位（**在排序、建形状、建 `tiersByCoil` 之前**），喂入 `superconductor_coil / 512 / "Superconductor"` 即可让 MI 自动完成形状、REI 类别、螺丝刀档位切换。两个代理类都要注入（`LoadedKubeJSProxy` 的重写不调 super），重复注册要 try/catch（MI 会抛异常）
- `mixin/EbfCoilTierCapMixin.java`：把 `getMaxRecipeEu` 抬到当前档位上限（MI 原来固定 128+升级，会让 512 档"看得到做不了"）
- 补了 MI 命名空间的语言键：`ebf_tier.modern_industrialization.superconductor_coil`（结构页档位标题，键格式由 `Tier.getTranslationKey()` 决定）、`rei_categories.modern_industrialization.electric_blast_furnace_superconductor_coil`

### 3.4 新物品与配方（全部照 MI 原版惯例）
- `silicon_carbide_dust`（碳化硅粉）：EBF 配方 1 碳粉+1 硅粉 → 1，`eu 64`、`duration 400`（64 落在 **kanthal 档** 32<eu≤128）
- `silicon_carbide_slab`（碳化硅板坯）：压缩机 1 粉 → 1，`eu 16`、`duration 200`；输入用标签 `c:dusts/silicon_carbide`
- `silicon_carbide_plate`（碳化硅板）：**电力烧结炉** 1 板坯 → 1，`eu 32`、`duration 200`（32 正好落在**铜镍档**，最低档即可运行）
- `annealed_copper_rod`（退火铜杆）：锻锤 1 锭→1 / 带工具(damage 20)→2；切割机 1 锭+1mB 润滑剂→2、1 双锭→4（MI 的 `rod→螺栓` 那条无法照搬，因为退火铜没有螺栓物品）；粉碎机 1 杆→4 小堆粉
- `annealed_copper_large_plate`（大型退火铜板）：工作台 2×2 板 → 1；打包机 4 板 → 1（`eu 2`/`200t`）；粉碎机 1 大板 → 4 粉
- `cobalt_large_plate`：新增打包机配方 4× `#c:plates/cobalt` → 1（`eu 2`、`200t`）—— 此前该物品**没有任何配方**
- 标签：`c:rods/annealed_copper` + 汇总 `c:rods`；`c:plates/silicon_carbide` + 挂进 `c:plates`。**MI 没有 `c:large_plates` 类别**，故未自创

### 3.5 高温冶炼机器外壳 `smfcore:high_temperature_smelting_machine_casing`
- 普通 `Block`（属性照抄 `nonconducting_casing`：`strength(3,4)` + `SoundType.METAL` + `requiresCorrectToolForDrops`），CTM 写在 **blockstate** 里（`athena:ctm` + 单 `default` 面组 5 角色），loot/挖掘标签/语言齐备
- 贴图当前是**照搬 GT** 的 `gtceu:high_temperature_smelting_casing`：基准图 + `_ctm.png`（32×32 = 2×2 瓦片），映射为
  `ctm/4`=GT 基准图(particle)、`ctm/0`=瓦片(0,0)(empty)、`ctm/1`=瓦片(1,0)(vertical)、`ctm/2`=瓦片(0,1)(horizontal)、`ctm/3`=瓦片(1,1)(center)，**逐像素 0/256 校验通过**
- 之后按用户要求把**整套 6 张**（5 角色 + 方块/物品贴图）的配色换成 `silicon_carbide_dust.png` 的 9 档碳化硅色（`#A7B8A8 #849686 #68796D #52645A #415048 #333F39 #28322D #1E2622 #161C19`），做法是**按亮度排名换色**，几何（GT 的板条/接缝/倒角/角标）逐像素未变（已用"亮度排名网格"校验）
- `ctm/4.png.user-redraw` 是用户自己重绘过的一版（碳化硅+脚手架配色，10 色），**已备份保留**，非 `.png` 后缀因此游戏不加载
- **尚未实现**：用户说过这块方块"设计中应由 `smfcore:silicon_carbide_plate` + `smfcore:steel_scaffolding` + `modern_industrialization:steel_large_plate` 合成" —— 具体形状/数量他没给，**待问**

### 3.6 其他
- 电力烧结炉的 **REI 结构标签页**：注册 3 条结构（每档一条，`alternative` 用线圈路径），因为 REI 的材料列表取自成员的 `getItemPreviewState()`，**用标签成员会把三种线圈并成一条**
- 修了一个会导致**存档死锁**的问题（`setRemoved` 里访问世界）+ 烘焙光照导致的旋转面全黑 + 90° 亮度跳变（`SMFRotatingMultiblockRenderer.kt` 改为逐帧用 4 角平均采样光照、轴向加权连续 `diffuseShade`）
- CI：`.github/workflows/build.yml` 已可用并上传构件；`gradle.properties` 不再固定 `org.gradle.java.home`，改用 `gradle/gradle-daemon-jvm.properties` 的 toolchain 条款（Kotlin 2.0.0 在 JDK 25 下会崩）
- 脚手架类方块（`steel/stainless_steel/titanium_scaffolding`）可攀爬（移植 GT 的 `entityInside` 逻辑 + 0.05 内缩碰撞箱）
- `MachineUIs.kt`：配方面板每行最多 4 格、物品与流体分行、概率 tooltip（对齐 MI `ViewerUtil.getProbabilityTooltip`）、`openMachineRecipes` 支持多 REI 类别（EBF 那种按线圈分页的机器）

---

## 4. 关键机制备忘（踩过的坑，别再踩）

### 4.1 形状与多方块
- `LayeredBuilder` 轴映射：**外层=深度(i)、行=高度(j)、字符=宽度(k)**，映射 `add(k, j, -i)`；写反了机器会"躺下"
- 控制器必须在**最后一个切片**（机体向 +z 生长）；`Builder.build()` 会移除控制器自身位置
- Athena CTM 的 5 角色语义（实测得出）：`particle`=四边都有边框（孤立方块）、`vertical`=左右边框、`horizontal`=上下边框、`empty`/`center`=无边框。**所有角色贴图必须共用同一底图**（Athena 按象限采样），且图案周期要能整除 16（最好 8）才能拼墙无缝
- 拼接无缝的正确填充法：**两侧同源镜像**（令 `col k` 与 `col(15-k)` 取同一内部像素），这样相邻方块接触列恒等；分别以左右框线为轴会留下 12/16 的错位
- MI 的 `ActiveShapeComponent` 有 `setShape`/`incrementShape`/`getActiveShapeIndex`；`activeShape` 是 `AbstractCraftingMultiblockBlockEntity` 的 `protected final` 字段 —— **子类可直接访问**，但**混入类不行**（`@Shadow` 只解析目标类自身成员，会抛 `InvalidMixinException`）。要在混入里读它，请用 `@Accessor` 挂在**声明它的那个类**上（`mixin/ActiveShapeAccessorMixin.java` 就是这么做的）

### 4.2 配方门禁与 REI
- `CrafterComponent.Behavior.banRecipe(MachineRecipe)` 是默认方法，`getRecipes` 里 `if (behavior.banRecipe(...)) continue;`
- MI EBF 档位 `registrationTiers` 内置两档（cupronickel 32、kanthal 128）；`ExtraTest` 区间是 `previousMax < eu <= currentMax`
- REI 类别标题 = lang 键 `rei_categories.<命名空间>.<类别路径>`（点号分隔，不是构造参数）；结构标签页每注册一条就一页；`registerWorkstation` 把线圈关联到页面
- MI 的 `steel_machine_casing` blockstate 证明：MI 自己就用 `athena:ctm`，角色名与索引映射与我们一致（`default` 用 0-4：center3/empty0/horizontal2/particle4/vertical1；它另有 `up` 5-9、`down` 10-14 因为顶底贴图不同）

### 4.3 命名与惯例
- MI 物品：`<material>_rod`、`<material>_large_plate`；机器配方放 `data/smfcore/recipe/materials/<材料>/<机器>/<东西>.json`，机器专属配方也可放同名机器子目录（如 `electric_fritting_furnace/`）
- 压缩/粉碎/打包/切割/锻锤的字段：`type`、`eu`、`duration`、`item_inputs`（列表）、`item_outputs`；锻锤另有 `ingredient`/`result`/`damage`；压缩机与打包机输入惯用**标签**
- 跨命名空间补语言键可行（lang 是全局合并的），例如在 smfcore 的 lang 里写 `modern_industrialization.*` 的键

### 4.4 工具/环境
- 像素分析脚本常用套路：`System.Drawing` 读图 → 按亮度排名输出网格；**PowerShell 里 `A -join ',' -eq B -join ','` 会因运算符优先级恒为 false，必须加括号**；`Bitmap` 读入后若要覆盖写回同一路径，必须先读进内存副本并 Dispose 句柄，否则报 `GDI+ 一般性错误`且**静默不写入**（务必用"实际用色"之类校验确认真的写成功）
- 构建通过 ≠ 混入正确：混入的应用失败只在运行时暴露（本会话遇到过一次加载期崩溃）

---

## 5. 当前状态

- **`./gradlew.bat build` 通过** ✓
- **几乎所有改动都未提交 git**（上一次提交之后累积：散热器、烧结炉结构/分档/REI、EBF 超导档、新物品、外壳方块、若干混入与修复）。用户多次被问是否提交，均未表态。**接手后请先问用户是否提交**，注意用户自己改过的 `titanium_scaffolding*.png`、`titanium_machine_pipe_casing.png` 等贴图此前是被有意保留在工作区的
- `smfcore.mixins.json` 现有 12 个混入

---

## 6. 待办与已提出但未获答复的可选项

1. **高温外壳的合成配方**（用户已给出材料意图，见 3.5）—— 形状/数量待确认
2. `cobalt_large_plate` 是否也补 **2×2 工作台**配方（MI 的大板两条都有）
3. 碳化硅板/板坯的**粉碎回收**配方（MI 惯例：板→4 粉，`200t/2EU`）
4. 外壳的 `center` 与 `empty` 是否要加一点**角部点缀**（MI 这两张只差 4 像素，是刻意的克制差异）
5. 若用户想要"纯重复"而非"镜像对称"的拼接，需要其基准图内部动机按周期 4/8 绘制
6. 早前一轮的**新增多方块方向**问题（并联装配机 / 高阶电路制造 / 外壳与机箱铸造 / 拆解机）仍悬置
7. 用户曾问过 `athena-neoforge-1.21.1-4.0.6.jar` 与 `.refer/tsassembly-1.0.5.jar` 的功能区别，已给出结论（Athena=通用烘焙模型加载器库、作用于自己的方块、无配置；tsassembly=独立连接纹理+面剔除模组、可作用于原版方块、规则瓦片+资源包+导出命令、客户端）。若之后想用 tsassembly 给别的方块做连接纹理，可参考该结论

---

## 7. 参考资料索引（省时间）

- MI 数据生成产物（模型/配方/标签/语言）：`.refer/Modern-Industrialization-1.21.x/src/generated/resources/`
- MI 语言（zh_cn 在 main、en_us 在 generated）：查 `rei_categories.*`、`ebf_tier.*`
- MI 关键类：`machines/multiblocks/ShapeTemplate.java`（LayeredBuilder + Builder）、`components/ActiveShapeComponent.java`、`components/CrafterComponent.java`（Behavior.banRecipe）、`blockentities/multiblocks/AbstractElectricCraftingMultiblockBlockEntity.java`、`blockentities/multiblocks/ElectricBlastFurnaceBlockEntity.java`、`compat/kubejs/KubeJSProxy.java`、`client/compat/viewer/usage/MultiblockCategory.java`（REI 结构页）
- GTCEu 外壳贴图：`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/casings/gcym/`
- 用户给的 KubeJS 形状导出片段（烧结炉）见 3.2
