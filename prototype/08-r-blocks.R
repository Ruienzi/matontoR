# =====================================================================
# 08-r-blocks.R —— 临时禁用/恢复 R 代码块（供无 R 环境渲染）
#
# 对应 Python：disable-r.py / restore-chapters.py
# 备份已标注章节 + 将 ```{r...} 替换为纯代码块，或反向恢复。
#
# 教学要点：
#   1. stringr::str_count / str_replace_all 配合 (?m) 多行模式
#   2. file.copy 做备份（等价 Python shutil.copy）
# =====================================================================
get_script_path <- function() {
  fa <- commandArgs(trailingOnly = FALSE)
  m <- grep("--file=", fa, value = TRUE)
  if (length(m)) sub("--file=", "", m[1]) else "."
}
source(file.path(dirname(get_script_path()), "00-setup.R"))

# ---------- 禁用 R 块（disable-r.py） ----------
disable_r_blocks <- function(dry_run = TRUE) {
  dir.create(BK_ANNO, showWarnings = FALSE, recursive = TRUE)
  for (ch in chapters) {
    src <- file.path(CH, paste0(ch, ".qmd"))
    bkp <- file.path(BK_ANNO, paste0(ch, ".qmd"))
    if (!dry_run) file.copy(src, bkp, overwrite = TRUE)   # 备份已标注章节
    txt <- read_text(src)
    n_before <- stringr::str_count(txt, '(?m)^```\\{r')   # 统计 r 块数
    t2 <- stringr::str_replace_all(txt, '(?m)^```\\{r[^\\n]*', '```')  # 去 r 标记
    if (!dry_run) write_text(t2, src)
    cat(ch, ": r-blocks", n_before, "-> 0",
        if (dry_run) "(DRY-RUN)" else "(backup saved)", "\n")
  }
  cat("DONE\n")
}

# ---------- 恢复章节（restore-chapters.py） ----------
restore_chapters <- function(dry_run = TRUE) {
  for (ch in chapters) {
    bkp <- file.path(BK_ANNO, paste0(ch, ".qmd"))
    src <- file.path(CH, paste0(ch, ".qmd"))
    if (!dry_run) file.copy(bkp, src, overwrite = TRUE)
    txt <- read_text(src)
    n_mat <- stringr::str_count(txt, '\\{\\{< mat ')
    cat(ch, ": restored, mat-shortcodes =", n_mat,
        if (dry_run) "(DRY-RUN)" else "", "\n")
  }
  cat("DONE\n")
}

# =====================================================================
# 执行区（默认 DRY-RUN，安全）
# =====================================================================
if (sys.nframe() == 0) {
  cat("========== 禁用 R 块（DRY-RUN） ==========\n"); disable_r_blocks(dry_run = TRUE)
  cat("\n========== 恢复章节（DRY-RUN） ==========\n"); restore_chapters(dry_run = TRUE)
}
