---
name: smf-gt-multiblock-structures
description: 查 GT（GregTech）多方块结构语义并移植到 SMF-core 自研多方块机器时使用。覆盖 StructureLib 的 [c][b][a] 下标序、transpose 与不 transpose 两种写法、保留字符、分层 ASCII 图怎么读、350 个结构的归档索引（.refer/gt-multiblock-structures）、tooltip 谎报的四处实测反例，以及归档的重新生成命令。
---

# GT 多方块结构：语义、归档与移植

写自研多方块机器（`CryogenicFractionationTowerBlockEntity` 这类）时，**不要凭印象猜 GT 的形状语义**。
`.refer/GT5-Unofficial-5.09.54.265`（源码）与 `.refer/gt-multiblock-structures`（提炼归档）是配套的一手证据链。

## 两个目录各管什么

| 目录 | 是什么 | 什么时候用 |
|---|---|---|
| `.refer/GT5-Unofficial-5.09.54.265` | GT5-Unofficial tag `5.09.54.265` 的**完整源码解包**（3375 个 java / 15224 个 resources / 75.8 MB） | 要读**机器逻辑**：`checkMachine` 校验链、`createProcessingLogic`、配方图注册、过时钟、仓类型接口、渲染、`Formed` 事件 |
| `.refer/gt-multiblock-structures` | 从上面那份源码里**提炼出的 350 个结构定义**（239 个类）＋ 62 份手工深度文档 | 要读**形状本身**：某台机器几格、每层怎么排、每个字母绑什么方块、控制器在哪、允许贴哪些仓 |

两者是同一版本，**交叉验证过**：`verify_orientation.py` 用源码里的 `checkPiece(piece, a, b, c)` 字面量
反查归档形状里 `~` 的位置，75 条全部吻合、0 条不符。

`GT5-Unofficial-5.09.54.265/src/main/java/` 下 16 个顶层包：
`gregtech`（主包，`common/tileentities/machines/multi/` 下 119 个顶层机器类 + 10 个子目录：
`beamcrafting compressor drone foundry nanochip pcb purification steam turbines xlturbines`）、
`gtPlusPlus`、`tectech`、`goodgenerator`、`bartworks`、`kekztech`、`gtnhlanth`、`kubatech`、
`gtnhintergalactic`、`ggfab`、`bwcrossmod`，其余是 `detrav` / `galacticgreg` / `gtneioreplugin` / `gttests` / `toxiceverglades`。

**别把 GT5 与 GTCEu 混用**：`.refer/GregTech-Modern-1.21` 是 1.21 的 GTCEu（现代版），
`.refer/GT5-Unofficial-5.09.54.265` 是 1.7.10 的 GT5-Unofficial。两者的多方块 API 完全不同
（StructureLib vs `addShape` in GTCEu 的 `StructureDefinition`），结构定义不可互相套用。

## 归档目录怎么读

```
.refer/gt-multiblock-structures/
├── INDEX.md                        ← Agent 入口点：先读这个
├── README.md                       ← 轴向语义、保留字符、元素对照、MI 移植差异
├── auto/                           ← 350 个结构，一结构一份 md（机器可读版 structures.json）
│   └── <包路径下划线化>/<类名>__<piece>.md
├── gregtech_core/ tectech/ gtpp/ goodgenerator/     ← 62 份手工深度文档
│   kekztech/ gtnhlanth/ bartworks/ kubatech/            （运行逻辑 / 校验链 / 移植坑）
└── tools/                          ← 4 个 Python 脚本，仅用标准库
```

`auto/` 示例：`auto/gregtech_common_tileentities_machines_multi/MTEAssemblyLine__first.md`。
`__` 左边是**类名**、右边是 **piece 名**；一个类有多个 piece（可变结构的 base/layer/top，
或一个文件里几台变体机器）就有多份文件。文件名里的包路径是把 `.` 和 `/` 换成 `_`。

## 查一台机器的标准四步

1. **定尺寸与控制器位置** —— `INDEX.md` §五 全表（350 条，字段：类 / piece / 尺寸 A×B×C /
   控制器偏移 (a,b,c) / 是否 transpose / 源码包）。或直接搜 `auto/**/<类名>__*.md`。
2. **看形状与字母表** —— 对应的 `auto/**.md`，含分层 ASCII 图（`b=0` 最顶层、`c=0` 最靠玩家）
   和「每个字母绑什么方块 / 哪个 hatch-adder / 什么 hint」。
3. **看校验链与运行逻辑** —— 该机器若在 62 份手工文档里（`INDEX.md` §三），直接读；
   否则去源码 `.refer/GT5-Unofficial-5.09.54.265/src/main/java/<包路径>/<类名>.java` 读
   `checkMachine` / `createStructureDefinition` / `construct`。
4. **要程序化处理** —— `auto/structures.json`（10 MB，350 条记录的完整字段：`shape_canonical`、
   `shape_as_written`、`used_chars`、`elements`、`check_offsets`、`tooltip`、`multi_piece`…）。

## 坐标语义（最常错的一条）

`StructureDefinition.Builder.addShape(String, String[][])` 的源码：

```java
for (String[] strings : structurePiece) {
    if (strings.length > 0) {
        for (String string : strings) { builder.append(string).append(B); }
        builder.setLength(builder.length() - 1);
    }
    builder.append(C);
}
int sizeA = 0; int sizeB = 0; long occupiedCount = 0;
for (String[] strings : structurePiece) {
    sizeB = Math.max(sizeB, strings.length);
    for (String string : strings) { sizeA = Math.max(sizeA, string.length()); ... }
}
OccupiedSpace occupiedSpace = new OccupiedSpace(sizeA, sizeB, structurePiece.length, occupiedCount);
// ' ' → 替换为 skip 字符；'~' → 替换为 skip 并 occupiedSpace.add(a, b, c)
```

⇒ **传入数组的下标顺序是 `[c][b][a]`**。`OccupiedSpace.index(a, b, c) = (c * sizeB + b) * sizeA + a`。

- **a** = 宽（左→右）。`IStructureDefinition` 类注释：A = 控制器**左侧**的方块数、B = 控制器**上方**、
  C = 玩家与控制器**之间**的方块数（均不含控制器本身）。
- **b** = 高（顶→底，第 0 组 = 最顶层）。
- **c** = 深（靠玩家→远离）。

写 `transpose(new String[][]{...})` 时（`StructureUtility.transpose` 是 `shape[j][i] = piece[i][j]`）：

| 你写的 | 实际含义 |
|---|---|
| 外层 `{ }` 的第 0 组 | **b = 0，最顶层**（i 增大 = 向下） |
| 组内第 0 个字符串 | **c = 0，最靠玩家** |
| 字符串里的字符 | **a，最左→右** |

**不写 transpose 时，外层 `{ }` 就是 c**（第 0 组 = 最靠玩家 / 最底，取决于源码怎么摆）。

### 保留字符

| 字符 | 含义 |
|---|---|
| `+` | 任何非空气方块 |
| `-` | 必须是空气 |
| 空格 | 跳过（不占位、不校验） |
| `~` | 跳过 + 标记控制器位置 |
| `\uA000–\uFFFF` | 自动 skip（结构超本体时避让用） |

### 形状数组允许参差

`sizeA` / `sizeB` 都按 **max** 取，短行 / 短串表示「该位置不存在」（不占位、不校验），`sizeC` 就是切片数。
归档里实测 3 条参差形状（全部合法）：`MTEUniversalChemicalFuelEngineLegacy::mName`（c=0 串长 [5]、
c≥1 是 [5,6]）、`MTENanochipAssemblyComplex::main`（串长 [62,63]）、`MTESynchrotron::base`（c=31 行数 6）。

## 三条必须记住的坑

1. **`addShape` 收到的数组下标序是 `[c][b][a]`**，不是 `[a][b][c]`。源码写 `transpose(...)` 时外层才是 b、
   组内是 c；**不写 transpose 时外层就是 c**。全库 **136 个类全用 transpose、99 个类一次不用、
   4 个类内部混用**（`MTEDroneCentre` / `MTENanoForge` / `MTESteamCompressor` / `MTESteamMacerator`）——
   **必须逐 piece 判断，不能按类套用**。混用明细：
   - `MTEDroneCentre`：`main` ✘（不转置）、`main_legacy` ✔
   - `MTENanoForge`：`main` ✔、`tier2` ✔、`tier3` ✔、`tier4airrender` ✘、`tier4base` ✘、`tier4render` ✘
   - `MTESteamCompressor`：`legacy` ✔、`main` ✘
   - `MTESteamMacerator`：`legacy` ✔、`main` ✘

2. **`beginStructureBlock(w, h, l, ...)` 只影响 JEI/提示显示，不参与结构判定**。
   `MultiblockTooltipBuilder` 的两个签名是 `beginStructureBlock(int w, int h, int l, boolean hollow)` 与
   `beginVariableStructureBlock(int wmin,int wmax,int hmin,int hmax,int lmin,int lmax,boolean hollow)`
   —— 参数序是 w/h/l = a/b/c，但**只影响显示**。归档里已实测出 4 处 tooltip 与 shape 不符：

   | 机器 | tooltip | 实测 shape |
   |---|---|---|
   | `MTERefinery` | 3×9×3 | **3×8×3** |
   | `MTEBECStorage` | 45×17×45 | **35**×17×45 |
   | `MTEBECAssembler` | 61×31×31 | **51**×31×31 |
   | `MTELargeBoiler` | 5×6×3 | **3×5×3** |

   **永远以 shape 为准**。移植时应从 shape 反推 tooltip，而不是反过来。

3. **`MTELargeBoiler`（旧）与 `MTELargeBoilerBase`（新）都写 `beginStructureBlock(5, 6, 3, false)`，
   但旧版 transpose 后实测 3×5×3、新版不 transpose 实测 5×6×3 —— a 与 c 恰好互换**，
   读错就把形状搭反。（旧版已被新版取代，但 `.refer` 里两份源码都在。）

## 可变结构的四种方向

**不能凭「塔状」直觉假设可变轴是 b**，必须看 `buildPiece` 的第三个参数（= c 偏移）还是第四个（= a 偏移）。

| 方向 | 例子 | 判据 |
|---|---|---|
| 沿 **b**（高度）堆叠 | `MTEAssemblyLine` 之外的大多数塔：`MTEYottaFluidTank`、`MTELapotronicSuperCapacitor`、`MTEDistillationTower` | `buildPiece(piece, stack, hints, x, y, z)` 里循环变量落在 **y** |
| 沿 **c**（深度）延长 | `MTETankTFFT`（5×5×**5~15**）、`MTELINAC`（7×7×**19~83**）、`MTEComponentAssemblyLine` | 循环变量落在 **z** |
| 沿 **a**（宽度）延长 | `MTEAssemblyLine`（单片 1(a) × 4(b) × 3(c)，长度沿 **a**） | 循环变量落在 **x** |
| 控制器正面朝上、c 轴变竖直 | `MTESolarTower`（`getInitialAlignmentLimits() = (d,r,f) -> d == ForgeDirection.UP`） | `getInitialAlignmentLimits` |

四段式可变结构的标准套路：**BASE（固定）→ LAYER（循环探）→ TOP / END（收尾）**。
探测期失败用 `errors.clear()` 重试是标准写法（`MTELargeBoilerBase` 之外的可变结构都这么干）；
唯一例外是 `MTELapotronicSuperCapacitor`，它不试探、直接 return，靠 `TopState` 三态机提前退出。

## 移植到 SMF-core（MI 1.21.1 / Kotlin）

1. **MI 的 `ShapeTemplate` / `SimpleMember` 没有 `transpose` 概念** —— 读 GT 结构时必须先自己把
   `String[][]` 转成 canonical（`[b][c][a]` 意义上的「层 → 行 → 字符」），再逐格翻译成
   `SimpleMember.forBlockId(...)` / `MachineCasings.XXX`。
2. **GT 的字符 → 仓用 `buildHatchAdder(...).atLeast(...).casingIndex(n).hint(n)`**；MI 用
   `ShapeTemplate.Builder` 的 `hatch(...)` 与 `MachineCasings`。两者语义可对照，但**没有自动映射**。
3. **GT 的 `checkCasingMin` / `checkHasXxxHatch` 后置校验在 MI 里要自己写** —— MI 的 `ShapeMatcher`
   只保证方块匹配，仓数量 / 类型约束全部要进 `BlockEntity` 的 `isValid` 或组装回调。
4. **GT 的「结构超本体」（如 `MTEForgeOfGods` 的三层环）在 MI 里没有等价机制** —— 那种机器要自己
   接管世界方块写入，并禁掉旋转/翻转（`isRotationChangeAllowed() → false`）。

### GT `[c][b][a]` → MI `LayeredBuilder` 的换算式（已逐格验证）

不要凭直觉写数组。两边的轴集不同，且 MI 的层序反向：

```java
// MI ShapeTemplate.java:194  (LayeredBuilder.build())
innerBuilder.add(kAdjusted, jAdjusted, -iAdjusted, def.member, def.flags);
//  → x = k - kController, y = j - jController, z = -(i - iController)
```

```text
GT  addShape 数组是 [c][b][a]：c=0 最靠玩家、b=0 顶层、a=0 最左
MI  layers[i][j][k]：  i 越大 z 越负（远离玩家）、j 越大 y 越高、k 越大 x 越大

换算：  i = (cMax - c)      控制器必须落在最后一层
        j = (bMax - b)      row 0 = 控制器所在的地面层
        k = a               直接透传
```

- `cMax` = GT 的深度层数 − 1，`bMax` = GT 的高度行数 − 1（`MTEMultiAutoclave` 是
  c:0..8 / b:0..6，故 `i = 8-c`、`j = 6-b`）。
- **空格与 `#` 不占位**：`ShapeTemplate.java:157` 写 `else if (c != ' ')`、L188 写
  `if (c != ' ' && c != '#')`。那些行里的空格是为了让每行长度相等，不是结构空位。
- **控制器落在最后一层 `i = cMax`，不是第 0 层**，否则 `z` 全为正，结构向玩家身前延伸。
  本仓现有 7 台多方块全都遵守这条（实测控制器层与层数）：`ElectricFrittingFurnace` 4/5、
  `HyperPressureReactor` 8/9、`LargeAutoclave` 4/5、`LargeChemicalBath` 6/7、`LargeElectrolyzer` 3/4、
  `LargeVacuumFreezer` 5/6、`RotatingGlassReactor` 4/5。写新机器时拿这个当基准。
- 验证手段：把 Kotlin 源里的字面量用正则读回来，按 `x=k-ck, y=j-cj, z=-(i-ci)`
  展开成策略集，再与 `structures.json` 的 `shape_canonical` 按 `(a-ak, bMax-b, c)` 展开的集合做集合差。
  `MTEMultiAutoclave` 实测 **265 vs 265 格，missing 0 / extra 0 / mismatch 0**。
  探针必须把每行当字符串读，不能用 `len(row)` 推断宽度（它会把尾部空格算进去）。

## 重新生成 / 换版本时怎么跑

`tools/` 下四个脚本纯标准库，**必须显式调 3.12 解释器**（PATH 里的 `python` 是 WindowsApps 存根，
退出码 9009）。本机固定路径：

```powershell
$py = "C:\Users\XOS\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe"
$R  = "D:\IdeaProjects\SMF-core\.refer\gt-multiblock-structures"
$S  = "D:\IdeaProjects\SMF-core\.refer\GT5-Unofficial-5.09.54.265\src\main\java"
$env:PYTHONIOENCODING = "utf-8"; $env:PYTHONDONTWRITEBYTECODE = "1"

& $py "$R\tools\extract_structures.py"  --src $S --out "$R\auto"   # 350 结构，约 20 秒
& $py "$R\tools\build_index.py"         --root $R                  # 重写 INDEX.md（997 行）
& $py "$R\tools\verify_archive.py"      --root $R                  # 自检，必须「问题 0 条」
& $py "$R\tools\verify_orientation.py"  --src $S --data "$R\auto\structures.json"   # 必须「✗ 不吻合 0 条」
```

`extract_structures.py` 也支持 `--zip <源码zip>` 与 `--download`（自动拉 tag `5.09.54.265`）。
**`--src` 与 `--zip` 产出逐条一致**（350/350，diff 为 0），有解包目录时优先 `--src`（省 50 MB zip）。
`--only gregtech gtPlusPlus` 可以只跑部分包。

四个脚本的职责：`extract_structures.py` 解析 `String[][]`（含字段 / 跨类常量 / 方法引用 /
命令式 `new`+`for` 构造）→ `build_index.py` 合并自动表与手工文档 → `verify_archive.py`
查字段完整与尺寸自洽 → `verify_orientation.py` 拿源码 `checkPiece` 反查坐标正确性。

`extract_structures.py` 的形状求值分布：**eval 322 + literal 26 + imperative 1 + unparsed 1**
（唯一未解析的是 `StructureWrapper::shape.left()`，那是 API 辅助类不是机器）。
`shape_kind` 字段就是这个分类。

改归档后**只跑 python，不需要 `gradlew`** —— 归档不进构建，`.refer/` 也在 `.gitignore:41` 里。

## 归档的已知缺口（不必重查）

`structures.json` 里**没有**这 22 个类的条目，原因分三类，查不到属正常：

- **`BECStructureDefinitions`** —— BEC 五台机器（Generator / Storage / Assembler / IONode / Diode）
  的形状集中在 `BECStructureDefinitions` 这一个常量类里，提取器扫的是 `addShape` 调用，常量类没有。
- **`MTENetworkSwitch` / `MTENetworkSwitchAdv`** —— 形状由 `StructureWrapper` 声明式框架给出，不走 `String[][]`。
- **godforge 四模块**（`MTESmeltingModule` / `MTEMoltenModule` / `MTEPlasmaModule` / `MTEExoticModule`）
  —— 继承 `MTEBaseModule` 的形状，自己不写 `addShape`。
- 其余是框架 / 参数容器：`Parameter`、`Parameters`、`LedStatus`、`GodforgeMath`、`ForgeOfGodsData`、
  `ForgeOfGodsUpgrade`、`ForgeOfGodsStarColor`、`StarColorStorage`、`UpgradeStorage`、`MTEBECMultiblockBase`。
