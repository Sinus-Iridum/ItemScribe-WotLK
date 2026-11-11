-- ==========================================================================
-- ItemScribe_GUI.lua
-- Profile-wide Notes Manager + Config (Wrath-safe)
-- Version 5.48.008
-- ==========================================================================

local API = ItemScribeAPI
local GUI = { frame=nil, selected = { itemID=nil, index=nil }, rows = {}, scroll=nil }
local RefreshList
local RefreshProfiles

local IS_DEFAULT_WIDTH  = 640
local IS_DEFAULT_HEIGHT = 520
local IS_MIN_HEIGHT     = 420
local IS_MAX_HEIGHT     = 820

local function IS_ClampHeight(h)
    h = tonumber(h) or IS_DEFAULT_HEIGHT
    if h < IS_MIN_HEIGHT then h = IS_MIN_HEIGHT end
    if h > IS_MAX_HEIGHT then h = IS_MAX_HEIGHT end
    return h
end

local function GetCheckTextRegion(cb)
    local name = cb:GetName()
    if name and _G[name.."Text"] then
        return _G[name.."Text"]
    else
        local t = cb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        return t
    end
end

local function IS_CreateStyledEditBox(parent, name, width, height, multiline)
    local eb = CreateFrame("EditBox", name, parent)
    eb:SetSize(width or 100, height or 20)
    eb:SetAutoFocus(false)
    eb:SetFontObject(GameFontHighlightSmall)
    eb:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    eb:SetBackdropColor(0, 0, 0, 0.88)
    eb:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.95)
    if eb.SetTextInsets then
        if multiline then
            eb:SetTextInsets(7, 7, 6, 6)
        else
            eb:SetTextInsets(7, 7, 0, 0)
        end
    end
    if eb.SetJustifyH then eb:SetJustifyH("LEFT") end
    if multiline then
        eb:SetMultiLine(true)
        if eb.SetJustifyV then eb:SetJustifyV("TOP") end
    else
        eb:SetMultiLine(false)
        if eb.SetJustifyV then eb:SetJustifyV("MIDDLE") end
    end
    return eb
end

local function IS_GetOption(name, defaultValue)
    if not ItemScribeDB then return defaultValue end
    ItemScribeDB.options = ItemScribeDB.options or {}
    if ItemScribeDB.options[name] == nil then
        ItemScribeDB.options[name] = defaultValue
    end
    return ItemScribeDB.options[name]
end

local function IS_AddTooltip(frame, text)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local IS_RESIZE_HANDLE_STYLES = {
    { key="dots",       label="1. Small grip dots",              shape="dots",        width=58, height=14, x=0, y=10, bg={0,0,0,0.55},       border={0.58,0.58,0.48,0.95}, hoverBorder={0.95,0.82,0.35,1.00}, tooltip="Small dot grip. Drag vertically to resize ItemScribe." },
    { key="arrow",      label="2. Double-arrow icon",            shape="doubleArrow", width=28, height=24, x=0, y=10, bg={0.02,0.02,0.02,0.75}, border={0.78,0.68,0.38,1.00}, hoverBorder={1.00,0.86,0.30,1.00}, tooltip="Double-arrow resize marker. Drag vertically to resize ItemScribe." },
    { key="bar",        label="3. Tiny handle bar",              shape="bar",         width=76, height=12, x=0, y=10, bg={0,0,0,0.55},       border={0.55,0.55,0.55,0.90}, hoverBorder={0.95,0.82,0.35,1.00}, tooltip="Tiny horizontal grip bar. Drag vertically to resize ItemScribe." },
    { key="hoverText",  label="4. Hover text only",              shape="hoverText",   width=94, height=16, x=0, y=10, bg={0,0,0,0.20},       border={0.35,0.35,0.35,0.35}, hoverBg={0,0,0,0.82}, hoverBorder={0.95,0.82,0.35,1.00}, tooltip="Hover-only resize hint. Drag vertically to resize ItemScribe." },
    { key="metalTab",   label="5. Small metal tab",              shape="metalTab",    width=98, height=16, x=0, y=10, bg={0.18,0.16,0.12,0.88}, border={0.78,0.69,0.42,1.00}, hoverBorder={1.00,0.84,0.30,1.00}, tooltip="Small metal tab. Drag vertically to resize ItemScribe." },
    { key="lines",      label="6. Three horizontal lines",       shape="lines",       width=74, height=16, x=0, y=10, bg={0,0,0,0.58},       border={0.62,0.58,0.42,0.95}, hoverBorder={1.00,0.84,0.30,1.00}, tooltip="Three-line resize grip. Drag vertically to resize ItemScribe." },
    { key="arrowGrip",  label="7. Vertical arrows with grip",    shape="arrowGrip",   width=48, height=24, x=0, y=10, bg={0.02,0.02,0.02,0.76}, border={0.78,0.68,0.38,1.00}, hoverBorder={1.00,0.86,0.30,1.00}, tooltip="Arrow grip with side dots. Drag vertically to resize ItemScribe." },
    { key="miniButton", label="8. Bottom-center mini button",    shape="miniButton",  width=30, height=24, x=0, y=10, bg={0.03,0.03,0.03,0.92}, border={0.80,0.72,0.48,1.00}, hoverBorder={1.00,0.86,0.30,1.00}, tooltip="Mini resize button. Drag vertically to resize ItemScribe." },
    { key="hoverGlow",  label="9. Tooltip + highlight on hover", shape="hoverGlow",   width=92, height=14, x=0, y=10, bg={0,0,0,0.25},       border={0.42,0.42,0.34,0.55}, hoverBg={0.12,0.10,0.02,0.88}, hoverBorder={1.00,0.86,0.24,1.00}, glow=true, tooltip="Drag to resize ItemScribe vertically." },
    { key="notch",      label="10. Pull notch",                  shape="notch",       width=72, height=12, x=0, y=10, bg={0,0,0,0.50},       border={0.70,0.62,0.38,0.95}, hoverBorder={1.00,0.84,0.30,1.00}, tooltip="Pull notch. Drag vertically to resize ItemScribe." },
}

local IS_RESIZE_HANDLE_STYLE_MAP = {}
for _, style in ipairs(IS_RESIZE_HANDLE_STYLES) do
    IS_RESIZE_HANDLE_STYLE_MAP[style.key] = style
end

local function IS_GetResizeHandleStyleKey()
    local key = IS_GetOption("resizeHandleStyle", "dots")
    if not IS_RESIZE_HANDLE_STYLE_MAP[key] then key = "dots" end
    return key
end

local function IS_GetResizeHandleStyleLabel(key)
    local style = IS_RESIZE_HANDLE_STYLE_MAP[key or IS_GetResizeHandleStyleKey()] or IS_RESIZE_HANDLE_STYLE_MAP["dots"]
    return style.label or "1. Small grip dots"
end

local function IS_ClearResizeHandleDecos(h)
    if not h then return end
    h._resizeDecoIndex = 0
    if h._resizeDecos then
        for _, slot in ipairs(h._resizeDecos) do
            if slot.obj then slot.obj:Hide() end
        end
    end
    if h.text then
        h.text:ClearAllPoints()
        h.text:SetPoint("CENTER", h, "CENTER", 0, 0)
        h.text:SetText("")
        h.text:SetTextColor(1, 0.82, 0.18, 1)
        h.text:Show()
    end
end

local function IS_GetResizeDeco(h, kind)
    h._resizeDecos = h._resizeDecos or {}
    h._resizeDecoIndex = (h._resizeDecoIndex or 0) + 1
    local idx = h._resizeDecoIndex
    local slot = h._resizeDecos[idx]
    if (not slot) or slot.kind ~= kind then
        local obj
        if kind == "text" then
            obj = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        else
            obj = h:CreateTexture(nil, "OVERLAY")
            obj:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
        end
        slot = { kind=kind, obj=obj }
        h._resizeDecos[idx] = slot
    end
    local obj = slot.obj
    obj:ClearAllPoints()
    obj:Show()
    return obj
end

local function IS_SetResizeHandleBackdrop(h, style, hovering)
    local bg = (hovering and style.hoverBg) or style.bg or {0,0,0,0.55}
    local border = (hovering and style.hoverBorder) or style.border or {0.55,0.55,0.55,0.9}
    if h.SetBackdropColor then h:SetBackdropColor(bg[1] or 0, bg[2] or 0, bg[3] or 0, bg[4] or 0.55) end
    if h.SetBackdropBorderColor then h:SetBackdropBorderColor(border[1] or 0.55, border[2] or 0.55, border[3] or 0.55, border[4] or 0.9) end
end

local function IS_AddResizeBar(h, y, w, alpha)
    local bar = IS_GetResizeDeco(h, "texture")
    bar:SetPoint("CENTER", h, "CENTER", 0, y or 0)
    bar:SetSize(w or 42, 2)
    bar:SetVertexColor(0.95, 0.80, 0.30, alpha or 0.85)
    return bar
end

local function IS_AddResizeText(h, text, x, y, r, g, b, a)
    local t = IS_GetResizeDeco(h, "text")
    t:SetPoint("CENTER", h, "CENTER", x or 0, y or 0)
    t:SetText(text or "")
    t:SetTextColor(r or 1, g or 0.82, b or 0.18, a or 1)
    return t
end

local function IS_BuildResizeHandleVisual(style, hovering)
    local h = GUI.resizeHandle
    if not h then return end
    IS_ClearResizeHandleDecos(h)
    IS_SetResizeHandleBackdrop(h, style, hovering)
    if h.glow then
        if (hovering and style.glow) then h.glow:Show() else h.glow:Hide() end
    end

    local shape = style.shape or style.key
    if shape == "dots" then
        IS_AddResizeText(h, "...", 0, -1, 1, 0.82, 0.18, 1)
    elseif shape == "doubleArrow" then
        IS_AddResizeText(h, "^", 0, 5, 1, 0.82, 0.18, 1)
        IS_AddResizeText(h, "v", 0, -6, 1, 0.82, 0.18, 1)
        IS_AddResizeBar(h, 0, 12, 0.45)
    elseif shape == "bar" then
        IS_AddResizeBar(h, 0, 44, hovering and 1 or 0.78)
    elseif shape == "hoverText" then
        if hovering then
            IS_AddResizeText(h, "drag resize", 0, 0, 1, 0.82, 0.18, 1)
        else
            IS_AddResizeBar(h, 0, 28, 0.22)
        end
    elseif shape == "metalTab" then
        IS_AddResizeBar(h, 3, 70, 0.30)
        IS_AddResizeBar(h, -3, 62, 0.45)
        IS_AddResizeText(h, "", 0, 0)
        local left = IS_GetResizeDeco(h, "texture")
        left:SetPoint("LEFT", h, "LEFT", 7, 0)
        left:SetSize(10, 8)
        left:SetVertexColor(0.95, 0.80, 0.35, 0.20)
        local right = IS_GetResizeDeco(h, "texture")
        right:SetPoint("RIGHT", h, "RIGHT", -7, 0)
        right:SetSize(10, 8)
        right:SetVertexColor(0.95, 0.80, 0.35, 0.20)
    elseif shape == "lines" then
        IS_AddResizeBar(h, 4, 32, hovering and 1 or 0.82)
        IS_AddResizeBar(h, 0, 32, hovering and 1 or 0.82)
        IS_AddResizeBar(h, -4, 32, hovering and 1 or 0.82)
    elseif shape == "arrowGrip" then
        IS_AddResizeText(h, "^", 0, 6, 1, 0.82, 0.18, 1)
        IS_AddResizeText(h, "v", 0, -7, 1, 0.82, 0.18, 1)
        IS_AddResizeText(h, ".", -15, 0, 0.95, 0.80, 0.30, 0.9)
        IS_AddResizeText(h, ".", 15, 0, 0.95, 0.80, 0.30, 0.9)
    elseif shape == "miniButton" then
        local inner = IS_GetResizeDeco(h, "texture")
        inner:SetPoint("CENTER", h, "CENTER", 0, 0)
        inner:SetSize(18, 15)
        inner:SetVertexColor(0.18, 0.16, 0.12, 0.72)
        IS_AddResizeText(h, "^", 0, 4, 1, 0.82, 0.18, 1)
        IS_AddResizeText(h, "v", 0, -6, 1, 0.82, 0.18, 1)
    elseif shape == "hoverGlow" then
        if hovering then
            IS_AddResizeBar(h, 0, 58, 1)
            IS_AddResizeText(h, "resize", 0, 0, 1, 0.88, 0.25, 1)
        else
            IS_AddResizeBar(h, 0, 44, 0.28)
        end
    elseif shape == "notch" then
        IS_AddResizeText(h, "v", 0, -1, 1, 0.82, 0.18, hovering and 1 or 0.75)
        IS_AddResizeBar(h, 4, 45, 0.25)
        local l = IS_GetResizeDeco(h, "texture")
        l:SetPoint("RIGHT", h, "CENTER", -9, 0)
        l:SetSize(18, 2)
        l:SetVertexColor(0.95, 0.80, 0.30, 0.30)
        local r = IS_GetResizeDeco(h, "texture")
        r:SetPoint("LEFT", h, "CENTER", 9, 0)
        r:SetSize(18, 2)
        r:SetVertexColor(0.95, 0.80, 0.30, 0.30)
    else
        IS_AddResizeText(h, "...", 0, -1, 1, 0.82, 0.18, 1)
    end
end

local function IS_ApplyResizeHandleStyle()
    if not (GUI.frame and GUI.resizeHandle) then return end
    local style = IS_RESIZE_HANDLE_STYLE_MAP[IS_GetResizeHandleStyleKey()] or IS_RESIZE_HANDLE_STYLE_MAP["dots"]
    local h = GUI.resizeHandle

    h:ClearAllPoints()
    h:SetPoint("BOTTOM", GUI.frame, "BOTTOM", style.x or 0, style.y or 10)
    h:SetSize(style.width or 86, style.height or 12)
    IS_BuildResizeHandleVisual(style, false)

    h:SetScript("OnEnter", function(self)
        IS_BuildResizeHandleVisual(style, true)
        if IS_GetOption("resizeHandleTooltip", true) ~= false then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(style.tooltip or "Drag to resize ItemScribe vertically.", 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    h:SetScript("OnLeave", function(self)
        IS_BuildResizeHandleVisual(style, false)
        GameTooltip:Hide()
    end)
end


local function IS_SaveWindowSize()
    if not (GUI.frame and ItemScribeDB and ItemScribeDB.options) then return end
    ItemScribeDB.options.guiHeight = IS_ClampHeight(GUI.frame:GetHeight())
end

local function IS_SaveWindowPosition()
    if not (GUI.frame and ItemScribeDB and ItemScribeDB.options) then return end
    local x, y = GUI.frame:GetLeft(), GUI.frame:GetTop()
    ItemScribeDB.options.guiPos = { x = x, y = y }
end

local function IS_SetWindowHeightKeepingTop(frame, height, left, top)
    if not frame then return end
    height = IS_ClampHeight(height)
    left = left or frame:GetLeft()
    top = top or frame:GetTop()
    frame:ClearAllPoints()
    frame:SetHeight(height)
    if left and top then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    else
        frame:SetPoint("CENTER")
    end
end

local function IS_UpdateResizeHandle()
    if not GUI.frame then return end
    local enabled = IS_GetOption("windowResizeHandle", true) ~= false

    if GUI.frame.SetResizable then GUI.frame:SetResizable(enabled) end
    if GUI.frame.SetMinResize then GUI.frame:SetMinResize(IS_DEFAULT_WIDTH, IS_MIN_HEIGHT) end
    if GUI.frame.SetMaxResize then GUI.frame:SetMaxResize(IS_DEFAULT_WIDTH, IS_MAX_HEIGHT) end

    if GUI.resizeHandle then
        IS_ApplyResizeHandleStyle()
        if enabled then GUI.resizeHandle:Show() else GUI.resizeHandle:Hide() end
    end
end


local function IS_StartWindowDrag(self)
    if IS_GetOption("lockWindowPosition", false) == true then return end
    if self.StartMoving then self:StartMoving() end
end

local function IS_ResetWindowSize()
    if not GUI.frame then return end
    GUI.frame:SetSize(IS_DEFAULT_WIDTH, IS_DEFAULT_HEIGHT)
    if ItemScribeDB and ItemScribeDB.options then
        ItemScribeDB.options.guiHeight = IS_DEFAULT_HEIGHT
    end
    RefreshList()
end

local function IS_GetListDisplayCount()
    local panelHeight = (GUI.notesPanel and GUI.notesPanel:GetHeight()) or (IS_DEFAULT_HEIGHT - 66)
    local bottomReserve = GUI.editorOpen and 200 or 64
    local count = math.floor((panelHeight - 82 - bottomReserve) / 20)
    if count < 4 then count = 4 end
    if #GUI.rows > 0 and count > #GUI.rows then count = #GUI.rows end
    return count
end

local function IS_ApplySearchLayout()
    if not (GUI.notesPanel and GUI.searchLabel and GUI.searchBox and GUI.clearSearch) then return end

    GUI.searchLabel:ClearAllPoints()
    GUI.searchBox:ClearAllPoints()
    GUI.clearSearch:ClearAllPoints()

    if IS_GetOption("centerSearch", true) ~= false then
        GUI.searchLabel:SetPoint("TOPLEFT", GUI.notesPanel, "TOPLEFT", 78, -42)
        GUI.searchBox:SetWidth(380)
    else
        GUI.searchLabel:SetPoint("TOPLEFT", GUI.notesPanel, "TOPLEFT", 12, -42)
        GUI.searchBox:SetWidth(430)
    end

    GUI.searchBox:SetPoint("LEFT", GUI.searchLabel, "RIGHT", 8, 0)
    GUI.clearSearch:SetPoint("LEFT", GUI.searchBox, "RIGHT", 6, 0)
end

local GUI_NOTE_WRAP_CHARS = 42

local function IS_LowerSafe(s)
    if s == nil then return "" end
    return string.lower(tostring(s))
end

local function IS_WrapTextByChars(text, limit)
    text = tostring(text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
    limit = tonumber(limit) or GUI_NOTE_WRAP_CHARS
    if limit < 10 then limit = 10 end
    local out = {}
    for part in (text.."\n"):gmatch("(.-)\n") do
        for _, line in ipairs(API.UTF8WrapLine(part, limit)) do table.insert(out, line) end
    end
    return out
end


local IS_GetItemName

local function IS_EscapeExportText(s)
    s = tostring(s or "")
    s = string.gsub(s, "\\", "\\\\")
    s = string.gsub(s, "\r\n", "\n")
    s = string.gsub(s, "\r", "\n")
    s = string.gsub(s, "\n", "\\n")
    s = string.gsub(s, "%[", "\\[")
    s = string.gsub(s, "%]", "\\]")
    return s
end

local function IS_AddWrappedExportLine(out, prefix, text, contPrefix, width)
    text = tostring(text or "")
    prefix = prefix or ""
    contPrefix = contPrefix or "  "
    width = tonumber(width) or 72

    local first = true
    while string.len(text) > 0 do
        local pfx = first and prefix or contPrefix
        local max = width - API.UTF8Length(pfx)
        if max < 12 then max = 12 end
        if API.UTF8Length(text) <= max then
            table.insert(out, pfx..text)
            return
        end

        local cut = #API.UTF8Sub(text, 1, max)
        -- Keep an escaped backslash/newline/bracket token together at the boundary.
        local slashCount, scan = 0, cut
        while scan > 0 and string.sub(text, scan, scan) == "\\" do slashCount = slashCount + 1; scan = scan - 1 end
        if slashCount % 2 == 1 then cut = cut - 1 end
        table.insert(out, pfx..string.sub(text, 1, cut))
        text = string.sub(text, cut + 1)
        first = false
    end

    if first then
        table.insert(out, prefix)
    end
end

local function IS_UnescapeExportText(s)
    return (tostring(s or ""):gsub("\\(.)", function(ch)
        if ch == "n" then return "\n" end
        if ch == "\\" or ch == "[" or ch == "]" then return ch end
        return "\\"..ch
    end))
end

local function IS_SplitExportCategory(text)
    if text:sub(1, 1) ~= "[" then return nil, text end
    local i = 2
    while i <= #text do
        local ch = text:sub(i, i)
        if ch == "\\" then
            i = i + 2
        elseif ch == "]" then
            return IS_UnescapeExportText(text:sub(2, i - 1)), (text:sub(i + 1):gsub("^ ", "", 1))
        else
            i = i + 1
        end
    end
    return nil, text
end

local function IS_BuildExportText()
    local profileName = API.ActiveProfileName()
    local notes = API.GetAllNotes()
    local ids = {}
    local names = {}

    for id, list in pairs(notes) do
        if type(list) == "table" and #list > 0 then
            local key = tostring(id)
            table.insert(ids, key)
            names[key] = IS_GetItemName(key)
        end
    end

    table.sort(ids, function(a, b)
        local an = IS_LowerSafe(names[a] or a)
        local bn = IS_LowerSafe(names[b] or b)
        if an == bn then return tostring(a) < tostring(b) end
        return an < bn
    end)

    local out = {}
    table.insert(out, "# ItemScribe Export v3")
    table.insert(out, "# Profile: "..IS_EscapeExportText(profileName))
    table.insert(out, "# Import mode: appends notes into the active profile")
    local categoryNames = {}
    for name in pairs(API.GetCategories()) do table.insert(categoryNames, name) end
    table.sort(categoryNames)
    for _, name in ipairs(categoryNames) do
        local r, green, b = API.GetCategoryColor(name)
        table.insert(out, ("# Category: [%s] %.17g %.17g %.17g"):format(IS_EscapeExportText(name), r, green, b))
    end
    table.insert(out, "")

    for _, id in ipairs(ids) do
        table.insert(out, "[item:"..id.."] "..IS_EscapeExportText(names[id] or id))
        for _, note in ipairs(notes[id]) do
            local noteText = (API.GetNoteText and API.GetNoteText(note)) or tostring(note or "")
            local category = API.GetNoteCategory and API.GetNoteCategory(note) or nil
            local prefix = "- "
            if category then
                prefix = "- ["..IS_EscapeExportText(category).."] "
            end
            IS_AddWrappedExportLine(out, prefix, IS_EscapeExportText(noteText), "  ", 72)
        end
        table.insert(out, "")
    end

    return table.concat(out, "\n")
end

local function IS_ImportTextIntoActiveProfile(text)
    text = tostring(text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
    if text == "" then return 0, 0 end
    local notes = API.CurrentNotes()
    local prof = ItemScribeDB.profiles[API.ActiveProfileName()]
    local currentID, pendingCategory, pendingParts
    local imported, items = 0, {}
    local function FlushNote()
        if pendingParts and currentID then
            -- Reassemble escaped fragments before decoding: a wrap may split \\n or \\\\.
            local note = IS_UnescapeExportText(table.concat(pendingParts))
            if note ~= "" then
                if pendingCategory then API.EnsureCategory(pendingCategory) end
                notes[currentID] = notes[currentID] or {}
                table.insert(notes[currentID], API.MakeNoteValue(note, pendingCategory))
                prof.edited[currentID] = (time and time()) or 0
                imported = imported + 1
                items[currentID] = true
            end
        end
        pendingParts, pendingCategory = nil, nil
    end
    for line in (text.."\n"):gmatch("(.-)\n") do
        local id = line:match("^%[item:(%d+)%]") or line:match("^item:(%d+)")
        local categoryDefinition = line:match("^# Category: (.*)$")
        if id then
            FlushNote()
            currentID = id
        elseif categoryDefinition then
            FlushNote()
            local name, rgb = IS_SplitExportCategory(categoryDefinition)
            if name then
                local r, green, b = rgb:match("^(%S+)%s+(%S+)%s+(%S+)$")
                r, green, b = API.ParseColorParts(r, green, b)
                if r then API.EnsureCategory(name, r, green, b) end
            end
        else
            local note = line:match("^%- (.*)$")
            local continuation = line:match("^  (.*)$")
            if note and currentID then
                FlushNote()
                local category, body = IS_SplitExportCategory(note)
                -- Empty note markers must not attach continuation text to the prior note.
                if body ~= "" then pendingCategory, pendingParts = category, { body } end
            elseif continuation and pendingParts then
                table.insert(pendingParts, continuation)
            else
                FlushNote()
            end
        end
    end
    FlushNote()
    local itemCount = 0
    for _ in pairs(items) do itemCount = itemCount + 1 end
    API.NotifyNotesChanged()
    return imported, itemCount
end

local function IS_ResizeImportExportBox()
    if not (GUI.importExportBox and GUI.importExportScroll) then return end

    local sw = (GUI.importExportScroll.GetWidth and GUI.importExportScroll:GetWidth()) or 560
    local sh = (GUI.importExportScroll.GetHeight and GUI.importExportScroll:GetHeight()) or 300
    local lines = (GUI.importExportBox.GetNumLines and GUI.importExportBox:GetNumLines()) or 1

    -- Leave room for the UIPanelScrollFrame scrollbar, but make the edit area
    -- visually fill its own scroll box instead of looking like a smaller grey panel.
    local newW = math.max(120, sw - 22)
    local newH = math.max(sh, (lines * 13) + 22)

    if math.abs(newW - (GUI.importExportBox:GetWidth() or 0)) > 2 then
        GUI.importExportBox:SetWidth(newW)
    end
    if math.abs(newH - (GUI.importExportBox:GetHeight() or 0)) > 2 then
        GUI.importExportBox:SetHeight(newH)
    end
    if GUI.importExportScroll.UpdateScrollChildRect then
        GUI.importExportScroll:UpdateScrollChildRect()
    end
end

local function IS_SetImportExportText(text)
    if GUI.importExportBox then
        GUI.importExportBox:SetText(text or "")
        GUI.importExportBox:SetCursorPosition(0)
        GUI.importExportBox:ClearFocus()
        -- Do not auto-highlight export text. Auto-select created the big grey
        -- selection block that looked like the text box was not fitting itself.
        IS_ResizeImportExportBox()
    end
end


function IS_GetItemName(id)
    return GetItemInfo(tonumber(id)) or tostring(id)
end

local function IS_GetQualityHex(id)
    local _, _, quality = GetItemInfo(tonumber(id))
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
    local hex = color and color.hex
    -- Wrath's global table omits quality 7. Ask the client for missing entries.
    if not hex and GetItemQualityColor then
        local r, green, b
        r, green, b, hex = GetItemQualityColor(quality or 1)
        if not hex and r and green and b then color = { r = r, g = green, b = b } end
    end
    if type(hex) == "string" then
        if hex:match("^|c%x%x%x%x%x%x%x%x$") then return hex end
        if hex:match("^%x%x%x%x%x%x%x%x$") then return "|c"..hex end
    end
    if color and color.r and color.g and color.b then
        return ("|cff%02x%02x%02x"):format(
            math.floor(math.max(0, math.min(1, color.r)) * 255 + 0.5),
            math.floor(math.max(0, math.min(1, color.g)) * 255 + 0.5),
            math.floor(math.max(0, math.min(1, color.b)) * 255 + 0.5))
    end
    return "|cffffffff"
end

local function IS_CategoriesEnabled()
    return IS_GetOption("categoriesEnabled", true) ~= false
end

local function IS_TooltipCategoriesEnabled()
    return IS_GetOption("showTooltipCategories", true) ~= false
end

local function IS_GetNoteText(note)
    if API.GetNoteText then return API.GetNoteText(note) end
    if type(note) == "table" then return tostring(note.text or "") end
    return tostring(note or "")
end

local function IS_GetNoteCategory(note)
    if API.GetNoteCategory then return API.GetNoteCategory(note) end
    if type(note) == "table" and note.category and note.category ~= "" and note.category ~= "Uncategorized" then return note.category end
    return nil
end

local function IS_GetCategoryKey(note)
    return IS_GetNoteCategory(note) or "Uncategorized"
end

local function IS_GetCategoryColorCode(category)
    if API.GetCategoryColorCode then return API.GetCategoryColorCode(category) end
    return "|cffffd100"
end

local function IS_GetSortedCategoryNames(includeUncategorized)
    local names = {}
    if includeUncategorized ~= false then table.insert(names, "Uncategorized") end
    local seen = { ["Uncategorized"] = true }
    local cats = API.GetCategories and API.GetCategories() or {}
    for name, _ in pairs(cats) do
        if name ~= "Uncategorized" and not seen[name] then
            table.insert(names, tostring(name))
            seen[name] = true
        end
    end
    table.sort(names, function(a, b)
        if a == b then return false end
        if a == "Uncategorized" then return true end
        if b == "Uncategorized" then return false end
        return IS_LowerSafe(a) < IS_LowerSafe(b)
    end)
    return names
end

local RefreshCategoryFilter
local RefreshCategoryManager
local IS_UpdateCategoryUI

local function IS_AddHeaderLines(lines, id, itemName)
    local text = "["..tostring(itemName or id).."]"
    local parts = IS_WrapTextByChars(text, GUI_NOTE_WRAP_CHARS)
    for i, part in ipairs(parts) do
        table.insert(lines, { header=true, itemID=id, headerPart=i, textPart=part })
    end
end

local function IS_AddNoteLines(lines, id, index, noteValue)
    local noteText = IS_GetNoteText(noteValue)
    local category = IS_CategoriesEnabled() and IS_GetNoteCategory(noteValue) or nil
    local categoryPrefix = category and ("["..category.."] ") or ""
    local prefix = ("  %d. "):format(index)
    local contPrefix = string.rep(" ", string.len(prefix))
    local firstLimit = GUI_NOTE_WRAP_CHARS - API.UTF8Length(prefix) - API.UTF8Length(categoryPrefix)
    if firstLimit < 10 then firstLimit = 10 end

    local parts = IS_WrapTextByChars(noteText, firstLimit)
    for i, part in ipairs(parts) do
        table.insert(lines, {
            itemID=id,
            index=index,
            text=noteText,
            category=category,
            textPart=part,
            prefix=(i == 1 and prefix or contPrefix),
            notePart=i,
        })
    end
end

function RefreshList()
    if not GUI.frame then return end
    local notes = API.GetAllNotes()
    local lines = {}
    local query = IS_LowerSafe(GUI.searchText)
    local selectedCategory = GUI.categoryFilter or "all"
    local categoriesEnabled = IS_CategoriesEnabled()

    local ids = {}
    local names = {}
    for id, list in pairs(notes) do
        table.insert(ids, tostring(id))
        names[tostring(id)] = IS_GetItemName(id)
    end
    table.sort(ids, function(a, b)
        local an = IS_LowerSafe(names[a] or a)
        local bn = IS_LowerSafe(names[b] or b)
        if an == bn then
            return tostring(a) < tostring(b)
        end
        return an < bn
    end)

    for _, id in ipairs(ids) do
        local list = notes[id]
        local itemName = names[id] or tostring(id)
        local itemNameLower = IS_LowerSafe(itemName)
        local itemIDLower = IS_LowerSafe(id)
        local itemMatches = (query == "" or string.find(itemNameLower, query, 1, true) or string.find(itemIDLower, query, 1, true))
        local addedHeader = false
        local filter = GUI.searchFilter or "all"
        local passesFilter = true
        if filter == "multi" then
            passesFilter = (list and #list > 1)
        elseif filter == "recent" then
            local editedAt = (API.GetItemEditedTime and API.GetItemEditedTime(id)) or 0
            local days = (ItemScribeDB and ItemScribeDB.options and ItemScribeDB.options.recentDays) or 14
            local cutoff = ((time and time()) or 0) - (days * 24 * 60 * 60)
            passesFilter = editedAt > 0 and editedAt >= cutoff
        end

        if passesFilter and type(list) == "table" then
            for i, n in ipairs(list) do
                local noteText = IS_GetNoteText(n)
                local noteCategory = IS_GetCategoryKey(n)
                local passesCategory = (not categoriesEnabled) or selectedCategory == "all" or selectedCategory == noteCategory
                local noteMatches = itemMatches or query == "" or string.find(IS_LowerSafe(noteText), query, 1, true) or string.find(IS_LowerSafe(noteCategory), query, 1, true)
                if passesCategory and noteMatches then
                    if not addedHeader then
                        IS_AddHeaderLines(lines, id, itemName)
                        addedHeader = true
                    end
                    IS_AddNoteLines(lines, id, i, n)
                end
            end
        end
    end
    GUI.lines = lines

    local display = IS_GetListDisplayCount()
    local offset = math.max(0, math.min(FauxScrollFrame_GetOffset(GUI.scroll) or 0, math.max(0, #lines - display)))
    if offset ~= (FauxScrollFrame_GetOffset(GUI.scroll) or 0) then GUI.scroll:SetVerticalScroll(offset * 18) end
    GUI.scroll.offset = offset
    FauxScrollFrame_Update(GUI.scroll, #lines, display, 18)

    local sb = _G["ItemScribe_List_ScrollScrollBar"]
    if sb then
        local up = sb.ScrollUpButton or _G["ItemScribe_List_ScrollScrollBarScrollUpButton"]
        local down = sb.ScrollDownButton or _G["ItemScribe_List_ScrollScrollBarScrollDownButton"]
        local thumb = sb.ThumbTexture or _G["ItemScribe_List_ScrollScrollBarThumbTexture"]
        if #lines <= display then
            sb:Hide()
            if up then up:Hide() end
            if down then down:Hide() end
            if thumb then thumb:Hide() end
        else
            sb:Show()
            if up then up:Show() end
            if down then down:Show() end
            if thumb then thumb:Show() end
        end
    end

    for i=1, #GUI.rows do
        local row = GUI.rows[i]
        if i <= display then
            local line = lines[i+offset]
            if line then
                row:Show()
                if line.header then
                    local hex = IS_GetQualityHex(line.itemID)
                    row.text:SetText(hex..(line.textPart or "").."|r")
                    row.isHeader = true
                    row.itemID = line.itemID
                    row.index = nil
                else
                    if line.category and line.notePart == 1 then
                        row.text:SetText((line.prefix or "")..IS_GetCategoryColorCode(line.category).."["..line.category.."]|r "..(line.textPart or line.text or ""))
                    else
                        row.text:SetText((line.prefix or "")..(line.textPart or line.text or ""))
                    end
                    row.isHeader = false
                    row.itemID = line.itemID
                    row.index = line.index
                end
                if GUI.selected.itemID == row.itemID and GUI.selected.index == row.index then
                    row.highlight:Show()
                else
                    row.highlight:Hide()
                end
            else
                row:Hide()
            end
        else
            row:Hide()
        end
    end
end

local function SelectRow(row)
    if row.isHeader then
        GUI.selected.itemID = row.itemID
        GUI.selected.index = nil
    else
        GUI.selected.itemID = row.itemID
        GUI.selected.index = row.index
    end
    RefreshList()
end

local IS_OpenEditor

local function CreateList(parent)
    local listBorder = CreateFrame("Frame", nil, parent)
    listBorder:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -76)
    listBorder:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -22, 58)
    listBorder:EnableMouse(false)
    listBorder:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    listBorder:SetBackdropBorderColor(0.45, 0.45, 0.45, 0.75)

    local scroll = CreateFrame("ScrollFrame", "ItemScribe_List_Scroll", parent, "FauxScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -82)
    scroll:SetPoint("BOTTOMRIGHT", -24, 64)
    GUI.scroll = scroll

    local sb = _G["ItemScribe_List_ScrollScrollBar"]
    if sb then
        -- Keep the scrollbar track between its arrow buttons so the thumb cannot hide under them.
        local up = sb.ScrollUpButton or _G["ItemScribe_List_ScrollScrollBarScrollUpButton"]
        local down = sb.ScrollDownButton or _G["ItemScribe_List_ScrollScrollBarScrollDownButton"]

        if up then
            up:ClearAllPoints()
            up:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -86)
        end
        if down then
            down:ClearAllPoints()
            down:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -4, 68)
        end

        sb:ClearAllPoints()
        sb:SetWidth(16)
        if up then
            sb:SetPoint("TOP", up, "BOTTOM", 0, -1)
        else
            sb:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -108)
        end
        if down then
            sb:SetPoint("BOTTOM", down, "TOP", 0, 1)
        else
            sb:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -4, 82)
        end
    end

    GUI.rows = {}
    local function makeRow(i)
        local r = CreateFrame("Button", "ItemScribe_Row"..i, parent)
        r:SetHeight(18)
        r:SetPoint("LEFT", 18, 0)
        r:SetPoint("RIGHT", -122, 0)
        if i==1 then
            r:SetPoint("TOP", parent, "TOP", 0, -84)
        else
            r:SetPoint("TOP", GUI.rows[i-1], "BOTTOM", 0, -2)
        end
        r.text = r:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        r.text:SetPoint("LEFT", 0, 0)
        r.text:SetPoint("RIGHT", -8, 0)
        r.text:SetJustifyH("LEFT")
        if r.text.SetWordWrap then r.text:SetWordWrap(false) end
        if r.text.SetNonSpaceWrap then r.text:SetNonSpaceWrap(false) end
        r.highlight = r:CreateTexture(nil, "BACKGROUND")
        r.highlight:SetAllPoints()
        r.highlight:SetTexture(1,1,1,0.08)
        r:SetScript("OnClick", function(self) SelectRow(self) end)
        r:SetScript("OnDoubleClick", function(self)
            if not self.isHeader and self.itemID and self.index then
                local list = API.GetAllNotes()[self.itemID]
                local note = list and list[self.index]
                if note then IS_OpenEditor(self.itemID, self.index, note) end
            end
        end)
        GUI.rows[i] = r
    end
    for i=1, 36 do makeRow(i) end

    scroll:SetScript("OnVerticalScroll", function(self, delta)
        FauxScrollFrame_OnVerticalScroll(self, delta, 18, RefreshList)
    end)
end


local function IS_ParseItemID(text)
    if API.ParseItemID then return API.ParseItemID(text) end
    text = tostring(text or "")
    return text:match("item:(%d+)") or text:match("Hitem:(%d+)") or text:match("^(%d+)$")
end

local function IS_SetEditorTarget(itemID)
    if itemID then itemID = tostring(itemID) end
    GUI.editItemTarget = itemID
    if GUI.itemBox then
        if itemID then
            local name = GetItemInfo(tonumber(itemID))
            if name then
                GUI.itemBox:SetText("["..name.."] "..itemID)
            else
                GUI.itemBox:SetText(itemID)
            end
        else
            GUI.itemBox:SetText("")
        end
    end
end

local function IS_LoadEditorTargetFromBox(silent)
    local raw = GUI.itemBox and GUI.itemBox:GetText() or ""
    local id = IS_ParseItemID(raw)
    if id then
        IS_SetEditorTarget(id)
        GUI.selected.itemID = tostring(id)
        GUI.selected.index = nil
        RefreshList()
        if not silent then
            local name = GetItemInfo(tonumber(id))
            API.Print("Loaded item "..(name and ("["..name.."]") or id).." ("..id..").")
        end
        return id
    end
    if not silent then API.Print("Paste an item link or itemID first.") end
    return nil
end

local function IS_CloseEditor()
    GUI.editItemID, GUI.editIndex = nil, nil
    GUI.editorMode = nil
    if GUI.editBox then GUI.editBox:SetText("") end
    IS_SetEditorTarget(nil)
    if GUI.editorPanel then GUI.editorPanel:Hide() end
    GUI.editorOpen = false
    RefreshList()
end

function ItemScribeGUI_ProfileListChanged()
    if RefreshProfiles then RefreshProfiles() end
end

function ItemScribeGUI_NotesChanged(itemID, structuralChange)
    if not GUI.frame then return end
    CloseDropDownMenus()
    if structuralChange then
        if not itemID or GUI.selected.itemID == itemID then GUI.selected.itemID, GUI.selected.index = nil, nil end
        if not itemID or (GUI.pendingDelete and GUI.pendingDelete.itemID == itemID) then
            GUI.pendingDelete = nil
            if StaticPopup_Hide then StaticPopup_Hide("ITEMSCRIBE_CONFIRM_DELETE_NOTE") end
        end
        if not itemID or GUI.editItemID == itemID then IS_CloseEditor() end
    end
    if RefreshCategoryFilter then RefreshCategoryFilter() end
    if RefreshCategoryManager then RefreshCategoryManager() end
    RefreshList()
end

function ItemScribeGUI_ProfileChanged()
    GUI.selected.itemID, GUI.selected.index = nil, nil
    GUI.categoryFilter, GUI.selectedCategory = "all", nil
    GUI.pendingDelete, GUI.pendingProfileDelete, GUI.pendingCategoryDelete = nil, nil, nil
    CloseDropDownMenus()
    if GUI.scroll then GUI.scroll.offset = 0; GUI.scroll:SetVerticalScroll(0) end
    if GUI.categoryScroll then GUI.categoryScroll.offset = 0; GUI.categoryScroll:SetVerticalScroll(0) end
    if StaticPopup_Hide then
        for _, name in ipairs({ "ITEMSCRIBE_CONFIRM_DELETE_NOTE", "ITEMSCRIBE_RENAME", "ITEMSCRIBE_CONFIRM_DELETE_PROFILE", "ITEMSCRIBE_CREATE_CATEGORY", "ITEMSCRIBE_RENAME_CATEGORY", "ITEMSCRIBE_CONFIRM_DELETE_CATEGORY" }) do
            StaticPopup_Hide(name)
        end
    end
    IS_CloseEditor()
    if RefreshProfiles then RefreshProfiles() end
    if RefreshCategoryFilter then RefreshCategoryFilter() end
    if RefreshCategoryManager then RefreshCategoryManager() end
    RefreshList()
end

function IS_OpenEditor(itemID, index, text)
    text = IS_GetNoteText(text)
    GUI.editItemID = index and itemID or nil
    GUI.editIndex  = index
    GUI.editorMode = index and "edit" or "add"
    IS_SetEditorTarget(itemID)
    if GUI.editTitle then GUI.editTitle:SetText(index and "Edit Note" or "Add Note") end
    if GUI.editBox then
        -- Imported/legacy notes can exceed the new-note editor limit. Never truncate them on open.
        GUI.editBox:SetMaxLetters(math.max(2000, string.len(text)))
        GUI.editBox:SetText(text)
        if GUI.editorPanel then
            GUI.editorOpen = true
            GUI.editorPanel:Show()
            RefreshList()
        end
        GUI.editBox:SetFocus()
    end
end

local function AddNoteFromEdit()
    local text = GUI.editBox:GetText()
    if text and text ~= "" then
        local itemID = IS_LoadEditorTargetFromBox(true) or GUI.editItemTarget or GUI.selected.itemID or API.GetHoveredItemID()
        if not itemID then API.Print("Hover an item, select an item header, or paste an item link/itemID."); return end
        if API.AddNote(itemID, text) then IS_CloseEditor() end
    else
        API.Print("Note text is empty.")
    end
end

local function EditSelectedNote()
    if not (GUI.selected.itemID and GUI.selected.index) then
        API.Print("Select a note line to edit.")
        return
    end
    local list = API.GetAllNotes()[GUI.selected.itemID]
    local cur = list and list[GUI.selected.index]
    if not cur then API.Print("The selected note no longer exists."); return end
    IS_OpenEditor(GUI.selected.itemID, GUI.selected.index, cur or "")
end

local function SaveEditBox()
    local txt = GUI.editBox:GetText() or ""
    if GUI.editItemID and GUI.editIndex then
        if not API.EditNote(GUI.editItemID, GUI.editIndex, txt) then return end
    else
        AddNoteFromEdit()
        return
    end
    IS_CloseEditor()
end

local function DeleteItemOrNote(itemID, index)
    if index then
        API.DeleteSpecificNote(itemID, index)
    else
        API.DeleteAllNotes(itemID)
    end
    GUI.selected.itemID, GUI.selected.index = nil, nil
    RefreshList()
end

local function DeleteSelectedNote()
    if not GUI.selected.itemID then API.Print("Select an item or note to delete.") return end

    local itemID = GUI.selected.itemID
    local index = GUI.selected.index
    GUI.pendingDelete = { itemID = itemID, index = index }

    StaticPopupDialogs["ITEMSCRIBE_CONFIRM_DELETE_NOTE"] = {
        text = index and "Delete this selected note?" or "Delete ALL notes for this item?",
        button1 = "Delete",
        button2 = "Cancel",
        OnAccept = function()
            local p = GUI.pendingDelete
            if p and p.itemID then
                DeleteItemOrNote(p.itemID, p.index)
            end
            GUI.pendingDelete = nil
        end,
        OnCancel = function() GUI.pendingDelete = nil end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
    StaticPopup_Show("ITEMSCRIBE_CONFIRM_DELETE_NOTE")
end

-- ------------------------------ GUI Init -----------------------------------

local function IS_CreateConfigSection(parent, title, x, y, w, h)
    local sec = CreateFrame("Frame", nil, parent)
    sec:SetPoint("TOPLEFT", parent, "TOPLEFT", x or 16, y or -16)
    sec:SetSize(w or 560, h or 90)
    sec:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    sec:SetBackdropColor(0, 0, 0, 0.26)
    sec:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.55)
    sec.title = sec:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    sec.title:SetPoint("TOPLEFT", sec, "TOPLEFT", 10, -8)
    sec.title:SetText(title or "Settings")
    return sec
end

function ItemScribeGUI_Init()
    if GUI.frame then return end -- prevent double init
    local f = CreateFrame("Frame", "ItemScribeFrame", UIParent)
    local savedHeight = IS_DEFAULT_HEIGHT
    if ItemScribeDB and ItemScribeDB.options and ItemScribeDB.options.guiHeight then
        savedHeight = IS_ClampHeight(ItemScribeDB.options.guiHeight)
    end
    f:SetSize(IS_DEFAULT_WIDTH, savedHeight); f:SetPoint("CENTER"); f:SetMovable(true); f:EnableMouse(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", IS_StartWindowDrag)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); IS_SaveWindowPosition() end)
    f:Hide(); GUI.frame = f

    f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 }
    })

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    title:SetPoint("TOP", f, "TOP", 0, -8); title:SetText("ItemScribe")
    title:SetDrawLayer("OVERLAY", 7)
    f.title = title

    -- Close button
    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    -- Bottom resize grip (height only)
    local resizeHandle = CreateFrame("Button", "ItemScribe_ResizeHandle", f)
    resizeHandle:SetSize(86, 12)
    resizeHandle:SetPoint("BOTTOM", f, "BOTTOM", 0, 10)
    resizeHandle:SetFrameLevel(f:GetFrameLevel() + 10)
    resizeHandle:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 }
    })
    resizeHandle:SetBackdropColor(0, 0, 0, 0.55)
    resizeHandle:SetBackdropBorderColor(0.55, 0.55, 0.55, 0.9)

    local resizeGlow = resizeHandle:CreateTexture(nil, "BACKGROUND")
    resizeGlow:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
    resizeGlow:SetVertexColor(0.9, 0.75, 0.1, 0.28)
    resizeGlow:SetAllPoints(resizeHandle)
    resizeGlow:Hide()
    resizeHandle.glow = resizeGlow

    local resizeText = resizeHandle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    resizeText:SetPoint("CENTER", resizeHandle, "CENTER", 0, 0)
    resizeText:SetTextColor(1, 0.82, 0.18, 1)
    resizeHandle.text = resizeText

    resizeHandle:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and IS_GetOption("windowResizeHandle", true) ~= false then
            local _, y = GetCursorPosition()
            local scale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
            self._resizeStartY = (y or 0) / scale
            self._resizeStartHeight = f:GetHeight()
            self._resizeStartLeft = f:GetLeft()
            self._resizeStartTop = f:GetTop()
            self._resizeLastHeight = self._resizeStartHeight
            self._resizeDragging = false
            self:SetScript("OnUpdate", function(handle)
                if not handle._resizeStartY then return end
                local _, cy = GetCursorPosition()
                local s = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
                cy = (cy or 0) / s
                local dy = cy - handle._resizeStartY
                if (not handle._resizeDragging) and math.abs(dy) < 4 then
                    return
                end
                handle._resizeDragging = true
                local newH = IS_ClampHeight((handle._resizeStartHeight or f:GetHeight()) - dy)
                if math.abs(newH - (handle._resizeLastHeight or 0)) >= 1 then
                    IS_SetWindowHeightKeepingTop(f, newH, handle._resizeStartLeft, handle._resizeStartTop)
                    handle._resizeLastHeight = newH
                    RefreshList()
                end
            end)
        end
    end)
    resizeHandle:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        if self._resizeDragging then
            local h = IS_ClampHeight(f:GetHeight())
            if math.abs(h - f:GetHeight()) > 0.5 then f:SetHeight(h) end
            IS_SaveWindowSize()
            IS_SaveWindowPosition()
            RefreshList()
        end
        self._resizeStartY = nil
        self._resizeStartHeight = nil
        self._resizeStartLeft = nil
        self._resizeStartTop = nil
        self._resizeLastHeight = nil
        self._resizeDragging = false
    end)
    GUI.resizeHandle = resizeHandle
    IS_UpdateResizeHandle()

    -- ESC closes this frame
    tinsert(UISpecialFrames, "ItemScribeFrame")

    -- Tabs
    local notesTab = CreateFrame("Button", "ItemScribeTab1", f, "UIPanelButtonTemplate")
    notesTab:SetSize(100, 24); notesTab:SetPoint("TOPLEFT", f, "TOPLEFT", 44, -30); notesTab:SetText("Notes")

    local categoriesTab = CreateFrame("Button", "ItemScribeTab2", f, "UIPanelButtonTemplate")
    categoriesTab:SetSize(110, 24); categoriesTab:SetPoint("LEFT", notesTab, "RIGHT", 6, 0); categoriesTab:SetText("Categories")

    local configTab = CreateFrame("Button", "ItemScribeTab3", f, "UIPanelButtonTemplate")
    configTab:SetSize(100, 24); configTab:SetPoint("LEFT", categoriesTab, "RIGHT", 6, 0); configTab:SetText("Config")

    local profilesTab = CreateFrame("Button", "ItemScribeTab4", f, "UIPanelButtonTemplate")
    profilesTab:SetSize(100, 24); profilesTab:SetPoint("LEFT", configTab, "RIGHT", 6, 0); profilesTab:SetText("Profiles")

    local importTab = CreateFrame("Button", "ItemScribeTab5", f, "UIPanelButtonTemplate")
    importTab:SetSize(118, 24); importTab:SetPoint("LEFT", profilesTab, "RIGHT", 6, 0); importTab:SetText("Import/Export")

    local notesPanel = CreateFrame("Frame", nil, f); notesPanel:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -58); notesPanel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
    GUI.notesPanel = notesPanel

-- Quick Profile selector (Notes tab)
local notesProfLabel = notesPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
notesProfLabel:SetPoint("TOPLEFT", notesPanel, "TOPLEFT", 10, -10)
notesProfLabel:SetText("Profile:")

local notesProfDrop = CreateFrame("Frame", "ItemScribeNotesProfileDropDown", notesPanel, "UIDropDownMenuTemplate")
notesProfDrop:SetPoint("TOPLEFT", notesProfLabel, "TOPRIGHT", -10, 5)
UIDropDownMenu_SetWidth(notesProfDrop, 200)

notesProfDrop:SetScript("OnShow", function()
    UIDropDownMenu_SetText(notesProfDrop, API.ActiveProfileName())
end)

-- Search box + filters (Notes tab)
local filterDrop = CreateFrame("Frame", "ItemScribe_SearchFilterDrop", notesPanel, "UIDropDownMenuTemplate")
GUI.filterDrop = filterDrop
UIDropDownMenu_SetWidth(filterDrop, 96)
filterDrop:SetPoint("TOPRIGHT", notesPanel, "TOPRIGHT", -18, -5)

local searchLabel = notesPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
searchLabel:SetText("Search:")
GUI.searchLabel = searchLabel

local searchBox = IS_CreateStyledEditBox(notesPanel, "ItemScribe_SearchBox", 380, 20, false)
searchBox:SetScript("OnTextChanged", function(self)
    GUI.searchText = self:GetText() or ""
    RefreshList()
end)
searchBox:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
end)
GUI.searchBox = searchBox

local clearSearch = CreateFrame("Button", nil, notesPanel, "UIPanelButtonTemplate")
clearSearch:SetSize(24, 20)
clearSearch:SetText("X")
GUI.clearSearch = clearSearch
IS_ApplySearchLayout()

clearSearch:SetScript("OnClick", function()
    searchBox:SetText("")
    GUI.searchText = ""
    RefreshList()
end)

if GUI.searchFilter ~= "multi" and GUI.searchFilter ~= "recent" then GUI.searchFilter = "all" end
local filterLabels = {
    all = "All notes",
    multi = "Multiple notes",
    recent = "Recently edited",
}
UIDropDownMenu_SetText(filterDrop, filterLabels[GUI.searchFilter] or "All notes")
UIDropDownMenu_Initialize(filterDrop, function(self, level)
    local items = {
        { key="all", text="All notes" },
        { key="multi", text="Multiple notes" },
        { key="recent", text="Recently edited" },
    }
    for _, item in ipairs(items) do
        local info = UIDropDownMenu_CreateInfo()
        info.text = item.text
        info.checked = (GUI.searchFilter == item.key)
        info.func = function()
            GUI.searchFilter = item.key
            UIDropDownMenu_SetText(filterDrop, item.text)
            CloseDropDownMenus()
            RefreshList()
        end
        UIDropDownMenu_AddButton(info, level)
    end
end)

-- Category filter (Notes tab)
local categoryDrop = CreateFrame("Frame", "ItemScribe_CategoryFilterDrop", notesPanel, "UIDropDownMenuTemplate")
UIDropDownMenu_SetWidth(categoryDrop, 118)
categoryDrop:SetPoint("TOPRIGHT", filterDrop, "TOPLEFT", 1, 0)
GUI.categoryDrop = categoryDrop
GUI.categoryFilter = GUI.categoryFilter or "all"
IS_AddTooltip(categoryDrop, "Filter the Notes list by category. Hidden when categories are disabled in Config.")

RefreshCategoryFilter = function()
    if not categoryDrop then return end
    if not IS_CategoriesEnabled() then
        GUI.categoryFilter = "all"
        UIDropDownMenu_SetText(categoryDrop, "All categories")
        return
    end
    local selected = GUI.categoryFilter or "all"
    if selected ~= "all" then
        local cats = API.GetCategories and API.GetCategories() or {}
        if selected ~= "Uncategorized" and not cats[selected] then selected = "all" end
    end
    GUI.categoryFilter = selected
    UIDropDownMenu_SetText(categoryDrop, selected == "all" and "All categories" or selected)
    UIDropDownMenu_Initialize(categoryDrop, function(self, level)
        local info = UIDropDownMenu_CreateInfo()
        info.text = "All categories"
        info.checked = (GUI.categoryFilter == "all")
        info.func = function()
            GUI.categoryFilter = "all"
            UIDropDownMenu_SetText(categoryDrop, "All categories")
            CloseDropDownMenus()
            RefreshList()
        end
        UIDropDownMenu_AddButton(info, level)
        for _, name in ipairs(IS_GetSortedCategoryNames(true)) do
            local n = name
            local i = UIDropDownMenu_CreateInfo()
            i.text = n
            i.checked = (GUI.categoryFilter == n)
            i.func = function()
                GUI.categoryFilter = n
                UIDropDownMenu_SetText(categoryDrop, n)
                CloseDropDownMenus()
                RefreshList()
            end
            UIDropDownMenu_AddButton(i, level)
        end
    end)
end
RefreshCategoryFilter()


    local profilesPanel = CreateFrame("Frame", nil, f); profilesPanel:SetAllPoints(notesPanel); profilesPanel:Hide()
    local importPanel = CreateFrame("Frame", nil, f); importPanel:SetAllPoints(notesPanel); importPanel:Hide()
    local categoriesPanel = CreateFrame("Frame", nil, f); categoriesPanel:SetAllPoints(notesPanel); categoriesPanel:Hide()
    GUI.categoriesPanel = categoriesPanel

    -- Profile dropdown
    -- Profiles tab controls (clean vertical layout)

    -- Active profile
    local profLabel = profilesPanel:CreateFontString(nil,"OVERLAY","GameFontNormal")
    profLabel:SetPoint("TOPLEFT", profilesPanel, "TOPLEFT", 20, -40)
    profLabel:SetText("Profile:")

    local profDrop = CreateFrame("Frame", "ItemScribe_ProfileDrop", profilesPanel, "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(profDrop, 200)
    profDrop:SetPoint("TOPLEFT", profLabel, "BOTTOMLEFT", -16, -6)

    local RefreshCopyProfiles, RefreshDeleteProfiles
    local btnCreate = CreateFrame("Button", nil, profilesPanel, "UIPanelButtonTemplate")
    btnCreate:SetSize(70,20)
    btnCreate:SetPoint("TOPLEFT", profDrop, "BOTTOMLEFT", 16, -10)
    btnCreate:SetText("Create")
    btnCreate:SetScript("OnClick", function()
        StaticPopupDialogs["ITEMSCRIBE_CREATE"] = {
            text = "New profile name:", button1 = "Create", button2 = "Cancel", hasEditBox = true,
            OnAccept = function(self)
                local n = self.editBox:GetText()
                if n and n ~= "" then
                    local ok, err = API.SwitchProfile(n)
                    if not ok then API.Print(err) end
                end
            end,
            EditBoxOnEnterPressed = function(self)
                local p = self:GetParent()
                p.button1:Click()
            end,
            timeout = 0, whileDead = true, hideOnEscape = true
        }
        StaticPopup_Show("ITEMSCRIBE_CREATE")
    end)

    local btnRename = CreateFrame("Button", nil, profilesPanel, "UIPanelButtonTemplate")
    btnRename:SetSize(70,20)
    btnRename:SetPoint("TOPLEFT", btnCreate, "BOTTOMLEFT", 0, -6)
    btnRename:SetText("Rename")
    btnRename:SetScript("OnClick", function()
        local cur = API.ActiveProfileName()
        StaticPopupDialogs["ITEMSCRIBE_RENAME"] = {
            text = "Rename profile '"..cur.."':", button1="Rename", button2="Cancel", hasEditBox=true,
            OnAccept=function(self)
                local new = self.editBox:GetText()
                if new and new ~= "" then
                    local ok, err = API.RenameProfile(cur, new)
                    if ok then API.Print("Profile renamed "..cur.." -> "..API.ActiveProfileName()) else API.Print(err) end
                end
            end,
            EditBoxOnEnterPressed=function(self)
                self:GetParent().button1:Click()
            end,
            timeout=0, whileDead=true, hideOnEscape=true
        }
        StaticPopup_Show("ITEMSCRIBE_RENAME")
    end)

    -- Copy section
    local copyProfLabel = profilesPanel:CreateFontString(nil,"OVERLAY","GameFontNormal")
    copyProfLabel:SetPoint("TOPLEFT", btnRename, "BOTTOMLEFT", 0, -20)
    copyProfLabel:SetText("Copy from profile:")

    local copyProfDrop = CreateFrame("Frame", "ItemScribe_CopyProfileDrop", profilesPanel, "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(copyProfDrop, 180)
    copyProfDrop:SetPoint("TOPLEFT", copyProfLabel, "BOTTOMLEFT", -16, -6)

    RefreshCopyProfiles = function()
        UIDropDownMenu_Initialize(copyProfDrop, function(self, level)
            if not level then return end
            local current = API.ActiveProfileName()
            for _, name in ipairs(API.GetProfileNames()) do
                if name ~= current then
                    local i = UIDropDownMenu_CreateInfo()
                    i.text = name
                    i.func = function()
                        copyProfDrop.selected = name
                        UIDropDownMenu_SetText(copyProfDrop, name)
                    end
                    UIDropDownMenu_AddButton(i, level)
                end
            end
        end)
        copyProfDrop.selected = nil
        UIDropDownMenu_SetText(copyProfDrop, "")
    end

    local btnCopy = CreateFrame("Button", nil, profilesPanel, "UIPanelButtonTemplate")
    btnCopy:SetSize(140,20)
    btnCopy:SetPoint("TOPLEFT", copyProfDrop, "BOTTOMLEFT", 18, -8)
    btnCopy:SetText("Copy into active")
    btnCopy:SetScript("OnClick", function()
        local src = copyProfDrop.selected
        if not src or src == "" then
            API.Print("Select a profile to copy from.")
            return
        end

        API.CopyIntoActiveProfile(src)
        if RefreshCategoryFilter then RefreshCategoryFilter() end
        if RefreshCategoryManager then RefreshCategoryManager() end
        RefreshList()
    end)

    -- Delete section
    local deleteProfLabel = profilesPanel:CreateFontString(nil,"OVERLAY","GameFontNormal")
    deleteProfLabel:SetPoint("TOPLEFT", btnCopy, "BOTTOMLEFT", -0, -20)
    deleteProfLabel:SetText("Delete profile:")

    local deleteProfDrop = CreateFrame("Frame", "ItemScribe_DeleteProfileDrop", profilesPanel, "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(deleteProfDrop, 180)
    deleteProfDrop:SetPoint("TOPLEFT", deleteProfLabel, "BOTTOMLEFT", -16, -6)

    RefreshDeleteProfiles = function()
        UIDropDownMenu_Initialize(deleteProfDrop, function(self, level)
            if not level then return end
            local current = API.ActiveProfileName()
            for _, name in ipairs(API.GetProfileNames()) do
                if name ~= current then
                    local i = UIDropDownMenu_CreateInfo()
                    i.text = name
                    i.func = function()
                        deleteProfDrop.selected = name
                        UIDropDownMenu_SetText(deleteProfDrop, name)
                    end
                    UIDropDownMenu_AddButton(i, level)
                end
            end
        end)
        deleteProfDrop.selected = nil
        UIDropDownMenu_SetText(deleteProfDrop, "")
    end

    local btnDelete = CreateFrame("Button", nil, profilesPanel, "UIPanelButtonTemplate")
    btnDelete:SetSize(90,20)
    btnDelete:SetPoint("TOPLEFT", deleteProfDrop, "BOTTOMLEFT", 18, -8)
    btnDelete:SetText("Delete")
    btnDelete:SetScript("OnClick", function()
        local target = deleteProfDrop.selected
        if not target or target == "" then
            API.Print("Select a profile to delete.")
            return
        end
        if target == API.ActiveProfileName() then
            API.Print("Cannot delete active profile.")
            return
        end
        if not ItemScribeDB.profiles[target] then
            API.Print("Profile not found: "..target)
            return
        end

        GUI.pendingProfileDelete = target
        StaticPopupDialogs["ITEMSCRIBE_CONFIRM_DELETE_PROFILE"] = {
            text = "Delete profile '"..target.."'? Characters using it will switch to '"..API.ActiveProfileName().."'. This cannot be undone.",
            button1 = "Delete",
            button2 = "Cancel",
            OnAccept = function()
                local t = GUI.pendingProfileDelete
                if t and t ~= API.ActiveProfileName() and ItemScribeDB.profiles[t] then
                    local ok, err = API.DeleteProfile(t)
                    if ok then API.Print("Profile deleted: "..t) else API.Print(err) end
                end
                GUI.pendingProfileDelete = nil
            end,
            OnCancel = function() GUI.pendingProfileDelete = nil end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
        }
        StaticPopup_Show("ITEMSCRIBE_CONFIRM_DELETE_PROFILE")
    end)

    RefreshProfiles = function()
        local function initDrop(drop)
            UIDropDownMenu_Initialize(drop, function(self, level)
                if not level then return end
                local current = API.ActiveProfileName()
                for _, name in ipairs(API.GetProfileNames()) do
                    local i = UIDropDownMenu_CreateInfo()
                    i.text = name
                    i.func = function()
                        API.SwitchProfile(name)
                        API.Print("Switched to profile: "..name)
                    end
                    i.checked = (name == current)
                    UIDropDownMenu_AddButton(i, level)
                end
            end)
            UIDropDownMenu_SetText(drop, API.ActiveProfileName())
        end

        initDrop(profDrop)
        if notesProfDrop then
            initDrop(notesProfDrop)
        end
        RefreshCopyProfiles()
        RefreshDeleteProfiles()
    end

    RefreshProfiles()
    local configPanel = CreateFrame("Frame", nil, f); configPanel:SetAllPoints(f); configPanel:Hide()
    local configScroll = CreateFrame("ScrollFrame", "ItemScribe_ConfigScroll", configPanel, "UIPanelScrollFrameTemplate")
    configScroll:SetPoint("TOPLEFT", configPanel, "TOPLEFT", 8, -58)
    configScroll:SetPoint("BOTTOMRIGHT", configPanel, "BOTTOMRIGHT", -44, 18)
    local configContent = CreateFrame("Frame", nil, configScroll)
    configContent:SetSize(IS_DEFAULT_WIDTH - 70, 960)
    configScroll:SetScrollChild(configContent)
    GUI.configScroll = configScroll
    GUI.configContent = configContent

    local configSB = _G["ItemScribe_ConfigScrollScrollBar"]
    if configSB then
        configSB:ClearAllPoints()
        configSB:SetPoint("TOPRIGHT", configPanel, "TOPRIGHT", -18, -82)
        configSB:SetPoint("BOTTOMRIGHT", configPanel, "BOTTOMRIGHT", -18, 28)
        local up = configSB.ScrollUpButton or _G["ItemScribe_ConfigScrollScrollBarScrollUpButton"]
        local down = configSB.ScrollDownButton or _G["ItemScribe_ConfigScrollScrollBarScrollDownButton"]
        if up then
            up:ClearAllPoints()
            up:SetPoint("TOPRIGHT", configPanel, "TOPRIGHT", -18, -64)
        end
        if down then
            down:ClearAllPoints()
            down:SetPoint("BOTTOMRIGHT", configPanel, "BOTTOMRIGHT", -18, 10)
        end
    end

    local function SetActiveTab(activeTab)
        local tabs = { notesTab, categoriesTab, configTab, profilesTab, importTab }
        for _, tab in ipairs(tabs) do
            if tab == activeTab then
                tab:Disable()
                if tab.SetButtonState then tab:SetButtonState("DISABLED", true) end
            else
                tab:Enable()
                if tab.SetButtonState then tab:SetButtonState("NORMAL") end
            end
        end
    end

    notesTab:SetScript("OnClick", function()
        notesPanel:Show(); configPanel:Hide()
        if profilesPanel then profilesPanel:Hide() end
        if importPanel then importPanel:Hide() end
        if categoriesPanel then categoriesPanel:Hide() end
        SetActiveTab(notesTab)
        RefreshList()
    end)
    categoriesTab:SetScript("OnClick", function()
        notesPanel:Hide(); configPanel:Hide()
        if profilesPanel then profilesPanel:Hide() end
        if importPanel then importPanel:Hide() end
        if categoriesPanel then categoriesPanel:Show() end
        SetActiveTab(categoriesTab)
        if RefreshCategoryManager then RefreshCategoryManager() end
    end)
    configTab:SetScript("OnClick", function()
        notesPanel:Hide(); configPanel:Show()
        if profilesPanel then profilesPanel:Hide() end
        if importPanel then importPanel:Hide() end
        if categoriesPanel then categoriesPanel:Hide() end
        SetActiveTab(configTab)
    end)
    profilesTab:SetScript("OnClick", function()
        notesPanel:Hide(); configPanel:Hide()
        if profilesPanel then profilesPanel:Show() end
        if importPanel then importPanel:Hide() end
        if categoriesPanel then categoriesPanel:Hide() end
        SetActiveTab(profilesTab)
    end)
    importTab:SetScript("OnClick", function()
        notesPanel:Hide(); configPanel:Hide()
        if profilesPanel then profilesPanel:Hide() end
        if importPanel then importPanel:Show() end
        if categoriesPanel then categoriesPanel:Hide() end
        SetActiveTab(importTab)
    end)
    SetActiveTab(notesTab)

    -- Profile controls moved to Profiles tab (moved by patch)

    -- List + controls
    CreateList(notesPanel)
    f:SetScript("OnSizeChanged", function()
        if GUI.scroll then RefreshList() end
        if RefreshCategoryManager then RefreshCategoryManager() end
    end)

    local addBtn = CreateFrame("Button", nil, notesPanel, "UIPanelButtonTemplate")
    addBtn:SetSize(80,22); addBtn:SetPoint("BOTTOMLEFT", notesPanel, "BOTTOMLEFT", 16, 16); addBtn:SetText("Add Note")
    addBtn:SetScript("OnClick", function()
        if IS_GetOption("editorButtonToggle", true) ~= false and GUI.editorOpen and GUI.editorMode == "add" then
            IS_CloseEditor()
        else
            IS_OpenEditor(GUI.selected.itemID or API.GetHoveredItemID(), nil, "")
        end
    end)

    local editBtn = CreateFrame("Button", nil, notesPanel, "UIPanelButtonTemplate")
    editBtn:SetSize(80,22); editBtn:SetPoint("LEFT", addBtn, "RIGHT", 6, 0); editBtn:SetText("Edit Note")
    editBtn:SetScript("OnClick", function()
        if IS_GetOption("editorButtonToggle", true) ~= false and GUI.editorOpen and GUI.editorMode == "edit" then
            IS_CloseEditor()
        else
            EditSelectedNote()
        end
    end)

    local delBtn = CreateFrame("Button", nil, notesPanel, "UIPanelButtonTemplate")
    delBtn:SetSize(100,22); delBtn:SetPoint("LEFT", editBtn, "RIGHT", 6, 0); delBtn:SetText("Delete")
    delBtn:SetScript("OnClick", DeleteSelectedNote)

    local catBtn = CreateFrame("Button", nil, notesPanel, "UIPanelButtonTemplate")
    catBtn:SetSize(110,22)
    catBtn:SetPoint("BOTTOMRIGHT", notesPanel, "BOTTOMRIGHT", -36, 16)
    catBtn:SetText("Category")
    GUI.categoryButton = catBtn
    IS_AddTooltip(catBtn, "Assign the selected note to a category.")
    catBtn:SetScript("OnClick", function(self)
        if not IS_CategoriesEnabled() then return end
        if not (GUI.selected.itemID and GUI.selected.index) then
            API.Print("Select a note first.")
            return
        end
        local itemID, index = GUI.selected.itemID, GUI.selected.index
        local profile = API.ActiveProfileName()
        local list = API.GetAllNotes()[itemID]
        local originalNote = list and list[index]
        if not originalNote then API.Print("The selected note no longer exists."); return end
        local names = IS_GetSortedCategoryNames(true)
        local pageSize = 12
        local pages = math.max(1, math.ceil(#names / pageSize))
        GUI.categoryMenuFrame = GUI.categoryMenuFrame or CreateFrame("Frame", "ItemScribe_CategoryMenu", UIParent, "UIDropDownMenuTemplate")
        local function ShowPage(page)
            local current = API.GetAllNotes()[itemID]
            if API.ActiveProfileName() ~= profile or not current or current[index] ~= originalNote then CloseDropDownMenus(); return end
            local menu = { { text = ("Set Category (%d/%d)"):format(page, pages), isTitle = true, notCheckable = true } }
            if page > 1 then table.insert(menu, { text = "Previous page", notCheckable = true, func = function() ShowPage(page - 1) end }) end
            for i = (page - 1) * pageSize + 1, math.min(page * pageSize, #names) do
                local name = names[i]
                table.insert(menu, {
                    text = name,
                    notCheckable = true,
                    func = function()
                        local active = API.GetAllNotes()[itemID]
                        if API.ActiveProfileName() ~= profile or GUI.selected.itemID ~= itemID or GUI.selected.index ~= index or not active or active[index] ~= originalNote then
                            API.Print("Select the note again before assigning a category.")
                            CloseDropDownMenus()
                            return
                        end
                        if API.SetNoteCategory(itemID, index, name) then API.Print("Category set to "..name..".") end
                    end,
                })
            end
            if page < pages then table.insert(menu, { text = "Next page", notCheckable = true, func = function() ShowPage(page + 1) end }) end
            table.insert(menu, { text = "Close", notCheckable = true, func = function() CloseDropDownMenus() end })
            CloseDropDownMenus()
            EasyMenu(menu, GUI.categoryMenuFrame, self, 0, 0, "MENU")
        end
        ShowPage(1)
    end)

    IS_UpdateCategoryUI = function()
        local enabled = IS_CategoriesEnabled()
        if GUI.categoryDrop then if enabled then GUI.categoryDrop:Show() else GUI.categoryDrop:Hide() end end
        if GUI.categoryButton then if enabled then GUI.categoryButton:Show() else GUI.categoryButton:Hide() end end
        if not enabled then GUI.categoryFilter = "all" end
        if RefreshCategoryFilter then RefreshCategoryFilter() end
        if GUI.categoriesDisabledText then if enabled then GUI.categoriesDisabledText:Hide() else GUI.categoriesDisabledText:Show() end end
        if RefreshCategoryManager then RefreshCategoryManager() end
        RefreshList()
    end
    IS_UpdateCategoryUI()

    -- Larger note editor (hidden by default)
    local editor = CreateFrame("Frame", "ItemScribe_EditorPanel", notesPanel)
    editor:SetPoint("BOTTOMLEFT", notesPanel, "BOTTOMLEFT", 12, 44)
    editor:SetPoint("BOTTOMRIGHT", notesPanel, "BOTTOMRIGHT", -12, 44)
    editor:SetHeight(118)
    editor:SetFrameLevel(notesPanel:GetFrameLevel() + 8)
    editor:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    editor:SetBackdropColor(0, 0, 0, 0.96)
    editor:SetBackdropBorderColor(0.55, 0.55, 0.55, 0.95)
    editor:Hide()
    GUI.editorPanel = editor

    local editTitle = editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    editTitle:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -8)
    editTitle:SetText("Add Note")
    GUI.editTitle = editTitle

    local itemLabel = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    itemLabel:SetPoint("TOPLEFT", editTitle, "BOTTOMLEFT", 0, -8)
    itemLabel:SetText("Item/link/id:")

    local itemBox = IS_CreateStyledEditBox(editor, "ItemScribe_ItemTargetBox", 250, 20, false)
    itemBox:SetPoint("LEFT", itemLabel, "RIGHT", 8, 0)
    itemBox:SetScript("OnEnterPressed", function(self) IS_LoadEditorTargetFromBox(false); self:ClearFocus() end)
    itemBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    GUI.itemBox = itemBox

    local loadItemBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    loadItemBtn:SetSize(52, 20)
    loadItemBtn:SetPoint("LEFT", itemBox, "RIGHT", 8, 0)
    loadItemBtn:SetText("Load")
    loadItemBtn:SetScript("OnClick", function() IS_LoadEditorTargetFromBox(false) end)

    local eb = IS_CreateStyledEditBox(editor, "ItemScribe_EditBox", 100, 70, true)
    eb:SetMaxLetters(2000)
    eb:SetPoint("TOPLEFT", itemLabel, "BOTTOMLEFT", 0, -8)
    eb:SetPoint("BOTTOMRIGHT", editor, "BOTTOMRIGHT", -98, 10)
    eb:SetScript("OnEscapePressed", function(self)
        IS_CloseEditor()
        self:ClearFocus()
    end)
    GUI.editBox = eb

    local saveBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    saveBtn:SetSize(76, 22)
    saveBtn:SetPoint("TOPRIGHT", editor, "TOPRIGHT", -12, -38)
    saveBtn:SetText("Save")
    saveBtn:SetScript("OnClick", SaveEditBox)

    local cancelBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    cancelBtn:SetSize(76, 22)
    cancelBtn:SetPoint("TOP", saveBtn, "BOTTOM", 0, -8)
    cancelBtn:SetText("Cancel")
    cancelBtn:SetScript("OnClick", function()
        IS_CloseEditor()
    end)


    -- Categories tab
    local catTitle = categoriesPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    catTitle:SetPoint("TOPLEFT", categoriesPanel, "TOPLEFT", 20, -22)
    catTitle:SetText("Categories")

    local catHint = categoriesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    catHint:SetPoint("TOPLEFT", catTitle, "BOTTOMLEFT", 0, -8)
    catHint:SetWidth(570)
    catHint:SetJustifyH("LEFT")
    catHint:SetText("Create, rename, delete and color categories for the active profile. Deleting a category moves its notes to Uncategorized.")

    local catDisabled = categoriesPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    catDisabled:SetPoint("TOPLEFT", catHint, "BOTTOMLEFT", 0, -18)
    catDisabled:SetText("Categories are disabled in Config.")
    GUI.categoriesDisabledText = catDisabled

    local catRows = {}
    GUI.categoryRows = catRows

    local selectedCatLabel = categoriesPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    selectedCatLabel:SetPoint("TOPLEFT", catHint, "BOTTOMLEFT", 320, -22)
    selectedCatLabel:SetText("Selected: none")
    GUI.selectedCategoryLabel = selectedCatLabel

    local createCatBtn = CreateFrame("Button", nil, categoriesPanel, "UIPanelButtonTemplate")
    createCatBtn:SetSize(90, 22)
    createCatBtn:SetPoint("TOPLEFT", catHint, "BOTTOMLEFT", 0, -18)
    createCatBtn:SetText("Create")

    local renameCatBtn = CreateFrame("Button", nil, categoriesPanel, "UIPanelButtonTemplate")
    renameCatBtn:SetSize(90, 22)
    renameCatBtn:SetPoint("LEFT", createCatBtn, "RIGHT", 8, 0)
    renameCatBtn:SetText("Rename")

    local deleteCatBtn = CreateFrame("Button", nil, categoriesPanel, "UIPanelButtonTemplate")
    deleteCatBtn:SetSize(90, 22)
    deleteCatBtn:SetPoint("LEFT", renameCatBtn, "RIGHT", 8, 0)
    deleteCatBtn:SetText("Delete")

    local colorCatLabel = categoriesPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    colorCatLabel:SetPoint("TOPLEFT", selectedCatLabel, "BOTTOMLEFT", 0, -18)
    colorCatLabel:SetText("Color RGB:")

    local catR = IS_CreateStyledEditBox(categoriesPanel, nil, 36, 20, false)
    catR:SetNumeric(true); catR:SetMaxLetters(3); catR:SetPoint("LEFT", colorCatLabel, "RIGHT", 8, 0)
    local catG = IS_CreateStyledEditBox(categoriesPanel, nil, 36, 20, false)
    catG:SetNumeric(true); catG:SetMaxLetters(3); catG:SetPoint("LEFT", catR, "RIGHT", 6, 0)
    local catB = IS_CreateStyledEditBox(categoriesPanel, nil, 36, 20, false)
    catB:SetNumeric(true); catB:SetMaxLetters(3); catB:SetPoint("LEFT", catG, "RIGHT", 6, 0)

    local applyCatColorBtn = CreateFrame("Button", nil, categoriesPanel, "UIPanelButtonTemplate")
    applyCatColorBtn:SetSize(60, 22)
    applyCatColorBtn:SetPoint("LEFT", catB, "RIGHT", 8, 0)
    applyCatColorBtn:SetText("Apply")

    local function CatTo255(v)
        return math.floor(((tonumber(v) or 0) * 255) + 0.5)
    end

    local function SetSelectedCategory(name)
        GUI.selectedCategory = name
        if selectedCatLabel then selectedCatLabel:SetText("Selected: "..tostring(name or "none")) end
        if name and API.GetCategoryColor then
            local r,g,b = API.GetCategoryColor(name)
            catR:SetNumber(CatTo255(r)); catG:SetNumber(CatTo255(g)); catB:SetNumber(CatTo255(b))
        end
        if RefreshCategoryManager then RefreshCategoryManager() end
    end

    local categoryScroll = CreateFrame("ScrollFrame", "ItemScribe_CategoryScroll", categoriesPanel, "FauxScrollFrameTemplate")
    categoryScroll:SetPoint("TOPLEFT", createCatBtn, "BOTTOMLEFT", 0, -14)
    categoryScroll:SetPoint("BOTTOMLEFT", categoriesPanel, "BOTTOMLEFT", 20, 20)
    categoryScroll:SetWidth(292)
    GUI.categoryScroll = categoryScroll
    categoryScroll:SetScript("OnVerticalScroll", function(self, value)
        FauxScrollFrame_OnVerticalScroll(self, value, 25, RefreshCategoryManager)
    end)
    categoryScroll:EnableMouseWheel(true)
    categoryScroll:SetScript("OnMouseWheel", function(self, delta)
        local visible = self.displayCount or 1
        local count = #IS_GetSortedCategoryNames(true)
        local offset = math.max(0, math.min(math.max(0, count - visible), (FauxScrollFrame_GetOffset(self) or 0) - delta))
        self:SetVerticalScroll(offset * 25)
        FauxScrollFrame_OnVerticalScroll(self, offset * 25, 25, RefreshCategoryManager)
    end)
    for i = 1, 28 do
        local row = CreateFrame("Button", nil, categoriesPanel)
        row:SetSize(270, 22)
        row:SetPoint("TOPLEFT", categoryScroll, "TOPLEFT", 0, -(i - 1) * 25)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        if row.text.SetWordWrap then row.text:SetWordWrap(false) end
        row.text:SetJustifyH("LEFT")
        row.highlight = row:CreateTexture(nil, "BACKGROUND")
        row.highlight:SetAllPoints(row)
        row.highlight:SetTexture(1, 1, 1, 0.08)
        row.highlight:Hide()
        row:SetScript("OnClick", function(self)
            if self.categoryName then SetSelectedCategory(self.categoryName) end
        end)
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta)
            categoryScroll:GetScript("OnMouseWheel")(categoryScroll, delta)
        end)
        catRows[i] = row
    end

    RefreshCategoryManager = function()
        if not categoriesPanel then return end
        local enabled = IS_CategoriesEnabled()
        if catDisabled then if enabled then catDisabled:Hide() else catDisabled:Show() end end
        local controls = { selectedCatLabel, createCatBtn, renameCatBtn, deleteCatBtn, colorCatLabel, catR, catG, catB, applyCatColorBtn }
        for _, c in ipairs(controls) do if c then if enabled then c:Show() else c:Hide() end end end
        for _, row in ipairs(catRows) do if enabled then row:Show() else row:Hide() end end
        if not enabled then categoryScroll:Hide(); return end

        local names = IS_GetSortedCategoryNames(true)
        local display = math.max(1, math.min(#catRows, math.floor(((categoryScroll:GetHeight() or 250) + 3) / 25)))
        categoryScroll.displayCount = display
        local offset = math.max(0, math.min(FauxScrollFrame_GetOffset(categoryScroll) or 0, math.max(0, #names - display)))
        if offset ~= (FauxScrollFrame_GetOffset(categoryScroll) or 0) then categoryScroll:SetVerticalScroll(offset * 25) end
        categoryScroll.offset = offset
        -- The Wrath updater restores the frame when scrolling is needed, including after re-enable.
        FauxScrollFrame_Update(categoryScroll, #names, display, 25)
        local counts = API.GetCategoryNoteCounts and API.GetCategoryNoteCounts() or {}
        if not GUI.selectedCategory or (GUI.selectedCategory ~= "Uncategorized" and not ((API.GetCategories and API.GetCategories() or {})[GUI.selectedCategory])) then
            GUI.selectedCategory = names[1] or "Uncategorized"
            local r, green, b = API.GetCategoryColor(GUI.selectedCategory)
            catR:SetNumber(CatTo255(r)); catG:SetNumber(CatTo255(green)); catB:SetNumber(CatTo255(b))
        end
        if selectedCatLabel then selectedCatLabel:SetText("Selected: "..tostring(GUI.selectedCategory or "none")) end
        for i, row in ipairs(catRows) do
            local name = i <= display and names[i + offset] or nil
            if name then
                row.categoryName = name
                row:Show()
                local count = counts[name] or 0
                local hex = IS_GetCategoryColorCode(name)
                row.text:SetText(hex..name.."|r  ("..count.." note"..(count == 1 and "" or "s")..")")
                if GUI.selectedCategory == name then row.highlight:Show() else row.highlight:Hide() end
            else
                row.categoryName = nil
                row:Hide()
            end
        end
    end

    createCatBtn:SetScript("OnClick", function()
        StaticPopupDialogs["ITEMSCRIBE_CREATE_CATEGORY"] = {
            text = "New category name:", button1 = "Create", button2 = "Cancel", hasEditBox = true,
            OnAccept = function(self)
                local name = self.editBox:GetText()
                if name and name ~= "" and API.EnsureCategory then
                    API.EnsureCategory(name)
                    SetSelectedCategory(name)
                    if RefreshCategoryFilter then RefreshCategoryFilter() end
                    RefreshList()
                end
            end,
            EditBoxOnEnterPressed = function(self) self:GetParent().button1:Click() end,
            timeout = 0, whileDead = true, hideOnEscape = true
        }
        StaticPopup_Show("ITEMSCRIBE_CREATE_CATEGORY")
    end)

    renameCatBtn:SetScript("OnClick", function()
        local old = GUI.selectedCategory
        if not old or old == "Uncategorized" then API.Print("Uncategorized cannot be renamed.") return end
        StaticPopupDialogs["ITEMSCRIBE_RENAME_CATEGORY"] = {
            text = "Rename category '"..old.."':", button1 = "Rename", button2 = "Cancel", hasEditBox = true,
            OnAccept = function(self)
                local newName = self.editBox:GetText()
                if API.RenameCategory then
                    local ok, err = API.RenameCategory(old, newName)
                    if ok then
                        API.Print("Category renamed: "..old.." -> "..newName)
                        SetSelectedCategory(newName)
                        if RefreshCategoryFilter then RefreshCategoryFilter() end
                        RefreshList()
                    else
                        API.Print(err or "Could not rename category.")
                    end
                end
            end,
            EditBoxOnEnterPressed = function(self) self:GetParent().button1:Click() end,
            timeout = 0, whileDead = true, hideOnEscape = true
        }
        StaticPopup_Show("ITEMSCRIBE_RENAME_CATEGORY")
    end)

    deleteCatBtn:SetScript("OnClick", function()
        local target = GUI.selectedCategory
        if not target or target == "Uncategorized" then API.Print("Uncategorized cannot be deleted.") return end
        GUI.pendingCategoryDelete = target
        StaticPopupDialogs["ITEMSCRIBE_CONFIRM_DELETE_CATEGORY"] = {
            text = "Delete category '"..target.."'? Notes in this category will become Uncategorized.",
            button1 = "Delete", button2 = "Cancel",
            OnAccept = function()
                local t = GUI.pendingCategoryDelete
                if t and API.DeleteCategory then
                    local ok, err = API.DeleteCategory(t)
                    if ok then
                        API.Print("Category deleted: "..t)
                        SetSelectedCategory("Uncategorized")
                        if RefreshCategoryFilter then RefreshCategoryFilter() end
                        RefreshList()
                    else
                        API.Print(err or "Could not delete category.")
                    end
                end
                GUI.pendingCategoryDelete = nil
            end,
            OnCancel = function() GUI.pendingCategoryDelete = nil end,
            timeout = 0, whileDead = true, hideOnEscape = true,
        }
        StaticPopup_Show("ITEMSCRIBE_CONFIRM_DELETE_CATEGORY")
    end)

    applyCatColorBtn:SetScript("OnClick", function()
        local target = GUI.selectedCategory
        if not target then API.Print("Select a category first.") return end
        local rr, gg, bb = API.ParseColorParts(catR:GetText(), catG:GetText(), catB:GetText())
        if rr and API.SetCategoryColor then
            API.SetCategoryColor(target, rr, gg, bb)
            API.Print("Category color updated: "..target)
            RefreshCategoryManager()
            if RefreshCategoryFilter then RefreshCategoryFilter() end
            RefreshList()
        else
            API.Print("Use RGB values like 255 200 0.")
        end
    end)

    RefreshCategoryManager()

    -- Import / Export tab
    local importTitle = importPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    importTitle:SetPoint("TOPLEFT", importPanel, "TOPLEFT", 20, -22)
    importTitle:SetText("Import / Export")

    local importHint = importPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    importHint:SetPoint("TOPLEFT", importTitle, "BOTTOMLEFT", 0, -8)
    importHint:SetWidth(570)
    importHint:SetJustifyH("LEFT")
    importHint:SetText("Export copies the active profile into the box. Import appends notes from the box into the active profile.")

    local exportBtn = CreateFrame("Button", nil, importPanel, "UIPanelButtonTemplate")
    exportBtn:SetSize(150, 24)
    exportBtn:SetPoint("TOPLEFT", importHint, "BOTTOMLEFT", 0, -12)
    exportBtn:SetText("Export Active Profile")
    exportBtn:SetScript("OnClick", function()
        IS_SetImportExportText(IS_BuildExportText())
        API.Print("Export text generated for profile: "..API.ActiveProfileName())
    end)

    local importBtn = CreateFrame("Button", nil, importPanel, "UIPanelButtonTemplate")
    importBtn:SetSize(150, 24)
    importBtn:SetPoint("LEFT", exportBtn, "RIGHT", 8, 0)
    importBtn:SetText("Import Into Active")
    importBtn:SetScript("OnClick", function()
        local imported, itemCount = IS_ImportTextIntoActiveProfile(GUI.importExportBox and GUI.importExportBox:GetText() or "")
        RefreshList()
        API.Print(("Imported %d note(s) across %d item(s) into profile '%s'."):format(imported or 0, itemCount or 0, API.ActiveProfileName()))
    end)

    local selectAllBtn = CreateFrame("Button", nil, importPanel, "UIPanelButtonTemplate")
    selectAllBtn:SetSize(80, 24)
    selectAllBtn:SetPoint("LEFT", importBtn, "RIGHT", 8, 0)
    selectAllBtn:SetText("Select All")
    selectAllBtn:SetScript("OnClick", function()
        if GUI.importExportBox and GUI.importExportBox.HighlightText then
            GUI.importExportBox:SetFocus()
            GUI.importExportBox:HighlightText()
        end
    end)

    local clearBtn = CreateFrame("Button", nil, importPanel, "UIPanelButtonTemplate")
    clearBtn:SetSize(70, 24)
    clearBtn:SetPoint("LEFT", selectAllBtn, "RIGHT", 8, 0)
    clearBtn:SetText("Clear")
    clearBtn:SetScript("OnClick", function()
        if GUI.importExportBox then GUI.importExportBox:SetText("") end
    end)

    local importScroll = CreateFrame("ScrollFrame", "ItemScribe_ImportExportScroll", importPanel, "UIPanelScrollFrameTemplate")
    importScroll:SetPoint("TOPLEFT", exportBtn, "BOTTOMLEFT", 0, -12)
    importScroll:SetPoint("BOTTOMRIGHT", importPanel, "BOTTOMRIGHT", -46, 32)
    GUI.importExportScroll = importScroll

    local importBox = IS_CreateStyledEditBox(importScroll, "ItemScribe_ImportExportBox", 560, 300, true)
    importBox:SetPoint("TOPLEFT", importScroll, "TOPLEFT", 0, 0)
    importBox:SetMaxLetters(60000)
    importScroll:SetScrollChild(importBox)
    importBox:SetScript("OnTextChanged", function(self)
        IS_ResizeImportExportBox()
    end)
    importBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    GUI.importExportBox = importBox

    -- Config panel
    local generalSec = IS_CreateConfigSection(configContent, "General", 12, -8, 520, 124)
    local displaySec = IS_CreateConfigSection(configContent, "Tooltip / Categories", 12, -142, 520, 210)
    local windowSec = IS_CreateConfigSection(configContent, "Window / Layout", 12, -364, 520, 300)
    local textSec = IS_CreateConfigSection(configContent, "Tooltip Text", 12, -686, 520, 132)
    local resetSec = IS_CreateConfigSection(configContent, "Reset", 12, -830, 520, 58)

    local versionLabel = configContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    versionLabel:SetPoint("TOPLEFT", generalSec, "TOPLEFT", 12, -28)
    local addonVersion = (GetAddOnMetadata and GetAddOnMetadata("ItemScribe", "Version")) or "5.48.008"
    versionLabel:SetText("ItemScribe version: "..addonVersion)

    local cbChat = CreateFrame("CheckButton", "ItemScribe_Config_ShowChat", configContent, "UICheckButtonTemplate")
    cbChat:SetPoint("TOPLEFT", versionLabel, "BOTTOMLEFT", 0, -8); GetCheckTextRegion(cbChat):SetText("Show chat confirmation")
    cbChat:SetChecked(ItemScribeDB.options.showChat)
    cbChat:SetScript("OnClick", function(self) ItemScribeDB.options.showChat = self:GetChecked() end)
    IS_AddTooltip(cbChat, "Shows a chat message when ItemScribe saves or changes something.")

    local cbMini = CreateFrame("CheckButton", "ItemScribe_Config_ShowMinimap", configContent, "UICheckButtonTemplate")
    cbMini:SetPoint("TOPLEFT", cbChat, "BOTTOMLEFT", 0, -10); GetCheckTextRegion(cbMini):SetText("Show minimap button")
    cbMini:SetChecked(not (ItemScribeDB.options and ItemScribeDB.options.minimap and ItemScribeDB.options.minimap.hide))
    cbMini:SetScript("OnClick", function(self)
        ItemScribeDB.options.minimap = ItemScribeDB.options.minimap or {}
        ItemScribeDB.options.minimap.hide = not self:GetChecked()
        API.Minimap_Show(not ItemScribeDB.options.minimap.hide)
    end)
    IS_AddTooltip(cbMini, "Shows or hides the ItemScribe minimap button.")

    local cbWrap = CreateFrame("CheckButton", "ItemScribe_Config_TooltipWrap", configContent, "UICheckButtonTemplate")
    cbWrap:SetPoint("TOPLEFT", displaySec, "TOPLEFT", 12, -28)
    GetCheckTextRegion(cbWrap):SetText("Wrap tooltip notes")
    cbWrap:SetChecked(IS_GetOption("tooltipWrap", true) ~= false)
    cbWrap:SetScript("OnClick", function(self)
        ItemScribeDB.options.tooltipWrap = self:GetChecked() and true or false
    end)
    IS_AddTooltip(cbWrap, "When enabled, long notes wrap across multiple tooltip lines. When disabled, notes use the max-character limit and colored dots.")

    local cbCategories = CreateFrame("CheckButton", "ItemScribe_Config_EnableCategories", configContent, "UICheckButtonTemplate")
    cbCategories:SetPoint("TOPLEFT", cbWrap, "BOTTOMLEFT", 0, -10)
    GetCheckTextRegion(cbCategories):SetText("Enable categories")
    cbCategories:SetChecked(IS_CategoriesEnabled())
    cbCategories:SetScript("OnClick", function(self)
        ItemScribeDB.options.categoriesEnabled = self:GetChecked() and true or false
        if IS_UpdateCategoryUI then IS_UpdateCategoryUI() end
        RefreshList()
    end)
    IS_AddTooltip(cbCategories, "Enables category management, the Notes category filter, and the Category button. Turning this off hides category UI but keeps category data saved.")

    local cbTooltipCategories = CreateFrame("CheckButton", "ItemScribe_Config_ShowTooltipCategories", configContent, "UICheckButtonTemplate")
    cbTooltipCategories:SetPoint("TOPLEFT", cbCategories, "BOTTOMLEFT", 0, -10)
    GetCheckTextRegion(cbTooltipCategories):SetText("Show categories in item tooltip")
    cbTooltipCategories:SetChecked(IS_TooltipCategoriesEnabled())
    cbTooltipCategories:SetScript("OnClick", function(self)
        ItemScribeDB.options.showTooltipCategories = self:GetChecked() and true or false
    end)
    IS_AddTooltip(cbTooltipCategories, "When enabled, item tooltips show category names before categorized notes. Disable it to keep tooltip notes cleaner while categories still work in the GUI.")

    local tagRGBLabel = configContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tagRGBLabel:SetPoint("TOPLEFT", cbTooltipCategories, "BOTTOMLEFT", 0, -16)
    tagRGBLabel:SetText("Default category RGB:")

    local function To255(v)
        return math.floor(((tonumber(v) or 0) * 255) + 0.5)
    end

    local tagR = IS_CreateStyledEditBox(configContent, nil, 36, 20, false)
    tagR:SetNumeric(true); tagR:SetMaxLetters(3)
    tagR:SetPoint("LEFT", tagRGBLabel, "RIGHT", 8, 0); tagR:SetNumber(To255(ItemScribeDB.options.categoryDefaultR or 1))

    local tagG = IS_CreateStyledEditBox(configContent, nil, 36, 20, false)
    tagG:SetNumeric(true); tagG:SetMaxLetters(3)
    tagG:SetPoint("LEFT", tagR, "RIGHT", 6, 0); tagG:SetNumber(To255(ItemScribeDB.options.categoryDefaultG or 0.82))

    local tagB = IS_CreateStyledEditBox(configContent, nil, 36, 20, false)
    tagB:SetNumeric(true); tagB:SetMaxLetters(3)
    tagB:SetPoint("LEFT", tagG, "RIGHT", 6, 0); tagB:SetNumber(To255(ItemScribeDB.options.categoryDefaultB or 0.18))

    local applyTagRGB = CreateFrame("Button", nil, configContent, "UIPanelButtonTemplate")
    applyTagRGB:SetSize(60,22); applyTagRGB:SetPoint("LEFT", tagB, "RIGHT", 8, 0); applyTagRGB:SetText("Apply")
    applyTagRGB:SetScript("OnClick", function()
        local rr, gg, bb = API.ParseColorParts(tagR:GetText(), tagG:GetText(), tagB:GetText())
        if rr then
            ItemScribeDB.options.categoryDefaultR = rr
            ItemScribeDB.options.categoryDefaultG = gg
            ItemScribeDB.options.categoryDefaultB = bb
            API.Print("Default category color updated. New categories will use it.")
        else
            API.Print("Use RGB values like 255 200 0.")
        end
    end)
    IS_AddTooltip(applyTagRGB, "Default RGB color used by newly created/imported categories. Existing categories keep their own colors from the Categories tab.")

    local cbEditorToggle = CreateFrame("CheckButton", "ItemScribe_Config_EditorButtonToggle", configContent, "UICheckButtonTemplate")
    cbEditorToggle:SetPoint("TOPLEFT", windowSec, "TOPLEFT", 12, -28)
    GetCheckTextRegion(cbEditorToggle):SetText("Add/Edit buttons toggle drawer")
    cbEditorToggle:SetChecked(IS_GetOption("editorButtonToggle", true) ~= false)
    cbEditorToggle:SetScript("OnClick", function(self)
        ItemScribeDB.options.editorButtonToggle = self:GetChecked() and true or false
    end)
    IS_AddTooltip(cbEditorToggle, "When enabled, pressing Add Note again closes the Add drawer, and pressing Edit Note again closes the Edit drawer.")

    local cbCenterSearch = CreateFrame("CheckButton", "ItemScribe_Config_CenterSearch", configContent, "UICheckButtonTemplate")
    cbCenterSearch:SetPoint("TOPLEFT", cbEditorToggle, "BOTTOMLEFT", 0, -10)
    GetCheckTextRegion(cbCenterSearch):SetText("Center search bar")
    cbCenterSearch:SetChecked(IS_GetOption("centerSearch", true) ~= false)
    cbCenterSearch:SetScript("OnClick", function(self)
        ItemScribeDB.options.centerSearch = self:GetChecked() and true or false
        IS_ApplySearchLayout()
    end)
    IS_AddTooltip(cbCenterSearch, "Keeps the Notes search field visually centered. Disable it to align search closer to the left/profile area.")

    local cbLockWindow = CreateFrame("CheckButton", "ItemScribe_Config_LockWindowPosition", configContent, "UICheckButtonTemplate")
    cbLockWindow:SetPoint("TOPLEFT", cbCenterSearch, "BOTTOMLEFT", 0, -10)
    GetCheckTextRegion(cbLockWindow):SetText("Lock window position")
    cbLockWindow:SetChecked(IS_GetOption("lockWindowPosition", false) == true)
    cbLockWindow:SetScript("OnClick", function(self)
        ItemScribeDB.options.lockWindowPosition = self:GetChecked() and true or false
    end)
    IS_AddTooltip(cbLockWindow, "Prevents dragging the ItemScribe window by accident. Resize handle still works if enabled.")

    local cbResizeHandle = CreateFrame("CheckButton", "ItemScribe_Config_WindowResizeHandle", configContent, "UICheckButtonTemplate")
    cbResizeHandle:SetPoint("TOPLEFT", cbLockWindow, "BOTTOMLEFT", 0, -10)
    GetCheckTextRegion(cbResizeHandle):SetText("Enable resize handle")
    cbResizeHandle:SetChecked(IS_GetOption("windowResizeHandle", true) ~= false)
    cbResizeHandle:SetScript("OnClick", function(self)
        ItemScribeDB.options.windowResizeHandle = self:GetChecked() and true or false
        IS_UpdateResizeHandle()
    end)
    IS_AddTooltip(cbResizeHandle, "Shows a small handle at the bottom of the window. Drag it up or down to resize ItemScribe vertically.")

    local cbResizeTooltip = CreateFrame("CheckButton", "ItemScribe_Config_ResizeHandleTooltip", configContent, "UICheckButtonTemplate")
    cbResizeTooltip:SetPoint("TOPLEFT", cbResizeHandle, "BOTTOMLEFT", 0, -10)
    GetCheckTextRegion(cbResizeTooltip):SetText("Show resize handle tooltip")
    cbResizeTooltip:SetChecked(IS_GetOption("resizeHandleTooltip", true) ~= false)
    cbResizeTooltip:SetScript("OnClick", function(self)
        ItemScribeDB.options.resizeHandleTooltip = self:GetChecked() and true or false
    end)
    IS_AddTooltip(cbResizeTooltip, "Shows or hides the tooltip when hovering the bottom resize handle. The handle itself still works either way.")

    local resizeStyleLabel = configContent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    resizeStyleLabel:SetPoint("TOPLEFT", cbResizeTooltip, "BOTTOMLEFT", 0, -14)
    resizeStyleLabel:SetText("Resize handle style:")

    local resizeStyleDrop = CreateFrame("Frame", "ItemScribe_ResizeHandleStyleDrop", configContent, "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(resizeStyleDrop, 210)
    resizeStyleDrop:SetPoint("TOPLEFT", resizeStyleLabel, "BOTTOMLEFT", -16, -2)
    UIDropDownMenu_SetText(resizeStyleDrop, IS_GetResizeHandleStyleLabel())
    UIDropDownMenu_Initialize(resizeStyleDrop, function(self, level)
        for _, style in ipairs(IS_RESIZE_HANDLE_STYLES) do
            local s = style
            local info = UIDropDownMenu_CreateInfo()
            info.text = s.label
            info.checked = (IS_GetResizeHandleStyleKey() == s.key)
            info.func = function()
                ItemScribeDB.options.resizeHandleStyle = s.key
                UIDropDownMenu_SetText(resizeStyleDrop, s.label)
                CloseDropDownMenus()
                IS_UpdateResizeHandle()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)
    IS_AddTooltip(resizeStyleDrop, "Choose how the bottom resize handle looks. The handle is still hidden completely if Enable resize handle is unchecked.")

    local fontLabel = configContent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    fontLabel:SetPoint("TOPLEFT", textSec, "TOPLEFT", 12, -28); fontLabel:SetText("Tooltip font size:")
    local fontEB = IS_CreateStyledEditBox(configContent, nil, 42, 20, false)
    fontEB:SetNumeric(true); fontEB:SetMaxLetters(2)
    fontEB:SetPoint("LEFT", fontLabel, "RIGHT", 6, 0)
    fontEB:SetNumber(ItemScribeDB.options.fontSize or 12)
    fontEB:SetScript("OnEnterPressed", function(self) local n=self:GetNumber(); if n>=8 and n<=32 then ItemScribeDB.options.fontSize=n; API.Print("Tooltip font size set to "..n) end self:ClearFocus() end)

    local maxLabel = configContent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    maxLabel:SetPoint("TOPLEFT", fontLabel, "BOTTOMLEFT", 0, -18); maxLabel:SetText("Max chars / wrap width:")
    local maxEB = IS_CreateStyledEditBox(configContent, nil, 50, 20, false)
    maxEB:SetNumeric(true); maxEB:SetMaxLetters(3)
    maxEB:SetPoint("LEFT", maxLabel, "RIGHT", 6, 0)
    maxEB:SetNumber(ItemScribeDB.options.tooltipMaxChars or 80)
    maxEB:SetScript("OnEnterPressed", function(self)
        local n = self:GetNumber()
        if n and n >= 10 and n <= 500 then
            ItemScribeDB.options.tooltipMaxChars = n
            API.Print("Tooltip max chars / wrap width set to "..n)
        else
            API.Print("Use a value from 10 to 500.")
        end
        self:ClearFocus()
    end)

    local dotsLabel = configContent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    dotsLabel:SetPoint("TOPLEFT", maxLabel, "BOTTOMLEFT", 0, -22); dotsLabel:SetText("Dots color RGB:")

    local dotR = IS_CreateStyledEditBox(configContent, nil, 36, 20, false)
    dotR:SetNumeric(true); dotR:SetMaxLetters(3)
    dotR:SetPoint("LEFT", dotsLabel, "RIGHT", 8, 0); dotR:SetNumber(To255(ItemScribeDB.options.ellipsisR or 0))

    local dotG = IS_CreateStyledEditBox(configContent, nil, 36, 20, false)
    dotG:SetNumeric(true); dotG:SetMaxLetters(3)
    dotG:SetPoint("LEFT", dotR, "RIGHT", 6, 0); dotG:SetNumber(To255(ItemScribeDB.options.ellipsisG or 1))

    local dotB = IS_CreateStyledEditBox(configContent, nil, 36, 20, false)
    dotB:SetNumeric(true); dotB:SetMaxLetters(3)
    dotB:SetPoint("LEFT", dotG, "RIGHT", 6, 0); dotB:SetNumber(To255(ItemScribeDB.options.ellipsisB or 0))

    local applyDots = CreateFrame("Button", nil, configContent, "UIPanelButtonTemplate")
    applyDots:SetSize(60,22); applyDots:SetPoint("LEFT", dotB, "RIGHT", 8, 0); applyDots:SetText("Apply")
    applyDots:SetScript("OnClick", function()
        local rr, gg, bb = API.ParseColorParts(dotR:GetText(), dotG:GetText(), dotB:GetText())
        if rr then
            ItemScribeDB.options.ellipsisR = rr
            ItemScribeDB.options.ellipsisG = gg
            ItemScribeDB.options.ellipsisB = bb
            API.Print("Truncated dots color updated.")
        else
            API.Print("Use RGB values like 0 255 0.")
        end
    end)

    local resetBtn = CreateFrame("Button", "ItemScribe_ResetPos", configContent, "UIPanelButtonTemplate")
    resetBtn:SetSize(180,24); resetBtn:SetPoint("TOPLEFT", resetSec, "TOPLEFT", 12, -22)
    resetBtn:SetText("Reset Window Position")
    resetBtn:SetScript("OnClick", function() f:ClearAllPoints(); f:SetPoint("CENTER"); ItemScribeDB.options.guiPos={x=0,y=0} end)

    local resetSizeBtn = CreateFrame("Button", "ItemScribe_ResetSize", configContent, "UIPanelButtonTemplate")
    resetSizeBtn:SetSize(160,24); resetSizeBtn:SetPoint("LEFT", resetBtn, "RIGHT", 8, 0)
    resetSizeBtn:SetText("Reset Window Size")
    resetSizeBtn:SetScript("OnClick", function() IS_ResetWindowSize() end)

    -- Restore saved window position
    if ItemScribeDB and ItemScribeDB.options and ItemScribeDB.options.guiPos then
        f:ClearAllPoints()
        local x,y = ItemScribeDB.options.guiPos.x, ItemScribeDB.options.guiPos.y
        if x ~= 0 or y ~= 0 then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y) else f:SetPoint("CENTER") end
    end

    RefreshList()
end

function ItemScribeGUI_Toggle()
    if not GUI.frame then if ItemScribeGUI_Init then ItemScribeGUI_Init() end end
    if not GUI.frame then if API and API.Print then API.Print("GUI failed to initialize.") end return end
    if GUI.frame:IsShown() then GUI.frame:Hide(); API.Print("GUI toggled: hidden") else GUI.frame:Show(); RefreshList(); API.Print("GUI toggled: shown") end
end

