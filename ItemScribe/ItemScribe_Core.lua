-- ==========================================================================
-- ItemScribe_Core.lua
-- Core logic: notes, profiles, tooltip hooks, slash commands, minimap button
-- Version 5.48.008
-- ==========================================================================

ItemScribeDB = ItemScribeDB or {}

-- ----------------------------- Utilities -----------------------------------
local function Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[ItemScribe]|r "..tostring(msg))
    end
end

local function GetCharKey()
    return UnitName("player") .. "-" .. GetRealmName()
end

local function EnsureDB()
    if type(ItemScribeDB) ~= "table" then ItemScribeDB = {} end
    ItemScribeDB.profiles     = ItemScribeDB.profiles     or {}
    ItemScribeDB.charProfiles = ItemScribeDB.charProfiles or {}
    ItemScribeDB.options      = ItemScribeDB.options      or {}

    local opts = ItemScribeDB.options
    if opts.r == nil then opts.r = 0 end
    if opts.g == nil then opts.g = 1 end
    if opts.b == nil then opts.b = 0 end
    if opts.fontSize == nil then opts.fontSize = 12 end
    if opts.showChat == nil then opts.showChat = true end
    if type(opts.guiPos) ~= "table" then opts.guiPos = { x = 0, y = 0 } end

    -- Tooltip display options
    if opts.tooltipWrap == nil then opts.tooltipWrap = true end
    if opts.tooltipMaxChars == nil then opts.tooltipMaxChars = 80 end
    if opts.ellipsisR == nil then opts.ellipsisR = 0 end
    if opts.ellipsisG == nil then opts.ellipsisG = 1 end
    if opts.ellipsisB == nil then opts.ellipsisB = 0 end
    if opts.recentDays == nil then opts.recentDays = 14 end
    if opts.editorButtonToggle == nil then opts.editorButtonToggle = true end
    if opts.centerSearch == nil then opts.centerSearch = true end
    if opts.categoriesEnabled == nil then opts.categoriesEnabled = true end
    if opts.showTooltipCategories == nil then opts.showTooltipCategories = true end
    if opts.categoryDefaultR == nil then opts.categoryDefaultR = 1 end
    if opts.categoryDefaultG == nil then opts.categoryDefaultG = 0.82 end
    if opts.categoryDefaultB == nil then opts.categoryDefaultB = 0.18 end

    if type(opts.minimap) ~= "table" then
        opts.minimap = { angle = 180, hide = false }
    else
        if opts.minimap.angle == nil then opts.minimap.angle = 180 end
        if opts.minimap.hide == nil then opts.minimap.hide = false end
    end

    local key = GetCharKey()
    if not ItemScribeDB.charProfiles[key] then
        ItemScribeDB.charProfiles[key] = key
    end
    local prof = ItemScribeDB.charProfiles[key]
    if not ItemScribeDB.profiles[prof] then
        ItemScribeDB.profiles[prof] = { notes = {}, edited = {} }
    end

    for _, p in pairs(ItemScribeDB.profiles) do
        if type(p) == "table" then
            if type(p.notes) ~= "table" then p.notes = {} end
            if type(p.edited) ~= "table" then p.edited = {} end
            if type(p.categories) ~= "table" then p.categories = {} end
            if type(p.categories["Uncategorized"]) ~= "table" then
                p.categories["Uncategorized"] = { r = 0.75, g = 0.75, b = 0.75 }
            end
        end
    end
end

local function ActiveProfileName()
    EnsureDB()
    return ItemScribeDB.charProfiles[GetCharKey()]
end

local function EnsureProfile(name)
    EnsureDB()
    if not ItemScribeDB.profiles[name] then
        ItemScribeDB.profiles[name] = { notes = {}, edited = {} }
    end
end

local function CurrentProfile()
    EnsureDB()
    local name = ActiveProfileName()
    ItemScribeDB.profiles[name] = ItemScribeDB.profiles[name] or { notes = {}, edited = {} }
    ItemScribeDB.profiles[name].notes = ItemScribeDB.profiles[name].notes or {}
    ItemScribeDB.profiles[name].edited = ItemScribeDB.profiles[name].edited or {}
    ItemScribeDB.profiles[name].categories = ItemScribeDB.profiles[name].categories or {}
    if type(ItemScribeDB.profiles[name].categories["Uncategorized"]) ~= "table" then
        ItemScribeDB.profiles[name].categories["Uncategorized"] = { r = 0.75, g = 0.75, b = 0.75 }
    end
    return ItemScribeDB.profiles[name]
end

local function CurrentNotes()
    return CurrentProfile().notes
end

local TouchItem

local IS_UNCATEGORIZED = "Uncategorized"

local function IS_Trim(s)
    s = tostring(s or "")
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function NotifyProfileChanged()
    if ItemScribeGUI_ProfileChanged then ItemScribeGUI_ProfileChanged() end
end

local function NotifyNotesChanged(itemID, structuralChange)
    if ItemScribeGUI_NotesChanged then ItemScribeGUI_NotesChanged(itemID and tostring(itemID), structuralChange) end
end

local function GetProfileNames()
    EnsureDB()
    local names = {}
    for name in pairs(ItemScribeDB.profiles) do table.insert(names, name) end
    table.sort(names, function(a, b)
        local al, bl = string.lower(a), string.lower(b)
        if al == bl then return a < b end
        return al < bl
    end)
    return names
end

local function SwitchProfile(name)
    name = IS_Trim(name)
    if name == "" then return false, "Profile name is empty." end
    EnsureProfile(name)
    ItemScribeDB.charProfiles[GetCharKey()] = name
    NotifyProfileChanged()
    return true
end

local function RenameProfile(oldName, newName)
    EnsureDB()
    newName = IS_Trim(newName)
    if newName == "" then return false, "Profile name is empty." end
    if not ItemScribeDB.profiles[oldName] then return false, "Profile not found: "..tostring(oldName) end
    if oldName == newName then return true end
    if ItemScribeDB.profiles[newName] then return false, "Profile already exists: "..newName end
    ItemScribeDB.profiles[newName] = ItemScribeDB.profiles[oldName]
    ItemScribeDB.profiles[oldName] = nil
    for character, name in pairs(ItemScribeDB.charProfiles) do
        if name == oldName then ItemScribeDB.charProfiles[character] = newName end
    end
    NotifyProfileChanged()
    return true
end

local function DeleteProfile(name)
    EnsureDB()
    name = IS_Trim(name)
    if name == "" then return false, "Profile name is empty." end
    local fallback = ActiveProfileName()
    if name == fallback then return false, "Cannot delete active profile." end
    if not ItemScribeDB.profiles[name] then return false, "Profile not found: "..name end
    ItemScribeDB.profiles[name] = nil
    -- Assign a surviving profile even when the deleted name was an alt's default key.
    for character, assigned in pairs(ItemScribeDB.charProfiles) do
        if assigned == name then ItemScribeDB.charProfiles[character] = fallback end
    end
    if ItemScribeGUI_ProfileListChanged then ItemScribeGUI_ProfileListChanged() end
    return true
end

-- Quoted names support whitespace; unquoted single-argument commands retain full names.
local function ReadProfileToken(text)
    text = IS_Trim(text)
    if text:sub(1, 1) ~= '"' then
        local name, tail = text:match("^(%S+)%s*(.*)$")
        return name, tail or ""
    end
    local out, i = {}, 2
    while i <= #text do
        local ch = text:sub(i, i)
        if ch == '"' then return table.concat(out), IS_Trim(text:sub(i + 1)) end
        local nextChar = text:sub(i + 1, i + 1)
        if ch == "\\" and (nextChar == '"' or nextChar == "\\") then
            table.insert(out, nextChar); i = i + 2
        else
            table.insert(out, ch); i = i + 1
        end
    end
    return nil, "Profile name has an unmatched quote."
end

local function ReadWholeProfileName(text)
    text = IS_Trim(text)
    if text:sub(1, 1) ~= '"' then return text end
    local name, tail = ReadProfileToken(text)
    if not name then return nil, tail end
    if tail ~= "" then return nil, "Unexpected text after the quoted profile name." end
    return name
end

local function ParseColorParts(r,g,b)
    r, g, b = tonumber(r), tonumber(g), tonumber(b)
    if not (r and g and b) then return end
    if r ~= r or g ~= g or b ~= b then return end
    if r < 0 or g < 0 or b < 0 or r > 255 or g > 255 or b > 255 then return end
    if r > 1 or g > 1 or b > 1 then return r/255, g/255, b/255 end
    return r, g, b
end

local function CurrentCategories()
    local prof = CurrentProfile()
    prof.categories = prof.categories or {}
    if type(prof.categories[IS_UNCATEGORIZED]) ~= "table" then
        prof.categories[IS_UNCATEGORIZED] = { r = 0.75, g = 0.75, b = 0.75 }
    end
    return prof.categories
end

local function GetNoteText(note)
    if type(note) == "table" then
        return tostring(note.text or "")
    end
    return tostring(note or "")
end

local function GetNoteCategory(note)
    if type(note) == "table" then
        local cat = IS_Trim(note.category or "")
        if cat ~= "" and cat ~= IS_UNCATEGORIZED then return cat end
    end
    return nil
end

local function MakeNoteValue(text, category)
    text = tostring(text or "")
    category = IS_Trim(category or "")
    if category ~= "" and category ~= IS_UNCATEGORIZED then
        return { text = text, category = category }
    end
    return text
end

local function GetCategoryColor(category)
    local cats = CurrentCategories()
    local cat = IS_Trim(category or IS_UNCATEGORIZED)
    if cat == "" then cat = IS_UNCATEGORIZED end
    local info = cats[cat]
    if type(info) ~= "table" then
        info = { r = 1, g = 0.82, b = 0.18 }
        cats[cat] = info
    end
    return tonumber(info.r) or 1, tonumber(info.g) or 0.82, tonumber(info.b) or 0.18
end

local function GetCategoryColorCode(category)
    local r, g, b = GetCategoryColor(category)
    r = math.floor(((tonumber(r) or 1) * 255) + 0.5)
    g = math.floor(((tonumber(g) or 1) * 255) + 0.5)
    b = math.floor(((tonumber(b) or 1) * 255) + 0.5)
    if r < 0 then r = 0 elseif r > 255 then r = 255 end
    if g < 0 then g = 0 elseif g > 255 then g = 255 end
    if b < 0 then b = 0 elseif b > 255 then b = 255 end
    return ("|cff%02x%02x%02x"):format(r, g, b)
end

local function EnsureCategory(name, r, g, b)
    name = IS_Trim(name)
    if name == "" then return nil end
    local cats = CurrentCategories()
    if type(cats[name]) ~= "table" then
        local opts = ItemScribeDB and ItemScribeDB.options or {}
        cats[name] = {
            r = tonumber(r) or tonumber(opts.categoryDefaultR) or 1,
            g = tonumber(g) or tonumber(opts.categoryDefaultG) or 0.82,
            b = tonumber(b) or tonumber(opts.categoryDefaultB) or 0.18,
        }
    end
    return name
end

local function GetCategories()
    return CurrentCategories()
end

local function RenameCategory(oldName, newName)
    oldName = IS_Trim(oldName)
    newName = IS_Trim(newName)
    if oldName == "" or newName == "" then return false, "Category name is empty." end
    if oldName == IS_UNCATEGORIZED then return false, "Uncategorized cannot be renamed." end
    if newName == IS_UNCATEGORIZED then return false, "That name is reserved." end
    local cats = CurrentCategories()
    if not cats[oldName] then return false, "Category not found." end
    if cats[newName] then return false, "Category already exists." end
    cats[newName] = cats[oldName]
    cats[oldName] = nil
    local notes = CurrentNotes()
    for id, list in pairs(notes) do
        local changed = false
        if type(list) == "table" then
            for i, note in ipairs(list) do
                if GetNoteCategory(note) == oldName then
                    list[i] = MakeNoteValue(GetNoteText(note), newName)
                    changed = true
                end
            end
        end
        if changed then TouchItem(id) end
    end
    NotifyNotesChanged()
    return true
end

local function DeleteCategory(name)
    name = IS_Trim(name)
    if name == "" then return false, "Category name is empty." end
    if name == IS_UNCATEGORIZED then return false, "Uncategorized cannot be deleted." end
    local cats = CurrentCategories()
    if not cats[name] then return false, "Category not found." end
    cats[name] = nil
    local notes = CurrentNotes()
    for id, list in pairs(notes) do
        local changed = false
        if type(list) == "table" then
            for i, note in ipairs(list) do
                if GetNoteCategory(note) == name then
                    list[i] = MakeNoteValue(GetNoteText(note), nil)
                    changed = true
                end
            end
        end
        if changed then TouchItem(id) end
    end
    NotifyNotesChanged()
    return true
end

local function SetCategoryColor(name, r, g, b)
    r, g, b = ParseColorParts(r, g, b)
    if not r then return false end
    name = EnsureCategory(name)
    if not name then return false end
    local cats = CurrentCategories()
    cats[name].r, cats[name].g, cats[name].b = r, g, b
    NotifyNotesChanged()
    return true
end

local function SetNoteCategory(itemID, index, category)
    if not itemID or not index then return false end
    local notes = CurrentNotes()
    local key = tostring(itemID)
    if not notes[key] or not notes[key][index] then return false end
    category = IS_Trim(category or "")
    if category ~= "" and category ~= IS_UNCATEGORIZED then EnsureCategory(category) end
    notes[key][index] = MakeNoteValue(GetNoteText(notes[key][index]), category)
    TouchItem(key)
    NotifyNotesChanged(key)
    return true
end

local function GetCategoryNoteCounts()
    local counts = { [IS_UNCATEGORIZED] = 0 }
    local notes = CurrentNotes()
    for _, list in pairs(notes) do
        if type(list) == "table" then
            for _, note in ipairs(list) do
                local cat = GetNoteCategory(note) or IS_UNCATEGORIZED
                counts[cat] = (counts[cat] or 0) + 1
            end
        end
    end
    return counts
end

local function ParseItemID(input)
    if type(input) ~= "string" then input = tostring(input or "") end
    input = input:gsub("^%s+",""):gsub("%s+$","")
    local id = input:match("item:(%d+)") or input:match("Hitem:(%d+)") or input:match("^(%d+)$") or input:match("itemID%s*[:=]%s*(%d+)")
    return id
end

local function GetItemIDFromLink(link)
    return ParseItemID(link)
end

TouchItem = function(itemID)
    if not itemID then return end
    local prof = CurrentProfile()
    prof.edited[tostring(itemID)] = (time and time()) or 0
end

local function GetItemEditedTime(itemID)
    if not itemID then return 0 end
    local prof = CurrentProfile()
    return prof.edited[tostring(itemID)] or 0
end

local function GetHoveredItemID()
    if not GameTooltip then return nil end
    local _, link = GameTooltip:GetItem()
    if not link then return nil end
    return GetItemIDFromLink(link)
end

local function IS_ClampNumber(n, minVal, maxVal, fallback)
    n = tonumber(n)
    if not n then return fallback end
    if n < minVal then return minVal end
    if n > maxVal then return maxVal end
    return n
end

local function IS_RGBToCode(r, g, b)
    r = math.floor(((tonumber(r) or 1) * 255) + 0.5)
    g = math.floor(((tonumber(g) or 1) * 255) + 0.5)
    b = math.floor(((tonumber(b) or 1) * 255) + 0.5)
    if r < 0 then r = 0 elseif r > 255 then r = 255 end
    if g < 0 then g = 0 elseif g > 255 then g = 255 end
    if b < 0 then b = 0 elseif b > 255 then b = 255 end
    return ("|cff%02x%02x%02x"):format(r, g, b)
end

-- Lua 5.1 has byte-based strings. Display cuts must land between UTF-8 code points.
-- Invalid legacy bytes advance one byte at a time without being rewritten or dropped.
local IS_UTF8_HIGH_BYTES = "["..string.char(128).."-"..string.char(255).."]"
local function IS_UTF8NextIndex(text, index)
    local first = string.byte(text, index)
    local size = 1
    if first and first >= 194 and first <= 223 then size = 2
    elseif first and first >= 224 and first <= 239 then size = 3
    elseif first and first >= 240 and first <= 244 then size = 4
    else return index + 1 end
    for i = index + 1, index + size - 1 do
        local byte = string.byte(text, i)
        if not byte or byte < 128 or byte > 191 then return index + 1 end
    end
    local second = string.byte(text, index + 1)
    if (first == 224 and second < 160) or (first == 237 and second > 159)
        or (first == 240 and second < 144) or (first == 244 and second > 143) then return index + 1 end
    return index + size
end

local function IS_UTF8Length(text)
    text = tostring(text or "")
    if not string.find(text, IS_UTF8_HIGH_BYTES) then return #text end
    local index, count = 1, 0
    while index <= #text do
        index = IS_UTF8NextIndex(text, index)
        count = count + 1
    end
    return count
end

local function IS_UTF8Sub(text, first, last)
    text = tostring(text or "")
    if not string.find(text, IS_UTF8_HIGH_BYTES) then return string.sub(text, first or 1, last) end
    first = math.floor(tonumber(first) or 1)
    if last ~= nil then last = math.floor(tonumber(last) or -1) end
    if first < 0 or (last and last < 0) then
        local length = IS_UTF8Length(text)
        if first < 0 then first = length + first + 1 end
        if last and last < 0 then last = length + last + 1 end
    end
    first = math.max(1, first)
    if last and last < first then return "" end
    local index, character = 1, 1
    while index <= #text and character < first do
        index = IS_UTF8NextIndex(text, index)
        character = character + 1
    end
    local start = index
    if not last then return string.sub(text, start) end
    while index <= #text and character <= last do
        index = IS_UTF8NextIndex(text, index)
        character = character + 1
    end
    return string.sub(text, start, index - 1)
end

local function IS_UTF8WrapLine(text, limit)
    text = tostring(text or "")
    limit = tonumber(limit)
    if not limit or limit ~= limit then limit = 80 end
    limit = math.max(1, math.floor(limit))
    local out = {}
    -- ASCII retains the original fast wrapping path and exact spacing behavior.
    if not string.find(text, IS_UTF8_HIGH_BYTES) then
        while #text > limit do
            local segment = string.sub(text, 1, limit)
            local lastSpace = segment:match(".*()[ \t]")
            local cut = limit
            if lastSpace and lastSpace > math.floor(limit * 0.45) then cut = lastSpace - 1 end
            table.insert(out, string.sub(text, 1, cut))
            text = string.gsub(string.sub(text, cut + 1), "^%s+", "")
        end
        table.insert(out, text)
        return out
    end
    while true do
        local index, count, spaceByte, spaceCharacter = 1, 0
        while index <= #text and count < limit do
            count = count + 1
            local byte = string.byte(text, index)
            if byte == 32 or byte == 9 then spaceByte, spaceCharacter = index, count end
            index = IS_UTF8NextIndex(text, index)
        end
        if index > #text then table.insert(out, text); break end
        local cut = index - 1
        if spaceCharacter and spaceCharacter > math.floor(limit * 0.45) then cut = spaceByte - 1 end
        table.insert(out, string.sub(text, 1, cut))
        text = string.gsub(string.sub(text, cut + 1), "^%s+", "")
    end
    return out
end

local function IS_WrapTextByChars(text, limit)
    return IS_UTF8WrapLine(text, IS_ClampNumber(limit, 10, 500, 80))
end

-- ----------------------------- Notes API -----------------------------------
local function AddNote(itemID, text, category)
    if not itemID or not text or IS_Trim(text) == "" then
        Print("Note text is empty.")
        return false
    end
    local notes = CurrentNotes()
    local key = tostring(itemID)
    notes[key] = notes[key] or {}
    if category and category ~= "" and category ~= IS_UNCATEGORIZED then EnsureCategory(category) end
    table.insert(notes[key], MakeNoteValue(text, category))
    TouchItem(key)
    if ItemScribeDB.options.showChat then
        Print(("Note added to item %s: %s"):format(key, text))
    end
    NotifyNotesChanged(key)
    return true
end

local function EditNote(itemID, index, newText)
    if not itemID or not index or not newText then return false end
    if IS_Trim(newText) == "" then Print("Note text is empty."); return false end
    local notes = CurrentNotes()
    local key = tostring(itemID)
    if not notes[key] or not notes[key][index] then
        Print(("No note #%d found for item %s"):format(index, key))
        return false
    end
    local category = GetNoteCategory(notes[key][index])
    notes[key][index] = MakeNoteValue(newText, category)
    TouchItem(key)
    Print(("Note #%d updated for item %s"):format(index, key))
    NotifyNotesChanged(key)
    return true
end

local function DeleteAllNotes(itemID)
    if not itemID then return end
    local notes = CurrentNotes()
    local key = tostring(itemID)
    if notes[key] then
        notes[key] = nil
        CurrentProfile().edited[key] = nil
        Print(("All notes removed from itemID %s"):format(key))
        NotifyNotesChanged(key, true)
    else
        Print("No notes found for that itemID.")
    end
end

local function DeleteSpecificNote(itemID, index)
    if not itemID or not index then return end
    local notes = CurrentNotes()
    local key = tostring(itemID)
    if not notes[key] or not notes[key][index] then
        Print(("No note #%d found for item %s"):format(index, key))
        return
    end
    table.remove(notes[key], index)
    if #notes[key] == 0 then
        notes[key] = nil
        CurrentProfile().edited[key] = nil
    else
        TouchItem(key)
    end
    Print(("Note #%d removed from item %s"):format(index, key))
    NotifyNotesChanged(key, true)
end

local function GetAllNotes()
    return CurrentNotes()
end

local function ListAllNotes()
    local notes = CurrentNotes()
    local count = 0
    for id, list in pairs(notes) do
        count = count + 1
        local name = GetItemInfo(tonumber(id))
        local header = name and (" - [%s] (%s):"):format(name, id) or (" - (item:%s):"):format(id)
        Print(header)
        for i, n in ipairs(list) do
            local text = GetNoteText(n)
            local cat = GetNoteCategory(n)
            if cat then
                Print(("    %d. [%s] %s"):format(i, cat, text))
            else
                Print(("    %d. %s"):format(i, text))
            end
        end
    end
    if count == 0 then
        Print("No notes saved in this profile.")
    end
end

local function CopyIntoActiveProfile(srcProfileName)
    EnsureDB()
    if not srcProfileName or srcProfileName == "" then return false end
    if srcProfileName == ActiveProfileName() then
        Print("Cannot copy a profile into itself.")
        return false
    end
    if not ItemScribeDB.profiles[srcProfileName] then
        Print("Profile not found: "..srcProfileName)
        return
    end
    local destNotes = CurrentNotes()
    local destCategories = CurrentCategories()
    local source = ItemScribeDB.profiles[srcProfileName]
    -- Preserve destination definitions on conflicts; copy missing colors by value.
    for name, info in pairs(source.categories or {}) do
        if not destCategories[name] and type(info) == "table" then
            destCategories[name] = { r = info.r, g = info.g, b = info.b }
        end
    end
    local srcNotes = source.notes or {}
    local copied = 0
    for id, list in pairs(srcNotes) do
        destNotes[id] = destNotes[id] or {}
        for _, n in ipairs(list) do
            local category = GetNoteCategory(n)
            if category then EnsureCategory(category) end
            table.insert(destNotes[id], MakeNoteValue(GetNoteText(n), category))
            copied = copied + 1
        end
        TouchItem(id)
    end
    Print(("Copied %d note(s) from profile '%s' into '%s'"):format(copied, srcProfileName, ActiveProfileName()))
    NotifyNotesChanged()
    return true
end

-- --------------------------- Tooltip Hook ----------------------------------
local function AdjustLastLinesFont(tt, fromIndex, fontSize)
    -- Try to bump font size for lines we just added (Wrath-safe approach)
    local name = tt:GetName()
    if not name then return end
    for i = fromIndex, tt:NumLines() do
        local fs = _G[name.."TextLeft"..i]
        if fs and fs.SetFont then
            local font, size, flags = fs:GetFont()
            fs:SetFont(font or STANDARD_TEXT_FONT, fontSize or 12, flags)
        end
    end
end

local function OnTooltipSetItem(self)
    EnsureDB()
    local _, link = self:GetItem()
    if not link then return end
    local id = GetItemIDFromLink(link)
    if not id then return end
    local list = CurrentNotes()[tostring(id)]
    if not list or #list == 0 then return end

    local opts = ItemScribeDB.options or {}
    local r, g, b = opts.r or 0, opts.g or 1, opts.b or 0
    local maxChars = IS_ClampNumber(opts.tooltipMaxChars, 10, 500, 80)
    local start = self:NumLines() + 1

    for _, n in ipairs(list) do
        local noteText = GetNoteText(n)
        local category = GetNoteCategory(n)
        local catPrefix = ""
        if opts.categoriesEnabled ~= false and opts.showTooltipCategories ~= false and category then
            catPrefix = GetCategoryColorCode(category).."["..category.."]|r "..IS_RGBToCode(r, g, b)
        end
        if opts.tooltipWrap ~= false then
            local firstLimit = maxChars
            if catPrefix ~= "" then
                firstLimit = maxChars - (IS_UTF8Length(category) + 3)
                if firstLimit < 10 then firstLimit = 10 end
            end
            local parts = IS_WrapTextByChars(noteText, firstLimit)
            for i, part in ipairs(parts) do
                if i == 1 then
                    self:AddLine("Note: "..catPrefix..part.."|r", r, g, b, false)
                else
                    self:AddLine("      "..part, r, g, b, false)
                end
            end
        else
            local display = noteText
            if IS_UTF8Length(display) > maxChars then
                local dots = IS_RGBToCode(opts.ellipsisR or 0, opts.ellipsisG or 1, opts.ellipsisB or 0).."...|r"
                display = IS_UTF8Sub(display, 1, maxChars)..dots
            end
            self:AddLine("Note: "..catPrefix..display.."|r", r, g, b, false)
        end
    end

    AdjustLastLinesFont(self, start, opts.fontSize or 12)
    self:Show()
end

-- One persistent button/menu is shared by all minimap controls below.
local MinimapButton, MinimapMenuFrame
local Minimap_Show

-- ----------------------------- API Export ----------------------------------
ItemScribeAPI = {
    Print = Print,
    EnsureDB = EnsureDB,
    ActiveProfileName = ActiveProfileName,
    EnsureProfile = EnsureProfile,
    SwitchProfile = SwitchProfile,
    RenameProfile = RenameProfile,
    DeleteProfile = DeleteProfile,
    NotifyNotesChanged = NotifyNotesChanged,
    GetProfileNames = GetProfileNames,
    CurrentNotes = CurrentNotes,
    GetHoveredItemID = GetHoveredItemID,
    AddNote = AddNote,
    EditNote = EditNote,
    DeleteAllNotes = DeleteAllNotes,
    DeleteSpecificNote = DeleteSpecificNote,
    GetAllNotes = GetAllNotes,
    ListAllNotes = ListAllNotes,
    CopyIntoActiveProfile = CopyIntoActiveProfile,
    UTF8Length = IS_UTF8Length,
    UTF8Sub = IS_UTF8Sub,
    UTF8WrapLine = IS_UTF8WrapLine,
    ParseColorParts = ParseColorParts,
    ParseItemID = ParseItemID,
    GetItemEditedTime = GetItemEditedTime,
    GetNoteText = GetNoteText,
    GetNoteCategory = GetNoteCategory,
    MakeNoteValue = MakeNoteValue,
    GetCategories = GetCategories,
    EnsureCategory = EnsureCategory,
    RenameCategory = RenameCategory,
    DeleteCategory = DeleteCategory,
    SetCategoryColor = SetCategoryColor,
    SetNoteCategory = SetNoteCategory,
    GetCategoryColor = GetCategoryColor,
    GetCategoryColorCode = GetCategoryColorCode,
    GetCategoryNoteCounts = GetCategoryNoteCounts,
    UncategorizedName = IS_UNCATEGORIZED,
    OnTooltipSetItem = OnTooltipSetItem,
    Minimap_Show = Minimap_Show,
}

-- --------------------------- Slash Commands --------------------------------
local function PrintHelp()
    Print("Commands:")
    Print(" /itemscribe add <note>                - Add note to the HOVERED item")
    Print(" /itemscribe add <itemID> <note>       - Add note to a specific itemID")
    Print(" /itemscribe del                       - Delete ALL notes from the HOVERED item")
    Print(" /itemscribe del <itemID>              - Delete ALL notes from a specific itemID")
    Print(" /itemscribe delnote <itemID> <num>    - Delete specific note number from itemID")
    Print(" /itemscribe delnote <num>             - Delete specific note number from the HOVERED item")
    Print(" /itemscribe list                      - List notes in current profile")
    Print(" /itemscribe color R G B               - Set note color (0-1 or 0-255)")
    Print(" /itemscribe fontsize <size>           - Set tooltip note font size (e.g., 12)")
    Print(" /itemscribe tooltip wrap on|off       - Toggle tooltip note wrapping")
    Print(" /itemscribe tooltip max <num>         - Set tooltip max chars / wrap width")
    Print(" /itemscribe dotscolor R G B           - Set truncated dots color")
    Print(" /itemscribe parseitem <itemlink/id>   - Test item ID extraction")
    Print(" /itemscribe profile                   - Show current profile")
    Print(" /itemscribe profile list              - List all profiles")
    Print(" /itemscribe profile create <name>     - Create a profile")
    Print(" /itemscribe profile delete <name>     - Delete a profile (not the active one)")
    Print(" /itemscribe profile copy <source>     - Copy notes from another profile into current profile")
    Print(' /itemscribe profile rename "old name" "new name" - Rename a profile (quote names with spaces)')
    Print(" /itemscribe profile switch <name>     - Switch to a profile (creates if missing)")
    Print(" /itemscribe profile reset             - Clear notes in current profile")
    Print(" /itemscribe gui                       - Toggle the GUI window")
end

SLASH_ITEMSCRIBE1 = "/itemscribe"
SLASH_ITEMSCRIBE2 = "/scribe"

SlashCmdList["ITEMSCRIBE"] = function(msg)
    EnsureDB()
    msg = (msg or ""):gsub("^%s+",""):gsub("%s+$","")
    if msg == "" or msg == "help" then return PrintHelp() end
    local cmd, rest = msg:match("^(%S+)%s*(.*)$")
    cmd = cmd and cmd:lower() or ""
    if cmd == "add" then
        local id, note = rest:match("^(%d+)%s+(.+)$")
        if id and note then AddNote(id, note); return end
        local hovered = GetHoveredItemID()
        if hovered and rest~="" then AddNote(hovered, rest); return end
        return Print("Usage: /itemscribe add <note> OR /itemscribe add <itemID> <note>")
    elseif cmd == "del" then
        local id = rest:match("^(%d+)$")
        if id then DeleteAllNotes(id); return end
        local hovered = GetHoveredItemID()
        if hovered then DeleteAllNotes(hovered); return end
        return Print("Usage: /itemscribe del OR /itemscribe del <itemID>")
    elseif cmd == "delnote" then
        local id,num = rest:match("^(%d+)%s+(%d+)$")
        if id and num then DeleteSpecificNote(id, tonumber(num)); return end
        local numOnly = rest:match("^(%d+)$")
        if numOnly then
            local hovered = GetHoveredItemID()
            if hovered then DeleteSpecificNote(hovered, tonumber(numOnly)); return end
        end
        return Print("Usage: /itemscribe delnote <itemID> <num> OR /itemscribe delnote <num> while hovering")
    elseif cmd == "list" then
        return ListAllNotes()
    elseif cmd == "color" then
        local r,g,b = rest:match("^(%S+)%s+(%S+)%s+(%S+)$")
        local rr,gg,bb = ParseColorParts(r,g,b)
        if rr then ItemScribeDB.options.r,ItemScribeDB.options.g,ItemScribeDB.options.b = rr,gg,bb; Print("Color updated.") else Print("Usage: /itemscribe color R G B") end
    elseif cmd == "fontsize" then
        local size = tonumber(rest)
        if size and size >= 8 and size <= 32 then ItemScribeDB.options.fontSize = size; Print("Tooltip font size set to "..size) else Print("Usage: /itemscribe fontsize <8-32>") end
    elseif cmd == "tooltip" then
        local sub, val = rest:match("^(%S+)%s*(.*)$")
        sub = sub and sub:lower() or ""
        val = val and val:lower() or ""
        if sub == "wrap" then
            if val == "on" or val == "1" or val == "true" then
                ItemScribeDB.options.tooltipWrap = true
                Print("Tooltip note wrapping enabled.")
            elseif val == "off" or val == "0" or val == "false" then
                ItemScribeDB.options.tooltipWrap = false
                Print("Tooltip note wrapping disabled. Long notes will use the character limit.")
            else
                Print("Usage: /itemscribe tooltip wrap on|off")
            end
        elseif sub == "max" then
            local n = tonumber(val)
            if n and n >= 10 and n <= 500 then
                ItemScribeDB.options.tooltipMaxChars = n
                Print("Tooltip max chars / wrap width set to "..n)
            else
                Print("Usage: /itemscribe tooltip max <10-500>")
            end
        else
            Print("Usage: /itemscribe tooltip wrap on|off OR /itemscribe tooltip max <10-500>")
        end
    elseif cmd == "parseitem" then
        local id = ParseItemID(rest)
        if id then
            local name = GetItemInfo(tonumber(id))
            Print("Parsed itemID: "..id..(name and (" ("..name..")") or ""))
        else
            Print("Could not find an itemID in that text.")
        end
    elseif cmd == "dotscolor" then
        local r,g,b = rest:match("^(%S+)%s+(%S+)%s+(%S+)$")
        local rr,gg,bb = ParseColorParts(r,g,b)
        if rr then
            ItemScribeDB.options.ellipsisR, ItemScribeDB.options.ellipsisG, ItemScribeDB.options.ellipsisB = rr, gg, bb
            Print("Truncated dots color updated.")
        else
            Print("Usage: /itemscribe dotscolor R G B")
        end
    elseif cmd == "profile" then
        if rest=="" then return Print("Current profile: "..ActiveProfileName()) end
        local sub, args = rest:match("^(%S+)%s*(.*)$")
        sub = sub:lower()
        if sub == "list" then
            for _, name in ipairs(GetProfileNames()) do Print("- "..name) end
        elseif sub == "reset" then
            local profile = CurrentProfile()
            profile.notes, profile.edited = {}, {}
            NotifyProfileChanged()
            Print("Current profile notes cleared.")
        elseif sub == "rename" then
            local old, remaining = ReadProfileToken(args)
            if not old then Print(remaining or 'Usage: /itemscribe profile rename "old name" "new name"'); return end
            local new, err = ReadWholeProfileName(remaining)
            if not new or new == "" then Print(err or "New profile name is empty."); return end
            local ok, renameError = RenameProfile(old, new)
            if ok then Print("Profile renamed "..old.." -> "..new) else Print(renameError) end
        elseif sub == "create" or sub == "switch" or sub == "copy" or sub == "delete" then
            local name, err = ReadWholeProfileName(args)
            if not name or name == "" then Print(err or "Profile name is empty."); return end
            if sub == "create" then
                EnsureProfile(name)
                if ItemScribeGUI_ProfileListChanged then ItemScribeGUI_ProfileListChanged() end
                Print("Profile created: "..name)
            elseif sub == "switch" then
                local ok, switchError = SwitchProfile(name)
                if ok then Print("Switched to profile: "..name) else Print(switchError) end
            elseif sub == "copy" then
                CopyIntoActiveProfile(name)
            else
                local ok, deleteError = DeleteProfile(name)
                if ok then Print("Profile deleted: "..name) else Print(deleteError) end
            end
        else
            Print("Usage: /itemscribe profile [list/create/delete/copy/rename/switch/reset]")
        end
    elseif cmd=="gui" then
        if ItemScribeGUI_Toggle then ItemScribeGUI_Toggle() else Print("GUI not available") end
    else
        PrintHelp()
    end
end

-- ------------------------------ Load ---------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, name)
    if name ~= "ItemScribe" then return end
    EnsureDB()
    -- Tooltip hooks
    if GameTooltip and not ItemScribe_TooltipHooked then
        GameTooltip:HookScript("OnTooltipSetItem", OnTooltipSetItem)
        if ItemRefTooltip then
            ItemRefTooltip:HookScript("OnTooltipSetItem", OnTooltipSetItem)
        end
        ItemScribe_TooltipHooked = true
    end
    -- Minimap button
    if ItemScribeAPI and ItemScribeAPI.Minimap_Show then
        ItemScribeAPI.Minimap_Show(not (ItemScribeDB.options and ItemScribeDB.options.minimap and ItemScribeDB.options.minimap.hide))
    end
    local version = (GetAddOnMetadata and GetAddOnMetadata("ItemScribe", "Version")) or "5.48.008"
    Print("ItemScribe v"..version.." loaded. /itemscribe help  —  /itemscribe gui for window")
end)

-- ==========================================================================
-- Persistent minimap button and color controls
-- ==========================================================================
ItemScribeAPI = ItemScribeAPI or {}

local function IS_EnsureDB()
    EnsureDB()
end
ItemScribeAPI.EnsureDB = IS_EnsureDB

-- Minimap helpers
local function IS_Minimap_UpdatePosition(angle)
    IS_EnsureDB()
    angle = angle or ItemScribeDB.options.minimap.angle or 180
    ItemScribeDB.options.minimap.angle = angle
    if not MinimapButton or not Minimap then return end
    local radius = (Minimap:GetWidth() / 2) + 5
    local x = math.cos(math.rad(angle)) * radius
    local y = math.sin(math.rad(angle)) * radius
    MinimapButton:ClearAllPoints()
    MinimapButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function IS_Minimap_OnDrag(self)
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local s = Minimap:GetEffectiveScale()
    px, py = px / s, py / s
    local angle = math.deg(math.atan2(py - my, px - mx))
    IS_Minimap_UpdatePosition(angle)
end


local function IS_OpenColorPicker()
    IS_EnsureDB()
    local prev = {
        r = ItemScribeDB.options.r or 0,
        g = ItemScribeDB.options.g or 1,
        b = ItemScribeDB.options.b or 0
    }

    local function apply(restore)
        local r, g, b
        if restore and restore.r then
            r, g, b = restore.r, restore.g, restore.b
        else
            r, g, b = ColorPickerFrame:GetColorRGB()
        end
        ItemScribeDB.options.r = r
        ItemScribeDB.options.g = g
        ItemScribeDB.options.b = b
    end

    ColorPickerFrame.hasOpacity = false
    ColorPickerFrame.opacity = 1
    ColorPickerFrame.previousValues = prev
    ColorPickerFrame.func = apply
    ColorPickerFrame.opacityFunc = nil
    ColorPickerFrame.cancelFunc = function(restore) apply(restore) end
    ColorPickerFrame:SetColorRGB(prev.r, prev.g, prev.b)
    ShowUIPanel(ColorPickerFrame)
end

local function IS_CreateMinimapButton()
    IS_EnsureDB()
    if MinimapButton then return end
    local b = CreateFrame("Button", "ItemScribe_MinimapButton", Minimap)
    b:SetSize(31,31)
    b:SetFrameStrata("MEDIUM")

    -- Round border
    b.border = b:CreateTexture(nil, "ARTWORK")
    b.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b.border:SetSize(54,54)
    b.border:SetPoint("TOPLEFT")

    -- Feather icon (centered, cropped)
    b.icon = b:CreateTexture(nil, "BACKGROUND")
    b.icon:SetTexture("Interface\\Icons\\INV_Feather_01")
    b.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    b.icon:SetSize(20,20)
    b.icon:SetPoint("CENTER")

    -- Hover highlight ring
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local hl = b:GetHighlightTexture()
    if hl then
        hl:ClearAllPoints()
        hl:SetPoint("CENTER", b, "CENTER", 0, 0)
        hl:SetSize(32,32)
    end

    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", IS_Minimap_OnDrag) end)
    b:SetScript("OnDragStop",  function(self) self:SetScript("OnUpdate", nil) end)

    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(self, button)
        if button == "MiddleButton" then
            IS_OpenColorPicker()
        elseif button == "RightButton" then
            local menu = {
                { text = "ItemScribe", isTitle = true, notCheckable = true },
                { text = "Open GUI", func = function() if ItemScribeGUI_Toggle then ItemScribeGUI_Toggle() end end, notCheckable = true },
                { text = "List Notes", func = function() if ListAllNotes then ListAllNotes() end end, notCheckable = true },
                { text = "Reload UI", func = function() ReloadUI() end, notCheckable = true },
                { text = "Close", func = function() CloseDropDownMenus() end, notCheckable = true },
            }
            MinimapMenuFrame = MinimapMenuFrame or CreateFrame("Frame", "ItemScribe_MinimapMenu", UIParent, "UIDropDownMenuTemplate")
            EasyMenu(menu, MinimapMenuFrame, "cursor", 0, 0, "MENU")
        else
            if ItemScribeGUI_Toggle then ItemScribeGUI_Toggle() end
        end
    end)

    MinimapButton = b
    IS_Minimap_UpdatePosition(ItemScribeDB.options.minimap.angle)
    if ItemScribeDB.options.minimap.hide then b:Hide() end
end

local function IS_Minimap_Hide()
    if MinimapButton then
        MinimapButton:Hide()
        MinimapButton:SetScript("OnUpdate", nil)
    end
end

Minimap_Show = function(show)
    IS_EnsureDB()
    if show == nil then show = not ItemScribeDB.options.minimap.hide end
    if show then
        ItemScribeDB.options.minimap.hide = false
        if not MinimapButton then IS_CreateMinimapButton() end
        MinimapButton:Show()
        IS_Minimap_UpdatePosition(ItemScribeDB.options.minimap.angle or 180)
    else
        ItemScribeDB.options.minimap.hide = true
        IS_Minimap_Hide()
    end
end
ItemScribeAPI.Minimap_Show = Minimap_Show
ItemScribeAPI.Minimap_Hide = function() Minimap_Show(false) end

-- Ensure correct state on login/reload
local IS_minimap_ev = CreateFrame("Frame")
IS_minimap_ev:RegisterEvent("PLAYER_LOGIN")
IS_minimap_ev:RegisterEvent("PLAYER_ENTERING_WORLD")
IS_minimap_ev:SetScript("OnEvent", function()
    IS_EnsureDB()
    Minimap_Show()
end)
