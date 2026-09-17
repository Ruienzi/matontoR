# =====================================================================
# 06-authority-write.R —— 将权威 URI（Wikidata QID + VIAF）写入索引 sameAs
#
# 对应 Python：write_sameas.py / write_14persons.py / backfill_8persons.py
#
# 教学要点：
#   1. 命名向量存映射表，NA_character_ 表示"无 URI"（等价 Python None）
#   2. 写回 JSON 前用 read_json 读、改、write_json 写（等价 Python 的 load/改/dump）
#   3. 幂等操作 + dry_run 开关（教学安全：默认不落盘）
# =====================================================================
get_script_path <- function() {
  fa <- commandArgs(trailingOnly = FALSE)
  m <- grep("--file=", fa, value = TRUE)
  if (length(m)) sub("--file=", "", m[1]) else "."
}
source(file.path(dirname(get_script_path()), "00-setup.R"))

WD <- "http://www.wikidata.org/entity/"
VF <- "http://viaf.org/viaf/"

# =====================================================================
# 任务 1：全书索引 sameAs（write_sameas.py）
# =====================================================================
QID <- c(
  "加菲尔德"="Q2142532", "普赖斯"="Q764747", "香农"="Q92760", "洛特卡"="Q470674",
  "布拉德福"="Q706365", "齐普夫"="Q548244", "巴拉巴西"="Q725467", "默顿"="Q312843",
  "DIKW"="Q2628489", "幂律分布"="Q428971", "数据科学"="Q2374463", "信息资源管理"="Q102314704",
  "大数据"="Q858810", "洛特卡定律"="Q1350547", "布拉德福定律"="Q896984", "齐普夫定律"="Q205472",
  "马太效应"="Q1337985", "长尾效应"=NA_character_, "古德哈特定律"="Q2575082", "线性代数"="Q82571",
  "概率论"="Q5862903", "集合论"="Q12482", "引文网络"="Q5122403", "整洁数据"="Q28456014",
  "数据清洗"="Q1172378", "GIGO"=NA_character_, "数据可视化"="Q6504956", "数据故事化"=NA_character_,
  "数据质量"="Q1757694", "数据治理"="Q872685", "算法偏见"="Q45253460", "指标异化"="Q115177388",
  "数据血缘"="Q1172162", "颠覆型创新"="Q1192297", "巩固型创新"=NA_character_, "声望权重"=NA_character_,
  "学科结构"=NA_character_, "技术轨迹"=NA_character_, "竞争情报"="Q552515", "数据字典"="Q1147639",
  "h指数"="Q310663", "影响因子"="Q5330", "信息熵"="Q204570", "香农熵"="Q204570",
  "TF-IDF"="Q796584", "奇异值分解"="Q420904", "回归分析"="Q208042", "逻辑回归"="Q1132755",
  "决策树"="Q16766476", "K-means 聚类"="Q310401", "关联规则挖掘"="Q386780", "机器学习"="Q2539",
  "混淆矩阵"="Q2709591", "CD指数"=NA_character_, "mCD_h"=NA_character_, "ECQ"=NA_character_,
  "HHI 指数"="Q370089", "S 曲线"="Q1052379",
  "R 语言"="Q206904", "ggplot2"="Q326489", "Tidyverse"="Q60755534", "dplyr"="Q104854189",
  "rvest"=NA_character_, "应用程序接口"="Q165194", "网络爬虫"="Q45842", "Shiny"="Q90803460",
  "Plotly"="Q17146476", "R Markdown"="Q53086556", "flextable"=NA_character_, "Git"="Q186055",
  "Bibliometrix"="Q28404211", "igraph"="Q25052508", "openalexR"=NA_character_,
  "OpenAlex"="Q107507571", "Web of Science"="Q1201886", "ESI"=NA_character_,
  "Semantic Scholar"="Q22908627", "Crossref"="Q5188229", "USPTO"="Q1459541",
  "PatentsView"=NA_character_, "JCR"="Q2701229"
)

VIAF <- c(
  "加菲尔德"="79414870", "普赖斯"="52650", "香农"="41924253", "洛特卡"="5080800",
  "布拉德福"="24465948", "齐普夫"="79156155", "巴拉巴西"="24707196", "默顿"="34521128"
)

write_sameas <- function(dry_run = TRUE) {
  data <- read_json(IDX)
  entities <- data$entities
  added <- 0; skipped <- 0
  for (name in names(entities)) {
    if (!(name %in% names(QID))) { cat("[警告] 索引实体未在映射表中:", name, "\n"); next }
    # 命名向量用 [name]（单方括号）取值；不存在时返回 NA（等价 Python dict.get 返回 None）
    qid_v  <- unname(QID[name])
    viaf_v <- unname(VIAF[name])
    sameas <- character(0)
    if (!is.na(viaf_v)) sameas <- c(sameas, paste0(VF, viaf_v))   # person 优先 VIAF
    if (!is.na(qid_v))  sameas <- c(sameas, paste0(WD, qid_v))
    if (length(sameas) > 0) { entities[[name]]$sameAs <- sameas; added <- added + 1 }
    else { entities[[name]]$`_authority` <- "local-only"; skipped <- skipped + 1 }
  }
  data$entities <- entities
  if (!dry_run) write_json(data, IDX)
  cat("已写入 sameAs:", added, "个实体", if (dry_run) "(DRY-RUN)" else "", "\n")
  cat("独特概念（本地锚点）:", skipped, "个\n")
  cat("person 含 VIAF:", length(VIAF), "个\n")
}

# =====================================================================
# 任务 2：深描 14 人物 sameAs + 生卒年更正（write_14persons.py）
# =====================================================================
PERSONS12 <- list(
  "赫勒姆"   = list(key="赫勒姆",     viaf="98911580", qid="Q109855563"),
  "纳利莫夫" = list(key="纳利莫夫",   viaf="79516448", qid="Q3483946"),
  "纳克"     = list(key="纳克",       viaf="15264293", qid="Q1577035"),
  "维纳"     = list(key="维纳",       viaf="51764820", qid="Q178577"),
  "布鲁克斯" = list(key="布鲁克斯",   viaf="55633354", qid="Q15439884"),
  "米尔格拉姆" = list(key="米尔格拉姆", viaf="61632899", qid="Q208236"),
  "斯旺森"   = list(key="斯旺森",     viaf="1297907",  qid="Q4500274"),
  "肖克利"   = list(key="肖克利",     viaf="84393841", qid="Q163415"),
  "布劳恩"   = list(key="布劳恩",     viaf="22299850", qid="Q22683731"),
  "斯莫尔"   = list(key="斯莫尔",     viaf="6401394",  qid="Q2887487"),
  "埃尔德什" = list(key="埃尔德什",   viaf="51768730", qid="Q173746"),
  "英格沃森" = list(key="英格沃森",   viaf=NULL,       qid="Q2075945")
)

FIX_FORMULA <- list(
  "纳克"     = "Otto Nacke (1915-2006)，德国信息科学家，1979 年提出信息计量学术语",
  "布鲁克斯" = "B. C. Brookes (1910-1991)，英国情报学家，知识基础论提出者",
  "布劳恩"   = "Tibor Braun (1932-2022)，匈牙利学者，1978 年创办《Scientometrics》"
)

write_14persons <- function(dry_run = TRUE) {
  data <- read_json(DEEP_IDX)
  entities <- data$entities

  for (info in PERSONS12) {
    key <- info$key
    if (!(key %in% names(entities))) { cat("!! 未找到实体 key:", key, "\n"); next }
    sameas <- character(0)
    if (!is.null(info$viaf)) sameas <- c(sameas, paste0(VF, info$viaf))
    sameas <- c(sameas, paste0(WD, info$qid))
    entities[[key]]$sameAs <- sameas
    cat(" ", key, ": sameAs =", paste(sameas, collapse = " | "), "\n")
  }
  for (zh in names(FIX_FORMULA)) {
    if (zh %in% names(entities)) { entities[[zh]]$formula <- FIX_FORMULA[[zh]]; cat("  更正 formula:", zh, "\n") }
  }
  for (zh in c("普里查德", "邱均平")) {
    if (zh %in% names(entities)) { entities[[zh]]$`_authority` <- "local-only"; cat("  local-only:", zh, "\n") }
  }
  data$entities <- entities
  if (!dry_run) write_json(data, DEEP_IDX)
  cat("写入完成，深描索引 person 总数:", sum(vapply(entities, function(e) e$role %||% "" == "person", logical(1))),
      if (dry_run) "(DRY-RUN)" else "", "\n")
}

# =====================================================================
# 任务 3：回填 8 位最初人物的 sameAs（backfill_8persons.py）
# =====================================================================
TARGETS8 <- c("洛特卡", "布拉德福", "齐普夫", "加菲尔德", "普赖斯", "香农", "默顿", "巴拉巴西")

backfill_8persons <- function(dry_run = TRUE) {
  deep <- read_json(DEEP_IDX)
  skel <- read_json(IDX)
  report <- character(0)
  for (name in TARGETS8) {
    if (!(name %in% names(deep$entities))) { report <- c(report, paste0("❌ 深描索引缺实体：", name)); next }
    ent <- deep$entities[[name]]
    if (!is.null(ent$sameAs)) { report <- c(report, paste0("⏭ 已有 sameAs，跳过：", name)); next }
    skel_ent <- skel$entities[[name]]
    if (is.null(skel_ent) || is.null(skel_ent$sameAs)) { report <- c(report, paste0("⚠️ 骨架索引无 sameAs：", name)); next }
    src <- skel_ent$sameAs
    if (!all(vapply(src, function(u) is.character(u) && startsWith(u, "http"), logical(1)))) {
      report <- c(report, paste0("⚠️ 骨架索引 sameAs 格式异常：", name)); next
    }
    deep$entities[[name]]$sameAs <- src
    report <- c(report, paste0("✅ 补齐 ", name, " <- ", paste(src, collapse = " | ")))
  }
  if (!dry_run) write_json(deep, DEEP_IDX)
  cat(paste(report, collapse = "\n"), "\n")

  # 复核
  persons <- names(deep$entities)[vapply(deep$entities, function(e) (e$role %||% "") == "person", logical(1))]
  with_sameas <- persons[vapply(persons, function(k) !is.null(deep$entities[[k]]$sameAs), logical(1))]
  local_only  <- persons[vapply(persons, function(k) identical(deep$entities[[k]]$`_authority`, "local-only"), logical(1))]
  no_auth     <- setdiff(persons, c(with_sameas, local_only))
  cat("\n=== 复核 ===\nperson 总数:", length(persons), "\n含 sameAs:", length(with_sameas),
      "\nlocal-only:", length(local_only), "->", paste(local_only, collapse = ","),
      "\n仍无权威:", length(no_auth), "->", paste(no_auth, collapse = ","), "\n")
}

# =====================================================================
# 执行区（默认 DRY-RUN）
# =====================================================================
if (sys.nframe() == 0) {
  cat("===== 任务 1：全书 sameAs =====\n"); write_sameas(dry_run = TRUE)
  cat("\n===== 任务 2：深描 14 人物 =====\n"); write_14persons(dry_run = TRUE)
  cat("\n===== 任务 3：回填 8 人物 =====\n"); backfill_8persons(dry_run = TRUE)
}
