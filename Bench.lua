-------------------------------------------------------------------------------
-- Flaty Gallery: performance bench. /flaty bench [label]
-- Times the costly paths of LibFlatyUI on a test window of its own and
-- prints the medians; each run is kept in FlatyGalleryBenchDB to compare
-- before and after a change of the library.
-------------------------------------------------------------------------------
local _, ns = ...
local lib = LibStub("LibFlatyUI-1.0")

local CARDS, ROWS = 12, 10      -- the big page: 12 cards of 10 controls
local LIST_ROWS = 1000
local CHART_POINTS = 5000

-- median time of fn in ms over n runs
local function Time(n, fn)
    local t = {}
    for i = 1, n do
        local start = debugprofilestop()
        fn(i)
        t[i] = debugprofilestop() - start
    end
    table.sort(t)
    return t[math.ceil(n / 2)]
end

-- KB of Lua memory fn leaves behind (after full collections)
local function Memory(fn)
    collectgarbage("collect")
    collectgarbage("collect")
    local before = collectgarbage("count")
    fn()
    collectgarbage("collect")
    return collectgarbage("count") - before
end

local function Run(label)
    if InCombatLockdown() then
        print("|cff45bf73Flaty bench|r: out of combat only.")
        return
    end
    local out = {}
    local UI
    -- per instance, over 5 kept alive (one alone is lost in the noise)
    local kept = {}
    out.newKB = Memory(function() for i = 1, 5 do kept[i] = lib:New() end end) / 5
    UI = kept[1]
    UI.OnChange = function() UI.RefreshAll() end

    local v = { check = true, slider = 5, drop = "b", text = "x" }
    local choices = {}
    for i = 1, 30 do choices[i] = { "o" .. i, "Option " .. i } end
    local win, page, list, chart, foldCard, dropRow

    out.buildMs = Time(1, function()
        win = UI.Window({ title = "Flaty bench", width = 760, height = 606 })
        win:AddNav("big", "Big page", function(container)
            page = UI.Page(container, 2)
            for c = 1, CARDS do
                local card = page:Add((c - 1) % 2 + 1, UI.Card(page.content, "Card " .. c, nil,
                    c == 1 and { fold = true } or nil))
                if c == 1 then foldCard = card end
                for r = 1, ROWS do
                    local k = r % 4
                    if k == 0 then
                        card:Add(UI.Check(card, "Check " .. r, function() return v.check end, function(x) v.check = x end))
                    elseif k == 1 then
                        card:Add(UI.Slider(card, "Slider " .. r, 0, 10, 1, function() return v.slider end, function(x) v.slider = x end))
                    elseif k == 2 then
                        local row = card:Add(UI.Dropdown(card, "Dropdown " .. r, choices, function() return v.drop end, function(x) v.drop = x end))
                        dropRow = dropRow or row
                    else
                        card:Add(UI.Input(card, "Input " .. r, function() return v.text end, function(x) v.text = x end))
                    end
                end
            end
        end)
        win:AddNav("list", "List", function(container)
            local p = UI.Page(container, 1)
            local items = {}
            for i = 1, LIST_ROWS do items[i] = { name = "Item " .. i, tag = (i % 7 == 0) and "TAGGED" or "TAG" } end
            local card = p:Add(1, UI.Card(p.content, "List"))
            list = card:Add(UI.List(card, {
                items = function() return items end,
                label = function(it) return it.name end,
                secondary = function(it) return tostring(#it.name) end,
                tag = function(it) return it.tag end,
                rows = 12,
            }))
            local pts = {}
            for i = 1, CHART_POINTS do pts[#pts + 1] = i pts[#pts + 1] = math.sin(i / 50) * 100 end
            chart = card:Add(UI.Chart(card, function() return { series = { { pts = pts } } } end))
        end)
        win:Select("big")
        win:Show()
    end)

    out.refreshMs = Time(50, function() UI.RefreshAll() end)
    out.layoutMs = Time(50, function() page:Layout() end)
    -- a fold frame: the card slides, its page lays out again
    out.foldFrameMs = Time(50, function() foldCard:Layout(foldCard:GetWidth()) page:Layout() end)
    out.dropOpenKB = Memory(function()
        for _ = 1, 50 do
            dropRow.button:Click()
            UI.CloseMenu()
        end
    end) / 50
    out.dropOpenMs = Time(50, function() dropRow.button:Click() UI.CloseMenu() end)

    win:Select("list")
    out.listMs = Time(50, function() list.Refresh() end)
    out.chartMs = Time(20, function() chart.Refresh() end)
    win:Hide()

    out.label = label ~= "" and label or nil
    out.minor = select(2, LibStub:GetLibrary("LibFlatyUI-1.0"))
    out.date = date("%Y-%m-%d %H:%M")
    FlatyGalleryBenchDB = FlatyGalleryBenchDB or {}
    table.insert(FlatyGalleryBenchDB, out)

    local p = function(...) print("|cff45bf73Flaty bench|r:", ...) end
    p(("MINOR %d%s"):format(out.minor, out.label and (" - " .. out.label) or ""))
    p(("build %.1f ms  |  refresh all %.2f ms  |  page layout %.2f ms  |  fold frame %.2f ms")
        :format(out.buildMs, out.refreshMs, out.layoutMs, out.foldFrameMs))
    p(("dropdown open %.2f ms, %.1f KB each  |  list (%d rows) %.2f ms  |  chart (%d points) %.2f ms")
        :format(out.dropOpenMs, out.dropOpenKB, LIST_ROWS, out.listMs, CHART_POINTS, out.chartMs))
    p(("new instance %.0f KB"):format(out.newKB))
end

ns.Bench = Run
