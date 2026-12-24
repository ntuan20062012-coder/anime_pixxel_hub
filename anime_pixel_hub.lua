-- anime_pixel_hub.lua — Luau — Roblox Executor
-- Anime Pixel Huyền Thoại

local Players              = game:GetService("Players")
local Workspace            = game:GetService("Workspace")
local ReplicatedStorage    = game:GetService("ReplicatedStorage")
local VirtualUser          = game:GetService("VirtualUser")
local VirtualInputManager  = game:GetService("VirtualInputManager")
local TweenService         = game:GetService("TweenService")

local LP   = Players.LocalPlayer
local Char = LP.Character or LP.CharacterAdded:Wait()
local HRP  = Char:WaitForChild("HumanoidRootPart")
local Hum  = Char:WaitForChild("Humanoid")

-- ================= CONFIG =================
local CONFIG = {
    BossNames    = { "Quỷ Súng", "Golem", "Ác Quỷ Song Sinh" },
    Difficulties = { "Dễ", "Thường", "Khó", "Địa Ngục" },
    GearTypes    = { "Tất cả", "Vũ khí", "Giáp", "Nhẫn", "Phụ kiện" },
    Speeds       = { ["1x"] = 1, ["2x"] = 2, ["3x"] = 3 },
    BaseAttackDelay = 0.14,
    BaseMoveDelay   = 0.25,
    AttackRange     = 14,
    AttackKey       = Enum.KeyCode.E,
    AttackRemotePaths = {
        { "Remotes", "Attack" },
        { "Remotes", "AttackMob" },
        { "RemoteEvents", "Attack" },
    },
    BossActionPaths = {
        { "Remotes", "StartBoss" },
        { "Remotes", "SpawnBoss" },
        { "Remotes", "Challenge" },
    },
    DifficultyPaths = {
        { "Remotes", "SetDifficulty" },
        { "Remotes", "SelectDifficulty" },
    },
    GearKeywords = {
        ["Tất cả"]  = { "gear", "equip", "item", "drop", "loot", "weapon", "armor" },
        ["Vũ khí"]  = { "sword", "blade", "weapon", "gun", "staff", "bow" },
        ["Giáp"]    = { "armor", "chest", "plate", "robe" },
        ["Nhẫn"]    = { "ring", "band" },
        ["Phụ kiện"]= { "amulet", "necklace", "boot", "glove", "helm" },
    },
}

local State = {
    AutoFarm      = false,
    AutoBoss      = false,
    AutoGear      = false,
    AntiAFK       = true,
    BossIdx       = 1,
    DiffIdx       = 1,
    GearIdx       = 1,
    SpeedKey      = "1x",
    Status        = "Sẵn sàng",
    Running       = true,
    CurrentTarget = nil,
}

-- ================= HELPERS =================
local function speedMul()
    return CONFIG.Speeds[State.SpeedKey] or 1
end

local function firePathList(paths, ...)
    for _, path in ipairs(paths) do
        local obj = ReplicatedStorage
        local ok = true
        for _, seg in ipairs(path) do
            obj = obj and obj:FindFirstChild(seg)
            if not obj then ok = false; break end
        end
        if ok and obj then
            if obj:IsA("RemoteEvent") then
                obj:FireServer(...)
                return true
            elseif obj:IsA("RemoteFunction") then
                pcall(function() obj:InvokeServer(...) end)
                return true
            end
        end
    end
    return false
end

local function pressKey(code)
    VirtualInputManager:SendKeyEvent(true, code, false, game)
    task.wait(0.02)
    VirtualInputManager:SendKeyEvent(false, code, false, game)
end

local function clickAttack()
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
    task.wait(0.01)
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
end

local function moveTo(pos)
    if HRP and Hum then
        HRP.CFrame = CFrame.new(pos + Vector3.new(0, 3, 6))
    end
end

local function getRoot(model)
    if not model then return nil end
    return model:FindFirstChild("HumanoidRootPart")
        or model:FindFirstChild("UpperTorso")
        or model:FindFirstChild("Torso")
        or model:FindFirstChildWhichIsA("BasePart", true)
end

local function getHumanoid(model)
    if not model then return nil end
    return model:FindFirstChildOfClass("Humanoid")
end

local function isAlive(model)
    local h = getHumanoid(model)
    return h and h.Health > 0
end

local function hasKeyword(str, list)
    local l = string.lower(str)
    for _, kw in ipairs(list) do
        if string.find(l, kw, 1, true) then return true end
    end
    return false
end

-- ================= TARGET SCAN =================
local function findTargetByName(names, requireBossTag)
    local best, bestDist = nil, math.huge
    local myPos = HRP and HRP.Position or Vector3.zero

    for _, obj in ipairs(Workspace:GetChildren()) do
        if obj:IsA("Model") then
            local n = obj.Name
            local matched = false

            for _, want in ipairs(names) do
                if string.find(string.lower(n), string.lower(want), 1, true) then
                    matched = true; break
                end
            end

            if not matched and requireBossTag then
                matched = string.find(string.lower(n), "boss", 1, true) ~= nil
            end

            if matched and isAlive(obj) then
                local root = getRoot(obj)
                if root then
                    local d = (root.Position - myPos).Magnitude
                    if d < bestDist then
                        bestDist = d
                        best = obj
                    end
                end
            end
        end
    end
    return best
end

local function findMob()
    local mobNames = { "Mob", "Enemy", "Monster", "Creep", "Slime", "Quái" }
    return findTargetByName(mobNames, false)
end

local function findBoss()
    local want = CONFIG.BossNames[State.BossIdx]
    return findTargetByName({ want }, false) or findTargetByName({ want }, true)
end

local function tryProximityPrompts(origin, radius)
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Enabled then
            local p = d.Parent
            local part = p and (p:IsA("BasePart") and p or p:FindFirstChildWhichIsA("BasePart", true))
            if part and (part.Position - origin).Magnitude <= radius then
                pcall(function() fireproximityprompt(d) end)
            end
        end
    end
end

-- ================= ANTI-AFK =================
LP.Idled:Connect(function()
    if not State.AntiAFK then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
    pressKey(Enum.KeyCode.Space)
end)

task.spawn(function()
    while State.Running do
        task.wait(45)
        if State.AntiAFK then
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
            end)
        end
    end
end)

-- ================= COMBAT LOOP =================
task.spawn(function()
    while State.Running do
        if State.AutoFarm or State.AutoBoss then
            local target = State.AutoBoss and findBoss() or findMob()
            if target then
                local root = getRoot(target)
                if root then
                    State.CurrentTarget = target.Name
                    moveTo(root.Position)
                    pressKey(CONFIG.AttackKey)
                    clickAttack()
                    firePathList(CONFIG.AttackRemotePaths, target)
                end
                State.Status = (State.AutoBoss and "Boss: " or "Farm: ") .. (State.CurrentTarget or "?")
            else
                State.Status = State.AutoBoss and "Đang tìm Boss..." or "Đang tìm quái..."
                if State.AutoBoss then
                    local diff = CONFIG.Difficulties[State.DiffIdx]
                    local gear = CONFIG.GearTypes[State.GearIdx]
                    firePathList(CONFIG.DifficultyPaths, diff)
                    firePathList(CONFIG.BossActionPaths, CONFIG.BossNames[State.BossIdx], diff, gear)
                end
            end
            task.wait(CONFIG.BaseAttackDelay / speedMul())
        else
            State.CurrentTarget = nil
            task.wait(0.1)
        end
    end
end)

-- ================= AUTO GEAR LOOT =================
task.spawn(function()
    while State.Running do
        if State.AutoGear then
            local gearType = CONFIG.GearTypes[State.GearIdx]
            local kws = CONFIG.GearKeywords[gearType] or CONFIG.GearKeywords["Tất cả"]
            local myPos = HRP and HRP.Position or Vector3.zero

            for _, obj in ipairs(Workspace:GetChildren()) do
                if obj:IsA("Model") or obj:IsA("Tool") or obj:IsA("BasePart") then
                    local name = obj.Name
                    if hasKeyword(name, kws) then
                        local part = obj:IsA("BasePart") and obj or getRoot(obj)
                        if part and (part.Position - myPos).Magnitude < 250 then
                            moveTo(part.Position)
                            pcall(function()
                                firetouchinterest(HRP, part, 0)
                                firetouchinterest(HRP, part, 1)
                            end)
                            tryProximityPrompts(part.Position, 8)
                        end
                    end
                end
            end
            task.wait(CONFIG.BaseMoveDelay / speedMul())
        else
            task.wait(0.15)
        end
    end
end)

-- ================= UI =================
local function makeUI()
    local parent = (gethui and gethui()) or game:GetService("CoreGui")
    local old = parent:FindFirstChild("AnimePixelHub")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "AnimePixelHub"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = parent

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 330, 0, 490)
    main.Position = UDim2.new(0, 30, 0, 50)
    main.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = gui

    local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 10); corner.Parent = main
    local stroke = Instance.new("UIStroke"); stroke.Color = Color3.fromRGB(255, 90, 44); stroke.Parent = main

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 42)
    title.BackgroundTransparency = 1
    title.Text = "  ANIME PIXEL HUB"
    title.TextColor3 = Color3.fromRGB(255, 90, 44)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 15
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = main

    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, -20, 0, 20)
    status.Position = UDim2.new(0, 10, 1, -24)
    status.BackgroundTransparency = 1
    status.Text = "Trạng thái: Sẵn sàng"
    status.TextColor3 = Color3.fromRGB(123, 134, 149)
    status.Font = Enum.Font.Gotham
    status.TextSize = 11
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.Parent = main

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -20, 1, -78)
    scroll.Position = UDim2.new(0, 10, 0, 46)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.CanvasSize = UDim2.new(0, 0, 0, 560)
    scroll.Parent = main

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = scroll

    local function addToggle(text, key, order)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 40)
        row.BackgroundColor3 = Color3.fromRGB(28, 33, 40)
        row.BorderSizePixel = 0
        row.LayoutOrder = order
        row.Parent = scroll
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = row

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -70, 1, 0)
        lbl.Position = UDim2.new(0, 12, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Color3.fromRGB(215, 222, 231)
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 13
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = row

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 46, 0, 22)
        btn.Position = UDim2.new(1, -56, 0.5, -11)
        btn.BackgroundColor3 = State[key] and Color3.fromRGB(255, 90, 44) or Color3.fromRGB(42, 49, 60)
        btn.Text = State[key] and "ON" or "OFF"
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.BorderSizePixel = 0
        btn.Parent = row
        local cb = Instance.new("UICorner"); cb.CornerRadius = UDim.new(0, 11); cb.Parent = btn

        btn.MouseButton1Click:Connect(function()
            State[key] = not State[key]
            btn.Text = State[key] and "ON" or "OFF"
            btn.BackgroundColor3 = State[key] and Color3.fromRGB(255, 90, 44) or Color3.fromRGB(42, 49, 60)
        end)
    end

    local function addSelector(text, options, getIdx, setIdx, order)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 68)
        row.BackgroundColor3 = Color3.fromRGB(28, 33, 40)
        row.BorderSizePixel = 0
        row.LayoutOrder = order
        row.Parent = scroll
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = row

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -16, 0, 22)
        lbl.Position = UDim2.new(0, 12, 0, 6)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Color3.fromRGB(123, 134, 149)
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 11
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = row

        local prev = Instance.new("TextButton")
        prev.Size = UDim2.new(0, 34, 0, 28)
        prev.Position = UDim2.new(0, 10, 0, 32)
        prev.BackgroundColor3 = Color3.fromRGB(42, 49, 60)
        prev.Text = "<"
        prev.TextColor3 = Color3.fromRGB(255, 255, 255)
        prev.Font = Enum.Font.GothamBold
        prev.BorderSizePixel = 0
        prev.Parent = row
        local c1 = Instance.new("UICorner"); c1.CornerRadius = UDim.new(0, 5); c1.Parent = prev

        local val = Instance.new("TextLabel")
        val.Size = UDim2.new(1, -100, 0, 28)
        val.Position = UDim2.new(0, 50, 0, 32)
        val.BackgroundColor3 = Color3.fromRGB(20, 24, 30)
        val.Text = options[getIdx()]
        val.TextColor3 = Color3.fromRGB(255, 90, 44)
        val.Font = Enum.Font.GothamBold
        val.TextSize = 12
        val.BorderSizePixel = 0
        val.Parent = row
        local c2 = Instance.new("UICorner"); c2.CornerRadius = UDim.new(0, 5); c2.Parent = val

        local nxt = Instance.new("TextButton")
        nxt.Size = UDim2.new(0, 34, 0, 28)
        nxt.Position = UDim2.new(1, -44, 0, 32)
        nxt.BackgroundColor3 = Color3.fromRGB(42, 49, 60)
        nxt.Text = ">"
        nxt.TextColor3 = Color3.fromRGB(255, 255, 255)
        nxt.Font = Enum.Font.GothamBold
        nxt.BorderSizePixel = 0
        nxt.Parent = row
        local c3 = Instance.new("UICorner"); c3.CornerRadius = UDim.new(0, 5); c3.Parent = nxt

        local function refresh() val.Text = options[getIdx()] end
        prev.MouseButton1Click:Connect(function()
            local i = getIdx() - 1; if i < 1 then i = #options end; setIdx(i); refresh()
        end)
        nxt.MouseButton1Click:Connect(function()
            local i = getIdx() + 1; if i > #options then i = 1 end; setIdx(i); refresh()
        end)
    end

    addToggle("Auto Farm", "AutoFarm", 1)
    addToggle("Auto Boss", "AutoBoss", 2)
    addToggle("Auto Nhặt Trang Bị", "AutoGear", 3)
    addToggle("Anti-AFK", "AntiAFK", 4)

    addSelector("Chọn Boss", CONFIG.BossNames,
        function() return State.BossIdx end,
        function(i) State.BossIdx = i end, 5)

    addSelector("Độ khó Boss", CONFIG.Difficulties,
        function() return State.DiffIdx end,
        function(i) State.DiffIdx = i end, 6)

    addSelector("Farm Trang Bị", CONFIG.GearTypes,
        function() return State.GearIdx end,
        function(i) State.GearIdx = i end, 7)

    local speedOpts = { "1x", "2x", "3x" }
    local function getSpeedIdx()
        for i, k in ipairs(speedOpts) do if k == State.SpeedKey then return i end end
        return 1
    end
    addSelector("Tốc độ (1x/2x/3x)", speedOpts, getSpeedIdx,
        function(i) State.SpeedKey = speedOpts[i] end, 8)

    task.spawn(function()
        while State.Running do
            status.Text = "Trạng thái: " .. State.Status
            task.wait(0.3)
        end
    end)
end

makeUI()
print("[AnimePixelHub] Loaded — Quỷ Súng / Golem / Ác Quỷ Song Sinh")
