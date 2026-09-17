# 审查 replace_first() 的边界行为：old 未命中 / 跨行 / fixed() 转义 / 中文 nchar
# 用法：Rscript review-replace_first.R
# 它会加载真实包（pkgload::load_all）后调用 matontoR:::replace_first，
# 测的是 R/utils.R 里的真代码，而非副本。

Sys.setlocale("LC_CTYPE", "")

pkgload::load_all("C:/Users/lenovo/Documents/WorkBuddy/matontor/matontoR", quiet = TRUE)
rf <- matontoR:::replace_first

# 一个轻量断言器：打印「用例 / 实际 / 期望 / 判定」
check <- function(no, text, old, new, expect_text, expect_hit) {
  r <- rf(text, old, new)
  ok_text <- identical(r$text, expect_text)
  ok_hit  <- identical(r$hit,  expect_hit)
  cat(sprintf("[%s] %s\n", if (ok_text && ok_hit) "PASS" else "FAIL", no))
  if (!ok_text) cat(sprintf("      text: 实际=「%s」 期望=「%s」\n", r$text, expect_text))
  if (!ok_hit)  cat(sprintf("      hit : 实际=%s 期望=%s\n", r$hit, expect_hit))
  invisible(ok_text && ok_hit)
}

cat("==== replace_first() 边界用例审查 ====\n\n")

# 1. 基本命中：只替换首次，第二次保持不变
check("1 基本命中（只换首次）",
      "数据 与 数据", "数据", "数据X",
      "数据X 与 数据", TRUE)

# 2. old 未命中：应原样返回 + hit=FALSE
check("2 old 未命中",
      "人工智能与图书馆", "不存在", "X",
      "人工智能与图书馆", FALSE)

# 3. 跨行：old 出现在第二行中间，换行符应完整保留
check("3 跨行定位",
      "第一行\n第二行数据在这里\n第三行", "数据", "标注",
      "第一行\n第二行标注在这里\n第三行", TRUE)

# 4. fixed() 转义：old 含正则元字符「+」和「.」，应按字面匹配而非正则
check("4 fixed 转义（含 + 与 .）",
      "C++ 与 3.14", "C++", "Rust",
      "Rust 与 3.14", TRUE)

# 5. 中文 nchar：substr 三段拼接对多字节中文应正确（按字符非字节）
check("5 中文多字节",
      "中文数据知识", "数据", "→标注←",
      "中文→标注←知识", TRUE)

# 6. 下划线（shortcode 场景）：_ 是正则里普通字符，但验证 fixed 下字面匹配
check("6 下划线字面匹配（mCD_h）",
      "见 $mCD_h$ 与 mCD_h 指标", "mCD_h", "M",
      "见 $M$ 与 mCD_h 指标", TRUE)

# 7. 连续多个匹配：应只动第一个，后面的都不动
check("7 多个匹配只动第一个",
      "AAA", "A", "B",
      "BAA", TRUE)

cat("\n==== 审查结束 ====\n")
