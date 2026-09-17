# =====================================================================
# 03-extract-graph.R —— 从 12 章标注短码 + 索引生成跨章知识图谱
#
# 对应 Python：extract-graph.py
# 不依赖 Quarto 渲染，纯正则提取。
#
# 教学要点：
#   1. lapply / sapply 家族（等价 Python 的列表推导与 lambda）
#   2. order() 多键排序（等价 Python sort(key=lambda x: (-x.a, x.b))）
#   3. 用 list 构建"实体 → 出现章节"的邻接结构
#   4. table() 统计 role 分布
# =====================================================================
get_script_path <- function() {
  fa <- commandArgs(trailingOnly = FALSE)
  m <- grep("--file=", fa, value = TRUE)
  if (length(m)) sub("--file=", "", m[1]) else "."
}
source(file.path(dirname(get_script_path()), "00-setup.R"))

# ---------- 1. 读索引 ----------
idx <- read_json(IDX)
entities <- idx$entities

# ---------- 2. 提取各章标注短码 ----------
actual <- list()        # 实体名 -> 出现的章节（字符向量）
role_actual <- list()   # 实体名 -> 标注的 role
for (ch in chapters) {
  txt <- read_text(file.path(CH, paste0(ch, ".qmd")))
  df <- extract_mat(txt)
  if (nrow(df) > 0) {
    for (i in seq_len(nrow(df))) {
      name <- df$name[i]; role <- df$role[i]
      if (is.null(actual[[name]])) actual[[name]] <- character(0)
      if (!(ch %in% actual[[name]])) actual[[name]] <- c(actual[[name]], ch)
      if (!is.na(role) && role != "") role_actual[[name]] <- role
    }
  }
}

# ---------- 3. 聚合跨章图谱 ----------
build_node <- function(name, e) {
  chs <- actual[[name]] %||% character(0)
  list(
    name = name,
    id = e$id %||% name,
    label = e$label %||% name,
    role = e$role %||% "theory",
    category = e$category %||% "",
    design_chapters = e$chapters %||% list(),
    actual_chapters = as.list(chs),
    degree = length(chs)          # 跨章度 = 出现的章节数
  )
}
nodes <- Map(build_node, names(entities), entities)

# 排序：跨章度降序 → role → name（等价 Python 的三元组 key）
ord <- order(
  -sapply(nodes, function(n) n$degree),
  sapply(nodes, function(n) n$role),
  sapply(nodes, function(n) n$name))
nodes <- nodes[ord]

# ---------- 4. 统计 ----------
cross_chapter  <- Filter(function(n) n$degree >= 2, nodes)
single_chapter <- Filter(function(n) n$degree == 1, nodes)
unannotated    <- Filter(function(n) n$degree == 0, nodes)

chapter_entity_count <- sapply(chapters, function(ch) {
  sum(sapply(nodes, function(n) ch %in% unlist(n$actual_chapters)))
}, USE.NAMES = TRUE)

# role 分布
role_distribution <- as.list(table(sapply(nodes, function(n) n$role)))

result <- list(
  total_entities = length(nodes),
  annotated_entities = sum(sapply(nodes, function(n) n$degree > 0)),
  cross_chapter_count = length(cross_chapter),
  single_chapter_count = length(single_chapter),
  unannotated_count = length(unannotated),
  total_annotations = sum(sapply(nodes, function(n) n$degree)),
  cross_chapter = cross_chapter,
  chapter_entity_count = chapter_entity_count,
  role_distribution = role_distribution,
  nodes = nodes
)

# ---------- 5. 输出 + 打印摘要 ----------
out <- file.path(ROUT, "cross-chapter-graph.R.json")
write_json(result, out)

cat("=== 跨章知识图谱摘要 ===\n")
cat("总实体数:", result$total_entities, "（已标注",
    result$annotated_entities, "，未标注", result$unannotated_count, "）\n")
cat("跨章实体（≥2章）:", result$cross_chapter_count, "个\n")
cat("单章实体:", result$single_chapter_count, "个\n")
cat("总标注数:", result$total_annotations, "\n")
cat("角色分布:\n")
for (r in names(role_distribution)) cat("  ", r, ":", role_distribution[[r]], "\n")
cat("\n=== 跨章实体 TOP（按跨章度）===\n")
for (n in head(cross_chapter, 20)) {
  cat(sprintf("  %-14s [%s] 跨 %d 章: %s\n",
              n$name, n$role, n$degree, paste(unlist(n$actual_chapters), collapse = ", ")))
}
cat("\n=== 各章标注实体数 ===\n")
for (ch in chapters) cat("  ", ch, ":", chapter_entity_count[[ch]], "\n")
cat("\n=== 未标注实体（索引有但正文未标）===\n")
for (n in unannotated) cat("  -", n$name, "(", n$role, ")\n")
cat("\n输出:", out, "\n")
