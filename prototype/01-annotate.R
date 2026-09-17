# =====================================================================
# 01-annotate.R —— 骨架级稀疏标注（在教材源中插入 mat shortcode）
#
# 对应 Python：annotate.py ~ annotate5.py
# 核心机制：对每个 (old, new) 替换对，只替换 old 的【首次出现】
#           （骨架级 = 标核心实体的关键出现），并报告是否命中。
#
# 教学要点：
#   1. stringr::str_locate 定位首次出现（等价 Python str.find）
#   2. stringr::str_count 统计出现次数（等价 Python str.count）
#   3. substr 拼接实现"只替换第一次"（等价 Python str.replace(old, new, 1)）
#   4. data.frame 组织规则表，比 Python 的元组列表更"表格化"
#   5. dry_run 开关：教学安全模式，默认只打印不写文件
# =====================================================================
# 定位当前脚本路径（base R 实现，等价 Python 的 __file__），再 source 同目录的 setup
get_script_path <- function() {
  fa <- commandArgs(trailingOnly = FALSE)
  m <- grep("--file=", fa, value = TRUE)
  if (length(m)) sub("--file=", "", m[1]) else "."
}
source(file.path(dirname(get_script_path()), "00-setup.R"))

# ---------- 对某文件应用一组替换规则 ----------
# 等价 Python 的 apply(path, reps)
apply_annots <- function(path, reps, dry_run = TRUE) {
  text <- read_text(path)
  cat("===", basename(path), "===\n")
  n_hit <- 0; n_miss <- 0
  for (i in seq_len(nrow(reps))) {
    old <- reps$old[i]; new <- reps$new[i]
    cnt <- stringr::str_count(text, stringr::fixed(old))  # 出现次数
    r <- replace_first(text, old, new)
    if (r$hit) {
      text <- r$text; n_hit <- n_hit + 1
      cat(sprintf("  #%d [OK]   hit=%d\n", i, cnt))
    } else {
      n_miss <- n_miss + 1
      cat(sprintf("  #%d [MISS] -> %s\n", i, substr(old, 1, 40)))
    }
  }
  if (!dry_run) write_text(text, path)
  cat(sprintf("  >> 命中 %d / 未命中 %d %s\n\n",
              n_hit, n_miss, if (dry_run) "(DRY-RUN，未写入)" else "(已写入)"))
  invisible(list(text = text, hit = n_hit, miss = n_miss))
}

# =====================================================================
# 以下为 5 批标注规则（与 annotate.py ~ annotate5.py 一一对应）
# 用 data.frame(old=..., new=...) 组织，比 Python 元组列表更直观
# =====================================================================

# ---------- 第 1 批（annotate.py）：索引微调 + 第 1 章 ----------
idx1 <- data.frame(
  old = c('    "API": {', '    "ECQ 模型": {'),
  new = c('    "应用程序接口": {', '    "ECQ": {'),
  stringsAsFactors = FALSE)
ch01 <- data.frame(
  old = c(
    "信息资源管理（IRM）与数据科学（DS）共同构成",
    "云计算、大数据、人工智能等新技术的兴起",
    "从DIKW模型的视角审视",
    "数据隐私保护、算法偏见防范、信息公平"),
  new = c(
    '{{< mat "信息资源管理" >}}（IRM）与 {{< mat "数据科学" >}}（DS）共同构成',
    '云计算、{{< mat "大数据" >}}、人工智能等新技术的兴起',
    '从{{< mat "DIKW" >}}模型的视角审视',
    '数据隐私保护、{{< mat "算法偏见" >}}防范、信息公平'),
  stringsAsFactors = FALSE)

# ---------- 第 2 批（annotate2.py）：第 3、4 章 ----------
ch03 <- data.frame(
  old = c(
    "线性代数是构建文本语义表征的基础工具",
    "概率论与随机过程是进行不确定性建模",
    "集合论是知识图谱构建与实体关联逻辑",
    "本章运用信息熵度量科学系统的有序度",
    "利用TF-IDF等权重算法对文本进行向量化",
    "包括奇异值分解（SVD）和 QR 分解"),
  new = c(
    '{{< mat "线性代数" >}}是构建文本语义表征的基础工具',
    '{{< mat "概率论" >}}与随机过程是进行不确定性建模',
    '{{< mat "集合论" >}}是知识图谱构建与实体关联逻辑',
    '本章运用{{< mat "信息熵" >}}度量科学系统的有序度',
    '利用{{< mat "TF-IDF" >}}等权重算法对文本进行向量化',
    '包括{{< mat "奇异值分解" >}}（SVD）和 QR 分解'),
  stringsAsFactors = FALSE)
ch04 <- data.frame(
  old = c(
    "通过应用程序接口（API）调用，编程访问",
    "OpenAlex、Web of Science 等平台，获取语义一致",
    "利用 R 语言的 rvest、polite",
    "OpenAlex、Semantic Scholar、Crossref"),
  new = c(
    '通过{{< mat "应用程序接口" >}}（API）调用，编程访问',
    '{{< mat "OpenAlex" >}}、{{< mat "Web of Science" >}} 等平台，获取语义一致',
    '利用 {{< mat "R 语言" >}} 的 {{< mat "rvest" >}}、polite',
    'OpenAlex、{{< mat "Semantic Scholar" >}}、{{< mat "Crossref" >}}'),
  stringsAsFactors = FALSE)

# ---------- 第 3 批（annotate3.py）：第 4 章修正 + 第 5/6/7 章 ----------
ch04fix <- data.frame(
  old = "rvest、polite 等工具包，从网页中提取所需数据",
  new = '{{< mat "rvest" >}}、polite 等工具包，从网页中提取所需数据',
  stringsAsFactors = FALSE)
ch05 <- data.frame(
  old = c(
    "数据清洗是最基础且最关键的预处理环节",
    "首先，确立并阐释整洁数据（Tidy Data）这一核心认知范式",
    "通过引入 Tidyverse 编程范式及其管道操作符",
    "Tidyverse 是一个由一系列协同工作的 R 语言软件包构成的工具集",
    "加载包括 dplyr、tidyr、ggplot2 等在内的核心工具集",
    "严格遵守输入决定输出（GIGO）的质量控制红线"),
  new = c(
    '{{< mat "数据清洗" >}}是最基础且最关键的预处理环节',
    '首先，确立并阐释{{< mat "整洁数据" >}}（Tidy Data）这一核心认知范式',
    '通过引入 {{< mat "Tidyverse" >}} 编程范式及其管道操作符',
    'Tidyverse 是一个由一系列协同工作的 {{< mat "R 语言" >}} 软件包构成的工具集',
    '加载包括 {{< mat "dplyr" >}}、tidyr、{{< mat "ggplot2" >}} 等在内的核心工具集',
    '严格遵守输入决定输出（{{< mat "GIGO" >}}）的质量控制红线'),
  stringsAsFactors = FALSE)
ch06 <- data.frame(
  old = c(
    "回归分析是 IRM 领域证据发现的基石",
    "逻辑回归如何识别高潜力成果",
    "将引入决策树与支持向量机（SVM）等分类算法",
    "利用 K-means 聚类与关联规则挖掘",
    "利用混淆矩阵、ROC 曲线与 AUC 值等指标"),
  new = c(
    '{{< mat "回归分析" >}}是 IRM 领域证据发现的基石',
    '{{< mat "逻辑回归" >}}如何识别高潜力成果',
    '将引入{{< mat "决策树" >}}与支持向量机（SVM）等分类算法',
    '利用 {{< mat "K-means 聚类" >}} 与 {{< mat "关联规则挖掘" >}}',
    '利用{{< mat "混淆矩阵" >}}、ROC 曲线与 AUC 值等指标'),
  stringsAsFactors = FALSE)
ch07 <- data.frame(
  old = c(
    "数据可视化是将数据转化为图形化表示的过程",
    "精通以 ggplot2 为核心的图形语法",
    "引入 Plotly 和 Shiny 框架",
    "数据故事化是跨越知识与智慧鸿沟的关键",
    "利用 R Markdown 实现智能报告的生产"),
  new = c(
    '{{< mat "数据可视化" >}}是将数据转化为图形化表示的过程',
    '精通以 {{< mat "ggplot2" >}} 为核心的图形语法',
    '引入 Plotly 和 {{< mat "Shiny" >}} 框架',
    '{{< mat "数据故事化" >}}是跨越知识与智慧鸿沟的关键',
    '利用 {{< mat "R Markdown" >}} 实现智能报告的生产'),
  stringsAsFactors = FALSE)

# ---------- 第 4 批（annotate4.py）：索引微调 + 第 8/10/11/12 章 ----------
# 索引插入"香农熵"别名键（等价 Python 里的多行字符串替换）
old_shannon <- '"chapters": ["ch03", "ch10"]\n    },\n    "TF-IDF": {'
new_shannon <- paste0(
  '"chapters": ["ch03", "ch10"]\n    },\n    "香农熵": {\n',
  '      "id": "information-entropy",\n',
  '      "label": "香农熵",\n',
  '      "formula": "香农提出：量化系统有序度与多样性的测度，信息熵的同义表述",\n',
  '      "category": "信息论指标",\n',
  '      "role": "metric",\n',
  '      "chapters": ["ch10"]\n',
  '    },\n    "TF-IDF": {')
idx4 <- data.frame(
  old = c(old_shannon, '    "S曲线": {'),
  new = c(new_shannon, '    "S 曲线": {'),
  stringsAsFactors = FALSE)
ch08 <- data.frame(
  old = c(
    "在 DIKW 层次模型中，底层数据的缺陷",
    "引入混淆矩阵、精确率、召回率等统计指标",
    "维护详尽的数据血缘（Data Lineage）或数据谱系",
    "利用版本管理工具（如 Git）追踪数据转换",
    "数据质量（Data Quality, DQ）是一个多维度概念",
    "数据治理（Data Governance, DG）则是指组织为确保"),
  new = c(
    '在 {{< mat "DIKW" >}} 层次模型中，底层数据的缺陷',
    '引入{{< mat "混淆矩阵" >}}、精确率、召回率等统计指标',
    '维护详尽的{{< mat "数据血缘" >}}（Data Lineage）或数据谱系',
    '利用版本管理工具（如 {{< mat "Git" >}}）追踪数据转换',
    '{{< mat "数据质量" >}}（Data Quality, DQ）是一个多维度概念',
    '{{< mat "数据治理" >}}（Data Governance, DG）则是指组织为确保'),
  stringsAsFactors = FALSE)
ch10 <- data.frame(
  old = c(
    "基于 ECQ（实体-类别-数量）数据模型",
    "学科结构是指高校为组织教学、科研和资源配置",
    "利用香农熵与 HHI 指数测度学科的丰富度与均衡性",
    "正如古德哈特定律所警示"),
  new = c(
    '基于 {{< mat "ECQ" >}}（实体-类别-数量）数据模型',
    '{{< mat "学科结构" >}}是指高校为组织教学、科研和资源配置',
    '利用{{< mat "香农熵" >}}与 {{< mat "HHI 指数" >}} 测度学科的丰富度与均衡性',
    '正如{{< mat "古德哈特定律" >}}所警示'),
  stringsAsFactors = FALSE)
ch11 <- data.frame(
  old = c(
    "利用美国专利及商标局（USPTO）的数据开放平台",
    "PatentsView 提供的消歧实体 ID",
    "通过拟合逻辑斯蒂增长模型绘制技术 S 曲线",
    "为竞争情报分析提供了重要的价值信号"),
  new = c(
    '利用美国专利及商标局（{{< mat "USPTO" >}}）的数据开放平台',
    '{{< mat "PatentsView" >}} 提供的消歧实体 ID',
    '通过拟合逻辑斯蒂增长模型绘制技术 {{< mat "S 曲线" >}}',
    '为{{< mat "竞争情报" >}}分析提供了重要的价值信号'),
  stringsAsFactors = FALSE)
ch12 <- data.frame(
  old = c(
    "在贯穿全书的 DIKW 价值链逻辑演进框架下",
    "介绍如何运用 R Markdown 技术",
    "利用 flextable 与 ggplot2 等扩展包",
    "例如借助 dplyr 包实现",
    "基于基本科学指标（ESI）的定期学科动态监测"),
  new = c(
    '在贯穿全书的 {{< mat "DIKW" >}} 价值链逻辑演进框架下',
    '介绍如何运用 {{< mat "R Markdown" >}} 技术',
    '利用 {{< mat "flextable" >}} 与 {{< mat "ggplot2" >}} 等扩展包',
    '例如借助 {{< mat "dplyr" >}} 包实现',
    '基于基本科学指标（{{< mat "ESI" >}}）的定期学科动态监测'),
  stringsAsFactors = FALSE)

# ---------- 第 5 批（annotate5.py）：第 2、9 章 ----------
ch02 <- data.frame(
  old = c(
    "这种演进驱动了DIKW模型的纵向跨越",
    "统一于幂律分布这一深刻的数学现象",
    "普遍存在的非对称性结构与马太效应",
    "洛特卡定律于1926年提出，阿尔弗雷德·洛特卡",
    "布拉德福定律于1934年提出，塞缪尔·布拉德福",
    "齐普夫定律于1935年提出，乔治·齐普夫",
    "这启发了普赖斯，促使其提出",
    "唯数量论的诱导效应（古德哈特定律）"),
  new = c(
    '这种演进驱动了{{< mat "DIKW" >}}模型的纵向跨越',
    '统一于{{< mat "幂律分布" >}}这一深刻的数学现象',
    '普遍存在的非对称性结构与{{< mat "马太效应" >}}',
    '{{< mat "洛特卡定律" >}}于1926年提出，{{< mat "洛特卡" >}}',
    '{{< mat "布拉德福定律" >}}于1934年提出，{{< mat "布拉德福" >}}',
    '{{< mat "齐普夫定律" >}}于1935年提出，{{< mat "齐普夫" >}}',
    '这启发了{{< mat "普赖斯" >}}，促使其提出',
    '唯数量论的诱导效应（{{< mat "古德哈特定律" >}}）'),
  stringsAsFactors = FALSE)
ch09 <- data.frame(
  old = c(
    "介绍一种整合创新极性与二阶声望权重的演化测度方法",
    "构建表征知识演化的动态三模引文网络",
    "基于免费的开放文献数据库 OpenAlex",
    "提出正确问题是跨越 DIKW 模型中数据与智慧鸿沟的首要步骤",
    "颠覆型创新： 施引文献",
    "巩固型创新： 施引文献"),
  new = c(
    '介绍一种整合创新极性与二阶{{< mat "声望权重" >}}的演化测度方法',
    '构建表征知识演化的动态三模{{< mat "引文网络" >}}',
    '基于免费的开放文献数据库 {{< mat "OpenAlex" >}}',
    '提出正确问题是跨越 {{< mat "DIKW" >}} 模型中数据与智慧鸿沟的首要步骤',
    '{{< mat "颠覆型创新" >}}： 施引文献',
    '{{< mat "巩固型创新" >}}： 施引文献'),
  stringsAsFactors = FALSE)

# =====================================================================
# 执行区：教学安全模式（dry_run = TRUE），只打印命中情况不写文件
# 真正要落盘时，把 dry_run 改为 FALSE
# =====================================================================
if (sys.nframe() == 0) {   # 仅当作为主脚本运行时执行
  apply_annots(IDX, idx1)                     # 索引微调
  apply_annots(IDX, idx4)                     # 索引加"香农熵"键 + S曲线改名
  apply_annots(file.path(CH, "chapter01.qmd"), ch01)
  apply_annots(file.path(CH, "chapter02.qmd"), ch02)
  apply_annots(file.path(CH, "chapter03.qmd"), ch03)
  apply_annots(file.path(CH, "chapter04.qmd"), ch04)
  apply_annots(file.path(CH, "chapter04.qmd"), ch04fix)
  apply_annots(file.path(CH, "chapter05.qmd"), ch05)
  apply_annots(file.path(CH, "chapter06.qmd"), ch06)
  apply_annots(file.path(CH, "chapter07.qmd"), ch07)
  apply_annots(file.path(CH, "chapter08.qmd"), ch08)
  apply_annots(file.path(CH, "chapter09.qmd"), ch09)
  apply_annots(file.path(CH, "chapter10.qmd"), ch10)
  apply_annots(file.path(CH, "chapter11.qmd"), ch11)
  apply_annots(file.path(CH, "chapter12.qmd"), ch12)
}
