# `smfcore:gt_ctm` —— 原生支持格雷 32×32 连接纹理

让 SMF Core 直接吃 GregTech 的 CTM 大图格式，资源包可以原样搬 GT 的贴图，不用再拆成 athena 的五张碎图。

## 格式

一张普通 16×16 贴图 + 一张 32×32 连接大图：

```
textures/block/<something>.png        16x16   四邻都不连时的样子（整圈框）
textures/block/<something>_ctm.png    32x32   4 行 x 4 列、每格 8x8 的连接图集
```

大图的格子含义（`row` / `col` 是 8×8 格子的行、列）：

| 格子 | 何时使用 |
|---|---|
| `row 0..1` × `col 0..1` | 四面全连（内部），无框 |
| `row 2` × `col 0..1` | 上方有邻居，画上框 |
| `row 3` × `col 0..1` | 下方有邻居，画下框 |
| `row 0..1` × `col 2` | 左方有邻居，画左框 |
| `row 0..1` × `col 3` | 右方有邻居，画右框 |
| `{2,3}²` 四格 | 同时有**两个**方向的邻居，画拐角 |

也就是说：**列索引编码左右连通，行索引编码上下连通**，两边都连时行列同时偏移 +2。
`tools/check-gt-ctm.ps1` 可以把任意一对贴图跑一遍，打印每格相对内部格的亮度差，确认它确实是这个布局。

## 模型 JSON

```json
{
  "loader": "smfcore:gt_ctm",
  "textures": {
    "all": "modern_industrialization:block/casings/solid/machine_casing_solid_steel"
  }
}
```

`textures.all` 必填；`textures.ctm` 可省略，缺省就是 `all` 后面加 `_ctm`——格雷所有大图都叫这个名字，所以通常只写 `all` 就够。`textures.particle` 可选，缺省等于 `all`。

注意 `loader` 写在**模型**里，不是 blockstate。blockstate 保持最朴素的形式：

```json
{ "variants": { "": { "model": "modern_industrialization:block/your_casing" } } }
```

## 贴图放哪

`textures/block/` 下面就行。原版 `assets/minecraft/atlases/blocks.json` 用 directory source 把 `textures/block/**` 全量裁进 blocks 图集，`_ctm.png` 不需要额外登记。

## 与 athena 五块方案的关系

athena 的 `athena:ctm` 要五张 16×16 整图（`particle` / `empty` / `center` / `vertical` / `horizontal`），而且索引是按**键名**分配的。`smfcore:gt_ctm` 用一张大图表达同样的信息量（大图 4×4×4 个象限块 + 普通图 2×2×4 个 = 20 个象限块，和 athena 的 5×4 完全等价），区别是：

- 格雷把「左右连通」放在列、「上下连通」放在行，athena 是五张整图各管一种组合；
- 格雷的「四邻都不连」用普通贴图，athena 用 `particle` 那一张。

两者不能混用在同一个方块上。

## 连通判定

邻居只按 `Block` 相同来判断，不看 blockstate。所以 `active=false` / `active=true` 两个状态之间也是连通的，墙不会在状态切换处断开。
