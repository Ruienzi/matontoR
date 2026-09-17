#' matontoR：语义标注与评估（Quarto 文档的「作者侧 / 评估侧」研究工具）
#'
#' @description
#' matontoR 是「文档语义化」的**作者侧 / 评估侧**研究工具，与渲染侧 Lua filter
#' `matonto` 分工互补、共享同一份 `ontology-index.json`。
#'
#' 一句话定位：**R 包生产语义标注，filter 消费语义标注。**
#'
#' ## 核心功能
#'
#' - **插 shortcode**：`annotate()` 对正文实体做稀疏标注（只替换首次出现）
#' - **读标注**：`extract_graph()` 构建跨章知识图谱
#' - **权威化**：`query_authority()` / `write_sameas()` 接 Wikidata / VIAF 权威 URI
#' - **验证**：`verify()` 模拟 ontology.lua 校验 `@type` 映射与 sameAs 覆盖
#' - **评估**：`evaluate()` 量化 E1（检索）/ E2（关联）/ E3（可信度）语义化增益
#'
#' ## 定位性质
#'
#' 这是一个**研究工具，不是生产软件**——「语义化」本身仍处研究阶段，matontoR
#' 的首要使命是支撑**项目评估研究**（让 E1/E2/E3 可复现、可对比）与**教学**
#' （研究生 R 语言实战案例），而非对外交付工业级产品。
#'
#' @keywords internal
#' @docType package
#' @name matontoR-package
"_PACKAGE"
