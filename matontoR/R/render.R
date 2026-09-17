# 渲染与扩展安装（可选延伸） ---------------------------------------------
# 对应设计文档 §1「可选延伸」：render_semantics() / use_matonto_filter()

#' 一键渲染出语义层
#'
#' 包装 `quarto render`，把已标注的 Quarto 项目渲染为 HTML + JSON-LD 语义层。
#' 这是 R 包与 Lua filter 的「握手」入口：R 包负责生产标注，此函数触发 filter
#' 消费标注、产出语义层。
#'
#' @param project_dir Quarto 项目目录（字符）。
#' @param ... 传给 `quarto::quarto_render()` 的额外参数。
#'
#' @return 渲染返回值（不可见）。
#' @export
render_semantics <- function(project_dir, ...) {
  stopifnot(dir.exists(project_dir))

  quarto_bin <- Sys.which("quarto")
  if (!nzchar(quarto_bin)) quarto_bin <- Sys.getenv("QUARTO_PATH")
  if (!nzchar(quarto_bin)) {
    cli::cli_abort("Quarto executable not found. Set QUARTO_PATH or add Quarto to PATH.")
  }

  args <- c("render", project_dir, as.character(unlist(list(...))))
  cli::cli_alert_info("Running: quarto {paste(args[-1], collapse = ' ')}")
  status <- system2(quarto_bin, args, stdout = TRUE, stderr = TRUE)
  invisible(status)
}

#' 把随包的 Lua filter 装进项目 _extensions/
#'
#' 将 matontoR 随包分发的 `matonto` Lua filter（`inst/extdata/`）复制到目标
#' Quarto 项目的 `_extensions/` 目录，并给出 `_quarto.yml` 配置建议。
#'
#' @param project_dir 目标 Quarto 项目目录（字符）。
#'
#' @return 不可见返回安装路径。
#' @export
use_matonto_filter <- function(project_dir) {
  stopifnot(dir.exists(project_dir))

  src <- system.file("extdata", "matonto", package = "matontoR")
  if (!nzchar(src)) {
    cli::cli_abort("matonto filter not bundled (inst/extdata/matonto missing).")
  }

  dest <- file.path(project_dir, "_extensions", "matonto")
  dir.create(dest, showWarnings = FALSE, recursive = TRUE)
  files <- list.files(src, full.names = TRUE)
  copied <- file.copy(files, dest, overwrite = TRUE)

  cli::cli_alert_success("matonto filter installed to {dest}")
  cli::cli_alert_info("Add 'filters: - matonto' under format.html in your _quarto.yml.")
  invisible(dest)
}
