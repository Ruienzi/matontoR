test_that("verify() checks @type mapping and sameAs coverage", {
  dir <- tempfile("chapters-")
  dir.create(dir)
  readr::write_file('{{< mat "DIKW" >}} 模型。\n', file.path(dir, "chapter01.qmd"))
  readr::write_file(
    '{{< mat "香农" role="person" >}} 提出。\n',
    file.path(dir, "chapter02.qmd")
  )
  # 一个 role 错误的标注：索引声明 metric，短码标注 theory
  readr::write_file(
    '{{< mat "H指数" role="theory" >}} 指标。\n',
    file.path(dir, "chapter03.qmd")
  )
  # 一个未匹配的 shortcode（名字不在索引）
  readr::write_file('{{< mat "幽灵实体" >}} 未知。\n', file.path(dir, "chapter04.qmd"))

  idx_path <- tempfile(fileext = ".json")
  idx <- list(
    baseURI = "https://example.org/",
    entities = list(
      DIKW = list(id = "dikw", label = "DIKW", role = "theory"),
      "香农" = list(id = "shannon", label = "香农", role = "person",
                    sameAs = list("https://viaf.org/viaf/123",
                                  "https://www.wikidata.org/wiki/Q123")),
      "H指数" = list(id = "hindex", label = "H指数", role = "metric")
    )
  )
  readr::write_file(jsonlite::toJSON(idx, auto_unbox = TRUE), idx_path)

  res <- verify(idx_path, dir)

  # coverage：仅香农有 sameAs（含 VIAF）
  expect_equal(res$coverage$total, 3L)
  expect_equal(res$coverage$with_sameas, 1L)
  expect_equal(res$coverage$local_only, 2L)
  expect_equal(res$coverage$with_viaf, 1L)

  # mapping：4 个标注，1 个 role 不一致，1 个 unmatched
  expect_equal(res$mapping$total_annotations, 4L)
  expect_equal(length(res$mapping$role_mismatch), 1L)
  expect_equal(length(res$mapping$unmatched), 1L)
  expect_false(res$mapping$ok)
})

test_that("verify() passes when all roles match and no unmatched", {
  dir <- tempfile("chapters-")
  dir.create(dir)
  readr::write_file('{{< mat "DIKW" >}} 模型。\n', file.path(dir, "chapter01.qmd"))

  idx_path <- tempfile(fileext = ".json")
  idx <- list(
    baseURI = "https://example.org/",
    entities = list(
      DIKW = list(id = "dikw", label = "DIKW", role = "theory")
    )
  )
  readr::write_file(jsonlite::toJSON(idx, auto_unbox = TRUE), idx_path)

  res <- verify(idx_path, dir)

  expect_equal(res$mapping$total_annotations, 1L)
  expect_equal(length(res$mapping$role_mismatch), 0L)
  expect_equal(length(res$mapping$unmatched), 0L)
  expect_true(res$mapping$ok)
})
