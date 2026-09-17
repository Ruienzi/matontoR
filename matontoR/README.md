# matontoR

> **语义标注与评估的 R 实现**：把「源头语义化」流水线打包成 R 包，作为**作者侧 / 评估侧**的研究工具。
>
> 一句话定位：**R 包生产语义标注，Lua Filter 消费语义标注**，二者共享 `ontology-index.json`，互不覆盖。

[![License: GPL-3](https://img.shields.io/badge/License-GPL--3-blue.svg)](https://www.gnu.org/licenses/gpl-3.0)

## 安装

```r
# 从 GitHub 安装（开发版）
install.packages("devtools")
devtools::install_github("Ruienzi/matontoR")
```

## 快速开始

```r
library(matontoR)

# 1. 标注：把正文实体包裹为 shortcode
rules <- tibble::tibble(
  old = c("香农"),
  new = c('{{< mat "香农" role="person" >}}')
)
annotate(rules, "chapter02.qmd", dry_run = TRUE)

# 2. 建图：跨章知识图谱
g <- extract_graph("chapters/", "ontology-index.json")

# 3. 权威化：查 Wikidata QID / VIAF
res <- query_authority(c("香农" = "Claude Shannon"), fetch_viaf = TRUE)

# 4. 验证：模拟 Lua filter 三重校验
v <- verify("ontology-index.json", "chapters/")

# 5. 评估：量化 E1 / E2 / E3 语义化增益
e <- evaluate("chapters/", "ontology-index.json", backup_dir = "backup/")
```

## 核心工作流

```
插 shortcode → 读标注 → 查 Wikidata → 接权威 URI → 量化评估（E1/E2/E3）
```

| 步骤 | 函数 | 说明 |
|---|---|---|
| 标注 | `annotate()` | 稀疏标注，只替换首次出现，`dry_run = TRUE` 默认 |
| 建图 | `extract_graph()` | 实体 → 出现章节映射，计算跨章度 |
| 权威化 | `query_authority()` / `write_sameas()` | 查 Wikidata（httr2）+ 落盘 sameAs |
| 验证 | `verify()` | 模拟 `@type` / role_mismatch / unmatched 校验 |
| 评估 | `evaluate()` | E1 检索 / E2 关联 / E3 可信度 |

完整教程见 `vignette("matontoR")` 或文档站。

## 定位与边界

- **性质**：研究工具（非生产软件），语义化仍处研究阶段。
- **职责**：作者侧（标注）+ 评估侧（E1/E2/E3 可复现可对比）。
- **与 matonto 的关系**：matonto 是**渲染侧** Lua Filter（消费 shortcode → JSON-LD）；matontoR 是**创作/评估侧**。不替代，只互补。
- **开发风格**：tidyverse，包内逐个 Import，`renv` 锁依赖（延后至评估运行期）。

## 项目结构

| 路径 | 内容 |
|---|---|
| `R/` | 9 个源文件（13 个导出函数） |
| `man/` | roxygen 生成的函数文档 |
| `vignettes/` | 教学 vignette（Python→R 对照 + E1/E2/E3 走查） |
| `tests/` | testthat 测试（56 项） |
| `inst/extdata/` | 随包分发的 Lua filter（`mat.lua` / `cite.lua` / `ontology.lua`） |

## 许可证

GPL-3（对齐 tinkr / bibliometrix）。作者：袁润 `yrun@ujs.edu.cn`。
