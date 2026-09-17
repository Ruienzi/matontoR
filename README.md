# matontoR · 语义化工具链的 R 实现（研究工具）

> 把"源头语义化"的流水线（插 shortcode → 读标注 → 查 Wikidata → 接权威 URI → 量化评估）打包成一个 **R 包**，作为**作者侧 / 评估侧**的研究工具。
>
> 一句话定位：**R 包生产语义标注，Lua Filter 消费语义标注**，二者共享 `ontology-index.json`，互不覆盖。

---

## 一、项目定位

| 维度 | 说明 |
|---|---|
| **性质** | 研究工具（非生产软件）——语义化仍处研究阶段 |
| **职责** | 作者侧（标注 qmd）+ 评估侧（E1/E2/E3 可复现可对比） |
| **与 matonto 的关系** | matonto 是**渲染侧** Lua Filter（消费 shortcode → JSON-LD）；matontoR 是**创作/评估侧**（生产 shortcode + 验证权威 URI + 量化增益）。**不替代，只互补** |
| **首要使命** | 项目评估研究（跨语料、跨模型跑同一套 E1/E2/E3 评估）+ R 教学 |
| **来源** | 从论文四实验 `Review/informetrics-semanticization/` 析出，独立成项目（2026-09-17） |

## 二、目录结构

| 路径 | 内容 |
|---|---|
| `research-notes.md` | **思路记录 / 论文素材**（本项目缘起、核心命题、深层研究意义、可能的论文落点） |
| `matontoR-design.md` | 架构设计文档（v0.3，含选型、职责边界、里程碑） |
| `matontoR/` | **R 包本体**（DESCRIPTION / NAMESPACE / R 9 文件 / man 14 文档 / tests） |
| `prototype/` | 9 个 base R 原型脚本（流水线重实现，**包函数的种子**） |
| `prototype/output/` | 原型脚本的验证产物（JSON） |
| `spike/` | M0 保真测试 + M1 搭建脚本的证据（可复现） |

## 三、上下游关系

```
教材语料《数据科学与信息计量》     论文四实验（Python 版流水线）
  data-science-informetrics-html/    Review/informetrics-semanticization/
        │（不迁移，仍是实验语料）          │（保留 Python 脚本 + 实验本体）
        └──────────────┬──────────────────┘
                       ▼
                  matontor/（本目录 · 独立 R 包项目）
            ┌──────────┴──────────┐
       prototype/           matontoR/
    （base R 原型种子）      （R 包本体 · 本文档说它是"作者侧/评估侧"）
```

- **上游语料**：教材 `../data-science-informetrics-html/` 与深描索引 `../Review/informetrics-semanticization/deep/` **不迁移**，仍是实验语料；原型脚本用绝对路径指向。
- **下游消费**：包最终产出的 `ontology-index.json` 供 matonto（Lua Filter）在 Quarto 渲染期消费。

## 四、当前状态与路线图

| 阶段 | 状态 |
|---|---|
| 设计文档 v0.3 | ✅ 已定稿（WikidataR 已移除 → 改用 httr2） |
| **M0 spike**（tinkr 往返保真测试） | ✅ 完成（结论 = 正则为主 + tinkr 为辅，见 `spike/roundtrip-report.md`） |
| **M1 包骨架**（create_package + 空函数 + testthat） | ✅ 完成（2026-09-17：可 install，13 导出函数，测试 3/3 通过） |
| **M2 核心函数**（annotate / extract_graph / verify） | ✅ 完成（2026-09-17：3 函数 + 31 测试全绿 + 真实教材对齐） |
| **M3 权威化 + 评估**（httpr2 查 Wikidata + evaluate E1/E2/E3） | ✅ 完成（2026-09-17：query_authority/write_sameas/evaluate 三函数 + 56 测试全绿 + 真实教材逐字对齐；bibliometrix 为条件钩子，未装则优雅跳过） |
| M4 文档 + 分发（vignette + pkgdown + GitHub + Zenodo DOI） | 🔄 进行中（vignette ✅ + README ✅ + pkgdown ✅ + 7 个 stub 全部补齐 ✅ + 测试 76 项全绿；GitHub 私有仓库待推、Zenodo 待转公开） |
| M5 CRAN（可选） | ⏳ 远期 |

## 五、关键设计决策（摘要，详见设计文档）

1. **命名 `matontoR`**（`matonto` 已被扩展占用）；许可证 **GPL-3**（对齐 tinkr/bibliometrix）。
2. **复用成熟 CRAN 包，不重造轮子**：`tinkr`（qmd 结构级编辑 + `protect_math()` 解 LaTeX 锚定难题）、`httr2`（Wikidata API 直封装，**替代 2026-02 已被 CRAN 归档的 WikidataR**）、`bibliometrix`（E1/E2 权威对照，仅 Suggests）、`jsonld`+`rdflib`（JSON-LD 闭环）。
3. **开发风格 tidyverse**：包内逐个 Import 具体包（不 Import 元包），vignette 才 `library(tidyverse)`；`renv` 延后至 M3 评估运行期（避免污染包目录）。
