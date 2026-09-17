# 跨章知识图谱 -----------------------------------------------------------
# 对应原型 prototype/03-extract-graph.R（extract-graph.py）

#' 构建跨章知识图谱
#'
#' 抽取各章 `{{< mat >}}` 短码，按实体聚合出「实体 → 出现章节」映射，计算
#' 跨章度（degree），产出跨章知识图谱，揭示哪些实体是全书知识网络的枢纽。
#'
#' @param chapters_dir 章节目录（含若干章 .qmd）。
#' @param index_path 全书骨架索引 JSON 路径（字符）。
#' @param out_path 输出 JSON 路径（字符）。默认 `NULL` 时不落盘、仅返回对象。
#'
#' @return 一个命名列表，含实体跨章映射、跨章度、role 分布与未标注清单。
#'
#' @details
#' 用 `purrr` + `dplyr` 实现聚合，`stringr::str_match_all()` 抽取短码；
#' 结构级读取（XPath）场景再引入 `tinkr`（见设计文档 M0 结论：整体抽取走正则）。
#'
#' @export
extract_graph <- function(chapters_dir, index_path, out_path = NULL) {
  # 1. 读索引
  idx <- read_json(index_path)
  entities <- idx$entities

  # 2. 扫描章节 qmd（按文件名排序，等价 chapter01..chapter12）
  files <- sort(list.files(chapters_dir, pattern = "\\.qmd$", full.names = TRUE))
  if (length(files) == 0) {
    cli::cli_abort("No .qmd files found under {chapters_dir}")
  }
  chapters <- sub("\\.qmd$", "", basename(files))

  # 3. 逐章提取标注，聚合为 tibble(name, role, chapter)
  ann <- purrr::map2_dfr(
    files, chapters,
    function(f, ch) dplyr::mutate(extract_mat(read_text(f)), chapter = ch)
  )

  # 4. 实体 -> 去重后的出现章节（保持章节扫描顺序）
  actual <- if (nrow(ann) == 0) list() else
    split(ann$chapter, ann$name) |> purrr::map(unique)

  # 5. 构建节点（entity -> node）
  build_node <- function(e, name) {
    chs <- actual[[name]] %||% character(0)
    list(
      name            = name,
      id              = e$id %||% name,
      label           = e$label %||% name,
      role            = e$role %||% "theory",
      category        = e$category %||% "",
      design_chapters = e$chapters %||% list(),
      actual_chapters = as.list(chs),
      degree          = length(chs)      # 跨章度 = 出现的章节数
    )
  }
  nodes <- purrr::imap(entities, build_node)

  # 6. 排序：跨章度降序 -> role -> name
  ord <- order(
    -purrr::map_int(nodes, "degree"),
    purrr::map_chr(nodes, "role"),
    purrr::map_chr(nodes, "name")
  )
  nodes <- nodes[ord]

  # 7. 统计
  cross_chapter  <- purrr::keep(nodes, ~ .x$degree >= 2)
  single_chapter <- purrr::keep(nodes, ~ .x$degree == 1)
  unannotated    <- purrr::keep(nodes, ~ .x$degree == 0)

  chapter_entity_count <- purrr::set_names(chapters) |>
    purrr::map(function(ch) {
      sum(purrr::map_lgl(nodes, ~ ch %in% unlist(.x$actual_chapters)))
    })

  role_distribution <- as.list(table(purrr::map_chr(nodes, "role")))

  result <- list(
    total_entities       = length(nodes),
    annotated_entities   = sum(purrr::map_int(nodes, "degree") > 0),
    cross_chapter_count  = length(cross_chapter),
    single_chapter_count = length(single_chapter),
    unannotated_count    = length(unannotated),
    total_annotations    = sum(purrr::map_int(nodes, "degree")),
    cross_chapter        = cross_chapter,
    chapter_entity_count = chapter_entity_count,
    role_distribution    = role_distribution,
    nodes                = nodes
  )

  # 8. 可选落盘
  if (!is.null(out_path)) {
    write_json(result, out_path)
  }

  result
}
