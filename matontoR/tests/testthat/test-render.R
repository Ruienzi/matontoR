test_that("use_matonto_filter 把随包 filter 装进项目 _extensions/", {
  proj <- tempfile(); dir.create(proj)
  dest <- use_matonto_filter(proj)
  expect_true(dir.exists(file.path(proj, "_extensions", "matonto")))
  expect_true(file.exists(file.path(proj, "_extensions", "matonto", "ontology.lua")))
  expect_true(file.exists(file.path(proj, "_extensions", "matonto", "mat.lua")))
  expect_true(file.exists(file.path(proj, "_extensions", "matonto", "cite.lua")))
})

test_that("render_semantics 校验项目目录存在", {
  expect_error(render_semantics(tempfile()))
})
