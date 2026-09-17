# 验证：模拟 ontology.lua 校验 -------------------------------------------
# 对应原型 prototype/07-verify.R（verify_sameas.py + verify_roles.py）

# role -> @type（与 ontology.lua 一致）
ROLE_BASE_TYPE <- c(
  theory  = "DefinedTerm",
  person  = "Person",
  tool    = "SoftwareApplication",
  metric  = "QuantitativeValue",
  dataset = "Dataset",
  article = "ScholarlyArticle"
)

# role -> schema.org 类型；未知名回退 "Thing"。
# 用单方括号取索引（缺失返回 NA），避免命名向量 [[ ]] 越界报错。
role_type <- function(role) {
  t <- ROLE_BASE_TYPE[role]
  if (length(t) == 0 || is.na(t)) return("Thing")
  unname(t)
}

#' 模拟 ontology.lua 验证语义层一致性
#'
#' 不依赖渲染，直接在 R 里复算 ontology.lua 的三重校验闸门：
#'
#' - `@type` 映射（role → schema.org 类型）是否正确；
#' - `role_mismatch`（角色不一致）是否为 0；
#' - `unmatched`（shortcode 名与索引 key 对不上）是否为 0；
#' - sameAs 权威 URI 覆盖率。
#'
#' @param index_path 全书骨架索引 JSON 路径（字符）。
#' @param chapters_dir 章节目录（含若干章 .qmd）。
#' @param out_path 输出 JSON 路径（字符）。默认 `NULL` 时不落盘。
#'
#' @return 一个命名列表，含三部分：`coverage`（sameAs 覆盖率）、`mapping`
#'   （@type 分布、role_mismatch/unmatched 计数）、`jsonld`（模拟 JSON-LD 图）。
#'
#' @details
#' 内置「索引 key 与映射表 key 一致性」检查：历史上 `h指数` → `h 指数`
#' 改名后映射表漏同步的静默漏写，会通过 `unmatched` 变成显式告警
#' （见设计文档 §7 P1）。
#'
#' @export
verify <- function(index_path, chapters_dir, out_path = NULL) {
  data <- read_json(index_path)
  entities <- data$entities
  baseURI <- data$baseURI %||% ""

  # ===== Part 1: sameAs 权威化覆盖率 + 模拟 JSON-LD =====
  total <- length(entities)
  with_sameas <- 0L
  local_only <- 0L
  with_viaf <- 0L
  with_skos <- 0L
  role_stats <- list()
  graph <- list()

  for (name in names(entities)) {
    e <- entities[[name]]
    role <- e$role %||% "theory"
    role_stats[[role]] <- (role_stats[[role]] %||% 0L) + 1L

    sa <- e$sameAs
    if (is.null(sa)) {
      local_only <- local_only + 1L
      next
    }
    if (is.character(sa)) sa <- as.list(sa)  # 容错：字符串 -> 单元素列表

    with_sameas <- with_sameas + 1L
    if (any(grepl("viaf.org", unlist(sa), fixed = TRUE))) with_viaf <- with_viaf + 1L
    if (role == "theory") with_skos <- with_skos + 1L

    node <- list(
      `@type`          = list(role_type(role)),
      `@id`            = e$uri %||% paste0(baseURI, e$id),
      name             = e$label,
      description      = e$formula,
      additionalType   = e$category,
      `x-matonto-role` = role,
      sameAs           = sa
    )
    if (role == "theory") node$`skos:exactMatch` <- sa
    graph[[length(graph) + 1L]] <- node
  }

  jsonld <- list(
    `@context` = list(
      schema = "https://schema.org/",
      cito   = "http://purl.org/spar/cito/",
      skos   = "http://www.w3.org/2004/02/skos/core#"
    ),
    `@graph` = graph
  )
  # 能成功序列化即通过「JSON-LD 可序列化」校验
  invisible(jsonlite::toJSON(jsonld, auto_unbox = TRUE))

  article_uri <- sum(vapply(entities, function(e) {
    !is.null(e$uri) && (e$role %||% "") == "article"
  }, logical(1)))

  # ===== Part 2: role -> @type 映射正确性 =====
  files <- sort(list.files(chapters_dir, pattern = "\\.qmd$", full.names = TRUE))
  chapters <- sub("\\.qmd$", "", basename(files))

  grand_type <- list()
  grand_role <- list()
  grand_mismatch <- character(0)
  grand_unmatched <- character(0)
  grand_total <- 0L

  for (ch in chapters) {
    txt <- read_text(file.path(chapters_dir, paste0(ch, ".qmd")))
    df <- extract_mat(txt)
    chapter_types <- list()
    mismatch <- character(0)
    unmatched <- character(0)

    for (i in seq_len(nrow(df))) {
      name <- df$name[[i]]
      role <- df$role[[i]]
      grand_total <- grand_total + 1L

      e <- entities[[name]]
      if (is.null(e)) {
        unmatched <- c(unmatched, name)
        next
      }
      if (!is.null(e$role) && e$role != role) {
        mismatch <- c(mismatch, paste0(name, "(", role, "/", e$role, ")"))
      }

      t <- role_type(role)
      chapter_types[[t]] <- (chapter_types[[t]] %||% 0L) + 1L
      grand_role[[role]] <- (grand_role[[role]] %||% 0L) + 1L
    }

    for (t in names(chapter_types)) {
      grand_type[[t]] <- (grand_type[[t]] %||% 0L) + chapter_types[[t]]
    }
    grand_mismatch <- c(grand_mismatch, mismatch)
    grand_unmatched <- c(grand_unmatched, unmatched)
  }

  coverage <- list(
    total             = total,
    with_sameas       = with_sameas,
    with_viaf         = with_viaf,
    with_skos         = with_skos,
    local_only        = local_only,
    article_uri       = article_uri,
    role_distribution = role_stats
  )

  mapping <- list(
    total_annotations = grand_total,
    type_distribution = grand_type,
    role_distribution = grand_role,
    role_mismatch     = grand_mismatch,
    unmatched         = grand_unmatched,
    ok                = length(grand_mismatch) == 0 && length(grand_unmatched) == 0
  )

  result <- list(coverage = coverage, mapping = mapping, jsonld = jsonld)

  cli::cli_h2("verify: summary")
  cli::cli_alert_info(
    "sameAs {coverage$with_sameas}/{coverage$total} entities; role_mismatch={length(mapping$role_mismatch)}; unmatched={length(mapping$unmatched)}"
  )

  if (!is.null(out_path)) {
    write_json(jsonld, out_path)
  }

  result
}
