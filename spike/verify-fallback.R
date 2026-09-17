# =====================================================================
# M0 spike 退路验证：正则占位符保护 shortcode → tinkr 往返 → 还原
# =====================================================================
Sys.setlocale("LC_CTYPE", "")
library(tinkr)

setwd("C:/Users/lenovo/Documents/WorkBuddy/matontor/spike")
infile <- "test-input.qmd"

write_utf8 <- function(txt, path) {
  con <- file(path, open = "w", encoding = "UTF-8")
  on.exit(close(con))
  writeLines(txt, con, useBytes = TRUE)
}

orig <- paste(readLines(infile, encoding = "UTF-8", warn = FALSE), collapse = "\n")

# ---- 分离 frontmatter 与 body ----
parts <- strsplit(orig, "---\n", fixed = TRUE)[[1]]
# qmd 结构："" + yaml + body（首行是 ---）
yaml_block <- parts[2]
body_orig  <- paste(parts[-(1:2)], collapse = "---\n")
# 还原 body 前导换行
body_orig <- sub("^\n", "", body_orig)

cat("frontmatter 提取:", ifelse(nchar(yaml_block) > 0, "OK", "空"), "\n")

# ---- 提取所有 shortcode，用占位符替换 ----
shortcode_re <- '\\{\\{<\\s*mat\\s+"[^"]*"\\s+role="[^"]*"\\s*>\\}\\}'
scs <- regmatches(body_orig, gregexpr(shortcode_re, body_orig, perl = TRUE))[[1]]
cat("提取到", length(scs), "个 shortcode:\n")
for (i in seq_along(scs)) cat(sprintf("  [%d] %s\n", i, scs[i]))

body_prot <- body_orig
for (i in seq_along(scs)) {
  token <- sprintf("MATONTOTOKEN%d", i)
  body_prot <- sub(shortcode_re, token, body_prot, perl = TRUE)
}

# 写临时保护文件（frontmatter + 保护后 body）
tmp_prot <- paste0("---\n", yaml_block, "---\n", body_prot)
write_utf8(tmp_prot, "test-protected.qmd")

# ---- tinkr 往返 ----
x <- to_xml("test-protected.qmd")
x$body <- protect_math(x$body)
res <- to_md(x)
rt_body <- res[[2]]

# ---- 还原占位符 ----
for (i in seq_along(scs)) {
  token <- sprintf("MATONTOTOKEN%d", i)
  rt_body <- sub(token, scs[i], rt_body, fixed = TRUE)
}

write_utf8(rt_body, "out-5-regex-hybrid.md")

# ---- 逐字对比 body ----
cat("\n===== body 逐字对比 =====\n")
cat("原始 body 长度:", nchar(body_orig), "\n")
cat("往返 body 长度:", nchar(rt_body), "\n")
cat("完全一致:", ifelse(identical(body_orig, rt_body), "✅ TRUE", "❌ FALSE"), "\n")

if (!identical(body_orig, rt_body)) {
  # 找出第一个差异位置
  n <- min(nchar(body_orig), nchar(rt_body))
  o_chars <- strsplit(body_orig, "")[[1]]
  r_chars <- strsplit(rt_body, "")[[1]]
  diff_at <- which(o_chars != r_chars)[1]
  if (!is.na(diff_at)) {
    cat("\n第一个差异在第", diff_at, "个字符处：\n")
    cat("  原始 : ...", substr(body_orig, diff_at - 15, diff_at + 15), "...\n")
    cat("  往返 : ...", substr(rt_body, diff_at - 15, diff_at + 15), "...\n")
  }
}

# ---- 关键锚点复查 ----
cat("\n===== 关键锚点复查 =====\n")
anchors <- c(
  shortcode  = '\\{\\{<\\s*mat\\s+"洛特卡定律"\\s+role="theory"\\s*>\\}\\}',
  anchor_mcd = '\\$mCD_h\\$ \\{\\{<\\s*mat\\s+"mCD_h"\\s+role="metric"\\s*>\\}\\}',
  callout    = '::: \\{\\.callout-note\\}',
  inline_m   = '\\$mCD_h\\$',
  block_m    = '\\$\\$ CD_t'
)
for (a in names(anchors)) {
  cat(sprintf("  %-10s 原始=%-4s 往返=%-4s\n", a,
      ifelse(grepl(anchors[[a]], body_orig), "OK", "✗"),
      ifelse(grepl(anchors[[a]], rt_body), "OK", "✗")))
}
