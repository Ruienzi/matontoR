# 内部工具函数（matontoR 内部使用，不对用户导出） -------------------------
#
# 这些函数将从原型 prototype/00-setup.R 提炼实现（tidyverse 风格）。
# M1 阶段先确立函数清单与签名；M2 里程碑补齐正文逻辑。
#
# 设计原则：查询与落盘分离、验证与渲染解耦；会改源文件的函数一律带
# dry_run = TRUE 默认（见各业务函数）。

# 空值回退（直接复用 rlang，不重复造轮子） -------------------------------
`%||%` <- rlang::`%||%`

# 读取文本文件为单个字符串（UTF-8） -------------------------------------
read_text <- function(path) {
  readr::read_file(path)
}

# 写字符串到文件（UTF-8） ------------------------------------------------
write_text <- function(text, path) {
  readr::write_file(text, path)
}

# 读取 JSON 为嵌套 R 对象（等价 Python json.load） ------------------------
read_json <- function(path) {
  jsonlite::fromJSON(read_text(path), simplifyVector = FALSE)
}

# 写 JSON（等价 Python json.dump(..., ensure_ascii=False, indent=2)） ------
write_json <- function(obj, path) {
  jsonlite::write_json(obj, path, auto_unbox = TRUE, pretty = TRUE, na = "null")
}

# mat 短码正则：{{< mat "名字" role="角色" >}}（等价原型 00-setup.R 的 mat_re）
# role 捕获组可选；\\s 容忍短码内的空白差异
mat_re <- function() {
  '\\{\\{<\\s*mat\\s+"([^"]+)"(?:\\s+role="([^"]+)")?\\s*>\\}\\}'
}

# cite 短码正则：{{< cite "文献" type="类型" >}}
cite_re <- function() {
  '\\{\\{<\\s*cite\\s+"([^"]+)"(?:\\s+type="([^"]+)")?\\s*>\\}\\}'
}

# 从文本提取所有 mat 标注 → tibble(name, role)，role 缺省为 theory ---------
extract_mat <- function(txt) {
  m <- stringr::str_match_all(txt, mat_re())[[1]]
  if (nrow(m) == 0) {
    return(tibble::tibble(name = character(0), role = character(0)))
  }
  role <- m[, 3]
  role[is.na(role) | role == ""] <- "theory"
  tibble::tibble(name = m[, 2], role = role)
}

# 从文本提取所有 cite 关系 → tibble(name, type) ---------------------------
extract_cite <- function(txt) {
  m <- stringr::str_match_all(txt, cite_re())[[1]]
  if (nrow(m) == 0) {
    return(tibble::tibble(name = character(0), type = character(0)))
  }
  tibble::tibble(name = m[, 2], type = m[, 3])
}

# 只替换 old 的首次出现（等价 Python str.replace(old, new, 1)） -----------
# 返回 list(text = 新文本, hit = 是否命中)
replace_first <- function(text, old, new) {
  loc <- stringr::str_locate(text, stringr::fixed(old))[1, ]
  if (is.na(loc[["start"]])) {
    return(list(text = text, hit = FALSE))
  }
  list(
    text = paste0(
      substr(text, 1, loc[["start"]] - 1),         # old 之前
      new,                                         # 替换内容
      substr(text, loc[["end"]] + 1, nchar(text))  # old 之后
    ),
    hit = TRUE
  )
}
