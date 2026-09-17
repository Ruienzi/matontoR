test_that("disable_r_blocks 把 R 块替换为纯代码块", {
  tmp <- tempfile(fileext = ".qmd")
  writeLines(c("```{r}", "x <- 1", "```", "", "正文"), tmp)
  bkp <- tempfile()
  res <- disable_r_blocks(tmp, bkp, dry_run = TRUE)
  expect_equal(res$r_blocks, 1)
  # dry_run 不写文件，源文件仍含 {r}
  expect_match(readLines(tmp)[1], "\\{r\\}")
})

test_that("disable_r_blocks 非 dry_run 会备份并改写", {
  tmp <- tempfile(fileext = ".qmd")
  writeLines(c("```{r echo=FALSE}", "x <- 1", "```"), tmp)
  bkp <- tempfile()
  res <- disable_r_blocks(tmp, bkp, dry_run = FALSE)
  expect_equal(res$r_blocks, 1)
  expect_true(file.exists(file.path(bkp, basename(tmp))))
  expect_false(grepl("\\{r", readLines(tmp)[1]))
})

test_that("restore_chapters 从备份还原", {
  bkp <- tempfile(); dir.create(bkp)
  writeLines("备份内容", file.path(bkp, "chapter01.qmd"))
  ch <- tempfile(); dir.create(ch)
  n <- restore_chapters(bkp, ch)
  expect_equal(n, 1)
  expect_equal(readLines(file.path(ch, "chapter01.qmd")), "备份内容")
})
