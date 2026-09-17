# 重置 locale 为系统默认，消除 bash 环境下 C locale 导致的中文 parse warning
Sys.setlocale("LC_CTYPE", "")
pkg <- "C:/Users/lenovo/Documents/WorkBuddy/matontor/matontoR"
roxygen2::roxygenise(pkg)
devtools::test(pkg)
