test_that("annotate() replaces only the first occurrence (dry-run)", {
  path <- tempfile(fileext = ".qmd")
  readr::write_file("DIKW 模型很重要。DIKW 再次出现。\n", path)

  rules <- tibble::tibble(
    old = "DIKW",
    new = '{{< mat "DIKW" >}}'
  )

  res <- annotate(rules, path, dry_run = TRUE)

  # dry-run 不写文件
  expect_identical(readr::read_file(path), "DIKW 模型很重要。DIKW 再次出现。\n")
  expect_equal(res$hit, 1L)
  expect_equal(res$miss, 0L)
  # 只替换第一次出现
  expect_match(
    res$text,
    '{{< mat "DIKW" >}} 模型很重要。DIKW 再次出现。',
    fixed = TRUE
  )
})

test_that("annotate() writes to file when dry_run = FALSE", {
  path <- tempfile(fileext = ".qmd")
  readr::write_file("洛特卡定律 1926。\n", path)

  rules <- tibble::tibble(
    old = "洛特卡定律",
    new = '{{< mat "洛特卡定律" >}}'
  )

  res <- annotate(rules, path, dry_run = FALSE)

  expect_equal(res$hit, 1L)
  expect_match(
    readr::read_file(path),
    '{{< mat "洛特卡定律" >}} 1926。',
    fixed = TRUE
  )
})

test_that("annotate() reports MISS for absent text", {
  path <- tempfile(fileext = ".qmd")
  readr::write_file("无关文本。\n", path)

  rules <- tibble::tibble(
    old = "不存在的实体",
    new = '{{< mat "不存在的实体" >}}'
  )

  res <- annotate(rules, path, dry_run = TRUE)

  expect_equal(res$hit, 0L)
  expect_equal(res$miss, 1L)
})
