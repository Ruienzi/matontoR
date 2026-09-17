test_that("find_unannotated 找出索引有、正文无的实体", {
  idx <- tempfile(fileext = ".json")
  jsonlite::write_json(list(entities = list(
    "香农" = list(role = "person", label = "香农"),
    "洛特卡定律" = list(role = "theory", label = "洛特卡定律"),
    "DIKW" = list(role = "theory", label = "DIKW")
  )), idx, auto_unbox = TRUE, pretty = TRUE)

  ch_dir <- tempfile()
  dir.create(ch_dir)
  writeLines('{{< mat "香农" role="person" >}} 提出了信息熵', file.path(ch_dir, "chapter01.qmd"))

  res <- find_unannotated(idx, ch_dir)
  expect_setequal(res$name, c("DIKW", "洛特卡定律"))
  expect_equal(nrow(res), 2)
  expect_equal(attr(res, "alias"), character(0))
})

test_that("annotate_missing 委托 annotate 机制补标", {
  tmp <- tempfile(fileext = ".qmd")
  writeLines("香农提出了信息熵", tmp)
  rules <- tibble::tibble(
    old = "香农",
    new = '{{< mat "香农" role="person" >}}'
  )
  res <- annotate_missing(rules, tmp, dry_run = TRUE)
  expect_equal(res$hit, 1)
  expect_match(res$text, '\\{\\{< mat "香农" role="person" >\\}\\}')
})

test_that("fix_roles 为缺 role 的 shortcode 补全", {
  tmp <- tempfile(fileext = ".qmd")
  writeLines('{{< mat "香农" >}} 与 {{< mat "洛特卡定律" role="theory" >}}', tmp)
  name2role <- c("香农" = "person", "洛特卡定律" = "theory")
  res <- fix_roles(tmp, name2role, dry_run = TRUE)
  expect_equal(res$fixed, 1)
  expect_equal(res$skip, 1)
})
