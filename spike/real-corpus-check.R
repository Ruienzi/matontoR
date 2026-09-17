# 真实教材对齐验证：用 matontoR 包跑真实语料，对比 Python/prototype 版基准数字
Sys.setlocale("LC_CTYPE", "")
library(matontoR)

CH  <- "C:/Users/lenovo/Documents/WorkBuddy/data-science-informetrics-html/chapters"
IDX <- "C:/Users/lenovo/Documents/WorkBuddy/data-science-informetrics-html/ontology-index.json"

g <- extract_graph(CH, IDX)
cat("=== extract_graph (真实教材) ===\n")
cat("total_entities: ", g$total_entities, "\n")
cat("annotated: ", g$annotated_entities, " | unannotated: ", g$unannotated_count, "\n")
cat("cross_chapter: ", g$cross_chapter_count, " | single: ", g$single_chapter_count, "\n")
cat("total_annotations: ", g$total_annotations, "\n")
unn <- g$nodes[purrr::map_int(g$nodes, "degree") == 0]
cat("unannotated: ", paste(purrr::map_chr(unn, "name"), collapse = ", "), "\n")
cat("top cross-chapter:\n")
for (n in head(g$cross_chapter, 6)) {
  cat(sprintf("  %-14s [%s] degree=%d\n", n$name, n$role, n$degree))
}

v <- verify(IDX, CH)
cat("\n=== verify (真实教材) ===\n")
cat("total_annotations: ", v$mapping$total_annotations, "\n")
cat("role_mismatch: ", length(v$mapping$role_mismatch), "\n")
cat("unmatched: ", length(v$mapping$unmatched), "\n")
cat("sameAs: ", v$coverage$with_sameas, "/", v$coverage$total, "\n")
cat("type_distribution: ",
    paste(names(v$mapping$type_distribution), unlist(v$mapping$type_distribution),
          sep = ":", collapse = ", "), "\n")
cat("role_distribution: ",
    paste(names(v$mapping$role_distribution), unlist(v$mapping$role_distribution),
          sep = ":", collapse = ", "), "\n")
