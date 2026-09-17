# =====================================================================
# 05-authority-query.R —— 调 Wikidata API 查询权威 URI（QID / VIAF）
#
# 对应 Python：query_wikidata.py / query_fixes.py / query_14persons*.py
#             / query_viaf.py / query_14persons_viaf.py
#             / probe_wikidata.py / verify_qid.py
#
# 教学要点：
#   1. base R 调 HTTP API（download.file + 临时文件，无需 httr）
#   2. URLencode 做查询串编码（等价 Python urllib.parse.urlencode）
#   3. 命名向量 c("名" = "值") 作为字典（等价 Python dict）
#   4. tryCatch 处理网络异常（等价 Python try/except）
# =====================================================================
get_script_path <- function() {
  fa <- commandArgs(trailingOnly = FALSE)
  m <- grep("--file=", fa, value = TRUE)
  if (length(m)) sub("--file=", "", m[1]) else "."
}
source(file.path(dirname(get_script_path()), "00-setup.R"))

# ---------- 通用 HTTP GET（返回 R 对象） ----------
# 等价 Python：urllib.request.urlopen(req).read() → json.loads
http_get_json <- function(url, ua = "MatontoR/0.1 (yrun@ujs.edu.cn)") {
  tmp <- tempfile(fileext = ".json")
  tryCatch({
    download.file(url, tmp, quiet = TRUE, mode = "wb",
                  method = "libcurl", headers = c("User-Agent" = ua))
  }, error = function(e) stop("HTTP 请求失败: ", conditionMessage(e)))
  jsonlite::fromJSON(read_text(tmp), simplifyVector = FALSE)
}

# ---------- 两个核心 API ----------
# 1) wbsearchentities：按搜索词找候选实体（等价 Python search_entities）
wikidata_search <- function(query, lang = "en", limit = 1) {
  url <- paste0(
    "https://www.wikidata.org/w/api.php?",
    "action=wbsearchentities",
    "&search=", URLencode(query, reserved = TRUE),
    "&language=", lang, "&format=json",
    "&limit=", limit, "&uselang=", lang)
  http_get_json(url)
}

# 2) wbgetentities：按 QID 反向取 label/claims（等价 Python get_entities）
wikidata_get_entities <- function(qids, lang = "en", props = "labels|claims") {
  url <- paste0(
    "https://www.wikidata.org/w/api.php?",
    "action=wbgetentities",
    "&ids=", paste(qids, collapse = "|"),
    "&props=", props, "&languages=", lang, "&format=json")
  http_get_json(url)
}

# 从 wbgetentities 结果里取某 QID 的英文 label 与 VIAF ID（P214）
extract_viaf <- function(entities, qid) {
  ent <- entities$entities[[qid]] %||% list()
  lab <- ent$labels$en$value %||% ""
  viaf <- ""
  for (c in (ent$claims$P214 %||% list())) {
    viaf <- c$mainsnak$datavalue$value %||% ""
    break
  }
  list(qid = qid, label = lab, viaf = viaf)
}

# ---------- 探测连通性（probe_wikidata.py / verify_qid.py） ----------
probe <- function() {
  res <- wikidata_search("Claude Shannon", limit = 3)
  cat("HTTP_OK\n")
  for (item in res$search) {
    cat(sprintf("  QID=%s  label=%s  desc=%s\n",
                item$id, item$label, item$description %||% ""))
  }
}

# =====================================================================
# 三组映射表（中文名 → 英文搜索词，命名向量 = 字典）
# =====================================================================

# 任务 1：全书 78 实体（query_wikidata.py）
ENTITIES <- c(
  # person
  "加菲尔德"="Eugene Garfield", "普赖斯"="Derek de Solla Price",
  "香农"="Claude Shannon", "洛特卡"="Alfred J. Lotka",
  "布拉德福"="Samuel C. Bradford", "齐普夫"="George Kingsley Zipf",
  "巴拉巴西"="Albert-Laszlo Barabasi", "默顿"="Robert K. Merton",
  # theory
  "DIKW"="DIKW pyramid", "幂律分布"="power law", "数据科学"="data science",
  "信息资源管理"="information resources management", "大数据"="big data",
  "洛特卡定律"="Lotka's law", "布拉德福定律"="Bradford's law", "齐普夫定律"="Zipf's law",
  "马太效应"="Matthew effect", "长尾效应"="long tail", "古德哈特定律"="Goodhart's law",
  "线性代数"="linear algebra", "概率论"="probability theory", "集合论"="set theory",
  "引文网络"="citation graph", "整洁数据"="tidy data", "数据清洗"="data cleansing",
  "GIGO"="garbage in garbage out", "数据可视化"="data visualization",
  "数据故事化"="data storytelling", "数据质量"="data quality", "数据治理"="data governance",
  "算法偏见"="algorithmic bias", "指标异化"="metric fixation", "数据血缘"="data lineage",
  "颠覆型创新"="disruptive innovation", "巩固型创新"="consolidating innovation",
  "声望权重"="prestige weight", "学科结构"="discipline (academia)",
  "技术轨迹"="technological trajectory", "竞争情报"="competitive intelligence",
  "数据字典"="data dictionary",
  # metric
  "h指数"="h-index", "影响因子"="impact factor", "信息熵"="Shannon entropy",
  "TF-IDF"="tf-idf", "奇异值分解"="singular value decomposition",
  "回归分析"="regression analysis", "逻辑回归"="logistic regression",
  "决策树"="decision tree learning", "K-means 聚类"="k-means clustering",
  "关联规则挖掘"="association rule learning", "机器学习"="machine learning",
  "混淆矩阵"="confusion matrix", "CD指数"="disruption index",
  "HHI 指数"="Herfindahl-Hirschman index", "S 曲线"="S-curve",
  # tool
  "R 语言"="R (programming language)", "ggplot2"="ggplot2", "Tidyverse"="tidyverse",
  "dplyr"="dplyr", "rvest"="rvest", "应用程序接口"="application programming interface",
  "网络爬虫"="web crawler", "Shiny"="Shiny (software)", "Plotly"="Plotly",
  "R Markdown"="R Markdown", "flextable"="flextable", "Git"="Git",
  "Bibliometrix"="bibliometrix", "igraph"="igraph", "openalexR"="openalexR",
  # dataset
  "OpenAlex"="OpenAlex", "Web of Science"="Web of Science",
  "ESI"="Essential Science Indicators", "Semantic Scholar"="Semantic Scholar",
  "Crossref"="Crossref", "USPTO"="United States Patent and Trademark Office",
  "PatentsView"="PatentsView", "JCR"="Journal Citation Reports"
)

# 任务 2：修正重查项（query_fixes.py）
FIXES <- c(
  "普赖斯"="Derek John de Solla Price", "长尾效应"="long tail marketing",
  "线性代数"="linear algebra", "GIGO"="garbage in garbage out principle",
  "数据故事化"="data storytelling", "技术轨迹"="technological trajectory innovation",
  "Shiny"="R Shiny", "信息资源管理"="information resource management",
  "CD指数"="consolidation disruption index", "S 曲线"="technology S-curve",
  "ESI"="Essential Science Indicators Clarivate"
)

# 任务 3：深描 14 补充人物（query_14persons.py）
PERSONS14 <- c(
  "赫勒姆"="Edward Wyndham Hulme", "普里查德"="Alan Pritchard bibliometrics",
  "纳利莫夫"="Vasily Nalimov", "布劳恩"="Tibor Braun scientometrics",
  "纳克"="Otto Nacke", "维纳"="Norbert Wiener", "布鲁克斯"="Bertram C. Brookes",
  "斯莫尔"="Henry Small information scientist", "英格沃森"="Peter Ingwersen",
  "邱均平"="Qiu Junping", "米尔格拉姆"="Stanley Milgram",
  "埃尔德什"="Paul Erdos mathematician", "斯旺森"="Don R. Swanson",
  "肖克利"="William Shockley"
)

# 任务 4：8 位人物取 VIAF（query_viaf.py，中文名 → 已知 QID）
PERSONS_QID <- c(
  "加菲尔德"="Q2142532", "普赖斯"="Q764747", "香农"="Q92760", "洛特卡"="Q470674",
  "布拉德福"="Q706365", "齐普夫"="Q548244", "巴拉巴西"="Q725467", "默顿"="Q312843"
)

# ---------- 批量查询函数 ----------
# 通用：对命名向量逐项 wbsearchentities，返回候选清单
query_candidates <- function(zh2en, limit = 1, sleep = 0.25) {
  results <- list()
  for (zh in names(zh2en)) {
    en <- zh2en[[zh]]
    tryCatch({
      res <- wikidata_search(en, limit = limit)
      cands <- lapply(res$search, function(it) list(
        qid = it$id, label = it$label, description = it$description %||% ""))
      results[[zh]] <- list(search = en, candidates = cands)
    }, error = function(e) results[[zh]] <<- list(search = en, candidates = list(), error = conditionMessage(e)))
    Sys.sleep(sleep)
  }
  results
}

# 任务 1：全书 81 实体候选
query_all <- function() {
  out <- query_candidates(ENTITIES, limit = 1)
  write_json(out, file.path(ROUT, "wikidata-candidates.R.json"))
  cat("DONE", length(out), "\n")
}

# 任务 2：修正重查
query_fixes <- function() {
  out <- query_candidates(FIXES, limit = 3)
  write_json(out, file.path(ROUT, "wikidata-fixes.R.json"))
  cat("DONE", length(out), "\n")
}

# 任务 3：14 人物候选（limit=5，多候选供人工核验）
query_14persons <- function() {
  out <- query_candidates(PERSONS14, limit = 5, sleep = 0.3)
  write_json(out, file.path(ROUT, "persons14-candidates.R.json"))
  for (zh in names(out)) {
    cat(sprintf("\n### %s  (search: %s)\n", zh, out[[zh]]$search))
    for (c in head(out[[zh]]$candidates, 3)) {
      cat(sprintf("  %s  %s  —  %s\n", c$qid, c$label, c$description))
    }
  }
  cat("\nDONE", length(out), "\n")
}

# 任务 4：8 人物取 VIAF
query_viaf <- function() {
  res <- wikidata_get_entities(unname(PERSONS_QID), props = "labels|claims")
  out <- list()
  for (zh in names(PERSONS_QID)) {
    qid <- unname(PERSONS_QID[zh])
    out[[zh]] <- extract_viaf(res, qid)
    cat(sprintf("%s: QID=%s label=%s VIAF=%s\n", zh, qid, out[[zh]]$label, out[[zh]]$viaf))
  }
  write_json(out, file.path(ROUT, "viaf-ids.R.json"))
  cat("DONE\n")
}

# =====================================================================
# 执行区：默认只跑连通性探测（其余查询会打 API，耗时，按需手动取消注释）
# =====================================================================
if (sys.nframe() == 0) {
  probe()                    # 连通性 + Claude Shannon 候选（快）
  # query_all()              # 全书 78 实体（约 20 秒 + 网络）
  # query_fixes()            # 修正重查
  # query_14persons()        # 14 人物（limit=5）
  # query_viaf()             # 8 人物 VIAF
}
