# M0 spike 结论：tinkr 对 shortcode / callout / LaTeX 公式的往返保真

> 日期：2026-09-17 · 项目：matontoR · 状态：**已跑通，结论锁定**
> 环境：R 4.6.1 + tinkr 0.3.1（commonmark 2.0.0）

---

## 一、测试目的

回答设计文档 §7 P0 的唯一拦路虎：**tinkr 基于 commonmark（非 Pandoc），对 Quarto 特有的 `{{< mat >}}` shortcode、`:::` callout、LaTeX 公式的"无损往返"是否成立？**

## 二、测试方法

- **语料**：`spike/test-input.qmd`，覆盖五类语法——shortcode 标注、callout、行内公式 `$...$`、块公式 `$$...$$`、公式旁锚定（`$mCD_h$ {{< mat "mCD_h" ... >}}`）、R 代码块。
- **四个场景**：无保护 / 仅 `protect_math` / `protect_math`+`protect_fences` / 三者全加 `protect_curly`。
- **退路验证**：正则占位符保护 shortcode → tinkr 往返 → 还原占位符。

## 三、结果矩阵

| 语法 | 无保护 | protect_math | +fences | +curly | 正则退路 |
|---|:---:|:---:|:---:|:---:|:---:|
| shortcode `{{< mat >}}` | ❌ | ❌ | ❌ | ❌ | ✅ |
| callout `:::` | ✅ | ✅ | ✅ | ✅ | ✅ |
| 行内公式 `$...$` | ❌ | ✅ | ✅ | ✅ | ✅ |
| 块公式 `$$...$$` | ❌ | ✅ | ✅ | ✅ | ✅ |

## 四、三个决定性发现

### 1. callout 天然无损 ✅
commonmark 对 fenced div（`:::`）的原生往返是安全的，`protect_fences` 甚至不是必需的（默认就 OK）。

### 2. `protect_math()` 有效，兑现设计文档预判 ✅
`$...$` 与 `$$...$$` 加 `protect_math` 后**逐字无损**。这正是此前"CD指数/mCD_h 无法在不破坏公式的前提下插 shortcode"这一遗留难题的**正解**——数学公式旁锚定从此有了结构级手段。

### 3. shortcode 是 tinkr 的盲区 ❌（关键）
`{{< mat "..." >}}` 在**所有 protect_* 组合下均失败**，破坏形态为：
- `<` → `\<`（commonmark 把 `<` 当潜在 HTML 标签边界转义）
- shortcode 内部 `_` → `\_`（如 `"mCD_h"` 的 `_` 被当 emphasis 标记）

根因：`protect_curly` 只保护**单花括号属性**（`{#id}`、`{.unnumbered}`），**不覆盖双花括号 + 尖括号的 shortcode** `{{< ... >}}`。

## 五、退路验证（正则占位符）✅

方案：提取所有 shortcode → 替换为 ASCII 占位符 `MATONTOTOKENn` → `to_xml` → `protect_math` → `to_md` → 还原占位符。

**结果**：5 个关键锚点（shortcode ×3、callout、公式旁锚定）**全部逐字无损**，包括最难的 `$mCD_h$ {{< mat "mCD_h" role="metric" >}}`（内部 `_` 正确还原）。

**唯一残留差异**：commonmark 把标题里 `数字.` 开头（`## 1. xxx`）转义为 `## 1\. xxx`。这是 commonmark 与 Pandoc 转义规则差异的又一例证，可逆（反转义即可），但它揭示了更根本的结论——

> **tinkr ≠ Pandoc 的字符级无损往返器。** 它适合"结构级读取/编辑"，不适合"原样往返整个文档"。

## 六、最终架构决策（锁进包设计）

> **annotate（插 shortcode）继续用正则**（已验证的 `replace_first` 逻辑，Python/R 版已跑通 73 + 17 处）；**tinkr 的定位收窄为"结构级读取 + 公式旁锚定"**（`to_xml` + XPath 定位、`protect_math` 保护公式），**不作为字符级无损往返的默认路径**。

| 能力 | 工具 | 理由 |
|---|---|---|
| 插 shortcode（annotate） | **正则**（stringr） | 已验证、幂等、不破坏其他语法 |
| 结构级读取（extract_graph） | **tinkr** to_xml + XPath | 精确定位 heading/paragraph，正则最弱处 |
| 公式旁锚定 | **tinkr** protect_math | 保护 `$...$` 不被转义，逐字无损 |

## 七、对包设计的影响

1. **tinkr 从"核心选型"降为"增强能力"**：`annotate()` 不依赖 tinkr（正则即可）；`extract_graph()` 可选 tinkr 做结构级读取。这意味着 tinkr 在 `DESCRIPTION` 里的 Imports 地位需重新评估——若核心功能不依赖，可降为 Suggests。
2. **`protect_math` 的价值保留**：公式旁锚定（P2 遗留问题）的解法确认有效，这是 tinkr 在包内**唯一不可替代**的能力。
3. **不用 tinkr 做"整体往返"**：避免 commonmark 特有转义（标题 `数字.`、shortcode 等）污染源文档。

## 八、结论

M0 spike **通过**：tinkr 的 `protect_math` 确实解掉了 LaTeX 锚定难题，但 shortcode 需正则占位符保护——**结论正是设计文档 §7 P0 预设的退路**。matontoR 采用"**正则为主（写标注）+ tinkr 为辅（读结构、护公式）**"的混合架构，进入 M1（包骨架）无阻塞。
