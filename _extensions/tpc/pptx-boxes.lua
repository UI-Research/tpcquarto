-- Turns .box-teal, .box-deepblue, .box-light and .note-box divs into
-- shaded PowerPoint rectangles (pptx has no CSS).

local styles = {
  ["box-teal"]     = { fill = "0195B8", text = "FFFFFF", bar = nil },
  ["box-deepblue"] = { fill = "185387", text = "FFFFFF", bar = nil },
  ["box-light"]    = { fill = "DDEBF1", text = "1F2A30", bar = "9FC6D4" },
  ["note-box"]     = { fill = "F2F2F2", text = "475960", bar = "C3C5C7", small = true },
}

local X, W = 342900, 8458200
local BODY_TOP, LINE = 1369219, 380000
local BOX_H, GAP, NOTE_Y, NOTE_H = 650000, 150000, 4050000, 550000

local function esc(s)
  return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function runs(inlines, color, size)
  local out = {}
  local function walk(list, b, i)
    for _, el in ipairs(list) do
      if el.t == "Str" or el.t == "Space" or el.t == "SoftBreak" then
        local txt = el.t == "Str" and el.text or " "
        out[#out + 1] = string.format(
          '<a:r><a:rPr lang="en-US" sz="%d"%s%s><a:solidFill><a:srgbClr val="%s"/></a:solidFill></a:rPr><a:t>%s</a:t></a:r>',
          size, b and ' b="1"' or "", i and ' i="1"' or "", color, esc(txt))
      elseif el.t == "Strong" then walk(el.content, true, i)
      elseif el.t == "Emph" then walk(el.content, b, true)
      elseif el.content then walk(el.content, b, i)
      end
    end
  end
  walk(inlines, false, false)
  return table.concat(out)
end

local function style_of(el)
  if el.t ~= "Div" then return nil end
  for cls, s in pairs(styles) do
    if el.classes:includes(cls) then return s end
  end
end

local counter = 0

function Pandoc(doc)
  local blocks, stack, before = {}, 0, 0
  for _, blk in ipairs(doc.blocks) do
    if blk.t == "Header" then
      stack, before = 0, 0
      blocks[#blocks + 1] = blk
    else
      local s = style_of(blk)
      if not s then
        if blk.t ~= "HorizontalRule" then before = before + 1 end
        blocks[#blocks + 1] = blk
      else
        counter = counter + 1
        local y, h
        if s.small then
          y, h = NOTE_Y, NOTE_H
        else
          y = BODY_TOP + before * LINE + stack * (BOX_H + GAP)
          h = BOX_H
          stack = stack + 1
        end
        local size = s.small and 1200 or 1600
        local paras = {}
        for _, inner in ipairs(blk.content) do
          if inner.t == "Para" or inner.t == "Plain" then
            paras[#paras + 1] = '<a:p><a:pPr algn="l"/>' ..
              runs(inner.content, s.text, size) .. '</a:p>'
          end
        end
        local xml = string.format(
          '<p:sp><p:nvSpPr><p:cNvPr id="%d" name="Callout %d"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr>' ..
          '<p:spPr><a:xfrm><a:off x="%d" y="%d"/><a:ext cx="%d" cy="%d"/></a:xfrm>' ..
          '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>' ..
          '<a:solidFill><a:srgbClr val="%s"/></a:solidFill>%s</p:spPr>' ..
          '<p:txBody><a:bodyPr wrap="square" lIns="182880" rIns="182880" tIns="91440" bIns="91440" anchor="ctr"><a:noAutofit/></a:bodyPr><a:lstStyle/>%s</p:txBody></p:sp>',
          1000 + counter, counter, X, y, W, h, s.fill,
          s.bar and ('<a:ln w="19050"><a:solidFill><a:srgbClr val="' .. s.bar .. '"/></a:solidFill></a:ln>') or "<a:ln><a:noFill/></a:ln>",
          table.concat(paras))
        blocks[#blocks + 1] = pandoc.RawBlock("openxml", xml)
      end
    end
  end
  doc.blocks = blocks
  return doc
end
