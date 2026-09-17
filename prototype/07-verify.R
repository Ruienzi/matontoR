# =====================================================================
# 07-verify.R —— 模拟 ontology.lua 输出逻辑，验证 @type 映射与 sameAs 覆盖
#
# 对应 Python：verify_sameas.py / verify_roles.py
# 无需 Quarto 渲染，直接读索引 + 扫章节验证。
#
# 教学要点：
#   1. 反引号 `` `@type` `` 表示含特殊字符的列表键（等价 Python 的 "@type"）
#   2. vapply / any / grepl 做断言统计
#   3. 用 list 构建 JSON-LD 图（等价 Python dict + list）
# =====================================================================
get_script_path <- function() {
  fa <- commandArgs(trailingOnly = FALSE)
  m <- grep("--file=", fa, value = TRUE)
  if (length(m)) sub("--file=", "", m[1]) else "."
}
source(file.path(dirname(get_script_path()), "00-setup.R"))

# 与 ontology.lua 一致的 role → @type 映射
ROLE_BASE_TYPE <- c(
  theory = "DefinedTerm", person = "Person", tool = "SoftwareApplication",
  metric = "QuantitativeValue", dataset = "Dataset", article = "ScholarlyArticle")

# =====================================================================
# 验证 1：sameAs 权威化覆盖率 + 模拟 JSON-LD（verify_sameas.py）
# =====================================================================
verify_sameas <- function() {
  data <- read_json(IDX)
  entities <- data$entities
  baseURI <- data$baseURI %||% ""

  total <- length(entities)
  with_sameas <- 0; local_only <- 0; with_viaf <- 0; with_skos <- 0
  role_stats <- list(); graph <- list()

  for (name in names(entities)) {
    e <- entities[[name]]
    role <- e$role %||% "theory"
    role_stats[[role]] <- (role_stats[[role]] %||% 0L) + 1L
    sa <- e$sameAs
    if (is.null(sa)) { local_only <- local_only + 1; next }
    if (is.character(sa)) sa <- as.list(sa)   # 容错：字符串 → 单元素列表

    with_sameas <- with_sameas + 1
    if (any(grepl("viaf.org", unlist(sa), fixed = TRUE))) with_viaf <- with_viaf + 1
    if (role == "theory") with_skos <- with_skos + 1

    # 模拟 lua 输出的 JSON-LD 节点
    node <- list(
      `@type` = list(ROLE_BASE_TYPE[[role]] %||% "Thing"),
      `@id` = e$uri %||% paste0(baseURI, e$id),
      name = e$label,
      description = e$formula,
      additionalType = e$category,
      `x-matonto-role` = role,
      sameAs = sa
    )
    if (role == "theory") node$`skos:exactMatch` <- sa
    graph[[length(graph) + 1]] <- node
  }

  # JSON-LD 可序列化验证
  jsonld <- list(
    `@context` = list(schema = "https://schema.org/",
                      cito = "http://purl.org/spar/cito/",
                      skos = "http://www.w3.org/2004/02/skos/core#"),
    `@graph` = graph
  )
  jsonlite::toJSON(jsonld, auto_unbox = TRUE)   # 能序列化即通过
  cat("JSON-LD 序列化验证: OK\n")

  cat("\n=== 权威化覆盖率统计 ===\n")
  cat("索引实体总数:", total, "\n")
  cat(sprintf("有 sameAs（权威锚定）: %d  (%.1f%%)\n", with_sameas, with_sameas / total * 100))
  cat("  其中 person 含 VIAF:", with_viaf, "\n")
  cat("  其中 theory 含 skos:exactMatch:", with_skos, "\n")
  cat(sprintf("独特概念（本地锚点 local-only）: %d  (%.1f%%)\n", local_only, local_only / total * 100))
  cat("\n=== 按 role 分布 ===\n")
  for (r in names(role_stats)[order(-unlist(role_stats))]) cat("  ", r, ":", role_stats[[r]], "\n")

  article_uri <- sum(vapply(entities, function(e) !is.null(e$uri) && (e$role %||% "") == "article", logical(1)))
  cat("\n=== E3 可验证性闭环 ===\n")
  cat("概念实体权威 URI（sameAs）:", with_sameas, "实体\n")
  cat("  person 双重锚点（VIAF+Wikidata）:", with_viaf, "\n")
  cat("  其余实体 Wikidata 单锚点:", with_sameas - with_viaf, "\n")
  cat("论文实例（article）真实 URI:", article_uri, "\n")
  cat("权威锚点总计:", with_sameas, "概念实体 +", article_uri, "论文实例 =", with_sameas + article_uri, "\n")

  write_json(jsonld, file.path(ROUT, "authority-verification.R.json"))
  cat("\n模拟 JSON-LD 已写入 authority-verification.R.json\n")
}

# =====================================================================
# 验证 2：role 修复后 @type 映射正确性（verify_roles.py）
# =====================================================================
verify_roles <- function() {
  data <- read_json(IDX)
  entities <- data$entities

  grand_type <- list(); grand_role <- list()
  grand_mismatch <- character(0); grand_unmatched <- character(0); grand_total <- 0

  for (ch in chapters) {
    txt <- read_text(file.path(CH, paste0(ch, ".qmd")))
    df <- extract_mat(txt)   # 已提取 (name, role)，role 缺省 theory
    chapter_types <- list(); mismatch <- character(0); unmatched <- character(0)

    for (i in seq_len(nrow(df))) {
      name <- df$name[i]; role <- df$role[i]
      grand_total <- grand_total + 1
      e <- entities[[name]]
      if (is.null(e)) { unmatched <- c(unmatched, name); next }
      if (!is.null(e$role) && e$role != role) mismatch <- c(mismatch, paste0(name, "(", role, "/", e$role, ")"))
      t <- ROLE_BASE_TYPE[[role]] %||% "Thing"
      chapter_types[[t]] <- (chapter_types[[t]] %||% 0L) + 1L
      grand_role[[role]] <- (grand_role[[role]] %||% 0L) + 1L
    }
    if (length(chapter_types) > 0) {
      cat(sprintf("%s: @type 分布 = %s\n", ch,
                  paste(sprintf("%s:%d", names(chapter_types), unlist(chapter_types)), collapse = ", ")))
    }
    for (t in names(chapter_types)) grand_type[[t]] <- (grand_type[[t]] %||% 0L) + chapter_types[[t]]
    grand_mismatch <- c(grand_mismatch, mismatch)
    grand_unmatched <- c(grand_unmatched, unmatched)
  }

  cat("\n=== 全书汇总 ===\n")
  cat("实体标注总数:", grand_total, "\n")
  cat("@type 分布:", paste(sprintf("%s:%d", names(grand_type), unlist(grand_type)), collapse = ", "), "\n")
  cat("role 分布:", paste(sprintf("%s:%d", names(grand_role), unlist(grand_role)), collapse = ", "), "\n")
  cat("role_mismatch 数量:", length(grand_mismatch), "\n")
  if (length(grand_mismatch)) cat("  不一致项:", paste(grand_mismatch, collapse = ", "), "\n")
  cat("unmatched 数量:", length(grand_unmatched), "\n")
  if (length(grand_unmatched)) cat("  未匹配项:", paste(grand_unmatched, collapse = ", "), "\n")
  cat("\n结论:", if (length(grand_mismatch) == 0 && length(grand_unmatched) == 0)
    "✅ role 修复成功，@type 映射全部正确" else "⚠️ 仍有问题需处理", "\n")
}

# =====================================================================
# 执行区
# =====================================================================
if (sys.nframe() == 0) {
  cat("========== 验证 1：sameAs 权威化 ==========\n"); verify_sameas()
  cat("\n========== 验证 2：@type 映射 ==========\n"); verify_roles()
}
