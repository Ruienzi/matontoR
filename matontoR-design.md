# matontoR 架构设计与技术选型（草案 v0.2）

> 状态：评审确认（v0.3）| 日期：2026-09-17 | 定位：研究工具（非生产软件）| 开发风格：tidyverse

---

## 0. 一句话定位

> **matontoR 是"语义化"的作者侧 / 评估侧研究工具；它与已有的 Lua Filter（渲染侧）共享同一份 `ontology-index.json`，二者分工互补、互不覆盖。**

**定位性质**：这是一个**研究工具，不是生产软件**——"语义化"本身仍处研究阶段，matontoR 的首要使命是支撑**项目评估研究**（让 E1/E2/E3 可复现、可对比）与**教学**（研究生 R 语言实战案例），而非对外交付一个工业级产品。

**一句话非目标**：matontoR 不负责渲染、不重写 Quarto 的 shortcode/lua filter 机制，更不是 `bibliometrix` 的替代品。

---

## 1. 目标与非目标

| | 内容 |
|---|---|
| **做** | 插 shortcode（标注）、读标注（跨章图谱）、查 Wikidata/VIAF（权威化）、落盘 sameAs、验证 @type/覆盖、E1/E2/E3 评估 |
| **不做** | 渲染 qmd → HTML/JSON-LD（归 Lua filter）；重建一套信息计量指标（复用 bibliometrix） |
| **可选延伸** | `render_semantics()` 包装 `quarto render` 一键出语义层；`use_matonto_filter()` 把随包的 lua filter 装进项目 `_extensions/` |

---

## 2. 职责边界（R 包 vs Lua Filter）

| 维度 | R 包 matontoR | Lua Filter `_extensions/matonto` |
|---|---|---|
| 运行时机 | **创作期 / 评估期**（作者敲命令时） | **渲染期**（`quarto render` 时） |
| 输入 | 语料 `.qmd` + `ontology-index.json` | 已标注 `.qmd` + 同一份索引 |
| 动作 | 标注、权威化、量化 | 消费 shortcode → 映射 roleMap → 输出 JSON-LD |
| 产出 | 已标注 qmd + 权威索引 + 评估报告 | HTML + JSON-LD 语义层 |
| 红线 | **不碰渲染** | **不碰标注** |

一句话：**R 包生产语义标注，filter 消费语义标注。**

---

## 3. 技术选型

### 3.1 开发风格（评审确认）

**采用 tidyverse 作为编码风格**（`dplyr` / `purrr` / `tidyr` / `stringr` / `tibble` / `readr` / `rlang`），理由：

- **分析研究**：`mutate/filter/map_*` 的声明式写法，比 base R 的 `lapply` 循环更贴合"数据 → 图谱 → 评估"的分析思维——代码即分析逻辑；
- **教学**：tidyverse 是当前 R 教学主流（R for Data Science 路线），与学生所学一致，读得懂、改得动；
- **一致性**：tinkr 与 WikidataR 本身就依赖 `purrr`/`dplyr`/`stringr`，风格天然统一。

> 注：包内按 CRAN 惯例**逐个 Import 具体包**（`dplyr`、`purrr`、…），不 Import `tidyverse` 元包；教学 vignette 中才 `library(tidyverse)`。

> ⚠️ 环境准备：本机 R 4.6.1 目前**未装** tidyverse 系包（此前核验仅 `jsonlite`/`stringr`/`glue`/`fs` 可用），开工前需 `install.packages("tidyverse")`。

### 3.2 复用包（已逐项核实 CRAN 现状）

| 包 | 版本 / 维护者 / 许可证 | 用途 | 对应原脚本 | 取舍 |
|---|---|---|---|---|
| **tinkr** | 0.3.1 / Zhian Kamvar (rOpenSci) / GPL-3 / 2025-10 更新 | Markdown→XML(AST) 结构级编辑，XPath 定位 | extract-graph（结构读取）+ 公式旁锚定 | **定位已收窄**（M0 spike 后：annotate 改用正则，tinkr 只做"读结构 + 护公式"）；见 §7 P0 |
| **httr2** | 1.3.0 / Hadley Wickham (Posit) / MIT / 活跃维护 | HTTP API 调用：直接封装 Wikidata `wbsearchentities`(搜) / `wbgetentities`(核验) / P214 提取 | query_wikidata / query_viaf | 替代已归档的 WikidataR（见 §7 P1） |
| **bibliometrix** | 5.4.1 / Massimo Aria / GPL-3 / 2026-06 更新 | `lotka()`/`bradford()`/`Hindex` 权威指标 | evaluate（E1/E2 对照） | **仅 Suggests**，作权威基线 |
| **jsonld** + **rdflib** | 0.2.9 / Carl Boettiger (rOpenSci) / MIT | JSON-LD / RDF 校验与生成 | verify（语义层校验） | Suggests，闭环保真 |
| **testthat / roxygen2 / usethis / pkgdown** | — | 测试 / 文档 / 脚手架 / 站点 | — | 标准工程化 |
| （可选）**quarto** | Posit 官方 | 从 R 内调 `quarto render` | — | `render_semantics()` 用 |

### 关键发现（影响架构的三件事）

1. **tinkr 的 `protect_math()` 直接解掉遗留难题**：它会把 `$mCD_h$`、`$CD_t$` 这类 LaTeX 数学模式在解析前保护起来、回写时无损还原。这正是我们此前"CD指数/mCD_h 无法在不破坏公式的前提下插 shortcode"这个遗留问题的正解——数学公式旁锚定从此有了结构级手段，不再靠正则硬闯。

2. **权威化查询改用 `httr2` 直封装**：原选型 WikidataR 已于 2026-02-08 从 CRAN 移除（其依赖 `WikidataQueryServiceR` 被归档），R 4.6 无可用版本，故改用 `httr2` 直接封装 Wikidata API。好在 Wikidata API 只有两个端点（`wbsearchentities` 搜索 / `wbgetentities` 反向核验），协议完全清楚，原型 05 已用 base R 调通验证（返回 Claude Shannon Q92760）；`httr2` 还自带重试与 User-Agent 礼仪，比手写 `download.file` 更稳。

3. **bibliometrix 给 E1/E2 提供"权威对照基线"**：我们的 E1 用洛特卡定律查准率、E2 用香农熵，`bibliometrix` 本身就有 `lotka()`、`bradford()`、`Hindex`。用它作基线，能让"语义化增益"的论证更站得住——不是自说自话，而是"与主流工具的指标同口径可对"。

---

## 4. 包结构（函数清单 · 9 脚本 → 包 API）

```
matontoR/
├── DESCRIPTION / NAMESPACE / LICENSE
├── R/
│   ├── utils.R            # %||% (rlang) / replace_first / io 封装（内部，tidyverse 下更薄）
│   ├── annotate.R         # annotate()          ← 01-annotate.R
│   ├── find-fix.R         # find_unannotated() + annotate_missing() + fix_roles()  ← 02
│   ├── graph.R            # extract_graph()     ← 03-extract-graph.R
│   ├── evaluate.R         # evaluate()          ← 04-evaluate.R
│   ├── authority.R        # query_authority() / write_sameas()  ← 05 + 06
│   ├── verify.R           # verify()            ← 07-verify.R
│   └── blocks.R           # disable_r_blocks() / restore_chapters()  ← 08
├── inst/extdata/          # 随包分发的 lua filter（可选）
├── tests/                 # testthat，网络用例 skip_on_cran()
└── vignettes/             # 教学：Python→R 对照 + E1/E2/E3 走查（tidyverse 风格）
```

**导出函数**（用户可见）：`annotate()`、`extract_graph()`、`evaluate()`、`query_authority()`、`write_sameas()`、`verify()`、`render_semantics()`、`use_matonto_filter()`。

**设计原则**：查询与落盘分离、验证与渲染解耦（沿用现有脚本已验证的好结构）；会改源文件的函数一律带 `dry_run = TRUE` 默认。

---

## 5. 命名与元数据

| 项 | 建议 | 理由 |
|---|---|---|
| 包名 | **matontoR** | `matonto` 已被 Quarto 扩展占用；加 R 后缀既区分又呼应 |
| 作者 | 袁润 `yrun@ujs.edu.cn`（+ 后续学生作为贡献者） | 与 git 身份一致 |
| 许可证 | **GPL-3** | 硬依赖 tinkr（GPL-3）与 bibliometrix（GPL-3），同许可证最稳妥 |
| 版本 | 0.1.0 起 | 语义化版本 |
| DOI | Zenodo（首次 release 时自动） | 论文可引用的最小闭环 |

---

## 6. 分发策略（GitHub → 视情况 CRAN）

**路线：先 GitHub + Zenodo DOI，CRAN 作二期目标。**

| | GitHub | CRAN |
|---|---|---|
| 门槛 | 低，当天可上 | `R CMD check` 零警告、测试不得联网、文档齐全 |
| 收益 | 快速可装、可引用 | "正式包"的学术信用 |
| 障碍 | 无 | 网络用例须 `skip_on_cran()`；bibliometrix 110 个依赖只能进 Suggests |

**依赖分档**（这是过 CRAN 的关键）：
- **Imports**（硬依赖）：`tinkr`、`httr2`、`dplyr`、`purrr`、`tidyr`、`tibble`、`rlang`、`stringr`、`readr`、`jsonlite`、`xml2`、`cli`
- **Suggests**（软依赖）：`bibliometrix`、`jsonld`、`rdflib`、`quarto`、`testthat`、`knitr`、`renv`

> ⚠️ 若把 bibliometrix 放进 Imports，等于拽进 110 个传递依赖（shiny/igraph/ggplot2/plotly…），CRAN 检查与用户安装成本都会陡增。放 Suggests 后，只有"跑 E1/E2 权威对照"时才要求装它。

> 可复现性：作为研究工具，用 `renv` 锁定依赖快照（`renv.lock`），确保 E1/E2/E3 评估结果在不同机器、不同时间点可复现。

---

## 7. 风险与开放问题（按优先级）

**P0 — tinkr 对 Quarto 语法的往返保真（✅ M0 spike 已跑通，2026-09-17）**
tinkr 基于 `commonmark`（非 Pandoc），对 Quarto 特有语法的无损往返已用最小 `.qmd` 实测。结论：**callout 天然无损；LaTeX 公式加 `protect_math()` 后逐字无损；shortcode `{{< mat >}}` 是 tinkr 盲区**（`protect_curly` 只护单花括号属性 `{#id}`，不护双花括号 shortcode，破坏形态为 `<`→`\<`、内部 `_`→`\_`）。**退路已验证可行**：正则占位符保护 shortcode → 往返 → 还原，5 个关键锚点全部无损（唯一残留 commonmark 把标题 `数字.` 转义为 `数字\.`，可逆）。→ **最终架构：annotate 用正则，tinkr 收窄为"结构级读取（XPath）+ 公式旁锚定（protect_math）"，不作字符级无损往返。** 详见 `spike/roundtrip-report.md`。

**P1 — WikidataR 已从 CRAN 移除（✅ 已解决，2026-09-17）**
原选型 WikidataR 于 2026-02-08 被 CRAN 归档（依赖 `WikidataQueryServiceR` 亦归档），R 4.6 无可用版本。**已改用 `httr2` 直封装 Wikidata API**，风险解除；`httr2` 自带重试与 User-Agent 礼仪，兼顾了原手写 `query_wikidata.py` 的容错需求。

**P1 — 索引 key 同步的历史 bug**
此前 `h指数`→`h 指数` 改名后 QID 映射表漏同步，导致该实体漏权威 URI。进包后应由 `verify()` 内置"索引 key 与映射表 key 一致性"检查，把这类静默漏写变成显式告警。

**P2 — LaTeX 旁锚定的标注语法**
数学公式旁如何插 shortcode 而不破坏公式，需在 spike 里定一个约定（如公式后紧跟 `{{< mat "mCD_h" role="metric" >}}` 作为旁注锚点）。

---

## 8. 里程碑

| 阶段 | 内容 | 产出 |
|---|---|---|
| **M0 · spike（先行）** | tinkr 对含 shortcode/callout/math 的 qmd 做往返测试；确认 LaTeX 旁锚定语法 | ✅ 完成：`spike/roundtrip-report.md`（结论=正则为主 + tinkr 为辅） |
| **M1 · 包骨架** | `usethis::create_package` + DESCRIPTION/NAMESPACE + 空函数 + testthat（tidyverse 风格） | ✅ 完成（2026-09-17）：可 `install()` 的空包，13 导出函数，测试 3/3 通过。注：`renv` 初始化延后至 M3（评估运行期才需锁依赖快照，M1 引入会污染包目录） |
| **M2 · 核心函数** | annotate / extract_graph / verify 三件套（只读优先，dplyr/purrr 实现） | ✅ 完成（2026-09-17）：3 函数实现 + 31 项测试全绿 + 真实教材对齐（90 标注 / 66 sameAs 与 Python 版逐字一致） |
| **M3 · 权威化 + 评估** | query_authority / write_sameas / evaluate，httpr2 直封装 Wikidata API + bibliometrix(Suggests) 条件钩子 | ✅ 完成（2026-09-17）：3 函数 + 56 测试全绿 + 真实教材逐字对齐（81 实体 / 90 标注 / 香农熵 1.2425 / 真实 URI 7） |
| **M4 · 文档 + 分发** | vignette + pkgdown + Zenodo DOI + GitHub release | 可引用的 v0.1.0 |
| **M5 ·（可选）CRAN** | 零警告 + skip_on_cran + 全文档 | 提交 CRAN |

---

## 9. 结论

这个方向**成立且时机正好**：它把你四主线里的"工具线（matonto）"补成"可安装、可引用、可评估"的完整形态，同时让 E1/E2/E3 从一次性脚本升格为**可复现的评估仪器**——这正是"项目评估研究"所缺的那块基础设施。

作为**研究工具**（而非生产软件），其重心落在评估研究的可复现性与教学可读性上，`tidyverse` 编码风格 + `renv` 依赖快照正是这两点的落地手段。

**建议的第一步不是写代码，而是 M0 spike**：用 tinkr 对一份含 shortcode + callout + LaTeX 公式的最小 qmd 做往返，确认它能无损走通。这一步过了，后面全是坦途；过不了，也能在第一天就锁定退路。
