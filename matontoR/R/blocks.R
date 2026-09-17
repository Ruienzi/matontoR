# 渲染环境：R 代码块开关 -------------------------------------------------
# 对应原型 prototype/08-r-blocks.R（disable-r.py + restore-chapters.py）

#' 禁用 R 代码块（供无 R 环境渲染）
#'
#' 把章节里的 R 代码块（```{r ...}）临时替换为纯代码块（```），
#' 使无 R 环境也能 `quarto render`；替换前先把原章备份到 `backup_dir`。
#'
#' @param path 待处理的 .qmd 文件路径（字符）。
#' @param backup_dir 备份目录（字符）。
#' @param dry_run 是否只打印、不写文件。默认 `TRUE`。
#'
#' @return 不可见返回处理计数。
#' @export
disable_r_blocks <- function(path, backup_dir, dry_run = TRUE) {
  stopifnot(file.exists(path))

  if (!dry_run) {
    dir.create(backup_dir, showWarnings = FALSE, recursive = TRUE)
    file.copy(path, file.path(backup_dir, basename(path)), overwrite = TRUE)
  }

  txt <- read_text(path)
  n_before <- stringr::str_count(txt, '(?m)^```\\{r')
  t2 <- stringr::str_replace_all(txt, '(?m)^```\\{r[^\\n]*', '```')
  if (!dry_run) {
    write_text(t2, path)
  }

  cli::cli_alert_info(
    "{basename(path)}: r-blocks {n_before} -> 0{ if (dry_run) ' (dry-run)' else ' (backup saved)' }"
  )
  invisible(list(r_blocks = n_before))
}

#' 从备份还原章节（撤销 disable_r_blocks）
#'
#' 把 `disable_r_blocks()` 备份的章节复制回原目录，撤销 R 代码块禁用。
#'
#' @param backup_dir 备份目录（字符）。
#' @param chapters_dir 章节目录（还原目标）。
#'
#' @return 不可见返回还原计数。
#' @export
restore_chapters <- function(backup_dir, chapters_dir) {
  stopifnot(dir.exists(backup_dir), dir.exists(chapters_dir))

  bkp_files <- sort(list.files(backup_dir, pattern = "\\.qmd$", full.names = TRUE))
  restored <- 0L
  for (b in bkp_files) {
    dest <- file.path(chapters_dir, basename(b))
    file.copy(b, dest, overwrite = TRUE)
    restored <- restored + 1L
  }

  cli::cli_alert_info("{restored} chapters restored from {backup_dir}")
  invisible(restored)
}
