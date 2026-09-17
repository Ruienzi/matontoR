# =====================================================================
# 04-evaluate.R —— 量化评估：E1 检索效率 / E2 知识关联深度 / E3 LLM 可信度
#
# 对应 Python：evaluate.py
# 对照设计：语义化前 = backup-textbook（未标注原文）
#           语义化后 = data-science-informetrics-html（已标注）+ 深描 2 章
#
# 教学要点：
#   1. 香农熵计算（等价 Python 的 shannon 函数）
#   2. stringr::str_count 做关键词全文检索（等价 Python str.count）
#   3. table() 统计类型分布（等价 Python collections.Counter）
#   4. 嵌套 list 构建复杂 JSON 结果
# =====================================================================
get_script_path <- function() {
  fa <- commandArgs(trailingOnly = FALSE)
  m <- grep("--file=", fa, value = TRUE)
  if (length(m)) sub("--file=", "", m[1]) else "."
}
source(file.path(dirname(get_script_path()), "00-setup.R"))

# 补充常量（evaluate.py 特有）
CROSS <- file.path(SEM, "cross-chapter-graph.json")   # Python 版跨章图（已被排序）
OUT   <- file.path(ROUT, "evaluation-data.R.json")

read_if_exists <- function(p) if (file.exists(p)) read_text(p) else ""
read_backup    <- function(ch) read_if_exists(file.path(BACKUP, paste0(ch, ".qmd")))
read_annotated <- function(ch) read_if_exists(file.path(CH, paste0(ch, ".qmd")))

# ---------- 加载索引 ----------
idx <- read_json(IDX); entities <- idx$entities
deep_idx <- read_json(DEEP_IDX); deep_entities <- deep_idx$entities
cross <- read_json(CROSS)

# 按 role 归组（等价 Python 的 defaultdict(list)）
by_role <- list()
for (name in names(entities)) {
  r <- entities[[name]]$role %||% "theory"
  by_role[[r]] <- c(by_role[[r]], name)
}

# ---------- 香农熵（等价 Python shannon） ----------
shannon <- function(counts) {
  n <- sum(counts)
  if (n == 0) return(0.0)
  -sum((counts / n) * log(counts / n))
}

# ---------- E1 检索效率 ----------
keyword_hits <- function(chapters_text, keyword) {
  hits <- list()
  for (ch in names(chapters_text)) {
    txt <- chapters_text[[ch]]
    if (is.null(txt) || txt == "") next
    c <- stringr::str_count(txt, stringr::fixed(keyword))
    if (c > 0) hits[[ch]] <- c
  }
  hits
}

backup_txt    <- setNames(lapply(chapters, read_backup), chapters)
annotated_txt <- setNames(lapply(chapters, read_annotated), chapters)

# 语义化后的标注清单（12 章 + 深描 2 章）
sem_annotations <- data.frame(name = character(0), role = character(0), stringsAsFactors = FALSE)
for (ch in chapters) sem_annotations <- rbind(sem_annotations, extract_mat(read_annotated(ch)))
sem_annotations <- rbind(sem_annotations, extract_mat(read_text(DEEP_CH02)))
sem_annotations <- rbind(sem_annotations, extract_mat(read_text(DEEP_CH09)))

sem_cites <- extract_cite(read_text(DEEP_CH09))

# 任务 B：同名词歧义（洛特卡）
lotka_txt <- keyword_hits(backup_txt, "洛特卡")
lotka_total <- sum(unlist(lotka_txt))
lotka_law_hits <- sum(sapply(chapters, function(ch) stringr::str_count(backup_txt[[ch]], stringr::fixed("洛特卡定律"))))
lotka_person_hits <- lotka_total - lotka_law_hits

# 任务 C：跨章聚合（DIKW）
dikw_txt <- keyword_hits(backup_txt, "DIKW")

# 任务 A：类型查询（人物 role=person）
person_sem <- by_role[["person"]] %||% character(0)
# 与 Python 一致：不去重，统计"实际标注次数"（同一人物可能多处标注）
person_sem_annotated <- sem_annotations$name[sem_annotations$role == "person"]

person_keyword_hits <- list()
for (name in person_sem) {
  n <- trimws(name)
  if (n != "") {
    person_keyword_hits[[name]] <- sum(sapply(chapters, function(ch)
      stringr::str_count(read_backup(ch), stringr::fixed(n))))
  }
}
# 按命中数降序（等价 Python sorted(..., key=lambda x: -x[1])）
person_keyword_hits <- person_keyword_hits[order(-unlist(person_keyword_hits))]

e1 <- list(
  task_B_同名词歧义 = list(
    语义意图 = "找出人物『洛特卡』(person)",
    纯文本_检索词 = "洛特卡",
    纯文本_总命中 = lotka_total,
    纯文本_其中定律噪声 = lotka_law_hits,
    纯文本_人名真相关 = lotka_person_hits,
    纯文本_查准率 = if (lotka_total > 0) round(lotka_person_hits / lotka_total, 4) else 0,
    语义化_精确结果 = "lotka(person) 与 lotka-law(theory) 两个独立 @id，一次查询精确区分",
    语义化_查准率 = 1.0
  ),
  task_C_跨章聚合 = list(
    语义意图 = "找出 DIKW 模型在全书哪些章节出现",
    纯文本_检索词 = "DIKW",
    纯文本_命中章节数 = length(dikw_txt),
    纯文本_命中章节 = sort(names(dikw_txt)),
    纯文本_需人工定位章节 = TRUE,
    语义化_精确结果 = cross$cross_chapter[[1]]$actual_chapters,
    语义化_跨章度 = cross$cross_chapter[[1]]$degree
  ),
  task_A_类型查询 = list(
    语义意图 = "找出全书所有人物(学者)实体",
    纯文本_能力 = "无法用单一关键词表达『人物』类型，需预先人名词典逐个检索",
    纯文本_人名命中 = person_keyword_hits,
    语义化_role_person召回数 = length(person_sem),
    语义化_实际标注人物数 = length(person_sem_annotated)
  )
)

# ---------- E2 知识关联深度 ----------
cite_types <- table(sem_cites$type)
cited_entities <- sort(unique(sem_cites$name))
total_cites <- nrow(sem_cites)
distinct_cited <- length(cited_entities)

H_unweighted <- shannon(total_cites)                 # 单一类型 → 0
H_weighted   <- shannon(as.numeric(cite_types))

e2 <- list(
  传统引文计数_无向无权 = list(
    总引用次数 = total_cites,
    被引实体数_去重 = distinct_cited,
    边类型数 = 1,
    方向性 = "无(无法区分 citing 与 cited 的语义)",
    类型多样性_香农熵 = round(H_unweighted, 4),
    能回答的问题 = list("引用了多少篇"),
    不能回答的问题 = list("为何引用", "用了谁的方法", "用了谁的数据", "批评还是支持")
  ),
  语义化引文网络_有向有类型 = list(
    引用关系总数 = total_cites,
    被引实体数_去重 = distinct_cited,
    边类型数 = length(cite_types),
    类型分布 = as.list(cite_types),
    方向性 = "有向(作者→被引实体，动机显式)",
    类型多样性_香农熵 = round(H_weighted, 4),
    能回答的问题 = list("引用了哪些文献", "每种引用的动机类型(方法借用/数据来源/中性引用/扩展)", "哪些文献被多种动机引用")
  ),
  跨章知识关联 = list(
    跨章实体数 = cross$cross_chapter_count,
    最强枢纽 = cross$cross_chapter[[1]]$label,
    最强枢纽跨章度 = cross$cross_chapter[[1]]$degree,
    跨章实体清单 = lapply(cross$cross_chapter, function(c) list(c$label, c$degree))
  )
)

# ---------- E3 LLM 可信度 ----------
real_uri_entities <- list()
for (name in names(deep_entities)) {
  e <- deep_entities[[name]]
  uri <- e$uri %||% ""
  if (uri != "" && (grepl("openalex.org", uri, fixed = TRUE) || grepl("doi.org", uri, fixed = TRUE))) {
    real_uri_entities[[length(real_uri_entities) + 1]] <- list(name = name, role = e$role, uri = uri)
  }
}
local_uri_count <- length(entities)
real_uri_count  <- length(real_uri_entities)

e3 <- list(
  评估协议 = list(
    问题集示例 = list(
      "教材第 9 章提到的 6 篇焦点文献分别对应哪些真实文献？",
      "教材借用了哪些方法（usesMethodFrom）？",
      "教材的演化测度使用了哪个数据源（usesDataFrom）？",
      "教材对 CD 指数做了何种扩展（extends）？"
    ),
    评分维度 = list("事实正确性", "可验证性(能否回溯到 URI)", "可追溯性(锚点是否带 @id)"),
    对照逻辑 = "语义化前 LLM 基于纯文本自由生成，答案无锚点、无法区分原文与幻觉；语义化后 LLM 基于 JSON-LD 三元组，每个实体/关系带 URI，答案可机器验证、幻觉可被 URI 回溯暴露。"
  ),
  可验证性_纯文本基线 = list(
    带URI锚点实体数 = 0,
    URI覆盖率 = 0.0,
    说明 = "纯文本无任何 URI 级锚点，LLM 答案无法机械回溯验证"
  ),
  可验证性_语义化后 = list(
    全书索引实体数 = local_uri_count,
    带本地id实体数 = local_uri_count,
    本地id覆盖率 = 1.0,
    深描真实URI实体数 = real_uri_count,
    真实URI实体 = real_uri_entities,
    说明 = "article 实例锚定真实 OpenAlex/DOI URI，可反查验证；theory/person 等概念实体暂用本地 @id，正式版应接 VIAF/Wikidata/SKOS 权威 URI"
  ),
  可验证性指标_核心结论 = list(
    纯文本可验证锚点 = 0,
    语义化可验证锚点 = real_uri_count,
    提升幅度 = sprintf("0 → %d（真实 URI）", real_uri_count)
  )
)

# ---------- 汇总 ----------
result <- list(
  总览 = list(
    语义化前_语料 = "backup-textbook-20260916（未标注原文 12 章）",
    语义化后_语料 = "data-science-informetrics-html（已标注 12 章）+ deep 深描 2 章",
    全书索引实体数 = local_uri_count,
    全书标注实体数 = cross$annotated_entities,
    全书标注短码数 = cross$total_annotations,
    深描实体数 = length(deep_entities),
    深描CiTO关系数 = total_cites
  ),
  E1_检索效率 = e1,
  E2_知识关联深度 = e2,
  E3_LLM可信度 = e3
)

write_json(result, OUT)

cat("=== EVALUATION SUMMARY ===\n")
cat("E1 taskB lotka: total=", lotka_total, " law_noise=", lotka_law_hits,
    " person=", lotka_person_hits,
    " precision=", if (lotka_total > 0) round(lotka_person_hits / lotka_total, 3) else 0, "\n")
cat("E1 taskC DIKW: chapters=", length(dikw_txt), sort(names(dikw_txt)), "\n")
cat("E1 taskA person: sem=", length(person_sem), " annotated=", length(person_sem_annotated), "\n")
cat("E2 cites: total=", total_cites, " distinct=", distinct_cited,
    " types=", length(cite_types), " H_weighted=", round(H_weighted, 4), "\n")
cat("E2 cross-chapter: ", cross$cross_chapter_count, " entities, hub=",
    cross$cross_chapter[[1]]$label, " degree=", cross$cross_chapter[[1]]$degree, "\n")
cat("E3 real-uri entities:", real_uri_count, "\n")
cat("OUT=", OUT, "\n=== DONE ===\n")
