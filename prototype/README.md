# matontoR 原型 · 信息计量语义化流水线（base R 重实现）

> ⚠️ **归属说明（2026-09-17 迁移）**：本目录已从 `Review/informetrics-semanticization/R/` 迁至 `matontor/prototype/`，作为 **matontoR 包的原型种子**——未来包函数将从这批脚本提炼，并用 **tidyverse** 重写。当前这批是 base R 教学版，定位 = "参考实现 + R 教学案例"，不是包本身的代码。
>
> 输入语料（教材 `data-science-informetrics-html/`、深描索引 `Review/informetrics-semanticization/deep/`）**仍留在原位**，脚本内用绝对路径指向，迁移后可直接运行；输出产物统一写至 `prototype/output/`（原 `R-output/` 已并入）。

本目录把 `informetrics-semanticization/` 下 27 个 Python 脚本，用 R 语言**功能对等**地重写为 9 个 R 文件，作为 R 语言教学案例。

> 教学立意：**同一任务，两种语言，两种表达**。通过对照 Python 与 R 的写法，讲透 R 的字符串处理、正则、列表、命名向量、apply 家族、JSON 读写与 HTTP 请求。

---

## 一、为什么用 R 重写？

1. **真实案例**：这套脚本有真实产出——把自编教材《数据科学与信息计量》标注成跨章知识图谱、接权威 URI（VIAF/Wikidata）、量化评估语义化增益（E1/E2/E3）。
2. **覆盖 R 核心技能点**：文件读写、正则、列表/命名向量、`lapply`/`sapply`、`table()`、`order()`、JSON、HTTP。
3. **零额外安装**：只用 base R + 已装的 `jsonlite`（JSON）+ `stringr`（字符串），无需先装 tidyverse。

---

## 二、文件清单与 Python → R 映射

| R 文件 | 对应 Python 脚本 | 功能 |
|---|---|---|
| `00-setup.R` | 各脚本顶部的路径/`io.open`/`json` 封装 | 路径常量 + 公共函数 |
| `01-annotate.R` | `annotate.py` ~ `annotate5.py` | 稀疏标注（70 条替换规则） |
| `02-find-fix.R` | `find_unannotated.py` + `annotate19.py` + `fix_roles.py` | 找未标 / 补标 17 / 补 role |
| `03-extract-graph.R` | `extract-graph.py` | 跨章知识图谱 |
| `04-evaluate.R` | `evaluate.py` | E1 检索 / E2 关联 / E3 可信度 |
| `05-authority-query.R` | `query_wikidata.py` / `query_fixes*.py` / `query_14persons*.py` / `query_viaf.py` / `probe_wikidata.py` / `verify_qid.py` | 调 Wikidata API 查 QID/VIAF |
| `06-authority-write.R` | `write_sameas.py` / `write_14persons.py` / `backfill_8persons.py` | 落盘 sameAs 到索引 |
| `07-verify.R` | `verify_sameas.py` / `verify_roles.py` | 模拟 ontology.lua 验证 |
| `08-r-blocks.R` | `disable-r.py` / `restore-chapters.py` | R 代码块开关 |

---

## 三、运行方法

```r
# 方式 1：批处理（每个脚本独立运行，会打印摘要）
"C:/Program Files/R/R-4.6.1/bin/Rscript.exe" prototype/07-verify.R

# 方式 2：RStudio 交互式（source 后手动调用函数，适合讲课逐段演示）
source("prototype/00-setup.R")     # 先加载常量与公共函数
source("prototype/07-verify.R")    # source 不会自动执行，需手动调用
verify_sameas()
verify_roles()
```

> **安全设计**：所有会修改教材源/索引的脚本（`01`/`02`/`06`/`08`）默认 `dry_run = TRUE`——只打印命中情况，不写文件。真正落盘时把 `dry_run` 改为 `FALSE`。验证脚本（`03`/`04`/`07`）只读源文件，输出到独立的 `prototype/output/` 目录，不会覆盖 Python 版产物。

---

## 四、R 技术点对照（教学主线）

| 脚本 | 核心 R 知识点 | 等价 Python |
|---|---|---|
| `00` | `readLines(encoding="UTF-8")`、`file()` 连接、`Sys.setlocale`、`stringr::str_match_all` | `io.open` / `re` |
| `01` | `stringr::str_locate` + `substr` 拼"只替换首次"、`data.frame` 组织规则表 | `str.replace(old,new,1)` / 元组列表 |
| `02` | `setdiff()` 求差集、`str_replace_all` + **函数回调**、闭包 `<<-` | `set` 差 / `re.sub(func)` |
| `03` | `lapply`/`sapply`/`Map`、`order()` 多键排序、`table()` | 列表推导 / `sort(key=)` / `Counter` |
| `04` | 香农熵手写、`stringr::str_count` 全文检索、嵌套 `list` 建 JSON | 同名 Python 函数 |
| `05` | `download.file` + `URLencode` 调 API、`tryCatch`、**命名向量**当字典 | `urllib.request` / `try` / `dict` |
| `06` | 命名向量 `[name]` 取值、`read_json`→改→`write_json` 落盘 | `dict.get` / `load`→`dump` |
| `07` | 反引号 `` `@type` `` 键、`vapply`/`any` 断言、构建 JSON-LD 图 | `dict` + `list` |
| `08` | `str_count`/`str_replace_all` + `(?m)` 多行模式、`file.copy` | `re.M` / `shutil.copy` |

### 三个值得课堂展开的对照点

1. **"只替换第一次出现"**：Python 一行 `s.replace(old, new, 1)`；R 需 `str_locate` 定位 + `substr` 三段拼接（见 `00-setup.R` 的 `replace_first`）。这是 R 字符串"向量化但无 replace-count 参数"的典型补法。

2. **函数回调替换**：Python `re.sub(pattern, func, txt)` 的 func 能拿到 `match` 对象访问捕获组；R 的 `str_replace_all(txt, pattern, function(x))` 拿到的是**匹配串**，需在回调里再 `str_match` 拆组（见 `02` 的 `fix_roles`）。

3. **命名向量 vs 字典**：Python 用 `dict`；R 最接近的是**命名向量** `c("香农"="Claude Shannon")`。但取值要用 `[name]`（单方括号），**不能用 `[[name]]`**——`[[` 对原子向量按名字索引会报 `subscript out of bounds`（这是本次调试踩到的坑，已修复）。

---

## 五、验证结果（与 Python 版逐字一致）

| 指标 | 结果 |
|---|---|
| 索引实体总数 | 81 |
| 已标注实体 / 短码数 | 79 / 90 |
| 未标注实体 | 2（CD指数、mCD_h，即 Python 版遗留的 LaTeX 实体） |
| sameAs 权威锚定 | 66 / 81（81.5%） |
| @type 分布 | DefinedTerm 37 · Person 8 · QuantitativeValue 17 · SoftwareApplication 19 · Dataset 9 |
| role_mismatch / unmatched | 0 / 0 ✅ |
| 跨章最强枢纽 | DIKW 模型（跨 5 章） |
| 深描 person 锚定 | 22 = 20 sameAs + 2 local-only，仍无权威 0 |

---

## 六、一个教学彩蛋（真实历史 bug）

运行 `06-authority-write.R` 会看到：

```
[警告] 索引实体未在映射表中: h 指数
```

这是忠实复现了 Python 版的真实遗留问题：索引 key 曾被 `annotate19.py` 从 `h指数` 改成 `h 指数`，但 `write_sameas.py` 里的 QID 映射表**没同步**，导致 `h 指数` 拿不到权威 URI。

**教学点**：映射表（字典/命名向量）的 key 必须与数据源的 key 精确一致，否则会**静默漏写**——这类 bug 不会报错，只会在统计覆盖率时少一个数。这正是"查询与落盘分离 + 独立验证"这套流水线能兜底的原因（`07-verify.R` 的覆盖率统计会暴露它）。
