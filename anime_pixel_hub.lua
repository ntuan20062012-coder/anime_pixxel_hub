-- anime_pixel_legends.lua — Luau — Roblox Executor
-- Game: Huyền thoại pixel anime (Anime Pixel Legends — FairsGames)

local Players             = game:GetService("Players")
local Workspace           = game:GetService("Workspace")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")
local VirtualUser         = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local CoreGui             = game:GetService("CoreGui")

local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")

local State = {
    AutoBattle   = true,
    AutoSpeed3x  = true,
    AutoSummon   = true,
    AutoUpgrade  = true,
    AutoBoss     = true,
    AutoClaim    = true,
    AntiAFK      = true,
    SpeedKey     = "3x",
    Status       = "Đang khởi động...",
    Running      = true,
}

local CONFIG = {
    SpeedOptions = { "1x", "2x", "3x" },
    ClickDelay   = 0.12,
    SummonDelay  = 0.8,
    UpgradeDelay = 1.0,
    BattleDelay  = 1.5,
    ClickKeywords = {
        battle = { "battle", "chiến", "đánh", "play", "stage", "wave", "quick" },
        auto   = { "auto", "tự động" },
        speed  = { "3x", "2x", "1x", "x3", "x2", "speed", "tốc độ" },
        summon = { "summon", "triệu hồi", "quay", "spin", "gacha", "recruit" },
        upgrade= { "upgrade", "nâng cấp", "level up", "lvl" },
        claim  = { "claim", "nhận", "reward", "quà", "chest", "hộp" },
        boss   = { "boss", "raid", "quái vật", "khiêu chiến" },
    },
    RemoteKeywords = {
        battle = { "battle", "wave", "stage", "attack", "fight", "quick" },
        speed  = { "speed", "time", "x3", "boost" },
        summon = { "summon", "spin", "gacha", "recruit" },
        upgrade= { "upgrade", "level", "enhance" },
    },
}

-- ================= HELPERS =================
local function containsAny(str, list)
    if not str then return false end
    local l = string.lower(tostring(str))
    for _, kw in ipairs(list) do
        if string.find(l, kw, 1, true) then return true end
    end
    return false
end

local function clickGuiText(keywords)
    local clicked = 0
    for _, gui in ipairs(PlayerGui:GetDescendants()) do
        if gui:IsA("GuiButton") and gui.Visible and gui.Active then
            local txt = gui.Text or gui.Name or ""
            if containsAny(txt, keywords) then
                pcall(function()
                    if gui:IsA("TextButton") then
                        gui:Fire("MouseButton1Click")
                    else
                        gui:Fire("Activated")
                    end
                end)
                clicked += 1
                if clicked >= 3 then break end
            end
        end
    end
    return clicked > 0
end

local function findButtonByName(keywords)
    for _, gui in ipairs(PlayerGui:GetDescendants()) do
        if gui:IsA("GuiButton") and gui.Visible then
            local txt = (gui.Text or "") .. " " .. gui.Name
            if containsAny(txt, keywords) then
                return gui
            end
        end
    end
    return nil
end

local function fireRemotes(keywords, ...)
    local fired = 0
    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            if containsAny(obj.Name, keywords) then
                if obj:IsA("RemoteEvent") then
                    pcall(function() obj:FireServer(...) end)
                    fired += 1
                else
                    pcall(function() obj:InvokeServer(...) end)
                    fired += 1
                end
            end
        end
    end
    return fired > 0
end

-- ================= ANTI-AFK =================
LP.Idled:Connect(function()
    if not State.AntiAFK then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
    VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
    task.wait(0.05)
    VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
end)

-- ================= AUTO SPEED & AUTO MODE =================
task.spawn(function()
    while State.Running do
        if State.AutoSpeed3x then
            local spdKey = { State.SpeedKey, "3x", "x3", "auto" }
            if not clickGuiText(spdKey) then
                fireRemotes(CONFIG.RemoteKeywords.speed, State.SpeedKey)
            end
        end
        task.wait(0.6)
    end
end)

-- ================= AUTO BATTLE / STAGE / QUICK =================
task.spawn(function()
    while State.Running do
        if State.AutoBattle then
            local ok = clickGuiText(CONFIG.ClickKeywords.battle)
            if not ok then
                fireRemotes(CONFIG.RemoteKeywords.battle)
            end
            State.Status = "Auto Battle / Stage"
        end
        task.wait(CONFIG.BattleDelay)
    end
end)

-- ================= AUTO BOSS / RAID =================
task.spawn(function()
    while State.Running do
        if State.AutoBoss then
            if clickGuiText(CONFIG.ClickKeywords.boss) then
                State.Status = "Đang đánh Boss / Raid"
            end
            fireRemotes({ "boss", "raid" })
        end
        task.wait(1.2)
    end
end)

-- ================= AUTO SUMMON =================
task.spawn(function()
    while State.Running do
        if State.AutoSummon then
            local ok = clickGuiText(CONFIG.ClickKeywords.summon)
            if not ok then
                fireRemotes(CONFIG.RemoteKeywords.summon)
            end
            State.Status = "Auto Summon"
        end
        task.wait(CONFIG.SummonDelay)
    end
end)

-- ================= AUTO UPGRADE TEAM =================
task.spawn(function()
    while State.Running do
        if State.AutoUpgrade then
            local ok = clickGuiText(CONFIG.ClickKeywords.upgrade)
            if not ok then
                fireRemotes(CONFIG.RemoteKeywords.upgrade)
            end
            State.Status = "Auto Nâng cấp Unit"
        end
        task.wait(CONFIG.UpgradeDelay)
    end
end)

-- ================= AUTO CLAIM REWARD =================
task.spawn(function()
    while State.Running do
        if State.AutoClaim then
            clickGuiText(CONFIG.ClickKeywords.claim)
        end
        task.wait(2.0)
    end
end)

-- ================= UI =================
local function makeUI()
    local parent = (gethui and gethui()) or CoreGui
    local old = parent:FindFirstChild("AnimePixelLegendsHub")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "AnimePixelLegendsHub"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = parent

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 310, 0, 390)
    main.Position = UDim2.new(0, 20, 0, 50)
    main.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = gui

    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = main
    local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(255, 80, 40); s.Parent = main

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 40)
    title.BackgroundTransparency = 1
    title.Text = "  ANIME PIXEL LEGENDS"
    title.TextColor3 = Color3.fromRGB(255, 80, 40)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 14
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = main

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -20, 1, -74)
    scroll.Position = UDim2.new(0, 10, 0, 42)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.CanvasSize = UDim2.new(0, 0, 0, 420)
    scroll.Parent = main

    local lay = Instance.new("UIListLayout")
    lay.Padding = UDim.new(0, 6)
    lay.SortOrder = Enum.SortOrder.LayoutOrder
    lay.Parent = scroll

    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, -20, 0, 22)
    status.Position = UDim2.new(0, 10, 1, -24)
    status.BackgroundTransparency = 1
    status.Text = "Trạng thái: đang chạy"
    status.TextColor3 = Color3.fromRGB(123, 134, 149)
    status.Font = Enum.Font.Gotham
    status.TextSize = 11
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.Parent = main

    local function addToggle(text, key, order)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 38)
        row.BackgroundColor3 = Color3.fromRGB(26, 31, 38)
        row.BorderSizePixel = 0
        row.LayoutOrder = order
        row.Parent = scroll
        local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 6); rc.Parent = row

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -65, 1, 0)
        lbl.Position = UDim2.new(0, 10, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Color3.fromRGB(220, 228, 238)
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 12
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = row

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 44, 0, 20)
        btn.Position = UDim2.new(1, -52, 0.5, -10)
        btn.BackgroundColor3 = State[key] and Color3.fromRGB(255, 80, 40) or Color3.fromRGB(42, 49, 60)
        btn.Text = State[key] and "ON" or "OFF"
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 10
        btn.BorderSizePixel = 0
        btn.Parent = row
        local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 10); bc.Parent = btn

        btn.MouseButton1Click:Connect(function()
            State[key] = not State[key]
            btn.Text = State[key] and "ON" or "OFF"
            btn.BackgroundColor3 = State[key] and Color3.fromRGB(255, 80, 40) or Color3.fromRGB(42, 49, 60)
        end)
    end

    addToggle("Auto Đánh / Qua Ải", "AutoBattle", 1)
    addToggle("Auto Tốc Độ 3x", "AutoSpeed3x", 2)
    addToggle("Auto Triệu Hồi (Summon)", "AutoSummon", 3)
    addToggle("Auto Nâng Cấp Unit", "AutoUpgrade", 4)
    addToggle("Auto Boss / Raid", "AutoBoss", 5)
    addToggle("Auto Nhận Quà", "AutoClaim", 6)
    addToggle("Anti-AFK", "AntiAFK", 7)

    task.spawn(function()
        while State.Running do
            status.Text = "Trạng thái: " .. State.Status
            task.wait(0.25)
        end
    end)
end

makeUI()
print("[AnimePixelLegends] loaded")
