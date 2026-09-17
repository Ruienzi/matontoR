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
  cli::cli_abort("Not implemented yet (planned for the M2 milestone).")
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
  cli::cli_abort("Not implemented yet (planned for the M2 milestone).")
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
  cli::cli_abort("Not implemented yet (planned for the M2 milestone).")
}
