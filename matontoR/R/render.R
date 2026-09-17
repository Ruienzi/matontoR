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
  cli::cli_abort("Not implemented yet (planned for the M4 milestone).")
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
  cli::cli_abort("Not implemented yet (planned for the M4 milestone).")
}
