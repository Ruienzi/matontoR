-- filters/ontology.lua
-- 三层架构之「映射层 + 输出层」（v0.3 深描版）
--
-- 相对 POC（v0.2）的三处升级（对应研究计划「三处替换」）：
--   1. 角色映射表 roleMap：材料五类 → 信息计量六类（新增 article 论文实例 → ScholarlyArticle）
--   2. 本体索引：MDO/OPTIMADE → schema.org/SKOS/CiTO（含 OpenAlex 论文实例 URI）
--   3. 关系层：新增 CiTO 引文类型三元组（cites/supports/refutes/extends/usesMethodFrom/usesDataFrom）
--
-- 三重校验闸门（unmatched / conflicts / role_mismatch）与索引加载、实体 JSON-LD 生成
-- 逻辑自 POC 起保持零改动——这正是论文三「领域无关性」主张的再次实证。
--
-- 索引文件路径通过文档 front matter 的 `mat-index` 字段配置（默认 ontology-index.json）。
-- JSON 结构：{ baseURI, entities = { [name] = { id, label, formula, category[, role][, uri] } } }

-- CiTO 引文类型 → 完整 URI 映射
local CITO_NS = "http://purl.org/spar/cito/"
local CITO_TYPE = {
  cites = "cites",
  supports = "supports",
  refutes = "refutes",
  extends = "extends",
  usesMethodFrom = "usesMethodFrom",
  usesDataFrom = "usesDataFrom",
}
local DEFAULT_CITE_TYPE = "cites"

-- 最小 JSON 字符串转义（POC 够用）
local function esc(s)
  return (s:gsub("\\", "\\\\"):gsub('"', '\\"'))
end

-- 从 front matter 读索引文件名（可配置，默认 ontology-index.json）
local function get_index_name()
  local name = "ontology-index.json"
  local mv = quarto.metadata.get("mat-index")
  if mv then
    local s = pandoc.utils.stringify(mv)
    if s and s ~= "" then name = s end
  end
  return name
end

-- 定位索引文件候选路径：优先基于输入文件所在目录，fallback 到 cwd 相对路径
local function resolve_index_paths(idx_name)
  local paths = {}
  local dir = pandoc.path.directory(quarto.doc.input_file)
  if dir and dir ~= "" then
    paths[#paths + 1] = pandoc.path.join({dir, idx_name})
  end
  paths[#paths + 1] = idx_name
  return paths
end

-- 极简 CSV 解析器：处理引号包裹、双引号转义、逗号、CRLF/LF
local function parse_csv(text)
  local rows, row, field, in_quotes = {}, {}, "", false
  local i, n = 1, #text
  while i <= n do
    local c = text:sub(i, i)
    if in_quotes then
      if c == '"' then
        if text:sub(i + 1, i + 1) == '"' then
          field = field .. '"'
          i = i + 1
        else
          in_quotes = false
        end
      else
        field = field .. c
      end
    else
      if c == '"' then
        in_quotes = true
      elseif c == ',' then
        row[#row + 1] = field
        field = ""
      elseif c == "\n" or c == "\r" then
        if c == "\r" and text:sub(i + 1, i + 1) == "\n" then i = i + 1 end
        row[#row + 1] = field
        field = ""
        rows[#rows + 1] = row
        row = {}
      else
        field = field .. c
      end
    end
    i = i + 1
  end
  if field ~= "" or #row > 0 then
    row[#row + 1] = field
    rows[#rows + 1] = row
  end
  return rows
end

-- CSV → entities：首行表头定位列，其余行为实体
local function csv_to_entities(text)
  text = text:gsub("^\xEF\xBB\xBF", "")
  local rows = parse_csv(text)
  if #rows < 2 then return nil, "CSV 索引为空或缺少数据行" end
  local header, col = rows[1], {}
  for idx, h in ipairs(header) do
    col[h:gsub("%s+", "")] = idx
  end
  if not col["name"] then return nil, "CSV 索引缺少 name 列" end
  local entities = {}
  for r = 2, #rows do
    local row = rows[r]
    local name = row[col["name"]]
    if name and name ~= "" then
      entities[name] = {
        uri = row[col["uri"]] or "",
        label = row[col["label"]] or name,
        formula = row[col["formula"]] or "",
        category = row[col["category"]] or "",
        role = row[col["role"]] or nil,
        type = row[col["type"]] or nil,
      }
    end
  end
  return entities, nil
end

-- 读取并解析外部本体索引（JSON/CSV 自动识别）
local function load_index(idx_name)
  for _, path in ipairs(resolve_index_paths(idx_name)) do
    local f = io.open(path, "rb")
    if f then
      local content = f:read("*a")
      f:close()
      if path:lower():match("%.csv$") then
        local entities, err = csv_to_entities(content)
        if entities then
          return { entities = entities, baseURI = "", format = "csv" }, nil
        else
          return nil, ("CSV 索引解析失败 (" .. path .. "): " .. tostring(err))
        end
      else
        local ok, decoded = pcall(quarto.json.decode, content)
        if ok then
          decoded.format = "json"
          return decoded, nil
        else
          return nil, ("本体索引 JSON 解析失败 (" .. path .. "): " .. tostring(decoded))
        end
      end
    end
  end
  return nil, ("无法打开本体索引文件（已尝试: " .. table.concat(resolve_index_paths(idx_name), ", ") .. "）")
end

function Pandoc(doc)
  -- role → schema.org 基础类型（信息计量学六类；原为材料五类，见论文三）
  -- 【替换点 1：角色映射表 roleMap】材料五类 → 信息计量六类（新增 article）
  local ROLE_BASE_TYPE = {
    theory = "DefinedTerm",
    person = "Person",
    tool = "SoftwareApplication",
    metric = "QuantitativeValue",
    dataset = "Dataset",
    article = "ScholarlyArticle",
  }
  local DEFAULT_ROLE = "theory"

  -- 1. 收集实体锚点（保持文档出现顺序、去重，记录角色）
  local found, seen, role_of, conflicts = {}, {}, {}, {}
  local function collect(el)
    local dm = el.attr.attributes["data-mat"]
    if dm then
      local role = el.attr.attributes["data-mat-role"] or DEFAULT_ROLE
      if not seen[dm] then
        seen[dm] = true
        role_of[dm] = role
        table.insert(found, dm)
      elseif role_of[dm] ~= role then
        conflicts[dm] = { role_of[dm], role }
      end
    end
    return el
  end
  -- 1b. 收集 CiTO 引文关系锚点（保持顺序；同一被引实体可含多条不同类型的引用关系）
  local cites_found, cites_seen = {}, {}
  local function collect_cites(el)
    local dc = el.attr.attributes["data-cite"]
    if dc then
      local ct = el.attr.attributes["data-cite-type"] or DEFAULT_CITE_TYPE
      local key = dc .. "|" .. ct
      if not cites_seen[key] then
        cites_seen[key] = true
        table.insert(cites_found, { name = dc, ctype = ct })
      end
    end
    return el
  end
  local out = {}
  for _, b in ipairs(doc.blocks) do
    out[#out + 1] = pandoc.walk_block(b, { Span = function(el)
      collect(el)
      collect_cites(el)
      return el
    end })
  end
  doc.blocks = out

  if #found == 0 and #cites_found == 0 then return doc end

  -- 2. 加载外部索引
  local idx_name = get_index_name()
  local index, err = load_index(idx_name)
  if not index then
    io.stderr:write("[matonto] 警告: " .. tostring(err) .. "\n")
    table.insert(doc.blocks, pandoc.RawBlock("html",
      '<script type="application/ld+json">\n'
      .. '{"@context":"https://schema.org/","@graph":[],"x-matonto-error":"'
      .. esc(tostring(err)) .. '"}\n</script>'))
    return doc
  end

  local entities = index.entities or {}
  local baseURI = index.baseURI or ""

  -- 3. 实体映射：实体名 → 本体 URI + 语义属性（按 role 分流基础类型）
  local items, unmatched, role_mismatch = {}, {}, {}
  for _, name in ipairs(found) do
    local e = entities[name]
    if e then
      local uri = (e.uri and e.uri ~= "") and e.uri or (baseURI .. (e.id or name))
      local role = role_of[name] or DEFAULT_ROLE
      if e.role and e.role ~= "" and e.role ~= role then
        role_mismatch[#role_mismatch + 1] = name .. "（标注 " .. role .. " / 索引 " .. e.role .. "）"
      end
      local base_type = ROLE_BASE_TYPE[role] or "Thing"
      local type_list = {'"' .. base_type .. '"'}
      local function append_types(t)
        if type(t) == "string" then
          if t ~= "" then type_list[#type_list + 1] = '"' .. esc(t) .. '"' end
        elseif type(t) == "table" then
          for _, s in ipairs(t) do
            if type(s) == "string" and s ~= "" then
              type_list[#type_list + 1] = '"' .. esc(s) .. '"'
            end
          end
        end
      end
      append_types(e.type)
      local types = table.concat(type_list, ",")
      -- 权威 URI 锚定（sameAs, schema.org）：VIAF / Wikidata / SKOS 体系
      -- 索引实体可带 sameAs 字段（字符串或数组）；theory 概念层额外输出 skos:exactMatch
      local authority_str = ""
      local sa = e.sameAs
      if type(sa) == "string" then sa = {sa} end
      if type(sa) == "table" and #sa > 0 then
        local uris = {}
        for _, u in ipairs(sa) do
          if type(u) == "string" and u ~= "" then uris[#uris + 1] = '"' .. esc(u) .. '"' end
        end
        if #uris > 0 then
          authority_str = ',"sameAs":[' .. table.concat(uris, ",") .. ']'
          if role == "theory" then
            authority_str = authority_str .. ',"skos:exactMatch":[' .. table.concat(uris, ",") .. ']'
          end
        end
      end
      table.insert(items, string.format(
        '    {"@type":[%s],"@id":"%s","name":"%s","description":"%s","additionalType":"%s","x-matonto-role":"%s"%s}',
        types, esc(uri), esc(e.label or name), esc(e.formula or ""), esc(e.category or ""), esc(role), authority_str
      ))
    else
      table.insert(unmatched, name)
    end
  end

  -- 3b. CiTO 关系映射：被引实体名 → 三元组（citing=本文档，cited=被引实体，type=CiTO 类型）
  local citems, cite_unmatched, cite_unmatched_seen = {}, {}, {}
  for _, c in ipairs(cites_found) do
    local name, ct = c.name, c.ctype
    local e = entities[name]
    if e then
      local uri = (e.uri and e.uri ~= "") and e.uri or (baseURI .. (e.id or name))
      local cto = CITO_TYPE[ct] or DEFAULT_CITE_TYPE
      table.insert(citems, string.format(
        '    {"@type":["cito:Citation"],"cito:hasCitationType":"cito:%s","cito:hasCitedEntity":{"@id":"%s","name":"%s"},"name":"%s"}',
        esc(cto), esc(uri), esc(e.label or name), esc(e.label or name)
      ))
    else
      if not cite_unmatched_seen[name] then
        cite_unmatched_seen[name] = true
        table.insert(cite_unmatched, name)
      end
    end
  end

  -- 4. 三重校验闸门 → stderr 警告
  if #unmatched > 0 then
    io.stderr:write("[matonto] 警告: 以下实体未在本体索引中找到，需人工消歧: "
      .. table.concat(unmatched, ", ") .. "\n")
  end
  if #cite_unmatched > 0 then
    io.stderr:write("[matonto] 警告: 以下被引实体未在本体索引中找到（CiTO 关系无法锚定 URI）: "
      .. table.concat(cite_unmatched, ", ") .. "\n")
  end
  if next(conflicts) then
    local msgs = {}
    for name, pair in pairs(conflicts) do
      msgs[#msgs + 1] = name .. "（" .. pair[1] .. " vs " .. pair[2] .. "）"
    end
    io.stderr:write("[matonto] 警告: 以下实体被标注为不一致的角色: " .. table.concat(msgs, ", ") .. "\n")
  end
  if #role_mismatch > 0 then
    io.stderr:write("[matonto] 警告: 以下实体标注角色与索引声明不一致: "
      .. table.concat(role_mismatch, ", ") .. "\n")
  end

  -- 5. 生成 JSON-LD 语义层（实体 + CiTO 引文三元组合并进 @graph）
  local graph_parts = {}
  for _, it in ipairs(items) do table.insert(graph_parts, it) end
  for _, ct in ipairs(citems) do table.insert(graph_parts, ct) end
  local graph = (#graph_parts > 0) and table.concat(graph_parts, ",\n") or ""
  local jsonld = '{\n  "@context":{"schema":"https://schema.org/","cito":"'
    .. CITO_NS .. '","skos":"http://www.w3.org/2004/02/skos/core#"},'
    .. '\n  "x-matonto-index":"'
    .. esc(idx_name) .. '",\n  "x-matonto-format":"' .. esc(index.format or "unknown") .. '",\n  "@graph":[\n'
    .. graph .. "\n  ]\n}"
  table.insert(doc.blocks, pandoc.RawBlock("html",
    '<script type="application/ld+json">\n' .. jsonld .. "\n</script>"))

  return doc
end
