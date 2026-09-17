# 找未标 / 补标 / 补 role -------------------------------------------------
# 对应原型 prototype/02-find-fix.R
# （find_unannotated.py + annotate19.py + fix_roles.py）

#' 找出「索引有、正文无」的未标注实体
#'
#' 对比全书骨架索引（`ontology-index.json`）的实体 key 与各章 shortcode 已标注
#' 的实体名，求差集，输出尚未在正文标注的实体名单。
#'
#' @param index_path 全书骨架索引 JSON 路径（字符）。
#' @param chapters_dir 章节目录（含 12 章 .qmd）。
#'
#' @return 一个 [tibble::tibble()]，列出未标注实体的名字与所在索引信息。
#' @export
find_unannotated <- function(index_path, chapters_dir) {
  stopifnot(file.exists(index_path), dir.exists(chapters_dir))

  idx <- read_json(index_path)
  idx_keys <- names(idx$entities)

  files <- sort(list.files(chapters_dir, pattern = "\\.qmd$", full.names = TRUE))
  annotated <- unique(unlist(lapply(files, function(f) extract_mat(read_text(f))$name)))

  not_annotated <- sort(setdiff(idx_keys, annotated))
  alias <- sort(setdiff(annotated, idx_keys))

  cli::cli_h2("find_unannotated")
  cli::cli_alert_info(
    "index={length(idx_keys)}; annotated={length(annotated)}; unannotated={length(not_annotated)}"
  )
  if (length(alias) > 0) {
    cli::cli_alert_warning("annotated but not in index (alias?): {paste(alias, collapse = ', ')}")
  }

  out <- tibble::tibble(
    name  = not_annotated,
    role  = vapply(not_annotated, function(k) idx$entities[[k]]$role %||% "", character(1)),
    label = vapply(not_annotated, function(k) idx$entities[[k]]$label %||% "", character(1))
  )
  attr(out, "alias") <- alias
  out
}

#' 补标缺失实体
#'
#' 对 `find_unannotated()` 查出的缺失实体，用一组补充规则补插 shortcode。
#' 与 [annotate()] 机制相同，但语义上针对「漏标」场景。
#'
#' @param rules 补标替换规则 [tibble::tibble()]（列 `old` / `new`）。
#' @param path 待补标的 .qmd 文件路径（字符）。
#' @param dry_run 是否只打印、不写文件。默认 `TRUE`。
#'
#' @return 不可见返回命中统计。
#' @export
annotate_missing <- function(rules, path, dry_run = TRUE) {
  annotate(rules, path, dry_run = dry_run)
}

#' 为缺 role 的 shortcode 补上 role 参数
#'
#' 早期骨架标注插入的 shortcode 可能缺 `role` 参数（默认落入 theory），
#' 导致 `@type` 映射错误。本函数按 `name2role` 映射为缺 role 的 shortcode 补全。
#'
#' @param path 待修复的 .qmd 文件路径（字符）。
#' @param name2role 命名字符向量，名字 → role（如 `c("香农" = "person")`）。
#' @param dry_run 是否只打印、不写文件。默认 `TRUE`。
#'
#' @return 不可见返回修复计数；未匹配的 shortcode 名单打印到控制台。
#' @export
fix_roles <- function(path, name2role, dry_run = TRUE) {
  stopifnot(file.exists(path), is.character(name2role), !is.null(names(name2role)))

  txt <- read_text(path)

  fixed <- 0L
  skip <- 0L
  notfound <- character(0)

  new_txt <- stringr::str_replace_all(txt, mat_re(), function(matches) {
    vapply(matches, function(x) {
      info <- stringr::str_match(x, mat_re())
      name <- info[1, 2]
      role_attr <- info[1, 3]
      correct <- unname(name2role[name])
      if (length(correct) == 0 || is.na(correct) || correct == "") {
        notfound <<- c(notfound, name)
        return(x)
      }
      if (!is.na(role_attr) && role_attr != "") {
        skip <<- skip + 1L
        return(x)
      }
      fixed <<- fixed + 1L
      sprintf('{{< mat "%s" role="%s" >}}', name, correct)
    }, character(1))
  })

  if (!dry_run) {
    write_text(new_txt, path)
  }

  cli::cli_alert_info(
    "fix_roles: {fixed} fixed / {skip} skipped / {length(unique(notfound))} not-in-index{ if (dry_run) ' (dry-run)' else '' }"
  )
  if (length(notfound) > 0) {
    cli::cli_alert_warning("not in index: {paste(unique(notfound), collapse = ', ')}")
  }

  invisible(list(fixed = fixed, skip = skip, notfound = unique(notfound)))
}
