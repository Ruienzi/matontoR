# matontoR 代码人工审核指南

> 版本：v1.0 ｜ 日期：2026-09-17 ｜ 适用状态：M1 骨架 + M2 核心 + M3 权威化/评估 已完成，find-fix / blocks / render 仍为 stub
>
> 用途：逐文件人工审核 `matontoR/` 包代码时的操作步骤清单，可逐项打勾推进。

---

## 一、审阅坐标系（先读，3 分钟）

动手前先明确三层"对照基准"，审阅才有抓手：

| 参照物 | 位置 | 用途 |
|---|---|---|
| **接口契约** | `matontoR-design.md` §4「函数清单」 | 每个函数该有哪个参数、返回什么——审阅的"图纸" |
| **忠实蓝本** | `prototype/01~08-*.R`（base R 版） | 逻辑正确性的原始参照 |
| **Python 原文** | `Review/informetrics-semanticization/*.py` | 追溯最底层逻辑（尤其 evaluate 的数字口径） |

---

## 二、按依赖顺序的审阅步骤

### 🔴 P0 — 核心已实现代码（7 个文件，本轮重点）

- [ ] **步骤 1 · 元数据 `DESCRIPTION` + `NAMESPACE`**
  - `Imports` 是否与设计文档 §6 一致（12 个硬依赖）；`Suggests` 里 `bibliometrix` 是否保留为条件依赖。
  - ⚠️ `WikidataR` 应**已不在**任何依赖里（CRAN 2026-02 已归档，改用 `httr2`）。

- [ ] **步骤 2 · `R/utils.R`（5 个内部函数，不导出）**
  - `mat_re()` / `cite_re()` 正则是否与 `ontology.lua` 消费的 shortcode 格式严格一致（`{{< mat "名" role="..." >}}`）。
  - ⚠️ 重点审 `replace_first()`：稀疏标注"只替换首次"，`str_locate` + `substr` 三段拼接是否正确处理 `old` 未命中、跨行、`fixed()` 转义。

- [ ] **步骤 3 · `R/annotate.R` → `annotate()`**
  - 对照原型 `01-annotate.R`：70 条 `(old, new)` 规则是否忠实；`dry_run=TRUE` 默认是否贯穿所有写文件分支。

- [ ] **步骤 4 · `R/graph.R` → `extract_graph()`**
  - `degree`（跨章度）计算：`purrr::map_int` 统计实体出现在几个章节，是否与原型 `03` 的"聚合 `actual_chapters` → 算 degree"一致。

- [ ] **步骤 5 · `R/verify.R` → `verify()`**
  - ⚠️ 数据质量闸门，最值得细看：复算 ontology.lua 的三重校验（`@type` 映射 / `role_mismatch` / `unmatched`）。
  - `@type` 的 role→类型映射表是否与 `ontology.lua` 第 228–232 行完全一致。

- [ ] **步骤 6 · `R/authority.R` → `query_authority()` / `write_sameas()`**
  - `query_authority()`：httr2 调 `wbsearchentities` + `wbgetentities` 两端点的 URL、参数、`P214`（VIAF）提取；`sleep` 是否真实生效（曾修过"死参数"）。
  - `write_sameas()`：person 优先 VIAF 再拼 Wikidata 的顺序、无 URI 标 `local-only` 的逻辑。

- [ ] **步骤 7 · `R/evaluate.R` → `evaluate()`（最复杂）**
  - ⚠️ 三个数字口径：`read_chapters()` 是否只扫 `chapterNN.qmd`（曾踩"扫了 20 个文件"的坑）；E1 洛特卡查准率分母、E2 香农熵公式、E3 真实 URI 计数。
  - 检索词应**自动从索引定位**（person 名 ⊂ theory 名），源码里**不应出现中文 literal**（byte-compile 安全硬约束）。

### 🟡 P1 — 仍是 stub 的文件（快速扫过）

- [ ] **步骤 8 · `R/find-fix.R` / `R/blocks.R` / `R/render.R`**
  - 共 7 个函数仍是 `cli_abort("Not implemented yet…")`。确认：错误消息是**英文**、注明了目标里程碑（M4）。

### 🟢 P2 — 测试与文档（交叉验证）

- [ ] **步骤 9 · 5 个测试文件 `tests/testthat/test-*.R`**
  - 网络测试是否包在 `skip_on_cran()`；中文**只作字符串值、不作符号名**（`"香农" = list(...)` 而非 `香农 = list(...)`）。

- [ ] **步骤 10 · `man/*.Rd`（15 个）**
  - 抽查 roxygen 注释与函数签名是否一致（尤其参数默认值）。

---

## 三、可复现的验证命令

```bash
# 1. 只跑测试（roxygenize + testthat，不 install）
"C:/Program Files/R/R-4.6.1/bin/Rscript.exe" \
  "C:/Users/lenovo/Documents/WorkBuddy/matontor/spike/test-m3.R"

# 2. 完整链路（install → load → test，暴露 byte-compile 中文坑）
"C:/Program Files/R/R-4.6.1/bin/Rscript.exe" \
  "C:/Users/lenovo/Documents/WorkBuddy/matontor/spike/install-check.R"

# 3. 真实教材对齐（关键数字对照 Python 基准）
"C:/Program Files/R/R-4.6.1/bin/Rscript.exe" \
  "C:/Users/lenovo/Documents/WorkBuddy/matontor/spike/real-corpus-check-m3.R"
```

预期绿线：`testthat` → **`[ FAIL 0 | WARN 0 | SKIP 0 | PASS 56 ]`**（install 模式下 SKIP 1 是网络测试正常跳过）。

真实教材对齐基准（与 Python 版逐字一致）：

| 指标 | 基准值 |
|---|---|
| 索引实体 / 标注实体 / 标注短码 | 81 / 79 / 90 |
| E1 洛特卡查准率 | 0.207（0.2069） |
| E1 DIKW 纯文本命中 / 语义跨章度 | 11 / 5 |
| E2 CiTO 香农熵 | 1.2425 |
| E3 真实 URI | 7 |
| role_mismatch / unmatched | 0 / 0 |
| @type 分布 | DefinedTerm 37 · Person 8 · QV 17 · Software 19 · Dataset 9 |

---

## 四、已踩过的 5 个坑（审阅时作"反面检查点"）

| # | 坑 | 在哪个文件里查证 |
|---|---|---|
| 1 | `cli_alert_info("a","b")` 多参数拼接报错（复犯 2 次） | `verify.R`、`evaluate.R` 结尾 |
| 2 | 源码中文字符串 literal 被 byte-compile 损坏 | 全局：`R/` 代码消息应全英文 |
| 3 | 测试用中文作符号名 → parse 失败 | `test-extract_graph.R`、`test-verify.R` |
| 4 | 命名向量 `[[name]]` 报 `subscript out of bounds` | 原型 `05/06`（包版已规避，确认无残留） |
| 5 | `read_chapters` 扫了非章节文件（20 个）→ 数字虚高 | `evaluate.R` 的 `read_chapters()` |

---

## 五、函数 ↔ 文件对照速查表

| 源文件 | 导出函数 | 状态 | 原型蓝本 |
|---|---|---|---|
| `utils.R` | （5 个内部函数，不导出） | ✅ 已实现 | `00-setup.R` |
| `annotate.R` | `annotate()` | ✅ | `01-annotate.R` |
| `graph.R` | `extract_graph()` | ✅ | `03-extract-graph.R` |
| `verify.R` | `verify()` | ✅ | `07-verify.R` |
| `authority.R` | `query_authority()` / `write_sameas()` | ✅ | `05`/`06` |
| `evaluate.R` | `evaluate()` | ✅ | `04-evaluate.R` |
| `find-fix.R` | `find_unannotated()` / `annotate_missing()` / `fix_roles()` | ⏳ stub | `02-find-fix.R` |
| `blocks.R` | `disable_r_blocks()` / `restore_chapters()` | ⏳ stub | `08-r-blocks.R` |
| `render.R` | `render_semantics()` / `use_matonto_filter()` | ⏳ stub | — |

---

## 六、建议的阅读起点

1. `verify.R`（数据质量闸门，逻辑最独立）
2. `utils.R`（公共地基）
3. `evaluate.R`（最复杂、口径最多）

其余按上表 P0 → P1 → P2 顺序推进即可。
