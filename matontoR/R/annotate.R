# 标注：插 shortcode ------------------------------------------------------
# 对应原型 prototype/01-annotate.R（annotate.py ~ annotate5.py）

#' 稀疏标注正文实体（插 mat shortcode）
#'
#' 对单个 Quarto 文档（.qmd）应用一组替换规则，把正文中首次出现的实体词
#' 包裹为 `{{< mat "名字" role="角色" >}}` 短码，实现「源头语义化」的稀疏标注。
#'
#' @param rules 一个 [tibble::tibble()]，至少含两列：`old`（待替换原文）与
#'   `new`（替换后的 shortcode 文本）。
#' @param path 待标注的 .qmd 文件路径（字符）。
#' @param dry_run 是否只打印命中、不写文件。默认 `TRUE`（安全模式）。
#'
#' @return 不可见返回 `list(text, hit, miss)`：替换后的全文、命中数、未命中数；
#'   命中情况打印到控制台。
#'
#' @details
#' 沿用原型已验证的「只替换首次出现」机制：同一实体在一章里可能多次出现，
#' 但只标注第一次，避免标注密度过高。用 [stringr::str_locate()] 定位首次出现、
#' [stringr::str_count()] 统计出现次数、`substr()` 三段拼接实现。
#'
#' @export
annotate <- function(rules, path, dry_run = TRUE) {
  stopifnot(
    is.data.frame(rules),
    all(c("old", "new") %in% names(rules)),
    file.exists(path)
  )

  text <- read_text(path)
  n_hit <- 0L
  n_miss <- 0L

  cli::cli_h2("annotate: {basename(path)}")

  for (i in seq_len(nrow(rules))) {
    old <- rules$old[[i]]
    new <- rules$new[[i]]
    cnt <- stringr::str_count(text, stringr::fixed(old))
    r <- replace_first(text, old, new)
    if (r$hit) {
      text <- r$text
      n_hit <- n_hit + 1L
      cli::cli_alert_success("#{i} [OK]   occurrences={cnt}")
    } else {
      n_miss <- n_miss + 1L
      cli::cli_alert_warning("#{i} [MISS] {substr(old, 1, 40)}")
    }
  }

  if (!dry_run) {
    write_text(text, path)
  }

  cli::cli_alert_info(
    "{n_hit} hit / {n_miss} miss{ if (dry_run) ' (dry-run, not written)' else ' (written)' }"
  )

  invisible(list(text = text, hit = n_hit, miss = n_miss))
}
