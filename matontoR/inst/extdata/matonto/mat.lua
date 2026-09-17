-- shortcodes/mat.lua
-- 实体标注 shortcode：{{< mat "实体名" [role="类别"] >}}
-- 三层架构之「文档层」：提供作者友好的轻量语义标注语法
-- 职责仅限「标注」：生成带 data-mat / data-mat-role 属性的实体锚点 Span
-- 映射（查本体索引）与 JSON-LD 输出由 ontology.lua 在渲染时完成
--
-- 信息计量学深描版（v0.3）：六类角色（默认 theory，新增 article 论文实例）
--   {{< mat "洛特卡定律" >}}                          → 理论/定律（默认）
--   {{< mat "加菲尔德" role="person" >}}              → 人物
--   {{< mat "Bibliometrix" role="tool" >}}            → 工具/软件
--   {{< mat "影响因子" role="metric" >}}              → 指标/方法
--   {{< mat "OpenAlex" role="dataset" >}}             → 数据源/平台
--   {{< mat "W2075514521" role="article" >}}          → 论文实例（焦点/参考/施引文献）

local DEFAULT_ROLE = "theory"

return {
  ["mat"] = function(args, kwargs, meta)
    local name = pandoc.utils.stringify(args[1] or "")
    local role = pandoc.utils.stringify(kwargs["role"] or DEFAULT_ROLE)
    if role == "" then role = DEFAULT_ROLE end
    return pandoc.Span(
      { pandoc.Str(name) },
      pandoc.Attr("", { "mat-entity" }, {
        ["data-mat"] = name,
        ["data-mat-role"] = role,
      })
    )
  end
}
