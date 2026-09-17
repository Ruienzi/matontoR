# =====================================================================
# 02-find-fix.R —— 找未标实体 + 补标 + 补 role
#
# 对应 Python：find_unannotated.py / annotate19.py / fix_roles.py
#
# 教学要点：
#   1. setdiff() 求差集（等价 Python set 的 - 运算）
#   2. stringr::str_replace_all + 函数回调（等价 Python re.sub(pattern, func, txt)）
#   3. 闭包内用 <<- 修改外层变量（superassignment）
#   4. names(list) 遍历 JSON 对象的键（等价 Python dict.keys()）
# =====================================================================
get_script_path <- function() {
  fa <- commandArgs(trailingOnly = FALSE)
  m <- grep("--file=", fa, value = TRUE)
  if (length(m)) sub("--file=", "", m[1]) else "."
}
source(file.path(dirname(get_script_path()), "00-setup.R"))

# =====================================================================
# 任务 1：找出「索引收录但正文未标注」的实体（find_unannotated.py）
# =====================================================================
find_unannotated <- function() {
  idx <- read_json(IDX)
  idx_keys <- names(idx$entities)                 # 索引所有实体 key

  # 扫描 12 章，收集所有 mat 标注名（等价 Python 的 set + 正则 finditer）
  annotated <- character(0)
  for (ch in chapters) {
    txt <- read_text(file.path(CH, paste0(ch, ".qmd")))
    annotated <- c(annotated, extract_mat(txt)$name)
  }
  annotated <- unique(annotated)

  not_annotated <- sort(setdiff(idx_keys, annotated))   # 索引有、正文无
  alias <- sort(setdiff(annotated, idx_keys))           # 已标注但不在索引（可能别名）

  cat("索引实体总数:", length(idx_keys), "\n")
  cat("正文已标注（去重）:", length(annotated), "\n")
  cat("未标注（索引有、正文无）:", length(not_annotated), "\n\n")
  cat("=== 未标注实体清单（key | role | label）===\n")
  for (k in not_annotated) {
    e <- idx$entities[[k]]
    cat(sprintf("  %s  |  %s  |  %s\n", k, e$role %||% "", e$label %||% ""))
  }
  cat("\n=== 已标注名中不在索引 key 里的（可能别名）===\n")
  for (a in alias) cat("  ", a, "\n")

  list(not_annotated = not_annotated, alias = alias)
}

# =====================================================================
# 任务 2：补标纯文本实体（annotate19.py）
# =====================================================================
# 17 条规则：data.frame(file, old, new, name)
rules19 <- data.frame(
  file = c(
    "chapter02.qmd", "chapter02.qmd", "chapter02.qmd", "chapter02.qmd",
    "chapter02.qmd", "chapter02.qmd", "chapter02.qmd",
    "chapter03.qmd", "chapter03.qmd",
    "chapter04.qmd", "chapter04.qmd", "chapter04.qmd", "chapter04.qmd",
    "chapter07.qmd", "chapter08.qmd", "chapter11.qmd", "chapter12.qmd"),
  old = c(
    "社会学家默顿（Merton）和普赖斯",
    "在引文分析中，加菲尔德的研究表明",
    "可以借鉴物理学家巴拉巴西（Albert-László",
    "Bibliometrix是一个专为文献计量分析而设计的R包",
    "第二，连贯性测度。利用 igraph",
    "减少后续机器学习模型的计算负担",
    "聚焦信息生态中的长尾效应",
    "自1948年由香农（Claude Shannon）奠基以来",
    "而传统指标（如 h 指数、被引频次）",
    "开发和维护复杂的网络爬虫或重复实现",
    "JCR（期刊引证报告）",
    "openalexR 是专为 R 语言用户设计的软件包",
    "高被引论文标签、期刊影响因子等提炼后的分析指标",
    "Plotly 是一个基于 Web 技术的开源绘图引擎",
    "指标异化现象便随之发生",
    "制定专利技术轨迹发展的专利计量分析方案",
    "通过构建详尽的数据字典"),
  new = c(
    '社会学家{{< mat "默顿" role="person" >}}（Merton）和普赖斯',
    '在引文分析中，{{< mat "加菲尔德" role="person" >}}的研究表明',
    '可以借鉴物理学家{{< mat "巴拉巴西" role="person" >}}（Albert-László',
    '{{< mat "Bibliometrix" role="tool" >}}是一个专为文献计量分析而设计的R包',
    '第二，连贯性测度。利用 {{< mat "igraph" role="tool" >}}',
    '减少后续{{< mat "机器学习" role="metric" >}}模型的计算负担',
    '聚焦信息生态中的{{< mat "长尾效应" role="theory" >}}',
    '自1948年由{{< mat "香农" role="person" >}}（Claude Shannon）奠基以来',
    '而传统指标（如 {{< mat "h 指数" role="metric" >}}、被引频次）',
    '开发和维护复杂的{{< mat "网络爬虫" role="tool" >}}或重复实现',
    '{{< mat "JCR" role="dataset" >}}（期刊引证报告）',
    '{{< mat "openalexR" role="tool" >}} 是专为 R 语言用户设计的软件包',
    '高被引论文标签、期刊{{< mat "影响因子" role="metric" >}}等提炼后的分析指标',
    '{{< mat "Plotly" role="tool" >}} 是一个基于 Web 技术的开源绘图引擎',
    '{{< mat "指标异化" role="theory" >}}现象便随之发生',
    '制定专利{{< mat "技术轨迹" role="theory" >}}发展的专利计量分析方案',
    '通过构建详尽的{{< mat "数据字典" role="theory" >}}'),
  name = c("默顿","加菲尔德","巴拉巴西","Bibliometrix","igraph","机器学习","长尾效应",
           "香农","h指数","网络爬虫","JCR","openalexR","影响因子","Plotly",
           "指标异化","技术轨迹","数据字典"),
  stringsAsFactors = FALSE)

annotate19 <- function(dry_run = TRUE) {
  # 1. 修正索引 key：h指数 → h 指数
  data <- read_json(IDX)
  if ("h指数" %in% names(data$entities) && !("h 指数" %in% names(data$entities))) {
    data$entities[["h 指数"]] <- data$entities[["h指数"]]
    data$entities[["h指数"]] <- NULL
    if (!dry_run) write_json(data, IDX)
    cat("索引 key 修正: h指数 → h 指数\n")
  }

  # 2. 逐条替换（等价 Python 的逐条 count + replace(..., 1)）
  hit <- 0; miss <- 0
  for (i in seq_len(nrow(rules19))) {
    fname <- rules19$file[i]; old <- rules19$old[i]; new <- rules19$new[i]
    path <- file.path(CH, fname)
    txt <- read_text(path)
    cnt <- stringr::str_count(txt, stringr::fixed(old))
    if (cnt == 0) {
      cat(sprintf("  [MISS] %s in %s: 未找到原文 '%s...'\n",
                  rules19$name[i], fname, substr(old, 1, 20)))
      miss <- miss + 1
      next
    }
    r <- replace_first(txt, old, new)   # 只替换第一处（稀疏标注）
    if (r$hit && !dry_run) write_text(r$text, path)
    cat(sprintf("  [OK] %s in %s: 命中 %d 处，替换 1 处%s\n",
                rules19$name[i], fname, cnt, if (dry_run) " (DRY-RUN)" else ""))
    hit <- hit + 1
  }
  cat(sprintf("\n完成：命中 %d / 失败 %d（共 %d 条）\n", hit, miss, nrow(rules19)))
}

# =====================================================================
# 任务 3：补全 shortcode 缺失的 role（fix_roles.py）
# =====================================================================
fix_roles <- function(dry_run = TRUE) {
  idx <- read_json(IDX)
  # name -> role 映射（等价 Python 的 name2role 字典）
  name2role <- lapply(idx$entities, function(e) e$role %||% "")

  for (ch in chapters) {
    path <- file.path(CH, paste0(ch, ".qmd"))
    txt <- read_text(path)

    # 统计 + 替换：函数回调（等价 Python re.sub(PAT, repl, txt)）
    stats <- c(fixed = 0L, skip = 0L, notfound = 0L)
    notfound_names <- character(0)
    new_txt <- stringr::str_replace_all(txt, mat_re, function(x) {
      info <- stringr::str_match(x, mat_re)      # 拆出 name / role
      name <- info[1, 2]; role_attr <- info[1, 3]
      correct <- name2role[[name]]
      if (is.null(correct) || correct == "") {
        stats["notfound"] <<- stats["notfound"] + 1L       # <<- 修改外层变量
        notfound_names <<- c(notfound_names, name)
        return(x)                                          # 索引无此实体，不改
      }
      if (!is.na(role_attr) && role_attr != "") {
        stats["skip"] <<- stats["skip"] + 1L               # 已有 role，跳过
        return(x)
      }
      stats["fixed"] <<- stats["fixed"] + 1L
      sprintf('{{< mat "%s" role="%s" >}}', name, correct)
    })

    if (new_txt != txt) {
      if (!dry_run) write_text(new_txt, path)
      cat(sprintf("%s: 补 role %d 处%s\n", ch, stats["fixed"], if (dry_run) " (DRY-RUN)" else ""))
    } else {
      cat(sprintf("%s: 无需修改\n", ch))
    }
    if (length(notfound_names) > 0) {
      cat("  索引无此实体:", paste(unique(notfound_names), collapse = ", "), "\n")
    }
  }
  cat("\n补 role 完成（教学安全模式，未写文件）\n")
}

# =====================================================================
# 执行区
# =====================================================================
if (sys.nframe() == 0) {
  cat("========== 任务 1：找未标实体 ==========\n")
  find_unannotated()
  cat("\n========== 任务 2：补标 17 实体（DRY-RUN） ==========\n")
  annotate19(dry_run = TRUE)
  cat("\n========== 任务 3：补 role（DRY-RUN） ==========\n")
  fix_roles(dry_run = TRUE)
}
