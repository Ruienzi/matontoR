# M3 真实教材对齐验证：evaluate() 跑真实语料，对比 Python 版基准
Sys.setlocale("LC_CTYPE", "")
pkgload::load_all("C:/Users/lenovo/Documents/WorkBuddy/matontor/matontoR")

CH       <- "C:/Users/lenovo/Documents/WorkBuddy/data-science-informetrics-html/chapters"
IDX      <- "C:/Users/lenovo/Documents/WorkBuddy/data-science-informetrics-html/ontology-index.json"
BACKUP   <- "C:/Users/lenovo/Documents/WorkBuddy/Review/informetrics-semanticization/backup-textbook-20260916/chapters"
DEEP_IDX <- "C:/Users/lenovo/Documents/WorkBuddy/Review/informetrics-semanticization/deep/ontology-index.json"
DEEP_CH02 <- "C:/Users/lenovo/Documents/WorkBuddy/Review/informetrics-semanticization/deep/chapter02-annotated.qmd"
DEEP_CH09 <- "C:/Users/lenovo/Documents/WorkBuddy/Review/informetrics-semanticization/deep/chapter09-annotated.qmd"

res <- evaluate(CH, IDX,
                backup_dir = BACKUP,
                deep_index_path = DEEP_IDX,
                deep_chapters = c(DEEP_CH02, DEEP_CH09))

cat("\n===== 对齐基准 =====\n")
cat("overview.index_entities      =", res$overview$index_entities, "    (基准 81)\n")
cat("overview.annotated_entities  =", res$overview$annotated_entities, "    (基准 79 = 81 - 2 未标注)\n")
cat("overview.total_annotations   =", res$overview$total_annotations, "\n")
cat("overview.deep_entities       =", res$overview$deep_entities, "\n")
cat("overview.deep_cito_relations =", res$overview$deep_cito_relations, "\n")

tb <- res$E1_retrieval$taskB_name_ambiguation
cat("\nE1 taskB 同名词歧义:\n")
cat("  person_name     =", tb$person_name, "\n")
cat("  law_name        =", tb$law_name, "\n")
cat("  plain_precision =", tb$plain_precision, "    (基准 0.207)\n")

tc <- res$E1_retrieval$taskC_cross_chapter
cat("\nE1 taskC DIKW 跨章:\n")
cat("  plain_hit_chapters =", tc$plain_hit_chapters_n, "    (基准 11)\n")
cat("  semantic_degree    =", tc$semantic_degree, "    (基准 5)\n")

ta <- res$E1_retrieval$taskA_type_query
cat("\nE1 taskA person 召回:\n")
cat("  role_person_recall  =", ta$semantic_role_person_recall, "\n")
cat("  annotated_person_n  =", ta$semantic_annotated_person_count, "\n")

e2 <- res$E2_association
cat("\nE2 知识关联:\n")
cat("  cites total    =", e2$semantic_citation_network$total_citations, "\n")
cat("  H_weighted     =", e2$semantic_citation_network$shannon_entropy, "    (基准 1.2425)\n")
cat("  cross_chapter  =", e2$cross_chapter_association$cross_chapter_entities, "\n")
cat("  strongest_hub  =", e2$cross_chapter_association$strongest_hub,
    " degree =", e2$cross_chapter_association$strongest_hub_degree, "\n")

e3 <- res$E3_trustworthiness
cat("\nE3 可信度:\n")
cat("  real_uri_entities =", e3$after_semanticization$deep_real_uri_entities, "    (基准 7)\n")
cat("  bibliometrix      =", e3$authority_baseline$available, "\n")

cat("\n===== DONE =====\n")
