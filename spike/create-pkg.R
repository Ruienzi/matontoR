# 用 usethis 生成 matontoR 包骨架（非交互）
Sys.setlocale("LC_CTYPE", "")
usethis::create_package(
  path = "C:/Users/lenovo/Documents/WorkBuddy/matontor/matontoR",
  rstudio = FALSE,
  open = FALSE,
  check_name = FALSE
)
cat("CREATE_PACKAGE_DONE\n")
