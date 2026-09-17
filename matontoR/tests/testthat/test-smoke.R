# 冒烟测试：验证包骨架可加载、导出函数存在且 stub 给出清晰提示

test_that("包可加载，13 个导出函数全部存在", {
  exports <- getNamespaceExports("matontoR")
  expected <- c(
    "annotate", "annotate_missing", "disable_r_blocks", "evaluate",
    "extract_graph", "find_unannotated", "fix_roles", "query_authority",
    "render_semantics", "restore_chapters", "use_matonto_filter",
    "verify", "write_sameas"
  )
  expect_true(all(expected %in% exports))
})

test_that("导出函数已实现（无 stub 残留，参数校验生效）", {
  # 无效参数应触发参数校验，而非 "Not implemented"
  expect_error(find_unannotated("index.json", "chapters"), "file.exists")
  expect_error(render_semantics(tempfile()), "dir.exists")
})

test_that("内部 IO 工具函数（utils）已在 M1 实现", {
  tmp <- tempfile(fileext = ".txt")
  matontoR:::write_text("semanticization test", tmp)
  expect_equal(matontoR:::read_text(tmp), "semanticization test")
  unlink(tmp)
})
