# 权威化：查 Wikidata / VIAF + 落盘 sameAs ---------------------------------
# 对应原型 prototype/05-authority-query.R + 06-authority-write.R
# （query_wikidata.py / query_viaf.py / write_sameas.py / write_14persons.py 等）
#
# 设计：查询与落盘分离（query_authority 只读 API，write_sameas 才写索引）；
#       write_sameas 默认 dry_run = TRUE（安全模式）。

# ---- 内部常量 ----------------------------------------------------------
.WIKIDATA_API  <- "https://www.wikidata.org/w/api.php"
.WIKIDATA_BASE <- "http://www.wikidata.org/entity/"
.VIAF_BASE     <- "http://viaf.org/viaf/"
.WIKIDATA_UA   <- "matontoR/0.1.0 (yrun@ujs.edu.cn)"

# ---- 内部：Wikidata API 封装（httr2） ------------------------------------

# 通用 GET → 解析 JSON（简化向量为 FALSE，等价 jsonlite::fromJSON(..., simplifyVector=FALSE)）
wd_get_json <- function(req) {
  httr2::resp_body_json(httr2::req_perform(req), simplifyVector = FALSE)
}

# wbsearchentities：按搜索词找候选实体（等价原型 wikidata_search）
wd_search <- function(query, limit = 1, lang = "en") {
  req <- httr2::request(.WIKIDATA_API) |>
    httr2::req_user_agent(.WIKIDATA_UA) |>
    httr2::req_url_query(
      action   = "wbsearchentities",
      search   = query,
      language = lang,
      format   = "json",
      limit    = limit,
      uselang  = lang
    )
  wd_get_json(req)
}

# wbgetentities：按 QID 反向取 label / claims（等价原型 wikidata_get_entities）
wd_get_entities <- function(qids, props = "labels|claims", lang = "en") {
  req <- httr2::request(.WIKIDATA_API) |>
    httr2::req_user_agent(.WIKIDATA_UA) |>
    httr2::req_url_query(
      action    = "wbgetentities",
      ids       = paste(qids, collapse = "|"),
      props     = props,
      languages = lang,
      format    = "json"
    )
  wd_get_json(req)
}

# 从 wbgetentities 结果取某 QID 的英文 label 与 VIAF ID（P214）
extract_label_viaf <- function(entities, qid) {
  ent <- entities$entities[[qid]]
  if (is.null(ent)) {
    return(list(qid = qid, label = NA_character_, viaf = NA_character_))
  }
  label <- ent$labels$en$value %||% NA_character_
  viaf  <- NA_character_
  claims <- ent$claims$P214
  if (!is.null(claims) && length(claims) > 0) {
    viaf <- claims[[1]]$mainsnak$datavalue$value %||% NA_character_
  }
  list(qid = qid, label = label, viaf = viaf)
}

#' 查询实体权威 URI（Wikidata QID / VIAF）
#'
#' 通过 Wikidata API 查询实体的权威标识：`wbsearchentities` 搜索候选 QID，
#' 可选 `wbgetentities` 反向核验并提取 P214（VIAF ID）。
#'
#' @param zh2en 命名字符向量，中文实体名 → 英文搜索词
#'   （如 `c("香农" = "Claude Shannon")`）。
#' @param limit 每个查询返回的候选数上限（用于消歧）。默认 `1`。
#' @param fetch_viaf 是否对 top1 候选反向取 VIAF（P214）。默认 `FALSE`。
#' @param sleep 两次请求之间的休眠秒数（rate-limit 礼仪）。默认 `0.25`。
#'
#' @return 一个命名列表，每个实体对应一个 `list(search, candidates, ...)`；
#'   候选为 `list(qid, label, description)`；网络失败时带 `error` 字段。
#'
#' @details
#' 原设计依赖 CRAN 包 `WikidataR`，但该包已于 2026-02-08 从 CRAN 移除
#' （其依赖 `WikidataQueryServiceR` 被归档）。故改用 `httr2` 直接封装
#' Wikidata API（协议与原型 05 已验证一致）。查询与落盘分离：本函数只读 API，
#' 结果需交给 [write_sameas()] 才写回索引。
#'
#' @export
query_authority <- function(zh2en, limit = 1, fetch_viaf = FALSE, sleep = 0.25) {
  stopifnot(is.character(zh2en), !is.null(names(zh2en)))

  cli::cli_h2("query_authority: {length(zh2en)} entities")
  cli::cli_alert_info("Wikidata API; limit={limit}; fetch_viaf={fetch_viaf}")

  # rate-limit 礼仪：逐项请求之间休眠（避免对 Wikidata 的密集请求）
  first <- TRUE
  results <- purrr::imap(zh2en, function(en, zh) {
    if (!first) Sys.sleep(sleep)   # 非首项才休眠，首项立即请求
    first <<- FALSE
    tryCatch({
      res <- wd_search(en, limit = limit)
      items <- res$search %||% list()
      cands <- purrr::map(items, function(it) {
        list(
          qid         = it$id,
          label       = it$label %||% NA_character_,
          description = it$description %||% NA_character_
        )
      })
      out <- list(search = en, candidates = cands)
      if (fetch_viaf && length(cands) > 0) {
        lv <- extract_label_viaf(wd_get_entities(cands[[1]]$qid), cands[[1]]$qid)
        out$top_label <- lv$label
        out$top_viaf  <- lv$viaf
      }
      cli::cli_alert_success("{zh} -> {length(cands)} candidate(s)")
      out
    }, error = function(e) {
      cli::cli_alert_danger("{zh}: {conditionMessage(e)}")
      list(search = en, candidates = list(), error = conditionMessage(e))
    })
  })

  results
}

#' 落盘 sameAs 权威 URI 到索引
#'
#' 把 `query_authority()` 查得的 QID / VIAF 写回 `ontology-index.json` 的
#' `sameAs` 字段（person 优先 VIAF，再拼 Wikidata；无 URI 的标
#' `_authority = "local-only"`）。
#'
#' @param index_path 目标索引 JSON 路径（字符）。
#' @param mapping 命名列表：实体名 → `list(qid = "Qxxx", viaf = "12345")`。
#'   `qid` / `viaf` 可为 `NULL` 或 `NA` 表示"无该 URI"。
#' @param dry_run 是否只打印、不写文件。默认 `TRUE`。
#'
#' @return 不可见返回 `list(added, skipped, missing)`：
#'   写入 sameAs 的实体数、标 local-only 的实体数、不在映射表中的实体数。
#'
#' @export
write_sameas <- function(index_path, mapping, dry_run = TRUE) {
  stopifnot(file.exists(index_path), is.list(mapping))

  data     <- read_json(index_path)
  entities <- data$entities
  added   <- 0L
  skipped <- 0L
  missing <- 0L

  cli::cli_h2("write_sameas: {basename(index_path)}")

  for (name in names(entities)) {
    if (!(name %in% names(mapping))) {
      cli::cli_alert_warning("index entity not in mapping: {name}")
      missing <- missing + 1L
      next
    }

    m     <- mapping[[name]]
    qid   <- m$qid  %||% NA_character_
    viaf  <- m$viaf %||% NA_character_

    sameas <- character(0)
    if (!is.na(viaf) && viaf != "") sameas <- c(sameas, paste0(.VIAF_BASE, viaf))     # person 优先 VIAF
    if (!is.na(qid)  && qid  != "") sameas <- c(sameas, paste0(.WIKIDATA_BASE, qid))  # 再拼 Wikidata

    if (length(sameas) > 0) {
      entities[[name]]$sameAs <- as.list(sameas)
      added <- added + 1L
    } else {
      entities[[name]]$`_authority` <- "local-only"
      skipped <- skipped + 1L
    }
  }

  data$entities <- entities
  if (!dry_run) {
    write_json(data, index_path)
  }

  cli::cli_alert_info(
    "{added} sameAs written / {skipped} local-only / {missing} not in mapping{ if (dry_run) ' (dry-run, not written)' else ' (written)' }"
  )

  invisible(list(added = added, skipped = skipped, missing = missing))
}
