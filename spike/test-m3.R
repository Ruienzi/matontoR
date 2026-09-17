# M3 验证：roxygenize + testthat（含 authority/evaluate 新测试）
Sys.setlocale("LC_CTYPE", "")
pkg <- "C:/Users/lenovo/Documents/WorkBuddy/matontor/matontoR"
roxygen2::roxygenise(pkg)
devtools::test(pkg)
