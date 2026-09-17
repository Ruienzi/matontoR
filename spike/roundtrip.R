# =====================================================================
# M0 spike · tinkr 往返保真测试
# 验证：to_xml → (可选 protect_*) → to_md 对 shortcode / callout / LaTeX 公式的保真度
# =====================================================================
Sys.setlocale("LC_CTYPE", "")

library(tinkr)

setwd("C:/Users/lenovo/Documents/WorkBuddy/matontor/spike")
infile <- "test-input.qmd"

orig <- paste(readLines(infile, encoding = "UTF-8", warn = FALSE), collapse = "\n")

# 四种场景：无保护 / 仅数学 / 数学+围栏 / 全部保护
scenarios <- list(
  "1-basic"       = character(0),
  "2-math"        = "math",
  "3-math-fences" = c("math", "fences"),
  "4-all"         = c("math", "fences", "curly")
)

write_utf8 <- function(txt, path) {
  con <- file(path, open = "w", encoding = "UTF-8")
  on.exit(close(con))
  writeLines(txt, con, useBytes = TRUE)
}

for (nm in names(scenarios)) {
  prot <- scenarios[[nm]]
  x <- to_xml(infile)
  if ("math" %in% prot)   x$body <- protect_math(x$body)
  if ("fences" %in% prot) x$body <- protect_fences(x$body)
  if ("curly" %in% prot)  x$body <- protect_curly(x$body)
  res <- to_md(x)
  body <- res[[2]]
  outfile <- sprintf("out-%s.md", nm)
  write_utf8(body, outfile)
  cat(sprintf("已写 %-20s body=%d 字符\n", outfile, nchar(body)))
}

# =====================================================================
# 关键片段对比：从原始文本与各场景输出里抽取锚点片段
# =====================================================================
cat("\n===== 关键片段保真度对比 =====\n")

anchors <- list(
  "shortcode"      = '\\{\\{<\\s*mat\\s+"洛特卡定律"\\s+role="theory"\\s*>\\}\\}',
  "shortcode2"     = '\\{\\{<\\s*mat\\s+"普赖斯"\\s+role="person"\\s*>\\}\\}',
  "callout_open"   = '::: \\{\\.callout-note\\}',
  "callout_warn"   = '::: \\{\\.callout-warning title="注意"\\}',
  "inline_math"    = '\\$mCD_h\\$',
  "block_math"     = '\\$\\$ CD_t',
  "anchor"         = '\\$mCD_h\\$ \\{\\{<\\s*mat\\s+"mCD_h"'
)

report <- function(label, txt) {
  hits <- vapply(anchors, function(pat) grepl(pat, txt), logical(1))
  line <- sprintf("%-14s", label)
  for (a in names(anchors)) line <- paste0(line, sprintf("  %-12s=%s", a, ifelse(hits[[a]], "OK", "✗")))
  cat(line, "\n")
}

report("原始", orig)
for (nm in names(scenarios)) {
  txt <- paste(readLines(sprintf("out-%s.md", nm), encoding = "UTF-8", warn = FALSE), collapse = "\n")
  report(nm, txt)
}

cat("\n===== shortcode 原文 vs 往返后（逐字） =====\n")
pick <- function(txt, pat) {
  m <- regmatches(txt, regexpr(pat, txt))
  if (length(m) == 0 || m == "") return("(未找到)")
  m
}
for (nm in names(scenarios)) {
  txt <- paste(readLines(sprintf("out-%s.md", nm), encoding = "UTF-8", warn = FALSE), collapse = "\n")
  cat(sprintf("[%s] 洛特卡 shortcode:\n  %s\n", nm, pick(txt, anchors[["shortcode"]])))
}
