test_that("evaluate computes E1/E2/E3 on a minimal corpus", {
  dir <- tempfile("chapters-")
  dir.create(dir)
  readr::write_file(
    '{{< mat "洛特卡" role="person" >}} 提出。{{< mat "DIKW" >}} 模型。\n',
    file.path(dir, "chapter01.qmd")
  )
  readr::write_file(
    '{{< mat "洛特卡定律" role="theory" >}} 描述。{{< mat "DIKW" >}} 再次出现。\n',
    file.path(dir, "chapter02.qmd")
  )

  idx_path <- tempfile(fileext = ".json")
  idx <- list(
    baseURI = "https://example.org/",
    entities = list(
      "洛特卡"   = list(id = "lotka",     label = "洛特卡",     role = "person"),
      "洛特卡定律" = list(id = "lotka-law", label = "洛特卡定律", role = "theory"),
      DIKW       = list(id = "dikw",      label = "DIKW",       role = "theory")
    )
  )
  readr::write_file(jsonlite::toJSON(idx, auto_unbox = TRUE), idx_path)

  res <- evaluate(dir, idx_path)

  # E1 taskB：洛特卡(person) ⊂ 洛特卡定律(theory) 是自动定位到的歧义案例
  tb <- res$E1_retrieval$taskB_name_ambiguation
  expect_equal(tb$person_name, "洛特卡")
  expect_equal(tb$law_name, "洛特卡定律")
  expect_equal(tb$semantic_precision, 1.0)

  # E1 taskC：DIKW 跨 2 章
  expect_equal(res$E1_retrieval$taskC_cross_chapter$semantic_degree, 2L)

  # E1 taskA：person 召回 1 个
  expect_equal(res$E1_retrieval$taskA_type_query$semantic_role_person_recall, 1L)

  # E2：无 deep 章节，cites 为 0，但跨章关联存在
  expect_equal(res$E2_association$semantic_citation_network$total_citations, 0L)
  expect_equal(res$E2_association$cross_chapter_association$cross_chapter_entities, 1L)
  expect_equal(res$E2_association$cross_chapter_association$strongest_hub, "DIKW")

  # E3：bibliometrix 钩子存在且为逻辑值
  expect_true(is.logical(res$E3_trustworthiness$authority_baseline$available))
})

test_that("evaluate falls back gracefully without backup/deep inputs", {
  dir <- tempfile("chapters-")
  dir.create(dir)
  readr::write_file('{{< mat "DIKW" >}} 模型。\n', file.path(dir, "chapter01.qmd"))

  idx_path <- tempfile(fileext = ".json")
  idx <- list(
    baseURI = "https://example.org/",
    entities = list(DIKW = list(id = "dikw", label = "DIKW", role = "theory"))
  )
  readr::write_file(jsonlite::toJSON(idx, auto_unbox = TRUE), idx_path)

  # 无 backup → E1 纯文本侧跳过；无 deep → E3 真实 URI 为 0
  res <- evaluate(dir, idx_path)

  expect_equal(res$overview$index_entities, 1L)
  expect_null(res$E1_retrieval$taskB_name_ambiguation$plain_query)
  expect_equal(res$E3_trustworthiness$after_semanticization$deep_real_uri_entities, 0L)
})
