-- shortcodes/cite.lua
-- 引文类型标注 shortcode：{{< cite "被引实体名" [type="supports"] >}}
-- 三层架构之「文档层 · 关系层」：作者在写作当下声明引用动机（CiTO 引文类型）
-- 生成带 data-cite / data-cite-type 属性的关系锚点 Span，
-- 由 ontology.lua 在渲染时收集并输出 CiTO 三元组（citing → cited，带类型）。
--
-- CiTO（Citation Typing Ontology）常用类型（type 参数）：
--   cites           中性引用（默认）
--   supports        支持性引用（被引文献支持本文观点）
--   refutes         反驳性引用（本文否定/批评被引文献）
--   extends         扩展性引用（本文在被引文献基础上推进）
--   usesMethodFrom  使用方法（借用被引文献的方法/模型）
--   usesDataFrom    使用数据（借用被引文献的数据/数据集）
--
-- 语义说明：CiTO 描述"citing entity（施引者，此处为教材本身）→ cited entity（被引文献）"
-- 的有类型引用关系。这与信息计量学"计数不分语义"的痛点直接对照——
-- 传统引文分析把支持/反驳/扩展等同计数，CiTO 让作者在源头就声明引用动机。

return {
  ["cite"] = function(args, kwargs, meta)
    local name = pandoc.utils.stringify(args[1] or "")
    local ctype = pandoc.utils.stringify(kwargs["type"] or "cites")
    if ctype == "" then ctype = "cites" end
    return pandoc.Span(
      { pandoc.Str(name) },
      pandoc.Attr("", { "mat-cite" }, {
        ["data-cite"] = name,
        ["data-cite-type"] = ctype,
      })
    )
  end
}
