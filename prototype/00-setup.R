# =====================================================================
# 00-setup.R —— 路径常量 + 公共辅助函数
# 信息计量语义化实验 · R 语言重实现
#
# 对应 Python 各脚本顶部的路径常量与 io.open / json 封装
# 依赖：base R + jsonlite + stringr（本机均已安装，零额外安装即可运行）
#
# 运行方式（先 source 本文件，再运行后续脚本）：
#   source("R/00-setup.R")
# =====================================================================

# 重置 locale 为系统默认（本机为 Chinese (Simplified)_China.utf8），
# 修复 Windows 控制台 cat 中文显示为 \u 转义的问题
Sys.setlocale("LC_CTYPE", "")

# ---------- 路径常量（等价 Python 的 ROOT / CH / IDX 等） ----------
ROOT     <- "C:/Users/lenovo/Documents/WorkBuddy/data-science-informetrics-html"
CH       <- file.path(ROOT, "chapters")                 # 12 章 qmd 所在目录
IDX      <- file.path(ROOT, "ontology-index.json")      # 全书骨架索引

SEM      <- "C:/Users/lenovo/Documents/WorkBuddy/Review/informetrics-semanticization"
DEEP_IDX <- file.path(SEM, "deep", "ontology-index.json")   # 深描索引
DEEP_CH02 <- file.path(SEM, "deep", "chapter02-annotated.qmd")
DEEP_CH09 <- file.path(SEM, "deep", "chapter09-annotated.qmd")
BACKUP   <- file.path(SEM, "backup-textbook-20260916", "chapters")  # 未标注原文
BK_ANNO  <- file.path(SEM, "annotated-backup")          # 已标注备份（R 块开关用）

# R 版独立输出目录（2026-09-17 随项目迁至 matontor/prototype/output，
# 与 Python 产物区分；输入语料 SEM 仍指向原实验目录，见上）
ROUT <- "C:/Users/lenovo/Documents/WorkBuddy/matontor/prototype/output"
dir.create(ROUT, showWarnings = FALSE, recursive = TRUE)

# 12 章文件名（等价 Python 的 ["chapter%02d" % i for i in range(1,13)]）
chapters <- sprintf("chapter%02d", 1:12)

# ---------- 公共函数 ----------

# 读取文本文件为单个字符串（等价 Python io.open(path, encoding="utf-8").read()）
# 关键：encoding = "UTF-8" 显式指定，避免 Windows 默认 GBK 乱码
read_text <- function(path) {
  paste(readLines(path, encoding = "UTF-8", warn = FALSE), collapse = "\n")
}

# 写入字符串到文件（等价 Python open(path, "w").write()）
write_text <- function(text, path) {
  con <- file(path, open = "w", encoding = "UTF-8")
  on.exit(close(con))
  writeLines(text, con)
}

# mat 短码正则：{{< mat "名字" role="角色" >}}（等价 Python mat_pat）
# 注意：R 正则里 \\s 表示空白字符，\\{\\{ 转义花括号
mat_re <- '\\{\\{<\\s*mat\\s+"([^"]+)"(?:\\s+role="([^"]+)")?\\s*>\\}\\}'

# cite 短码正则：{{< cite "文献" type="类型" >}}
cite_re <- '\\{\\{<\\s*cite\\s+"([^"]+)"(?:\\s+type="([^"]+)")?\\s*>\\}\\}'

# 从文本提取所有 mat 标注 → data.frame(name, role)，role 缺省为 theory
# 等价 Python extract_mat：返回 [(name, role), ...]
extract_mat <- function(txt) {
  m <- stringr::str_match_all(txt, mat_re)[[1]]
  if (nrow(m) == 0) {
    return(data.frame(name = character(0), role = character(0), stringsAsFactors = FALSE))
  }
  role <- m[, 3]
  role[is.na(role) | role == ""] <- "theory"
  data.frame(name = m[, 2], role = role, stringsAsFactors = FALSE)
}

# 从文本提取所有 cite 关系 → data.frame(name, type)
extract_cite <- function(txt) {
  m <- stringr::str_match_all(txt, cite_re)[[1]]
  if (nrow(m) == 0) {
    return(data.frame(name = character(0), type = character(0), stringsAsFactors = FALSE))
  }
  data.frame(name = m[, 2], type = m[, 3], stringsAsFactors = FALSE)
}

# 读取 JSON 为 R 对象（等价 Python json.load(open(...))）
# simplifyVector = FALSE 保持嵌套 list 结构，等价 Python 的 dict/list
read_json <- function(path) jsonlite::fromJSON(read_text(path), simplifyVector = FALSE)

# 写 JSON（等价 Python json.dump(..., ensure_ascii=False, indent=2)）
# auto_unbox = TRUE：单个值的向量写成标量而非数组（近似 Python 的 str/int）
write_json <- function(obj, path) {
  jsonlite::write_json(obj, path, auto_unbox = TRUE, pretty = TRUE, na = "null")
}

# 只替换 old 的首次出现（等价 Python str.replace(old, new, 1)）
# 返回 list(text = 新文本, hit = 是否命中)
replace_first <- function(text, old, new) {
  loc <- stringr::str_locate(text, stringr::fixed(old))[1, ]  # 定位首次出现
  if (is.na(loc[["start"]])) return(list(text = text, hit = FALSE))
  list(
    text = paste0(
      substr(text, 1, loc[["start"]] - 1),                     # old 之前
      new,                                                      # 替换内容
      substr(text, loc[["end"]] + 1, nchar(text))               # old 之后
    ),
    hit = TRUE
  )
}

# 空值回退（等价 Python 的 x or ""）
# 只判断 NULL / 空长度：本项目中 JSON 的 null 会被 fromJSON 读成 NULL（非 NA），
# 而 list/长向量不能对 is.na 求值，故此处不检查 NA
`%||%` <- function(a, b) {
  if (is.null(a) || length(a) == 0) return(b)
  a
}

cat("00-setup.R 已加载：路径常量 + 公共函数就绪\n")
