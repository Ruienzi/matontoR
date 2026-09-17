test_that("write_sameas writes sameAs with VIAF priority and local-only", {
  idx_path <- tempfile(fileext = ".json")
  idx <- list(
    baseURI = "https://example.org/",
    entities = list(
      "香农" = list(id = "shannon", label = "香农", role = "person"),
      DIKW = list(id = "dikw", label = "DIKW", role = "theory"),
      "长尾效应" = list(id = "longtail", label = "长尾效应", role = "theory")
    )
  )
  readr::write_file(jsonlite::toJSON(idx, auto_unbox = TRUE), idx_path)

  mapping <- list(
    "香农" = list(qid = "Q92760", viaf = "41924253"),  # person，有 VIAF
    DIKW  = list(qid = "Q2628489", viaf = NULL),        # 只有 QID
    "长尾效应" = list(qid = NULL, viaf = NULL)          # 无 URI → local-only
  )

  res <- write_sameas(idx_path, mapping, dry_run = FALSE)

  expect_equal(res$added, 2L)
  expect_equal(res$skipped, 1L)
  expect_equal(res$missing, 0L)

  data <- jsonlite::fromJSON(readr::read_file(idx_path), simplifyVector = FALSE)

  # 香农：VIAF 优先，再拼 Wikidata
  expect_equal(data$entities[["香农"]]$sameAs[[1]], "http://viaf.org/viaf/41924253")
  expect_equal(data$entities[["香农"]]$sameAs[[2]], "http://www.wikidata.org/entity/Q92760")

  # DIKW：只有 QID（单元素可能被 auto_unbox 成字符串，用 unlist 兼容）
  expect_true(any(grepl("Q2628489", unlist(data$entities[["DIKW"]]$sameAs))))

  # 长尾效应：无 URI → local-only
  expect_equal(data$entities[["长尾效应"]]$`_authority`, "local-only")
})

test_that("write_sameas dry-run does not write file", {
  idx_path <- tempfile(fileext = ".json")
  idx <- list(
    baseURI = "https://example.org/",
    entities = list(DIKW = list(id = "dikw", label = "DIKW", role = "theory"))
  )
  readr::write_file(jsonlite::toJSON(idx, auto_unbox = TRUE), idx_path)

  mapping <- list(DIKW = list(qid = "Q2628489", viaf = NULL))
  before <- readr::read_file(idx_path)

  res <- write_sameas(idx_path, mapping, dry_run = TRUE)

  expect_equal(res$added, 1L)
  after <- readr::read_file(idx_path)
  expect_identical(before, after)  # 文件未被修改
})

test_that("query_authority hits Wikidata API (online)", {
  skip_on_cran()
  online <- tryCatch({
    httr2::request("https://www.wikidata.org/w/api.php") |>
      httr2::req_url_query(action = "wbsearchentities", search = "test",
                           language = "en", format = "json", limit = 1) |>
      httr2::req_perform()
    TRUE
  }, error = function(e) FALSE)
  skip_if_not(online, "no network access to Wikidata")

  res <- query_authority(c("香农" = "Claude Shannon"), limit = 1, sleep = 0)

  expect_true("香农" %in% names(res))
  expect_null(res[["香农"]]$error)
  expect_gt(length(res[["香农"]]$candidates), 0)
  expect_equal(res[["香农"]]$candidates[[1]]$qid, "Q92760")
})
