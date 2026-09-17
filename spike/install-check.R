# 安装并验证 matontoR 空包：install → load → 跑 testthat
Sys.setlocale("LC_CTYPE", "")
pkg <- "C:/Users/lenovo/Documents/WorkBuddy/matontor/matontoR"

# 1. 安装（upgrade="never" 避免升级已装依赖，quick=TRUE 跳过文档重建）
devtools::install(pkg, upgrade = FALSE, quick = TRUE, quiet = FALSE)
cat("INSTALL_DONE\n")

# 2. 加载并列出导出函数
library(matontoR)
cat("=== 导出函数 ===\n")
print(sort(getNamespaceExports("matontoR")))
cat("=== 包版本 ===\n")
print(as.character(packageVersion("matontoR")))

# 3. 跑 testthat
cat("=== 运行测试 ===\n")
testthat::test_dir(file.path(pkg, "tests", "testthat"))
cat("ALL_DONE\n")
