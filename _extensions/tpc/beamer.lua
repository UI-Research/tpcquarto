-- Pandoc/Quarto Lua filter for TPC beamer slides. It gives the PDF the same layout classes as the RevealJS template.

local ext_dir = quarto.utils.resolve_path("."):gsub("\\", "/"):gsub("/%.?$", "") .. "/"

local box_environments = {
  ["box-teal"] = "tpcboxteal",
  ["box-deepblue"] = "tpcboxdeepblue",
  ["box-light"] = "tpcboxlight",
  ["note-box"] = "tpcnotebox",
}

local function latex(text)
  return pandoc.RawBlock("latex", text)
end

local function write_latex(blocks)
  return pandoc.write(pandoc.Pandoc(blocks), "latex"):gsub("%s+$", "")
end

function Meta(meta)
  local header_path = quarto.utils.resolve_path("beamer-header.tex")
  local header_file = io.open(header_path, "r")
  local header = header_file:read("a")
  header_file:close()
  local includes = meta["header-includes"] or pandoc.List()
  if includes.t ~= "List" then includes = pandoc.List({ includes }) end
  local scale = meta.smaller and "\\def\\tpcscale{0.7}\n" or ""
  local note = meta["frontmatter"] and ("\\def\\tpcfrontmatter{" .. write_latex({ pandoc.Plain(meta["frontmatter"]) }) .. "}\n") or ""
  includes:insert(1, pandoc.MetaBlocks({ latex("\\def\\tpcextdir{" .. ext_dir .. "}\n" .. scale .. note .. header) }))
  meta["header-includes"] = includes
  return meta
end

function Header(el)
  if el.level == 2 and el.classes:includes("section-slide") then
    local options = el.attributes["frameoptions"]
    el.attributes["frameoptions"] = options and (options .. ",tpcsection") or "tpcsection"
    return { el, latex("\\tpcsectionheading") }
  end
end

function Div(el)
  if el.classes:includes("two-col") then
    el.classes = pandoc.List({ "columns" })
    el.attributes["totalwidth"] = "\\textwidth"
    return el
  end

  if el.classes:includes("col") then
    el.classes = pandoc.List({ "column" })
    el.attributes["width"] = "48%"
    return el
  end

  for class, environment in pairs(box_environments) do
    if el.classes:includes(class) then
      local blocks = pandoc.List({ latex("\\begin{" .. environment .. "}") })
      blocks:extend(el.content)
      blocks:insert(latex("\\end{" .. environment .. "}"))
      return blocks
    end
  end

  if el.classes:includes("figure-label") then
    local content = el.content:walk({ Str = function(s) return pandoc.Str(pandoc.text.upper(s.text)) end })
    local blocks = pandoc.List({ latex("\\begin{tpcfigurelabel}") })
    blocks:extend(content)
    blocks:insert(latex("\\end{tpcfigurelabel}"))
    return blocks
  end
end

-- Pandoc's longtable output cannot draw a rule under every row, so tables are written out here to match the RevealJS style.
function Table(tbl)
  local simple = pandoc.utils.to_simple_table(tbl)
  local column_count = #simple.aligns
  local align_letters = { AlignRight = ">{\\raggedleft\\arraybackslash}X", AlignCenter = ">{\\centering\\arraybackslash}X" }
  local column_spec = ""
  for _, align in ipairs(simple.aligns) do
    column_spec = column_spec .. (align_letters[align] or ">{\\raggedright\\arraybackslash}X")
  end

  local function write_row(cells, is_header)
    local texts = {}
    for i = 1, column_count do
      local text = write_latex(cells[i] or {})
      if is_header then text = "\\textcolor{tpcdeepblue}{\\textbf{" .. text .. "}}" end
      texts[i] = text
    end
    return table.concat(texts, " & ") .. " \\\\[0.6ex]"
  end

  local lines = {
    "{\\tpcsize{10.3}{12.5}\\setlength{\\tabcolsep}{1.2mm}\\renewcommand{\\arraystretch}{1.35}",
    "\\begin{tabularx}{\\textwidth}{" .. column_spec .. "}",
  }
  if #simple.headers > 0 then
    table.insert(lines, write_row(simple.headers, true))
    table.insert(lines, "\\tpcheadrule")
  end
  for i, row in ipairs(simple.rows) do
    table.insert(lines, write_row(row, false))
    if i < #simple.rows then table.insert(lines, "\\tpcrowrule") end
  end
  table.insert(lines, "\\end{tabularx}\\par}")
  return latex(table.concat(lines, "\n"))
end

return {
  { Meta = Meta, Header = Header, Div = Div, Table = Table },
}
