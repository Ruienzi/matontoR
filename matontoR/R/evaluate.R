# 量化评估 E1 / E2 / E3 ---------------------------------------------------
# 对应原型 prototype/04-evaluate.R（evaluate.py）
#
# 设计要点：
# 1. 复用 extract_graph() 现算跨章图（替代原型读外部 CROSS json）；
# 2. E1 的检索词（如"洛特卡"/"洛特卡定律"）从索引自动定位——person 名是某
#    theory 名子串的实体即为"同名词歧义"案例，中文名作为运行期数据流转，
#    源码保持纯 ASCII（规避 R CMD INSTALL byte-compile 的中文 literal 坑）；
# 3. 权威对照基线 bibliometrix 为 Suggests，做成条件钩子：未装则优雅跳过；
# 4. 可选项（backup_dir / deep_index_path / deep_chapters）缺省时降级跳过
#    对应的"纯文本基线 / 真实 URI / CiTO"对照，主体评估仍可运行。

# 香农熵（自然对数，单位 nat；等价原型 shannon）
shannon_entropy <- function(counts) {
  n <- sum(counts)
  if (n == 0) return(0)
  -sum((counts / n) * log(counts / n))
}

# 关键词命中：返回 list(章节名 = 命中次数)，仅保留命中 > 0 的章节
keyword_hits <- function(chapters_text, keyword) {
  if (is.null(chapters_text) || length(chapters_text) == 0) return(list())
  hits <- list()
  for (ch in names(chapters_text)) {
    txt <- chapters_text[[ch]]
    if (is.null(txt) || !nzchar(txt)) next
    c <- stringr::str_count(txt, stringr::fixed(keyword))
    if (c > 0) hits[[ch]] <- c
  }
  hits
}

# 读取目录下的章节 .qmd（默认只读 chapterNN.qmd，排除 abstract/preface/part 等
# 非章节文件），返回命名 list(章节名 = 全文)
read_chapters <- function(dir, pattern = "^chapter[0-9]+\\.qmd$") {
  if (is.null(dir) || !dir.exists(dir)) return(list())
  files <- sort(list.files(dir, pattern = pattern, full.names = TRUE))
  if (length(files) == 0) return(list())
  stats::setNames(lapply(files, read_text), sub("\\.qmd$", "", basename(files)))
}

#' 量化语义化增益（E1 检索 / E2 关联 / E3 可信度）
#'
#' 计算三组评估指标，作为「语义化前后对照」的可复现评估仪器：
#'
#' - **E1 检索**：洛特卡定律查准率（同名词歧义）、DIKW 跨章命中、person 类型召回；
#' - **E2 关联**：CiTO 引文关系的香农熵（知识关联深度）+ 跨章枢纽；
#' - **E3 可信度**：实体接权威 URI 的锚点覆盖（可验证性 / 可追溯性）。
#'
#' @param chapters_dir 已标注章节目录（含若干章 .qmd）。
#' @param index_path 全书骨架索引 JSON 路径（字符）。
#' @param backup_dir 未标注原文目录（可选）。提供时计算 E1/E3 的"纯文本基线"对照。
#' @param deep_index_path 深描索引 JSON 路径（可选）。提供时计算 E3 真实 URI 锚点。
#' @param deep_chapters 深描章节 .qmd 路径向量（可选）。提供时计算 E2 CiTO 关系。
#' @param out_path 输出 JSON 路径（字符）。默认 `NULL` 时不落盘。
#'
#' @return 一个命名列表，含 `overview`、`E1_retrieval`、`E2_association`、
#'   `E3_trustworthiness` 四部分（英文 key，中文实体名作为值从索引读出）。
#'
#' @details
#' 权威对照基线（洛特卡 / 布拉德福 / H 指数）依赖 `bibliometrix`（Suggests），
#' 本函数做成条件钩子：装了才可用，未装则跳过并在结果中标注。主体评估
#' （E1/E2/E3）不依赖它，与原型 evaluate.py 逐字对齐。
#'
#' @export
evaluate <- function(chapters_dir, index_path,
                     backup_dir = NULL,
                     deep_index_path = NULL,
                     deep_chapters = NULL,
                     out_path = NULL) {
  stopifnot(file.exists(index_path))

  cli::cli_h2("evaluate: E1 / E2 / E3")

  # ---- 0. 加载索引与跨章图 ----
  idx      <- read_json(index_path)
  entities <- idx$entities

  cross <- extract_graph(chapters_dir, index_path)

  roles  <- vapply(entities, function(e) e$role %||% "theory", character(1))
  by_role <- if (length(roles) > 0) split(names(entities), roles) else list()

  # ---- 1. 语料（已标注 + 可选 backup / deep） ----
  annotated_txt <- read_chapters(chapters_dir)
  backup_txt    <- read_chapters(backup_dir)
  has_backup    <- length(backup_txt) > 0

  has_deep_index <- !is.null(deep_index_path) && file.exists(deep_index_path)
  deep_entities  <- if (has_deep_index) read_json(deep_index_path)$entities else list()
  has_deep       <- length(deep_entities) > 0

  deep_chs <- if (is.null(deep_chapters)) character(0) else deep_chapters
  has_deep_chapters <- length(deep_chs) > 0 && any(file.exists(deep_chs))

  # ---- 2. 语义化标注清单（12 章 + 深描章节） ----
  sem_annotations <- purrr::map2_dfr(
    names(annotated_txt), annotated_txt,
    function(ch, txt) dplyr::mutate(extract_mat(txt), chapter = ch)
  )
  if (has_deep_chapters) {
    for (dp in deep_chs) {
      if (file.exists(dp)) {
        sem_annotations <- dplyr::bind_rows(sem_annotations, extract_mat(read_text(dp)))
      }
    }
  }

  # CiTO 关系（仅深描章节）
  sem_cites <- tibble::tibble(name = character(0), type = character(0))
  if (has_deep_chapters) {
    for (dp in deep_chs) {
      if (file.exists(dp)) {
        sem_cites <- dplyr::bind_rows(sem_cites, extract_cite(read_text(dp)))
      }
    }
  }

  # ---- E1 检索效率 ----
  # taskB 同名词歧义：自动定位 person 名是 theory 名子串的案例
  person_names <- by_role[["person"]] %||% character(0)
  theory_names <- by_role[["theory"]] %||% character(0)
  ambig <- list()
  for (pn in person_names) {
    for (tn in theory_names) {
      if (nzchar(pn) && grepl(pn, tn, fixed = TRUE)) ambig[[pn]] <- tn
    }
  }
  has_ambig_case <- length(ambig) > 0

  taskB <- list(intent = "Find a person whose name is a substring of a theory name (homonym disambiguation)")
  if (has_ambig_case) {
    person_name <- names(ambig)[[1]]
    law_name    <- ambig[[1]]
    taskB$person_name <- person_name
    taskB$law_name    <- law_name
    taskB$semantic_precise_result <- paste0(
      person_name, "(person) and ", law_name,
      "(theory) are two independent @id, disambiguated by a single query"
    )
    taskB$semantic_precision <- 1.0

    if (has_backup) {
      lotka_total      <- sum(unlist(keyword_hits(backup_txt, person_name)))
      lotka_law_hits   <- sum(unlist(keyword_hits(backup_txt, law_name)))
      lotka_person_hits <- lotka_total - lotka_law_hits
      taskB$plain_query        <- person_name
      taskB$plain_total_hits   <- lotka_total
      taskB$plain_law_noise    <- lotka_law_hits
      taskB$plain_person_hits  <- lotka_person_hits
      taskB$plain_precision    <- if (lotka_total > 0) round(lotka_person_hits / lotka_total, 4) else 0
    }
  }

  # taskC 跨章聚合：DIKW
  taskC <- list(intent = "Locate which chapters mention a cross-cutting concept (DIKW)")
  dikw_name <- if ("DIKW" %in% names(entities)) "DIKW" else NULL
  if (!is.null(dikw_name)) {
    if (has_backup) {
      dikw_hits <- keyword_hits(backup_txt, dikw_name)
      taskC$plain_query               <- dikw_name
      taskC$plain_hit_chapters_n      <- length(dikw_hits)
      taskC$plain_hit_chapters        <- sort(names(dikw_hits))
      taskC$plain_needs_manual_location <- TRUE
    }
    # 语义化侧：从跨章图取 DIKW 节点的实际章节与跨章度
    dikw_node <- cross$nodes[[dikw_name]]
    if (!is.null(dikw_node)) {
      taskC$semantic_precise_result <- as.list(dikw_node$actual_chapters)
      taskC$semantic_degree         <- dikw_node$degree
    }
  }

  # taskA 类型查询：person 召回
  person_sem            <- person_names
  person_sem_annotated  <- sem_annotations$name[sem_annotations$role == "person"]  # 不去重，与 Python 一致
  taskA <- list(intent = "Recall all person (scholar) entities in the book")
  if (has_backup) {
    person_hits <- list()
    for (name in person_sem) {
      n <- trimws(name)
      if (nzchar(n)) {
        person_hits[[name]] <- sum(unlist(keyword_hits(backup_txt, n)))
      }
    }
    person_hits <- person_hits[order(-unlist(person_hits))]
    taskA$plain_capability        <- "cannot express 'person type' with a single keyword; needs a prebuilt name list"
    taskA$plain_person_hits       <- person_hits
  }
  taskA$semantic_role_person_recall    <- length(person_sem)
  taskA$semantic_annotated_person_count <- length(person_sem_annotated)

  E1 <- list(taskB_name_ambiguation = taskB, taskC_cross_chapter = taskC, taskA_type_query = taskA)

  # ---- E2 知识关联深度 ----
  cite_types      <- table(sem_cites$type)
  cited_entities  <- sort(unique(sem_cites$name))
  total_cites     <- nrow(sem_cites)
  distinct_cited  <- length(cited_entities)

  E2 <- list(
    traditional_citation_counting = list(
      total_citations   = total_cites,
      distinct_cited    = distinct_cited,
      edge_types        = 1,
      directionality    = "none (cannot distinguish citing vs cited semantics)",
      shannon_entropy   = round(shannon_entropy(total_cites), 4),
      answerable        = list("how many references are cited"),
      unanswerable      = list("why cited", "whose method used", "whose data used", "support or refute")
    ),
    semantic_citation_network = list(
      total_citations  = total_cites,
      distinct_cited   = distinct_cited,
      edge_types       = length(cite_types),
      type_distribution = as.list(cite_types),
      directionality   = "directed (author -> cited entity, motivation explicit)",
      shannon_entropy  = round(shannon_entropy(as.numeric(cite_types)), 4),
      answerable       = list("which references cited", "motivation type per citation (usesMethodFrom/usesDataFrom/cites/extends)", "which refs cited under multiple motivations")
    )
  )

  # 跨章知识关联（用 cross）
  cross_nodes <- cross$cross_chapter
  if (length(cross_nodes) > 0) {
    E2$cross_chapter_association <- list(
      cross_chapter_entities = cross$cross_chapter_count,
      strongest_hub          = cross_nodes[[1]]$label,
      strongest_hub_degree   = cross_nodes[[1]]$degree,
      cross_chapter_list     = purrr::map(cross_nodes, ~ list(.x$label, .x$degree))
    )
  } else {
    E2$cross_chapter_association <- list(
      cross_chapter_entities = 0,
      strongest_hub          = NA_character_,
      strongest_hub_degree   = 0,
      cross_chapter_list     = list()
    )
  }

  # ---- E3 LLM 可信度 ----
  real_uri_entities <- list()
  if (has_deep) {
    for (name in names(deep_entities)) {
      e   <- deep_entities[[name]]
      uri <- e$uri %||% ""
      if (nzchar(uri) && (grepl("openalex.org", uri, fixed = TRUE) || grepl("doi.org", uri, fixed = TRUE))) {
        real_uri_entities[[length(real_uri_entities) + 1L]] <-
          list(name = name, role = e$role, uri = uri)
      }
    }
  }

  E3 <- list(
    protocol = list(
      question_examples = list(
        "Which 6 focus papers in chapter 9 correspond to which real publications?",
        "Which methods are borrowed (usesMethodFrom)?",
        "Which data source does the evolution measure use (usesDataFrom)?",
        "How does the book extend the CD index (extends)?"
      ),
      scoring_dimensions = list("factual correctness", "verifiability (traceable to URI)", "traceability (anchor carries @id)"),
      comparison_logic   = "pre-semanticization LLM generates free text with no anchors and cannot separate source text from hallucination; post-semanticization LLM answers from JSON-LD triples where every entity/relation carries a URI, so answers are machine-verifiable and hallucination is exposed by URI traceback."
    ),
    baseline_plain_text = list(
      uri_anchored_entities = 0,
      uri_coverage          = 0.0,
      note                  = "plain text has no URI-level anchors; LLM answers cannot be mechanically traced back"
    ),
    after_semanticization = list(
      index_entities        = length(entities),
      local_id_entities     = length(entities),
      local_id_coverage     = 1.0,
      deep_real_uri_entities = length(real_uri_entities),
      real_uri_entities     = real_uri_entities,
      note                  = "article instances anchored to real OpenAlex/DOI URIs; theory/person concepts use local @id, formal version should link VIAF/Wikidata/SKOS authoritative URIs"
    )
  )

  # ---- 权威对照基线（bibliometrix，Suggests，条件钩子） ----
  bibliometrix_available <- rlang::is_installed("bibliometrix")
  E3$authority_baseline <- list(
    available = bibliometrix_available,
    note       = if (bibliometrix_available)
      "bibliometrix installed: lotka()/bradford()/Hindex() could serve as the authoritative E1/E2 baseline (to be wired in a follow-up milestone)"
      else
      "bibliometrix not installed (Suggests): authority baseline skipped; E1/E2 computed by matontoR's own algorithms"
  )

  # ---- 汇总 ----
  overview <- list(
    pre_corpus             = if (has_backup) backup_dir else NULL,
    post_corpus            = chapters_dir,
    index_entities         = length(entities),
    annotated_entities     = cross$annotated_entities,
    total_annotations      = cross$total_annotations,
    deep_entities          = length(deep_entities),
    deep_cito_relations    = total_cites
  )

  result <- list(
    overview           = overview,
    E1_retrieval       = E1,
    E2_association     = E2,
    E3_trustworthiness = E3
  )

  lotka_prec    <- if (has_ambig_case && has_backup) taskB$plain_precision else NA_real_
  dikw_chapters <- if (!is.null(dikw_name) && has_backup) length(keyword_hits(backup_txt, dikw_name)) else NA_integer_
  H_weighted    <- round(shannon_entropy(as.numeric(cite_types)), 4)

  cli::cli_alert_info(
    "E1 lotka precision={lotka_prec}; E1 DIKW chapters={dikw_chapters}; E2 cites={total_cites} types={length(cite_types)} H={H_weighted}; E3 real-uri={length(real_uri_entities)}"
  )

  if (!is.null(out_path)) {
    write_json(result, out_path)
  }

  result
}
