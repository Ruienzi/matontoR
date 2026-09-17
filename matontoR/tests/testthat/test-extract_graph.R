test_that("extract_graph() builds cross-chapter knowledge graph", {
  dir <- tempfile("chapters-")
  dir.create(dir)
  readr::write_file('{{< mat "DIKW" >}} 模型。\n', file.path(dir, "chapter01.qmd"))
  readr::write_file(
    '{{< mat "DIKW" >}} 再次。\n{{< mat "香农" role="person" >}} 提出。\n',
    file.path(dir, "chapter02.qmd")
  )
  readr::write_file('无标注。\n', file.path(dir, "chapter03.qmd"))

  idx_path <- tempfile(fileext = ".json")
  idx <- list(
    entities = list(
      DIKW = list(id = "dikw", label = "DIKW", role = "theory",
                  chapters = list("ch01", "ch02")),
      "香农" = list(id = "shannon", label = "香农", role = "person",
                    chapters = list("ch02")),
      "未标" = list(id = "unmarked", label = "未标", role = "metric",
                    chapters = list("ch03"))
    )
  )
  readr::write_file(jsonlite::toJSON(idx, auto_unbox = TRUE), idx_path)

  res <- extract_graph(dir, idx_path)

  expect_equal(res$total_entities, 3L)
  expect_equal(res$annotated_entities, 2L)
  expect_equal(res$unannotated_count, 1L)
  expect_equal(res$cross_chapter_count, 1L)   # DIKW 跨 2 章
  expect_equal(res$single_chapter_count, 1L)  # 香农 单章
  expect_equal(res$total_annotations, 3L)     # DIKW x2 + 香农 x1

  # 定位 DIKW 节点，验证跨章度与出现章节
  nodes <- res$nodes
  dikw <- nodes[[which(purrr::map_chr(nodes, "name") == "DIKW")]]
  expect_equal(dikw$degree, 2L)
  expect_equal(dikw$actual_chapters, list("chapter01", "chapter02"))
})
