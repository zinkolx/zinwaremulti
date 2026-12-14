local Players         = game:GetService("Players")
local TweenService    = game:GetService("TweenService")
local UIS             = game:GetService("UserInputService")
local RunService      = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local HttpService     = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualInputManager = game:GetService("VirtualInputManager")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- rename here, everything else is built off it. letters/digits/_ only
local GUI_NAME   = "zinware"
local VERSION    = "V1.0"

local NAMES = {
    legacy = "zinware",
}
do
    local n = GUI_NAME
    NAMES.title      = n
    NAMES.log        = "[" .. n .. "] "
    NAMES.fovGui     = n .. "SilentFOV"
    NAMES.barsFolder = n .. "HealthBars"
    NAMES.outline    = n .. "Outline"
    NAMES.config     = n .. "_config.json"
    NAMES.bots       = n .. "_bots.json"
    NAMES.botCmd     = n .. "_botcmd.json"
    -- one status file per bot, so bots never fight over the same file
    NAMES.botStatus  = function(alt) return n .. "_botstatus_" .. alt:lower() .. ".json" end
    NAMES.script     = n .. ".lua"
    NAMES.picker     = n .. "Picker"
    NAMES.mm2Folder  = n .. "MM2"
    NAMES.mm2Alert   = n .. "MM2Alert"
    NAMES.cheatAlert = n .. "CheatAlert"
    NAMES.cheatFile  = n .. "_cheaters.json"
    NAMES.cheatWindow = n .. "CheatWindow"
    NAMES.bbFolder   = n .. "BladeBall"
    NAMES.bbHud      = n .. "BladeBallHud"
    NAMES.bbFile     = n .. "_bladeball_v4.json"
    -- set by the teleport loader so the game picker can skip itself
    NAMES.reinjectFlag = n .. "_reinject"
    NAMES.cleanup = {
        GUI_NAME, NAMES.fovGui, NAMES.barsFolder, NAMES.picker, NAMES.mm2Folder, NAMES.mm2Alert, NAMES.cheatAlert, NAMES.cheatWindow, NAMES.bbHud,
        NAMES.legacy, "zinwareSilentFOV", "ZinwareHealthBars",
    }

    -- renamed: carry the old saves over once
    if n ~= NAMES.legacy and type(isfile) == "function" and type(readfile) == "function"
    and type(writefile) == "function" then
        for _, suffix in ipairs({ "_config.json", "_bots.json" }) do
            local new, old = n .. suffix, NAMES.legacy .. suffix
            local ok, err = pcall(function()
                if not isfile(new) and isfile(old) then writefile(new, readfile(old)) end
            end)
            if not ok then warn(NAMES.log .. "couldn't migrate " .. old .. ": " .. tostring(err)) end
        end
    end
end
local LOG = NAMES.log

-- bot defaults, only used on first run. edit them in Bots > Accounts after that
local BOT_CONTROLLER = "hockeyking2424"
local BOT_ALTS = { "binkolx", "ginkolx", "lordsquirre1" }
local BOT_FILE = NAMES.bots
local BOT_CMD_FILE = NAMES.botCmd

local function validUsername(name)
    return type(name) == "string" and #name >= 3 and #name <= 20 and name:match("^[%w_]+$") ~= nil
end

-- saved list wins over the defaults. BOT_ALTS is edited in place, don't reassign it
local botFile = { raw = nil }

-- false = no file, nil = read failed
function botFile.read()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return nil end
    local ok, raw = pcall(function()
        if not isfile(BOT_FILE) then return false end
        return readfile(BOT_FILE)
    end)
    if not ok then return nil end
    return raw
end

function botFile.apply(raw)
    local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if not ok or type(data) ~= "table" then return false end
    if data.controller == "" or validUsername(data.controller) then
        BOT_CONTROLLER = data.controller
    end
    if type(data.alts) == "table" then
        table.clear(BOT_ALTS)
        for _, name in ipairs(data.alts) do
            if validUsername(name) and #BOT_ALTS < 12 then table.insert(BOT_ALTS, name) end
        end
    end
    return true
end

do
    local raw = botFile.read()
    if type(raw) == "string" then
        if botFile.apply(raw) then
            botFile.raw = raw
        else
            warn(LOG .. "couldn't read " .. BOT_FILE .. ", using the defaults in the script")
        end
    end
end

local function saveBotList()
    if type(writefile) ~= "function" then return false end
    local raw = HttpService:JSONEncode({
        controller = BOT_CONTROLLER,
        alts = BOT_ALTS,
    })
    local ok, err = pcall(writefile, BOT_FILE, raw)
    if ok then
        botFile.raw = raw
    else
        warn(LOG .. "couldn't save " .. BOT_FILE .. ": " .. tostring(err))
    end
    return ok
end


for _, name in ipairs(NAMES.cleanup) do
    local old = playerGui:FindFirstChild(name)
    if old then old:Destroy() end
end

local Purple    = Color3.fromRGB(175, 100, 255)
local White     = Color3.fromRGB(245, 230, 255)
local Muted     = Color3.fromRGB(190, 165, 220)
local Dark      = Color3.fromRGB(25, 12, 42)
local HeaderCol = Color3.fromRGB(100, 50, 150)
local ButtonCol = Color3.fromRGB(120, 65, 175)
local PanelCol  = Color3.fromRGB(70, 40, 100)
local Pink      = Color3.fromRGB(255, 125, 225)
local Green     = Color3.fromRGB(90, 255, 130)
local Amber     = Color3.fromRGB(255, 190, 80)
local Red       = Color3.fromRGB(255, 95, 110)
local Grey      = Color3.fromRGB(120, 110, 140)
local Cyan      = Color3.fromRGB(110, 210, 255)

local function make(className, props, parent)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        inst[k] = v
    end
    if parent then inst.Parent = parent end
    return inst
end

local function corner(parent, radius)
    return make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function stroke(parent, transparency, thickness)
    return make("UIStroke", {
        Color = Purple,
        Transparency = transparency or 0.2,
        Thickness = thickness or 1.5,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function tween(obj, time, goal, style, dir)
    local info = TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out)
    local t = TweenService:Create(obj, info, goal)
    t:Play()
    return t
end

local function hoverFade(btn)
    btn.MouseEnter:Connect(function() tween(btn, 0.15, { BackgroundTransparency = 0.1 }) end)
    btn.MouseLeave:Connect(function() tween(btn, 0.15, { BackgroundTransparency = 0.35 }) end)
end

local function label(parent, props)
    local defaults = {
        BackgroundTransparency = 1,
        TextColor3 = White,
        Font = Enum.Font.Gotham,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
    }
    for k, v in pairs(props) do defaults[k] = v end
    return make("TextLabel", defaults, parent)
end

-- game picker: runs before anything else is built, so only the picked game's features load.
-- after a teleport re-inject into a game it knows, it skips itself and picks that game
local GAME = (function()
    local GAMES = {
        -- public place ids, used only to mark the game you're in
        {
            id = "pl", name = "Prison Life", key = Enum.KeyCode.One,
            sub = "Silent aim, punch aura, fake macro, bot panel",
            accent = Color3.fromRGB(255, 170, 70), places = { [155615604] = true },
        },
        {
            id = "mm2", name = "Murder Mystery 2", key = Enum.KeyCode.Two,
            sub = "Silent aim, magic bullet, role ESP, coins",
            accent = Color3.fromRGB(255, 95, 110), places = { [142823291] = true },
        },
        {
            id = "bb", name = "Blade Ball", key = Enum.KeyCode.Three,
            sub = "Auto parry, clash spam, ball ESP, timing HUD",
            accent = Color3.fromRGB(90, 170, 255), places = { [13772394625] = true },
        },
    }
    local detected = nil
    for _, g in ipairs(GAMES) do
        if g.places[game.PlaceId] then detected = g.id end
    end

    local reinjected = false
    pcall(function()
        local env = getgenv()
        reinjected = env[NAMES.reinjectFlag] == true
        env[NAMES.reinjectFlag] = nil
    end)
    if reinjected and detected then return detected end

    -- palette: quiet neutrals, purple only where something is active
    local SURFACE   = Color3.fromRGB(18, 14, 26)
    local RAISED    = Color3.fromRGB(26, 21, 38)
    local HOVER     = Color3.fromRGB(34, 27, 50)
    local LINE      = Color3.fromRGB(52, 43, 74)
    local TEXT      = Color3.fromRGB(240, 234, 250)
    local SUBTLE    = Color3.fromRGB(150, 138, 172)
    local FAINT     = Color3.fromRGB(104, 94, 124)
    local W, PAD, ROW_H, ROW_GAP = 440, 20, 68, 8
    local LIST_Y = 128
    local H = LIST_Y + #GAMES * ROW_H + (#GAMES - 1) * ROW_GAP + 58

    local conns = {}
    local pickGui = make("ScreenGui", {
        Name = NAMES.picker,
        IgnoreGuiInset = true,
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 10,
    }, playerGui)

    local backdrop = make("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, pickGui)
    tween(backdrop, 0.3, { BackgroundTransparency = 0.45 })

    local holder = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(W, H),
        BackgroundTransparency = 1,
    }, pickGui)
    local fitScale = make("UIScale", {}, holder)
    local function fit()
        local cam = workspace.CurrentCamera
        if not cam then return end
        local v = cam.ViewportSize
        fitScale.Scale = math.clamp(math.min((v.X - 24) / W, (v.Y - 24) / H), 0.5, 1.1)
    end
    fit()
    local cam0 = workspace.CurrentCamera
    if cam0 then table.insert(conns, cam0:GetPropertyChangedSignal("ViewportSize"):Connect(fit)) end

    -- soft shadow: a few stacked, fading frames behind the panel
    for i, a in ipairs({ 0.86, 0.91, 0.95 }) do
        local sh = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 6 + i * 2),
            Size = UDim2.new(1, i * 12, 1, i * 12),
            BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = a,
            BorderSizePixel = 0,
        }, holder)
        corner(sh, 18 + i * 6)
    end

    local panel = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 12),
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = SURFACE,
        BorderSizePixel = 0,
    }, holder)
    corner(panel, 16)
    make("UIStroke", { Color = LINE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, panel)
    tween(panel, 0.35, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Quart)

    local function text(parent, props)
        props.TextColor3 = props.TextColor3 or TEXT
        props.TextWrapped = props.TextWrapped == true
        props.TextTruncate = Enum.TextTruncate.AtEnd
        return label(parent, props)
    end
    local function bar(parent, x, y, w, h, rot, color)
        local f = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(x, y),
            Size = UDim2.fromOffset(w, h),
            Rotation = rot or 0,
            BackgroundColor3 = color or TEXT,
            BorderSizePixel = 0,
        }, parent)
        corner(f, 1)
        return f
    end

    -- header: logo mark, wordmark + version pill, close
    -- logo: dark tile with a pink-to-purple rim and a soft halo, the letter in the brand font
    local halo = make("Frame", {
        Position = UDim2.fromOffset(PAD - 4, 13),
        Size = UDim2.fromOffset(44, 44),
        BackgroundColor3 = Purple,
        BackgroundTransparency = 0.82,
        BorderSizePixel = 0,
    }, panel)
    corner(halo, 14)
    local logo = make("Frame", {
        Position = UDim2.fromOffset(PAD, 17),
        Size = UDim2.fromOffset(36, 36),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
    }, panel)
    corner(logo, 11)
    make("UIGradient", {
        Rotation = 135,
        Color = ColorSequence.new(Color3.fromRGB(74, 38, 118), Color3.fromRGB(30, 18, 48)),
    }, logo)
    local rim = make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5 }, logo)
    make("UIGradient", { Rotation = 135, Color = ColorSequence.new(Pink, Purple) }, rim)
    -- the Z is drawn from three bars instead of a font glyph, so it sits dead-center on every device.
    -- tile is 36x36: top bar, bottom bar, and a diagonal joining their inner corners, all centered on 18,18
    local zGrad = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(222, 190, 255))
    for _, z in ipairs({
        { 18, 11, 16, 3.2, 0 },          -- top
        { 18, 25, 16, 3.2, 0 },          -- bottom
        { 18, 18, 18.6, 3.2, -37.65 },   -- diagonal, top-right to bottom-left
    }) do
        local piece = bar(logo, z[1], z[2], z[3], z[4], z[5], Color3.new(1, 1, 1))
        make("UIGradient", { Rotation = 90, Color = zGrad }, piece)
    end

    -- wordmark: brand font with the same purple-to-white sweep as the main window title, version pill beside it
    local nameRow = make("Frame", {
        Position = UDim2.fromOffset(PAD + 50, 16),
        Size = UDim2.new(1, -(PAD + 50) - 60, 0, 22),
        BackgroundTransparency = 1,
    }, panel)
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, nameRow)
    local word = label(nameRow, {
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = NAMES.title,
        TextColor3 = TEXT,
        TextSize = 17,
        Font = Enum.Font.Michroma,
        TextWrapped = false,
        LayoutOrder = 1,
    })
    make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(205, 150, 255), Color3.new(1, 1, 1)) }, word)
    local pill = label(nameRow, {
        Size = UDim2.new(0, 0, 0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = RAISED,
        BackgroundTransparency = 0,
        Text = VERSION,
        TextColor3 = SUBTLE,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextWrapped = false,
        LayoutOrder = 2,
    })
    corner(pill, 6)
    make("UIStroke", { Color = LINE, Thickness = 1 }, pill)
    make("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, pill)
    text(panel, {
        Position = UDim2.fromOffset(PAD + 50, 38),
        Size = UDim2.new(1, -(PAD + 50) - 60, 0, 16),
        Text = "Game loader",
        TextColor3 = SUBTLE,
        TextSize = 12,
    })

    local choice = nil
    local close = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -PAD + 4, 0, 18),
        Size = UDim2.fromOffset(32, 32),
        BackgroundColor3 = RAISED,
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
    }, panel)
    corner(close, 9)
    bar(close, 16, 16, 13, 2, 45, SUBTLE)
    bar(close, 16, 16, 13, 2, -45, SUBTLE)
    close.MouseEnter:Connect(function() tween(close, 0.12, { BackgroundTransparency = 0 }) end)
    close.MouseLeave:Connect(function() tween(close, 0.12, { BackgroundTransparency = 1 }) end)
    close.MouseButton1Click:Connect(function() if not choice then choice = false end end)

    make("Frame", {
        Position = UDim2.fromOffset(0, 66),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = LINE,
        BorderSizePixel = 0,
    }, panel)

    text(panel, {
        Position = UDim2.fromOffset(PAD, 80),
        Size = UDim2.new(1, -PAD * 2, 0, 18),
        Text = "Select a game",
        TextSize = 14,
        Font = Enum.Font.GothamBold,
    })
    text(panel, {
        Position = UDim2.fromOffset(PAD, 98),
        Size = UDim2.new(1, -PAD * 2, 0, 16),
        Text = "Only the selected game's features will load.",
        TextColor3 = SUBTLE,
        TextSize = 12,
    })

    -- game icons: shapes drawn from frames so there are no asset ids to break. 40x40 tile space,
    -- x/y = centre, r = corner radius, ring = outline thickness, c = "dk" for the dark accent detail.
    -- each icon is drawn twice: a soft drop shadow first, then the glyph
    local ICONS = {
        pl = {   -- barred cell door + padlock
            { x = 14.5, y = 17.5, w = 13, h = 17.5, r = 3, ring = 2.4 },
            { x = 10.9, y = 17.5, w = 2, h = 17.5, r = 1 },
            { x = 14.5, y = 17.5, w = 2, h = 17.5, r = 1 },
            { x = 18.1, y = 17.5, w = 2, h = 17.5, r = 1 },
            { x = 14.5, y = 12.4, w = 13, h = 1.5, r = 1, tr = 0.4 },
            { x = 29.5, y = 23.2, w = 5.4, h = 6.2, r = 2.7, ring = 2.2 },
            { x = 29.5, y = 29.2, w = 11.5, h = 9.4, r = 2.5 },
            { x = 29.5, y = 28.3, w = 2.8, h = 2.8, r = 1.4, c = "dk" },
            { x = 29.5, y = 30.1, w = 1.4, h = 3, r = 0.7, c = "dk" },
        },
        mm2 = {   -- knife, tip to the top-right
            { x = 12.15, y = 27.85, w = 9.8, h = 5.2, rot = -45, r = 2.2 },
            { x = 8.26, y = 31.74, w = 5.8, h = 5.8, r = 2.9 },
            { x = 10.74, y = 29.26, w = 1, h = 5.4, rot = -45, r = 0, c = "dk" },
            { x = 13, y = 27, w = 1, h = 5.4, rot = -45, r = 0, c = "dk" },
            { x = 16.46, y = 23.54, w = 2.4, h = 11.5, rot = -45, r = 1.2 },
            { x = 20.07, y = 19.93, w = 7.8, h = 6.6, rot = -45, r = 1 },
            { x = 24.24, y = 15.76, w = 14, h = 6.6, rot = -45, r = 3.3 },
            { x = 22.02, y = 16.15, w = 10.7, h = 1.3, rot = -45, r = 0.65, c = "dk", tr = 0.3 },
        },
        bb = {   -- ball with a halo and speed streaks
            { x = 25.5, y = 14.5, w = 17, h = 17, r = 8.5, ring = 1.4, tr = 0.55 },
            { x = 17.65, y = 28.57, w = 8, h = 2.4, rot = 135, r = 1.2, tr = 0.45 },
            { x = 13.13, y = 26.87, w = 12, h = 2.8, rot = 135, r = 1.4, tr = 0.1 },
            { x = 12.14, y = 21.64, w = 6, h = 2.4, rot = 135, r = 1.2, tr = 0.55 },
            { x = 25.5, y = 14.5, w = 13, h = 13, r = 6.5 },
            { x = 23.3, y = 12.3, w = 3.4, h = 3.4, r = 1.7, c = "dk", tr = 0.55 },
        },
    }
    local function drawIcon(tile, accent, shapes)
        local dark = accent:Lerp(Color3.new(0, 0, 0), 0.55)
        for pass = 1, 2 do
            local shadow = pass == 1
            for _, s in ipairs(shapes) do
                local color = shadow and Color3.new(0, 0, 0) or (s.c == "dk" and dark or TEXT)
                local alpha = shadow and 0.72 or (s.tr or 0)
                local f = make("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromOffset(s.x, s.y + (shadow and 1.5 or 0)),
                    Size = UDim2.fromOffset(s.w, s.h),
                    Rotation = s.rot or 0,
                    BackgroundColor3 = color,
                    BackgroundTransparency = s.ring and 1 or alpha,
                    BorderSizePixel = 0,
                }, tile)
                make("UICorner", { CornerRadius = UDim.new(0, s.r or 1) }, f)
                if s.ring then
                    make("UIStroke", { Color = color, Thickness = s.ring, Transparency = alpha }, f)
                end
            end
        end
    end

    local rows = {}
    for i, g in ipairs(GAMES) do
        local here = g.id == detected
        local row = make("TextButton", {
            Position = UDim2.fromOffset(PAD, LIST_Y + (i - 1) * (ROW_H + ROW_GAP)),
            Size = UDim2.new(1, -PAD * 2, 0, ROW_H),
            BackgroundColor3 = RAISED,
            Text = "",
            AutoButtonColor = false,
        }, panel)
        corner(row, 12)
        local edge = make("UIStroke", {
            Color = here and Purple or LINE,
            Thickness = 1,
            Transparency = here and 0.2 or 0,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        }, row)

        local tile = make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 14, 0.5, 0),
            Size = UDim2.fromOffset(40, 40),
            BackgroundColor3 = Color3.new(1, 1, 1),
            BorderSizePixel = 0,
        }, row)
        corner(tile, 10)
        make("UIGradient", {
            Rotation = 135,
            Color = ColorSequence.new(g.accent, g.accent:Lerp(Color3.new(0, 0, 0), 0.45)),
        }, tile)
        drawIcon(tile, g.accent, ICONS[g.id])

        text(row, {
            Position = UDim2.fromOffset(68, 15),
            Size = UDim2.new(1, -68 - 130, 0, 20),
            Text = g.name,
            TextSize = 15,
            Font = Enum.Font.GothamBold,
        })
        text(row, {
            Position = UDim2.fromOffset(68, 36),
            Size = UDim2.new(1, -68 - 44, 0, 16),
            Text = g.sub,
            TextColor3 = SUBTLE,
            TextSize = 12,
        })

        -- right side: detected badge, key hint, chevron
        if here then
            local badge = make("Frame", {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -40, 0, 14),
                Size = UDim2.fromOffset(86, 20),
                BackgroundColor3 = Color3.fromRGB(24, 58, 40),
                BorderSizePixel = 0,
            }, row)
            corner(badge, 10)
            local dot = make("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 9, 0.5, 0),
                Size = UDim2.fromOffset(6, 6),
                BackgroundColor3 = Green,
                BorderSizePixel = 0,
            }, badge)
            corner(dot, 3)
            text(badge, {
                Position = UDim2.fromOffset(20, 0),
                Size = UDim2.new(1, -24, 1, 0),
                Text = "Detected",
                TextColor3 = Green,
                TextSize = 11,
                Font = Enum.Font.GothamBold,
            })
        end
        if UIS.KeyboardEnabled then
            local key = text(row, {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, here and -132 or -40, 0, 14),
                Size = UDim2.fromOffset(20, 20),
                BackgroundColor3 = SURFACE,
                BackgroundTransparency = 0,
                Text = tostring(i),
                TextColor3 = FAINT,
                TextSize = 11,
                Font = Enum.Font.GothamBold,
                TextXAlignment = Enum.TextXAlignment.Center,
            })
            corner(key, 5)
            make("UIStroke", { Color = LINE, Thickness = 1 }, key)
        end
        local chev = make("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -14, 0.5, 0),
            Size = UDim2.fromOffset(14, 14),
            BackgroundTransparency = 1,
        }, row)
        local c1 = bar(chev, 7, 4.5, 8, 2, 45, FAINT)
        local c2 = bar(chev, 7, 9.5, 8, 2, -45, FAINT)

        local function paint(hot)
            tween(row, 0.14, { BackgroundColor3 = hot and HOVER or RAISED })
            tween(edge, 0.14, { Color = (hot or here) and Purple or LINE, Transparency = hot and 0 or (here and 0.2 or 0) })
            for _, c in ipairs({ c1, c2 }) do tween(c, 0.14, { BackgroundColor3 = hot and TEXT or FAINT }) end
            tween(chev, 0.14, { Position = UDim2.new(1, hot and -10 or -14, 0.5, 0) })
        end
        row.MouseEnter:Connect(function() if choice == nil then paint(true) end end)
        row.MouseLeave:Connect(function() if choice == nil then paint(false) end end)
        row.MouseButton1Click:Connect(function() if choice == nil then choice = g.id end end)
        rows[g.id] = { row = row, edge = edge, paint = paint }
    end

    -- footer
    make("Frame", {
        Position = UDim2.new(0, 0, 1, -42),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = LINE,
        BorderSizePixel = 0,
    }, panel)
    text(panel, {
        Position = UDim2.new(0, PAD, 1, -33),
        Size = UDim2.new(0.5, -PAD, 0, 24),
        Text = detected and "Your current game is marked as detected." or "Current game not recognized.",
        TextColor3 = FAINT,
        TextSize = 11,
    })
    text(panel, {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -PAD, 1, -33),
        Size = UDim2.new(0.5, -PAD, 0, 24),
        Text = UIS.KeyboardEnabled and ("1-" .. #GAMES .. " to select, Esc to cancel") or "Tap a game to load it",
        TextColor3 = FAINT,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Right,
    })

    table.insert(conns, UIS.InputBegan:Connect(function(input, processed)
        if processed or choice ~= nil then return end
        if input.KeyCode == Enum.KeyCode.Escape then choice = false return end
        for _, g in ipairs(GAMES) do
            if input.KeyCode == g.key then choice = g.id end
        end
    end))

    while choice == nil and pickGui.Parent do task.wait() end
    for _, c in ipairs(conns) do c:Disconnect() end
    -- picker destroyed without a pick: a newer copy of the script started, so this one stops
    if not pickGui.Parent then return nil end

    local picked = choice and rows[choice]
    if picked then
        picked.paint(true)
        tween(picked.edge, 0.12, { Color = Green, Transparency = 0 })
        task.wait(0.18)
    end
    tween(panel, 0.22, { Position = UDim2.new(0.5, 0, 0.5, 12) }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
    tween(backdrop, 0.22, { BackgroundTransparency = 1 })
    for _, f in ipairs(holder:GetChildren()) do
        if f:IsA("Frame") and f ~= panel then tween(f, 0.2, { BackgroundTransparency = 1 }) end
    end
    task.wait(0.22)
    pickGui:Destroy()
    if choice == false then
        print(NAMES.log .. "loading cancelled")
        return nil
    end
    return choice
end)()
if not GAME then return end

local gui = make("ScreenGui", {
    Name = GUI_NAME,
    IgnoreGuiInset = true,
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local connections = {}
local function track(conn)
    table.insert(connections, conn)
    return conn
end
gui.Destroying:Connect(function()
    for _, c in ipairs(connections) do c:Disconnect() end
    table.clear(connections)
end)

-- shared state goes on here so the main chunk stays under luau's local limit
local app = {
    starTweens = {},
    friends = {},        -- userId -> bool
    friendPending = {},
    holds = {},          -- who currently wants collision off
    saved = {},          -- parts we turned CanCollide off on
    alive = true,
    tabListeners = {},   -- key -> fn, called after every tab change
    -- filled in later in the file, declared here so the shape of app is all in one place
    saveConfig = nil :: any,
    wallParams = nil :: any,
    currentTab = nil :: any,
    formationCollapsed = false,
    punchSafe = {},   -- Player -> true while a bot defends them
}
gui.Destroying:Connect(function() app.alive = false end)

-- the controller and every alt in the bot lists, so bots never punch each other or the main
function app.isBotTeam(plr)
    if not plr then return false end
    local name = plr.Name:lower()
    if BOT_CONTROLLER ~= "" and name == BOT_CONTROLLER:lower() then return true end
    for _, alt in ipairs(BOT_ALTS) do
        if name == alt:lower() then return true end
    end
    return false
end

-- cached part set for our character so noclip isn't GetDescendants every frame
do
    local cachedChar, partSet, conns = nil, {}, {}
    local function drop()
        for _, c in ipairs(conns) do c:Disconnect() end
        table.clear(conns)
        table.clear(partSet)
        cachedChar = nil
    end
    function app.charParts(character)
        if character ~= cachedChar then
            drop()
            if not character then return partSet end
            cachedChar = character
            for _, d in ipairs(character:GetDescendants()) do
                if d:IsA("BasePart") then partSet[d] = true end
            end
            table.insert(conns, character.DescendantAdded:Connect(function(d)
                if d:IsA("BasePart") then partSet[d] = true end
            end))
            table.insert(conns, character.DescendantRemoving:Connect(function(d)
                partSet[d] = nil
            end))
        end
        return partSet
    end
    gui.Destroying:Connect(drop)
end

-- noclip and target lock both turn collision off, only restore once neither holds it
function app.ghostParts(character)
    for part in pairs(app.charParts(character)) do
        if part.Parent and part.CanCollide then
            app.saved[part] = true
            part.CanCollide = false
        end
    end
end

function app.holdCollision(owner, on)
    app.holds[owner] = on or nil
    if not on and next(app.holds) == nil then
        for part in pairs(app.saved) do
            if part.Parent then part.CanCollide = true end
        end
        table.clear(app.saved)
    end
end

-- sounds
local toggleSound = make("Sound", {
    Name = "ToggleOn",
    SoundId = "rbxassetid://6895079853",
    Volume = 0.6,
    PlaybackSpeed = 1.3,
}, gui)

local function playToggleSound()
    pcall(function()
        toggleSound.TimePosition = 0
        toggleSound:Play()
    end)
end

-- window
local main = make("Frame", {
    Name = "MainWindow",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Size = UDim2.fromOffset(620, 400),
    Position = UDim2.fromScale(0.5, 0.5),
    BackgroundColor3 = Dark,
    BackgroundTransparency = 0.1,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, gui)
corner(main, 18)
local mainStroke = stroke(main, 0.2, 1.5)
app.mainFullSize = main.Size   -- side panels only show while the window is at this size

-- spinning border gradient
do
    make("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 140, 175)),
        }),
    }, main)
    mainStroke.Thickness = 2
    mainStroke.Transparency = 0.1
    local borderGrad = make("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0,    Color3.fromRGB(175, 100, 255)),
            ColorSequenceKeypoint.new(0.35, Pink),
            ColorSequenceKeypoint.new(0.5,  Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(0.65, Color3.fromRGB(135, 165, 255)),
            ColorSequenceKeypoint.new(1,    Color3.fromRGB(175, 100, 255)),
        }),
    }, mainStroke)
    TweenService:Create(borderGrad,
        TweenInfo.new(6, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
        { Rotation = 360 }):Play()
end

-- stars
local bg = make("Frame", {
    Name = "StarField",
    Size = UDim2.new(1, -16, 1, -16),
    Position = UDim2.fromOffset(8, 8),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 0,
}, main)

do
    local TINTS = {
        Color3.fromRGB(170, 200, 255),
        Color3.fromRGB(210, 226, 255),
        Color3.fromRGB(255, 255, 255),
        Color3.fromRGB(255, 255, 255),
        Color3.fromRGB(255, 244, 222),
        Color3.fromRGB(255, 214, 170),
    }
    local rng = Random.new()

    local function disc(parent, size, color, transparency)
        local d = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(size, size),
            BackgroundColor3 = color,
            BackgroundTransparency = transparency,
            BorderSizePixel = 0,
            ZIndex = 0,
        }, parent)
        make("UICorner", { CornerRadius = UDim.new(1, 0) }, d)
        return d
    end

    local function ray(parent, length, vertical, color, transparency)
        local r = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = vertical and UDim2.fromOffset(1, length) or UDim2.fromOffset(length, 1),
            BackgroundColor3 = color,
            BackgroundTransparency = transparency,
            BorderSizePixel = 0,
            ZIndex = 0,
        }, parent)
        make("UIGradient", {
            Rotation = vertical and 90 or 0,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.35, 0.75),
                NumberSequenceKeypoint.new(0.5, 0),
                NumberSequenceKeypoint.new(0.65, 0.75),
                NumberSequenceKeypoint.new(1, 1),
            }),
        }, r)
        return r
    end

    local function twinkle(part, dimTo, time, delayTime)
        local t = TweenService:Create(part,
            TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, delayTime),
            { BackgroundTransparency = dimTo }
        )
        t:Play()
        table.insert(app.starTweens, t)
    end

    local function star(kind)
        local color = TINTS[rng:NextInteger(1, #TINTS)]
        local holder = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber()),
            Size = UDim2.fromOffset(1, 1),
            BackgroundTransparency = 1,
            ZIndex = 0,
        }, bg)
        local time = rng:NextNumber(0.8, 2.6)
        local delayTime = rng:NextNumber(0, 2.5)

        if kind == "faint" then
            local base = rng:NextNumber(0.3, 0.7)
            local dot = disc(holder, rng:NextInteger(1, 2), color, base)
            if rng:NextNumber() < 0.4 then
                twinkle(dot, math.min(base + 0.3, 0.9), time, delayTime)
            end
        elseif kind == "medium" then
            twinkle(disc(holder, 7, color, 0.88), 0.95, time, delayTime)
            twinkle(disc(holder, 2, color, 0), 0.35, time, delayTime)
        else
            local length = rng:NextInteger(14, 24)
            twinkle(disc(holder, 12, color, 0.92), 0.97, time, delayTime)
            twinkle(disc(holder, 6, color, 0.75), 0.86, time, delayTime)
            twinkle(ray(holder, length, false, color, 0.1), 0.55, time, delayTime)
            twinkle(ray(holder, length, true, color, 0.1), 0.55, time, delayTime)
            disc(holder, 3, Color3.new(1, 1, 1), 0)
        end
    end

    for _ = 1, 130 do star("faint") end
    for _ = 1, 22 do star("medium") end
    for _ = 1, 7 do star("bright") end
end

-- pause the star tweens while hidden
do
    local playing = true
    local function syncStars()
        local want = main.Visible and bg.Visible
        if want == playing then return end
        playing = want
        for _, t in ipairs(app.starTweens) do
            if want then t:Play() else t:Pause() end
        end
    end
    track(main:GetPropertyChangedSignal("Visible"):Connect(syncStars))
    track(bg:GetPropertyChangedSignal("Visible"):Connect(syncStars))
    syncStars()
end

-- scale to viewport
local uiScale = make("UIScale", {}, main)
local function updateScale()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local v = cam.ViewportSize
    uiScale.Scale = math.clamp(math.min((v.X - 20) / 620, (v.Y - 20) / 400), 0.5, 1)
end

local viewportConn
local function watchCamera()
    if viewportConn then viewportConn:Disconnect() end
    local cam = workspace.CurrentCamera
    if cam then
        viewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
    end
    updateScale()
end
watchCamera()
track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera))
gui.Destroying:Connect(function()
    if viewportConn then viewportConn:Disconnect() end
end)

local header = make("Frame", {
    Name = "Header",
    Size = UDim2.new(1, -16, 0, 52),
    Position = UDim2.fromOffset(8, 8),
    BackgroundColor3 = HeaderCol,
    BackgroundTransparency = 0.55,
    BorderSizePixel = 0,
    Active = true,
}, main)
corner(header, 12)

do
    make("UIGradient", {
        Rotation = 0,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(1, 0.6),
        }),
    }, header)
    local line = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 1),
        Position = UDim2.new(0.5, 0, 1, 0),
        Size = UDim2.new(1, -24, 0, 2),
        BackgroundColor3 = White,
        BorderSizePixel = 0,
    }, header)
    make("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0,   Purple),
            ColorSequenceKeypoint.new(0.5, Pink),
            ColorSequenceKeypoint.new(1,   Purple),
        }),
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.5, 0.1),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, line)
end

local titleLabel = label(header, {
    Size = UDim2.new(0, 180, 1, 0),
    Position = UDim2.fromOffset(16, 0),
    Text = NAMES.title,
    TextSize = 20,
    Font = Enum.Font.Michroma,
    TextWrapped = false,
})

make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Purple),
        ColorSequenceKeypoint.new(1, White),
    }),
}, titleLabel)

local versionLabel = label(header, {
    Size = UDim2.new(0, 160, 1, 0),
    Position = UDim2.fromOffset(138, 2),
    Text = VERSION .. "  |  " .. (({ mm2 = "MM2", bb = "Blade Ball" })[GAME] or "Prison Life"),
    TextColor3 = Muted,
    TextSize = 12,
    Font = Enum.Font.GothamSemibold,
    TextWrapped = false,
})

local function placeVersion()
    versionLabel.Position = UDim2.fromOffset(16 + titleLabel.TextBounds.X + 8, 2)
end
placeVersion()
titleLabel:GetPropertyChangedSignal("TextBounds"):Connect(placeVersion)

local minimizeBtn = make("TextButton", {
    Name = "Minimize",
    AnchorPoint = Vector2.new(1, 0.5),
    Size = UDim2.fromOffset(34, 34),
    Position = UDim2.new(1, -9, 0.5, 0),
    BackgroundColor3 = Purple,
    BackgroundTransparency = 0.35,
    Text = "",
    TextColor3 = White,
    TextSize = 22,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
}, header)
corner(minimizeBtn, 9)
corner(make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(14, 3),
    BackgroundColor3 = White,
    BorderSizePixel = 0,
}, minimizeBtn), 2)

hoverFade(minimizeBtn)

local content = make("Frame", {
    Name = "Content",
    Size = UDim2.new(1, -20, 1, -140),
    Position = UDim2.fromOffset(10, 70),
    BackgroundColor3 = PanelCol,
    BackgroundTransparency = 0.58,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, main)
corner(content, 14)
stroke(content, 0.65, 1)

local tabBar = make("Frame", {
    Name = "TabBar",
    Size = UDim2.new(1, -20, 0, 56),
    Position = UDim2.new(0, 10, 1, -66),
    BackgroundColor3 = PanelCol,
    BackgroundTransparency = 0.58,
    BorderSizePixel = 0,
}, main)
corner(tabBar, 14)
stroke(tabBar, 0.65, 1)

for _, panelFrame in ipairs({ content, tabBar }) do
    make("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(175, 165, 200)),
        }),
    }, panelFrame)
end

make("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    VerticalAlignment = Enum.VerticalAlignment.Center,
}, tabBar)
make("UIPadding", {
    PaddingLeft = UDim.new(0, 6),
    PaddingRight = UDim.new(0, 6),
    PaddingTop = UDim.new(0, 6),
    PaddingBottom = UDim.new(0, 6),
}, tabBar)

local theme = { active = Purple, button = ButtonCol, idle = 0.55, hover = 0.3 }
local function newPage(title)
    local page = make("ScrollingFrame", {
        Name = title,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = Purple,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, content)

    make("UIPadding", {
        PaddingTop = UDim.new(0, 16),
        PaddingBottom = UDim.new(0, 16),
        PaddingLeft = UDim.new(0, 18),
        PaddingRight = UDim.new(0, 18),
    }, page)
    make("UIListLayout", {
        Padding = UDim.new(0, 10),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, page)

    local heading = make("Frame", {
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundTransparency = 1,
        LayoutOrder = 0,
    }, page)
    local pill = make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(4, 22),
        BackgroundColor3 = White,
        BorderSizePixel = 0,
    }, heading)
    corner(pill, 2)
    make("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Pink),
            ColorSequenceKeypoint.new(1, Purple),
        }),
    }, pill)
    local headingText = label(heading, {
        Size = UDim2.new(1, -14, 1, 0),
        Position = UDim2.fromOffset(14, 0),
        Text = title:upper(),
        TextSize = 20,
        Font = Enum.Font.GothamBlack,
        TextWrapped = false,
    })
    make("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, White),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 160, 255)),
        }),
    }, headingText)

    return page
end

local function bodyText(page, text, order)
    return label(page, {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Text = text,
        TextColor3 = Muted,
        LayoutOrder = order,
    })
end

local function section(parent, title, order, maxHeight)
    local box = make("Frame", {
        Name = title,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Dark,
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
        LayoutOrder = order,
    }, parent)
    corner(box, 14)

    local boxStroke = stroke(box, 0.15, 1.2)
    make("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(205, 160, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 55, 140)),
        }),
    }, boxStroke)
    make("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 150, 185)),
        }),
    }, box)

    make("UIPadding", {
        PaddingTop = UDim.new(0, 10),
        PaddingBottom = UDim.new(0, 12),
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
    }, box)
    make("UIListLayout", {
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, box)

    local titleRow = make("Frame", {
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
        LayoutOrder = 0,
    }, box)
    local dot = make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 2, 0.5, -2),
        Size = UDim2.fromOffset(8, 8),
        BackgroundColor3 = Purple,
        BorderSizePixel = 0,
    }, titleRow)
    corner(dot, 4)
    make("UIStroke", { Color = Purple, Thickness = 3, Transparency = 0.7 }, dot)
    label(titleRow, {
        Size = UDim2.new(1, -18, 0, 20),
        Position = UDim2.fromOffset(18, 0),
        Text = title,
        TextSize = 15,
        Font = Enum.Font.GothamBold,
        TextColor3 = White,
        TextWrapped = false,
    })
    local divider = make("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Purple,
        BorderSizePixel = 0,
    }, titleRow)
    make("UIGradient", {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.3),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, divider)

    -- grows with its rows up to SECTION_MAX_HEIGHT, then scrolls inside itself
    local SECTION_MAX_HEIGHT = maxHeight or 170
    local body = make("ScrollingFrame", {
        Name = "Body",
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Purple,
        ScrollBarImageTransparency = 0.2,
        VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        LayoutOrder = 1,
    }, box)
    make("UIPadding", {
        PaddingTop = UDim.new(0, 2),
        PaddingBottom = UDim.new(0, 2),
        PaddingLeft = UDim.new(0, 2),
        PaddingRight = UDim.new(0, 2),
    }, body)
    local bodyLayout = make("UIListLayout", {
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, body)

    local function fit()
        -- AbsoluteContentSize is post-UIScale, Size isn't
        local scale = (uiScale and uiScale.Scale > 0) and uiScale.Scale or 1
        local h = bodyLayout.AbsoluteContentSize.Y / scale + 4
        body.Size = UDim2.new(1, 0, 0, math.min(h, SECTION_MAX_HEIGHT))
    end
    bodyLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
    uiScale:GetPropertyChangedSignal("Scale"):Connect(fit)
    fit()

    return body
end

local function twoColumns(page, order)
    local columns = make("Frame", {
        Name = "Columns",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        LayoutOrder = order,
    }, page)

    local function column(x, offset)
        local col = make("Frame", {
            Size = UDim2.new(0.5, -6, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            Position = UDim2.new(x, offset, 0, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
        }, columns)
        make("UIListLayout", {
            Padding = UDim.new(0, 10),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, col)
        return col
    end

    return column(0, 0), column(0.5, 6)
end

local function card(page, order)
    local c = make("Frame", {
        Size = UDim2.new(1, 0, 0, 44),
        BackgroundColor3 = ButtonCol,
        BackgroundTransparency = 0.7,
        BorderSizePixel = 0,
        LayoutOrder = order,
    }, page)
    corner(c, 10)
    local edge = stroke(c, 0.82, 1)
    make("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(185, 175, 205)),
        }),
    }, c)
    c.MouseEnter:Connect(function() tween(edge, 0.15, { Transparency = 0.45 }) end)
    c.MouseLeave:Connect(function() tween(edge, 0.15, { Transparency = 0.82 }) end)
    return c
end

local function searchBox(parent, order)
    local box = make("TextBox", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = PanelCol,
        BackgroundTransparency = 0.4,
        BorderSizePixel = 0,
        Text = "",
        PlaceholderText = "Search players...",
        PlaceholderColor3 = Muted,
        TextColor3 = White,
        TextSize = 13,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        LayoutOrder = order,
    }, parent)
    corner(box, 8)
    local edge = stroke(box, 0.75, 1)
    make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, box)
    box.Focused:Connect(function() tween(edge, 0.15, { Transparency = 0.1 }) end)
    box.FocusLost:Connect(function() tween(edge, 0.15, { Transparency = 0.75 }) end)
    return box
end

-- keybinds / config state
app.binds = {}          -- name -> KeyCode
app.bindChips = {}
app.bindActions = {}
app.controls = { toggles = {}, sliders = {}, cycles = {} }
app.capturing = nil     -- bind waiting for a key press
app.cfgReady = false    -- no autosaving until the saved config has loaded
app.CONFIG_FILE = NAMES.config
app.KEY_SHORT = {
    LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
    LeftAlt = "LAlt", RightAlt = "RAlt", CapsLock = "Caps", Backquote = "`",
    Insert = "Ins", Delete = "Del", PageUp = "PgUp", PageDown = "PgDn",
    Zero = "0", One = "1", Two = "2", Three = "3", Four = "4",
    Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
}

function app.markDirty()
    if not app.cfgReady then return end
    app.dirtyToken = (app.dirtyToken or 0) + 1
    local token = app.dirtyToken
    -- debounced so dragging a slider doesn't spam writefile
    task.delay(1, function()
        if token == app.dirtyToken and app.saveConfig then app.saveConfig() end
    end)
end

function app.renderChip(name)
    local chip = app.bindChips[name]
    if not chip then return end
    local key = app.binds[name]
    local waiting = app.capturing == name
    chip.Text = waiting and "..." or (key and (app.KEY_SHORT[key.Name] or key.Name:sub(1, 6)) or "-")
    chip.TextColor3 = (key or waiting) and White or Muted
end

function app.setBind(name, key)
    if key then
        -- a key can only be bound once
        for other, bound in pairs(app.binds) do
            if bound == key and other ~= name then
                app.binds[other] = nil
                app.renderChip(other)
            end
        end
    end
    app.binds[name] = key
    app.renderChip(name)
    app.markDirty()
end

function app.keyChip(parent, name, position)
    local chip = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Size = UDim2.fromOffset(46, 22),
        Position = position,
        BackgroundColor3 = Dark,
        BackgroundTransparency = 0.3,
        Text = "-",
        TextColor3 = Muted,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, parent)
    corner(chip, 6)
    stroke(chip, 0.7, 1)
    app.bindChips[name] = chip
    chip.MouseButton1Click:Connect(function()
        local prev = app.capturing
        app.capturing = (prev ~= name) and name or nil
        if prev then app.renderChip(prev) end
        app.renderChip(name)
    end)
    app.renderChip(name)
    return chip
end

local function toggleRow(page, name, default, order, onChanged)
    local c = card(page, order)
    label(c, {
        Size = UDim2.new(1, -130, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        Text = name,
        Font = Enum.Font.GothamSemibold,
    })
    app.keyChip(c, name, UDim2.new(1, -66, 0.5, 0))

    local track_ = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Size = UDim2.fromOffset(46, 24),
        Position = UDim2.new(1, -12, 0.5, 0),
        BackgroundColor3 = Dark,
        Text = "",
        AutoButtonColor = false,
    }, c)
    corner(track_, 12)
    stroke(track_, 0.4, 1)
    make("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 175, 215)),
        }),
    }, track_)

    local knob = make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Size = UDim2.fromOffset(18, 18),
        BackgroundColor3 = White,
        BorderSizePixel = 0,
    }, track_)
    corner(knob, 9)
    make("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.75 }, knob)

    local state = default
    local function render(animate)
        local goalKnob = { Position = state and UDim2.new(1, -21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }
        local goalTrack = { BackgroundColor3 = state and Purple or Dark }
        if animate then
            tween(knob, 0.15, goalKnob)
            tween(track_, 0.15, goalTrack)
        else
            knob.Position = goalKnob.Position
            track_.BackgroundColor3 = goalTrack.BackgroundColor3
        end
    end
    render(false)

    track_.MouseButton1Click:Connect(function()
        state = not state
        render(true)
        if state then playToggleSound() end
        onChanged(state)
        app.markDirty()
    end)

    local function set(newState)
        if state == newState then return end
        state = newState
        render(true)
        onChanged(state)
        app.markDirty()
    end

    app.controls.toggles[name] = { get = function() return state end, set = set }
    app.bindActions[name] = function()
        set(not state)
        if state then playToggleSound() end
    end
    return set
end

local function sliderRow(page, name, min, max, default, suffix, order, onChanged)
    local c = card(page, order)
    c.Size = UDim2.new(1, 0, 0, 62)

    label(c, {
        Size = UDim2.new(0.5, -12, 0, 20),
        Position = UDim2.fromOffset(12, 8),
        Text = name,
        Font = Enum.Font.GothamSemibold,
    })
    local valueLabel = label(c, {
        Size = UDim2.new(0.5, -12, 0, 20),
        Position = UDim2.new(0.5, 0, 0, 8),
        Text = "",
        TextXAlignment = Enum.TextXAlignment.Right,
        Font = Enum.Font.GothamBold,
    })

    local hitbox = make("TextButton", {
        Size = UDim2.new(1, -36, 0, 24),
        Position = UDim2.fromOffset(18, 32),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
    }, c)

    local bar = make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Size = UDim2.new(1, 0, 0, 6),
        Position = UDim2.fromScale(0, 0.5),
        BackgroundColor3 = Dark,
        BorderSizePixel = 0,
    }, hitbox)
    corner(bar, 3)

    local fill = make("Frame", {
        Size = UDim2.fromScale(0, 1),
        BackgroundColor3 = White,
        BorderSizePixel = 0,
    }, bar)
    corner(fill, 3)
    make("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Purple),
            ColorSequenceKeypoint.new(1, Pink),
        }),
    }, fill)

    local knob = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(16, 16),
        Position = UDim2.fromScale(0, 0.5),
        BackgroundColor3 = White,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, bar)
    corner(knob, 8)
    make("UIStroke", { Color = Purple, Thickness = 2, Transparency = 0.1 }, knob)

    local current
    local function setValue(value)
        if value == current then return end
        current = value
        local alpha = (value - min) / (max - min)
        fill.Size = UDim2.fromScale(alpha, 1)
        knob.Position = UDim2.fromScale(alpha, 0.5)
        valueLabel.Text = value .. suffix
        onChanged(value)
        app.markDirty()
    end
    setValue(default)
    app.controls.sliders[name] = {
        get = function() return current end,
        set = function(v) setValue(math.clamp(math.floor(v + 0.5), min, max)) end,
    }

    local function setFromX(x)
        local width = bar.AbsoluteSize.X
        if width <= 0 then return end
        local alpha = math.clamp((x - bar.AbsolutePosition.X) / width, 0, 1)
        setValue(math.floor(min + alpha * (max - min) + 0.5))
    end

    local sliding, slideInput = false, nil
    -- lock every scroll frame above us while dragging, not just the nearest
    local locked = {}
    local function lockScrolling(on)
        if on then
            local node = hitbox.Parent
            while node do
                if node:IsA("ScrollingFrame") and node.ScrollingEnabled then
                    node.ScrollingEnabled = false
                    table.insert(locked, node)
                end
                node = node.Parent
            end
        else
            for _, sf in ipairs(locked) do
                if sf.Parent then sf.ScrollingEnabled = true end
            end
            table.clear(locked)
        end
    end

    hitbox.InputBegan:Connect(function(input)
        if sliding then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            sliding = true
            slideInput = input
            lockScrolling(true)
            setFromX(input.Position.X)

            local endConn
            endConn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End
                or input.UserInputState == Enum.UserInputState.Cancel then
                    sliding = false
                    lockScrolling(false)
                    endConn:Disconnect()
                end
            end)
        end
    end)

    track(UIS.InputChanged:Connect(function(input)
        if not sliding then return end
        local isMouse = input.UserInputType == Enum.UserInputType.MouseMovement
        local isSameTouch = input.UserInputType == Enum.UserInputType.Touch and input == slideInput
        if isMouse or isSameTouch then
            setFromX(input.Position.X)
        end
    end))
end

local function cycleRow(page, name, options, default, order, onChanged)
    local c = card(page, order)
    label(c, {
        Size = UDim2.new(1, -150, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        Text = name,
        Font = Enum.Font.GothamSemibold,
    })

    local btn = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Size = UDim2.fromOffset(130, 28),
        Position = UDim2.new(1, -10, 0.5, 0),
        BackgroundColor3 = Purple,
        BackgroundTransparency = 0.35,
        Text = default,
        TextColor3 = White,
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
    }, c)
    corner(btn, 8)

    hoverFade(btn)

    local idx = 1
    for i, v in ipairs(options) do
        if v == default then idx = i; break end
    end
    onChanged(options[idx])

    btn.MouseButton1Click:Connect(function()
        idx = idx % #options + 1
        btn.Text = options[idx]
        onChanged(options[idx])
        app.markDirty()
    end)

    app.controls.cycles[name] = {
        get = function() return options[idx] end,
        set = function(v)
            local i = table.find(options, v)
            if i and i ~= idx then
                idx = i
                btn.Text = v
                onChanged(v)
            end
        end,
    }
end

local function buttonRow(page, name, buttonText, order, onClick)
    local c = card(page, order)
    local status = label(c, {
        Size = UDim2.new(1, #buttonText > 10 and -190 or -130, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        Text = name,
        Font = Enum.Font.GothamSemibold,
    })

    local btn = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Size = UDim2.fromOffset(#buttonText > 10 and 160 or 100, 28),
        Position = UDim2.new(1, -10, 0.5, 0),
        BackgroundColor3 = Purple,
        BackgroundTransparency = 0.35,
        Text = buttonText,
        TextColor3 = White,
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
    }, c)
    corner(btn, 8)

    hoverFade(btn)

    local busy = false
    btn.MouseButton1Click:Connect(function()
        if busy then return end
        busy = true
        local original = btn.Text
        btn.Text = "..."
        local ok, err = pcall(onClick)
        if not ok then
            status.Text = name .. "  (failed)"
            warn(LOG .. "" .. name .. " failed: " .. tostring(err))
        end
        task.wait(3)
        btn.Text = original
        status.Text = name
        busy = false
    end)
end

-- icons
local ICON_SIZE = 24

local function newIcon(parent)
    local holder = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = false,
    }, parent)
    return { holder = holder, fills = {}, color = Muted }
end

local function iconFill(icon, parent, x, y, w, h, radius, rotation)
    local f = make("Frame", {
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, h),
        Rotation = rotation or 0,
        BackgroundColor3 = icon.color,
        BorderSizePixel = 0,
    }, parent or icon.holder)
    corner(f, radius or 1)
    table.insert(icon.fills, f)
    return f
end

local function iconBitmap(icon, rows)
    for y, row in ipairs(rows) do
        local x = 1
        while x <= #row do
            local v = tonumber(row:sub(x, x))
            if v > 0 then
                local x2 = x
                while x2 < #row and tonumber(row:sub(x2 + 1, x2 + 1)) == v do x2 += 1 end
                local f = make("Frame", {
                    Position = UDim2.fromOffset(x - 1, y - 1),
                    Size = UDim2.fromOffset(x2 - x + 1, 1),
                    BackgroundColor3 = icon.color,
                    BackgroundTransparency = 1 - v / 4,
                    BorderSizePixel = 0,
                }, icon.holder)
                table.insert(icon.fills, f)
                x = x2 + 1
            else
                x += 1
            end
        end
    end
end

local function tintIcon(icon, color, animate)
    icon.color = color
    for _, f in ipairs(icon.fills) do
        if animate then
            tween(f, 0.2, { BackgroundColor3 = color })
        else
            f.BackgroundColor3 = color
        end
    end
end

local HOME_BITMAP = {
    "000000000000000000000000",
    "000000000000000000000000",
    "000000000003300000000000",
    "000000000034430012210000",
    "000000000344443014410000",
    "000000003443344314410000",
    "000000034430034444410000",
    "000001344300003444410000",
    "000014443003300344410000",
    "000144430134431034441000",
    "001444201444444102444100",
    "014442014444444410244410",
    "000000144444444441000000",
    "000001444444444444100000",
    "000002444443344444200000",
    "000002444410014444200000",
    "000002444300003444200000",
    "000002444300003444200000",
    "000002444300003444200000",
    "000002444300003444200000",
    "000002444300003444200000",
    "000002333200002333200000",
    "000000000000000000000000",
    "000000000000000000000000",
}

local function buildHouseIcon(parent)
    local icon = newIcon(parent)
    iconBitmap(icon, HOME_BITMAP)
    return icon
end

local SWORDS_BITMAP = {
    "000000000000000000000000",
    "000000000000000000000000",
    "000000000000000000000000",
    "000100000000000000001000",
    "000043100000000001340000",
    "000034430000000034430000",
    "000014443000000344410000",
    "000003444300003444300000",
    "000000344430034443000000",
    "000000034443344430000000",
    "000000103444444301000000",
    "000003420344443024300000",
    "000014442344443244410000",
    "000001444444444444100000",
    "000000144443344441000000",
    "000000144442244441000000",
    "000001444444444444100000",
    "000124441144441144421000",
    "000444410014410014444000",
    "000444200001100002444000",
    "000244100000000001442000",
    "000000000000000000000000",
    "000000000000000000000000",
    "000000000000000000000000",
}

local function buildSwordsIcon(parent)
    local icon = newIcon(parent)
    iconBitmap(icon, SWORDS_BITMAP)
    return icon
end

local function buildCharacterIcon(parent)
    local icon = newIcon(parent)
    icon.holder.ClipsDescendants = true
    iconFill(icon, nil, 8, 3, 8, 8, 4)
    iconFill(icon, nil, 4, 14, 16, 14, 8)
    return icon
end

local GEAR_BITMAP = {
    "000000000000000000000000",
    "000000000024420000000000",
    "000000000034430000000000",
    "000003000044440000300000",
    "000034410044440014430000",
    "000344443344443344443000",
    "000044444444444444440000",
    "000014444444444444410000",
    "000003444432234444300000",
    "000003444200002444300000",
    "023444443000000344444320",
    "044444442000000244444440",
    "044444442000000244444440",
    "023444443000000344444320",
    "000003444200002444300000",
    "000003444432234444300000",
    "000014444444444444410000",
    "000044444444444444440000",
    "000344443344443344443000",
    "000034410044440014430000",
    "000003000044440000300000",
    "000000000034430000000000",
    "000000000024420000000000",
    "000000000000000000000000",
}

local function buildSettingsIcon(parent)
    local icon = newIcon(parent)
    iconBitmap(icon, GEAR_BITMAP)
    return icon
end

local function buildBotIcon(parent)
    local icon = newIcon(parent)
    iconFill(icon, nil, 11, 1, 2, 4, 1)      -- antenna
    iconFill(icon, nil, 10, 0, 4, 3, 2)
    iconFill(icon, nil, 4, 5, 16, 2, 1)      -- head outline
    iconFill(icon, nil, 4, 17, 16, 2, 1)
    iconFill(icon, nil, 4, 5, 2, 14, 1)
    iconFill(icon, nil, 18, 5, 2, 14, 1)
    iconFill(icon, nil, 8, 9, 3, 4, 1)       -- eyes
    iconFill(icon, nil, 13, 9, 3, 4, 1)
    iconFill(icon, nil, 9, 14, 6, 1, 0)      -- mouth
    iconFill(icon, nil, 1, 9, 3, 6, 1)       -- ears
    iconFill(icon, nil, 20, 9, 3, 6, 1)
    return icon
end

-- re-inject on teleport
local SCRIPT_FILE = NAMES.script
-- falls back to NAMES.script in the workspace folder if the url fails
local REPO = { owner = "zinkolx", name = "zinwaremulti", branch = "main", path = "main.lua" }
local SCRIPT_URL  = ("https://raw.githubusercontent.com/%s/%s/refs/heads/%s/%s")
    :format(REPO.owner, REPO.name, REPO.branch, REPO.path)

local queueTeleport = queue_on_teleport or queueonteleport or queue_on_tp
    or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)

local reinjectQueued = false
local function queueReinject()
    if reinjectQueued then return end
    if not queueTeleport then
        warn(LOG .. "queue_on_teleport not available, script won't re-inject")
        return
    end

    local loader = [==[
if not game:IsLoaded() then game.Loaded:Wait() end
local Players = game:GetService("Players")
while not Players.LocalPlayer do task.wait() end
Players.LocalPlayer:WaitForChild("PlayerGui")

local URL, FILE, LOG = __URL__, __FILE__, __LOG__
pcall(function() getgenv()[__FLAG__] = true end)

local function getSource()
    local errs = {}
    if URL ~= "" then
        local ok, src = pcall(function() return game:HttpGet(URL) end)
        if ok and type(src) == "string" and #src > 0 then return src end
        table.insert(errs, "url: " .. tostring(src))
    end
    if type(isfile) == "function" and type(readfile) == "function" then
        local ok, src = pcall(function() return isfile(FILE) and readfile(FILE) or nil end)
        if ok and type(src) == "string" and #src > 0 then return src end
        table.insert(errs, "file: " .. (ok and (FILE .. " not found") or tostring(src)))
    end
    error(table.concat(errs, " | "))
end

for attempt = 1, 5 do
    local ok, result = pcall(function()
        local chunk, compileError = loadstring(getSource())
        return chunk or error(compileError)
    end)
    if ok then
        result()
        return
    end
    warn(LOG .. "reload attempt " .. attempt .. " failed: " .. tostring(result))
    task.wait(3)
end
]==]
    local values = {
        __URL__ = ("%q"):format(SCRIPT_URL),
        __FILE__ = ("%q"):format(SCRIPT_FILE),
        __LOG__ = ("%q"):format(LOG),
        __FLAG__ = ("%q"):format(NAMES.reinjectFlag),
    }
    for token, value in pairs(values) do
        local i, j = loader:find(token, 1, true)
        loader = loader:sub(1, i - 1) .. value .. loader:sub(j + 1)
    end

    queueTeleport(loader)
    reinjectQueued = true
end

local queued, queueError = pcall(queueReinject)
if not queued then
    warn(LOG .. "couldn't queue re-inject: " .. tostring(queueError))
end

local function rejoin()
    queueReinject()
    local ok = pcall(function()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
    end)
    if not ok then
        TeleportService:Teleport(game.PlaceId, player)
    end
end

local function serverHop()
    queueReinject()
    local ok, servers = pcall(function()
        local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId)
        local raw = game:HttpGet(url)
        return HttpService:JSONDecode(raw).data
    end)

    if ok and type(servers) == "table" then
        local options = {}
        for _, s in ipairs(servers) do
            if s.id ~= game.JobId and type(s.playing) == "number" and type(s.maxPlayers) == "number"
            and s.playing < s.maxPlayers then
                table.insert(options, s.id)
            end
        end
        if #options > 0 then
            TeleportService:TeleportToPlaceInstance(game.PlaceId, options[math.random(#options)], player)
            return
        end
    end

    TeleportService:Teleport(game.PlaceId, player)
end

local function getCharacterParts()
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root or humanoid.Health <= 0 then
        error("no living character")
    end
    return character, humanoid, root
end

local function leaveSeat(humanoid)
    if humanoid.SeatPart then
        humanoid.Sit = false
        humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        task.wait(0.2)
    end
end

local function moveTo(character, root, cf)
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    character:PivotTo(cf)
end

-- fake macro
local autoSwitch = false
local switchSpeed = 4
local toolOrder = {}
local toolCount = 0
local GUN_MARKS = { "Local_CurrentAmmo", "CurrentAmmo", "MaxAmmo", "FireRate", "Ammo" }

local function isGun(tool)
    if not tool or not tool:IsA("Tool") then return false end
    if tool.Name:lower():find("taser", 1, true) then return false end
    if tool:FindFirstChild("GunStates") then return true end
    if tool:FindFirstChild("Configuration") then return true end
    for _, name in ipairs(GUN_MARKS) do
        if tool:GetAttribute(name) ~= nil then return true end
    end
    return false
end

local function getTools(character)
    local tools = {}
    local seen = {}
    local backpack = player:FindFirstChildOfClass("Backpack")
    for _, container in ipairs({ backpack, character }) do
        if container then
            for _, item in ipairs(container:GetChildren()) do
                if item:IsA("Tool") and isGun(item) then
                    if not toolOrder[item] then
                        toolCount += 1
                        toolOrder[item] = toolCount
                    end
                    seen[item] = true
                    table.insert(tools, item)
                end
            end
        end
    end
    table.sort(tools, function(a, b) return toolOrder[a] < toolOrder[b] end)
    local stale = {}
    for tool in pairs(toolOrder) do
        if not seen[tool] then table.insert(stale, tool) end
    end
    for _, tool in ipairs(stale) do toolOrder[tool] = nil end
    return tools
end

local function switchWeapon()
    local character, humanoid = getCharacterParts()
    local tools = getTools(character)
    if #tools < 2 then return end
    local equipped = character:FindFirstChildOfClass("Tool")
    if equipped and not isGun(equipped) then return end
    local index = equipped and table.find(tools, equipped) or 0
    local nextTool = tools[index % #tools + 1]
    humanoid:EquipTool(nextTool)
    -- set further down by auto shoot, so each freshly swapped gun fires straight away
    if app.onMacroSwitch then app.onMacroSwitch(nextTool, character) end
end

task.spawn(function()
    while gui.Parent do
        if autoSwitch then
            -- with auto shoot on, only swap while it's actually shooting something,
            -- so you keep the gun you're holding while nothing is locked
            if app.macroShouldWait and app.macroShouldWait() then
                task.wait(0.05)
            else
                pcall(switchWeapon)
                task.wait(1 / switchSpeed)
            end
        else
            task.wait(0.1)
        end
    end
end)

-- silent aim
local saSettings = {
    Enabled = false,
    TargetPart = "Head",
    TeamCheck = true,
    FriendCheck = true,
    WallCheck = false,
    ForceFieldCheck = true,
    HostileCheck = false,
    FOVEnabled = true,
    FOVRadius = 120,
    FOVColor = Purple,
    SilentAimRange = 500,
    TargetTeams = { Inmates = true, Guards = true, Criminals = true },
    TargetOnPlayer = {},   -- names; if set, only these get aimed at
    IgnoreTargets = {},    -- names
}
if type(getgenv) == "function" then getgenv().SilentAimSettings = saSettings end

-- CurrentCamera can get swapped out
local camera = workspace.CurrentCamera
track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    camera = workspace.CurrentCamera
end))
local currentTarget = nil

local autoShootEnabled = false

local saFovGui = make("ScreenGui", {
    Name = NAMES.fovGui,
    IgnoreGuiInset = true,
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = -1,
}, playerGui)

local saFovCircle = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Size = UDim2.new(0, saSettings.FOVRadius * 2, 0, saSettings.FOVRadius * 2),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Visible = false,
}, saFovGui)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, saFovCircle)
local saFovStroke = make("UIStroke", {
    Color = saSettings.FOVColor,
    Thickness = 1.5,
}, saFovCircle)

local function isVisible(targetCharacter)
    if not targetCharacter then return false end
    local targetHRP = targetCharacter:FindFirstChild("HumanoidRootPart")
    if not targetHRP then return false end
    local localChar = player.Character
    local localHRP = localChar and localChar:FindFirstChild("HumanoidRootPart")
    if not localHRP then return false end
    local params = app.wallParams
    if not params then
        params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        app.wallParams = params
        app.wallFilter = {}
    end
    app.wallFilter[1], app.wallFilter[2] = localChar, targetCharacter
    params.FilterDescendantsInstances = app.wallFilter
    return workspace:Raycast(targetHRP.Position, localHRP.Position - targetHRP.Position, params) == nil
end

local HOSTILE_NAMES = { "Hostile", "IsHostile", "hostile", "isHostile" }

local isHostile
do
    local function holderIsHostile(holder)
        if not holder then return false end
        for _, name in ipairs(HOSTILE_NAMES) do
            if holder:GetAttribute(name) == true then return true end
            local child = holder:FindFirstChild(name)
            if child and child:IsA("BoolValue") and child.Value then return true end
        end
        return false
    end
    isHostile = function(plr)
        return holderIsHostile(plr) or holderIsHostile(plr.Character)
    end
end

-- IsFriendsWith yields, so look it up once in the background and cache it
function app.isFriend(plr)
    local id = plr.UserId
    local cached = app.friends[id]
    if cached ~= nil then return cached end
    if not app.friendPending[id] then
        app.friendPending[id] = true
        task.spawn(function()
            local ok, result = pcall(player.IsFriendsWith, player, id)
            app.friends[id] = ok and result == true
            app.friendPending[id] = nil
        end)
    end
    return false
end

for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= player then app.isFriend(plr) end
end
track(Players.PlayerAdded:Connect(function(plr) app.isFriend(plr) end))
track(Players.PlayerRemoving:Connect(function(plr)
    app.friends[plr.UserId] = nil
    app.friendPending[plr.UserId] = nil
end))

local function isValidTarget(plr)
    if not plr or plr == player then return false end
    if not plr.Character then return false end
    if saSettings.IgnoreTargets and #saSettings.IgnoreTargets > 0 then
        for _, name in ipairs(saSettings.IgnoreTargets) do
            if plr.Name == name then return false end
        end
    end
    local hum = plr.Character:FindFirstChildOfClass("Humanoid")
    local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
    if not hum or hum.Health <= 0 or not hrp then return false end
    if saSettings.FriendCheck and app.isFriend(plr) then return false end
    if saSettings.TeamCheck and player.Team and plr.Team == player.Team then return false end
    if plr.Team and saSettings.TargetTeams and not saSettings.TargetTeams[plr.Team.Name] then return false end
    if saSettings.SilentAimRange then
        local localRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if localRoot and (hrp.Position - localRoot.Position).Magnitude > saSettings.SilentAimRange then return false end
    end
    if saSettings.HostileCheck and plr.Team and plr.Team.Name == "Inmates" and not isHostile(plr) then return false end
    if saSettings.WallCheck and not isVisible(plr.Character) then return false end
    if saSettings.ForceFieldCheck and plr.Character:FindFirstChildOfClass("ForceField") then return false end
    return true
end

local RANDOM_PARTS = { "Head", "Torso" }
local randomPart = "Head"

task.spawn(function()
    while gui.Parent do
        if saSettings.TargetPart == "Random" then
            randomPart = RANDOM_PARTS[math.random(#RANDOM_PARTS)]
        end
        task.wait(0.5)
    end
end)

local function getEffectiveTargetPart()
    if saSettings.TargetPart == "Random" then return randomPart end
    return saSettings.TargetPart
end

-- r15 has UpperTorso instead of Torso
local function targetPartOf(character)
    local name = getEffectiveTargetPart()
    local part = character:FindFirstChild(name)
    if not part and name == "Torso" then part = character:FindFirstChild("UpperTorso") end
    return part or character:FindFirstChild("HumanoidRootPart")
end

-- mouse, or screen centre on touch-only. fov circle uses the same point.
-- decided once at load: auto shoot's virtual mouse clicks can flip MouseEnabled on phones,
-- which used to drag the aim point (and the fov circle) off the centre of the screen
app.touchAim = UIS.TouchEnabled and not UIS.MouseEnabled
function app.aimPoint()
    if not app.touchAim then return UIS:GetMouseLocation() end
    local cam = camera
    local v = cam and cam.ViewportSize or Vector2.zero
    return Vector2.new(v.X / 2, v.Y / 2)
end

local function getSaClosestTarget()
    local cam = camera
    if not cam then return nil end
    local aimAt = app.aimPoint()

    if saSettings.TargetOnPlayer and #saSettings.TargetOnPlayer > 0 then
        local closest, closestDist = nil, math.huge
        for _, targetName in ipairs(saSettings.TargetOnPlayer) do
            local targetPlr = Players:FindFirstChild(targetName)
            if targetPlr and targetPlr:IsA("Player") and isValidTarget(targetPlr) then
                local part = targetPartOf(targetPlr.Character)
                if part then
                    local screenPos, onScreen = cam:WorldToViewportPoint(part.Position)
                    if onScreen then
                        local dist = (Vector2.new(screenPos.X, screenPos.Y) - aimAt).Magnitude
                        if dist < closestDist then closest = part; closestDist = dist end
                    end
                end
            end
        end
        return closest
    end

    local localRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if not localRoot then return nil end
    local closest, shortestDistance = nil, math.huge

    for _, plr in ipairs(Players:GetPlayers()) do
        if isValidTarget(plr) then
            local part = targetPartOf(plr.Character)
            if part then
                local screenPos, onScreen = cam:WorldToViewportPoint(part.Position)
                if onScreen then
                    local dist = (Vector2.new(screenPos.X, screenPos.Y) - aimAt).Magnitude
                    if dist <= saSettings.FOVRadius then
                        local d = (part.Position - localRoot.Position).Magnitude
                        if d < shortestDistance then closest = part; shortestDistance = d end
                    end
                end
            end
        end
    end
    return closest
end

local RAYCAST_ARG_TYPES = { "Instance", "Vector3", "Vector3", "RaycastParams" }

local function looksLikeRaycast(args)
    if #args < 3 then return false end
    local matches = 0
    for i, arg in pairs(args) do
        if typeof(arg) == RAYCAST_ARG_TYPES[i] then matches += 1 end
    end
    return matches >= 3
end

-- aim at a random point on the part instead of dead center
local function spreadDirection(origin, direction, part)
    if typeof(part) ~= "Instance" or not part.Parent then return direction end
    local length = direction.Magnitude
    if length == 0 then length = 1000 end
    local size = part.Size
    local offset = Vector3.new(
        (math.random() - 0.5) * (size.X + 2) * 0.2,
        (math.random() - 0.5) * (size.Y + 2) * 0.2,
        (math.random() - 0.5) * (size.Z + 2) * 0.2
    )
    if offset.Magnitude == 0 then offset = Vector3.new(0.1, 0.1, 0.1) end
    local toTarget = part.Position + offset - origin
    local dist = toTarget.Magnitude
    if dist == 0 then return direction end
    return toTarget.Unit * math.max(length, dist)
end

-- is this raycast one of our gun's shots (not camera/ui stuff)
local function isOurShot(args, origin, direction)
    local character = player.Character
    local cam = camera
    if not character or not cam then return false end
    local fromCamera = (origin - cam.CFrame.Position).Magnitude <= 2
    if fromCamera and direction.Magnitude < 30 then return false end
    local params = args[4]
    if typeof(params) == "RaycastParams" then
        for _, inst in ipairs(params.FilterDescendantsInstances) do
            if inst == character then return true end
        end
    end
    return fromCamera
end

-- hooks stay installed after a re-execute, so they no-op once app.alive is false
local oldNamecall
local hookedNamecall, namecallErr = pcall(function()
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    if not app.alive or checkcaller() then return oldNamecall(...) end
    local method = getnamecallmethod()
    if method ~= "Raycast" and method ~= "Play" then return oldNamecall(...) end

    local self = ...

    -- our gun sounds get replayed from the camera instead of the tool
    if method == "Play" then
        if typeof(self) ~= "Instance" or self.ClassName ~= "Sound" then
            return oldNamecall(...)
        end
        local tool = self.Parent and self.Parent.Parent
        local localChar = player.Character
        local cam = camera
        if cam and localChar and tool and tool.Parent == localChar and tool.ClassName == "Tool" and tool.GetAttribute(tool, "ToolType") == "Gun" then
            local soundClone = self:Clone()
            soundClone.Parent = cam
            soundClone.Playing = true
            task.delay(5, soundClone.Destroy, soundClone)
            return
        end
        return oldNamecall(...)
    end

    if self == workspace then
        local _, origin, direction = ...
        if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
            local n = select("#", ...)
            local args = { ... }
            if isOurShot(args, origin, direction) then
                if saSettings.Enabled and currentTarget and currentTarget.Parent
                and looksLikeRaycast(args) then
                    args[3] = spreadDirection(origin, direction, currentTarget)
                    local params = RaycastParams.new()
                    params.FilterType = Enum.RaycastFilterType.Include
                    params.FilterDescendantsInstances = { currentTarget.Parent }
                    params.IgnoreWater = true
                    args[4] = params
                    if n < 4 then n = 4 end
                end
                return oldNamecall(table.unpack(args, 1, n))
            end
        end
    end
    return oldNamecall(...)
end))
end)
if not hookedNamecall then
    warn(LOG .. "silent aim: couldn't hook namecall (" .. tostring(namecallErr) .. "), silent aim won't redirect shots")
end

task.spawn(function()
    while gui.Parent do
        task.wait(0.1)
        if saSettings.Enabled then
            -- auto shoot already does this every frame
            if not autoShootEnabled then
                currentTarget = getSaClosestTarget()
            end
        else
            currentTarget = nil
        end
    end
end)

-- auto shoot: holds mouse for autos and spams Activate() for semis
local shootHeld = false
local function setShootHeld(down)
    if shootHeld == down then return end
    shootHeld = down
    -- phones: no held virtual click at all. a held click sits on the screen like a finger and
    -- steals the touch from the move stick, so you couldn't walk. Activate() below does the firing
    if app.touchAim then return end
    local at = app.aimPoint()
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(at.X, at.Y, 0, down, game, 0)
    end)
end

-- fake macro hooks: wait while nothing is locked, and fire each newly swapped gun right away
function app.macroShouldWait()
    return autoShootEnabled and saSettings.Enabled and currentTarget == nil
end
function app.onMacroSwitch(tool, character)
    if not (autoShootEnabled and saSettings.Enabled and currentTarget) then return end
    -- let go so the next frame presses again: a held click doesn't carry over to the new gun
    setShootHeld(false)
    task.defer(function()
        if tool.Parent == character then pcall(tool.Activate, tool) end
    end)
end

track(RunService.Heartbeat:Connect(function()
    if not (autoShootEnabled and saSettings.Enabled) then
        setShootHeld(false)
        return
    end
    currentTarget = getSaClosestTarget()
    local character = player.Character
    local tool = character and character:FindFirstChildOfClass("Tool")
    local hum = character and character:FindFirstChildOfClass("Humanoid")
    if currentTarget and tool and isGun(tool) and hum and hum.Health > 0 then
        setShootHeld(true)
        pcall(tool.Activate, tool)
    else
        setShootHeld(false)
    end
end))
track(UIS.WindowFocusReleased:Connect(function() setShootHeld(false) end))
gui.Destroying:Connect(function() setShootHeld(false) end)

-- fov circle
do
    local lastVisible, lastRadius, lastLocked, lastX, lastY
    local LOCKED_COLOR = Color3.fromRGB(0, 255, 120)
    track(RunService.RenderStepped:Connect(function()
        if not saFovCircle then return end
        local visible = saSettings.Enabled and saSettings.FOVEnabled
        if visible ~= lastVisible then
            lastVisible = visible
            saFovCircle.Visible = visible
        end
        if not visible then return end

        local mp = app.aimPoint()
        if mp.X ~= lastX or mp.Y ~= lastY then
            lastX, lastY = mp.X, mp.Y
            saFovCircle.Position = UDim2.fromOffset(mp.X, mp.Y)
        end
        local radius = saSettings.FOVRadius
        if radius ~= lastRadius then
            lastRadius = radius
            saFovCircle.Size = UDim2.fromOffset(radius * 2, radius * 2)
        end
        if saFovStroke then
            local locked = currentTarget ~= nil
            if locked ~= lastLocked then
                lastLocked = locked
                saFovStroke.Color = locked and LOCKED_COLOR or saSettings.FOVColor
            end
        end
    end))
end

gui.Destroying:Connect(function()
    saSettings.Enabled = false
    currentTarget = nil
    if saFovGui then saFovGui:Destroy() end
end)

-- esp
local barsFolder = make("Folder", { Name = NAMES.barsFolder }, playerGui)

local barsEnabled = false
local trackers = {}
local espOptions = { Outline = true, Health = true, Name = true, Distance = true, Box = false }

local function applyEsp(t)
    if t.bar then t.bar.Enabled = barsEnabled and espOptions.Health end
    if t.outline then t.outline.Enabled = barsEnabled and espOptions.Outline end
    if t.tag then t.tag.Enabled = barsEnabled and (espOptions.Name or espOptions.Distance) end
    if t.tagText then t.tagText.Visible = espOptions.Name end
    if t.boxGui then t.boxGui.Enabled = barsEnabled and espOptions.Box end
    if t.distText then
        t.distText.Visible = espOptions.Distance
        t.distText.Position = UDim2.fromOffset(0, espOptions.Name and 33 or 14)
    end
end

local function teamColor(plr)
    if plr.Team and not plr.Neutral then
        return plr.TeamColor.Color
    end
    return White
end

local function clearCharacter(t)
    for _, c in ipairs(t.charConns) do c:Disconnect() end
    t.charConns = {}
    if t.bar then t.bar:Destroy() end
    if t.outline then t.outline:Destroy() end
    if t.tag then t.tag:Destroy() end
    if t.boxGui then t.boxGui:Destroy() end
    t.bar, t.fill, t.outline, t.tag, t.tagText = nil, nil, nil, nil, nil
    t.distText, t.root, t.boxGui, t.boxHpFill, t.boxParts = nil, nil, nil, nil, nil
end

local function buildBar(plr, character)
    local t = trackers[plr]
    if not t then return end
    clearCharacter(t)

    local humanoid = character:WaitForChild("Humanoid", 10)
    local root = character:WaitForChild("HumanoidRootPart", 10)
    if not humanoid or not root or trackers[plr] ~= t or plr.Character ~= character
    or not barsFolder.Parent then return end

    clearCharacter(t)

    local bar = make("BillboardGui", {
        Name = plr.Name,
        Adornee = root,
        AlwaysOnTop = true,
        LightInfluence = 0,
        Size = UDim2.fromOffset(200, 50),
        StudsOffset = Vector3.new(0, 4.2, 0),
        MaxDistance = 1000,
        ResetOnSpawn = false,
        Enabled = barsEnabled,
    }, barsFolder)

    local back = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 4),
        Size = UDim2.fromOffset(70, 7),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
    }, bar)
    make("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1 }, back)

    corner(back, 3)
    local fill = make("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = teamColor(plr),
        BorderSizePixel = 0,
    }, back)
    corner(fill, 3)

    local outline = make("Highlight", {
        Name = NAMES.outline,
        Adornee = character,
        DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
        OutlineColor = teamColor(plr),
        OutlineTransparency = 0,
        FillColor = teamColor(plr),
        FillTransparency = 0.8,
        Enabled = barsEnabled,
    }, character)

    local tag = make("BillboardGui", {
        Name = plr.Name .. "_Name",
        Adornee = root,
        AlwaysOnTop = true,
        LightInfluence = 0,
        Size = UDim2.fromOffset(200, 50),
        StudsOffset = Vector3.new(0, 4.2, 0),
        MaxDistance = 1000,
        ResetOnSpawn = false,
        Enabled = barsEnabled,
    }, barsFolder)

    local tagText = make("TextLabel", {
        Size = UDim2.new(1, 0, 0, 18),
        Position = UDim2.fromOffset(0, 14),
        BackgroundTransparency = 1,
        Text = plr.Name,
        TextColor3 = teamColor(plr),
        TextStrokeColor3 = Color3.new(0, 0, 0),
        TextStrokeTransparency = 0.2,
        TextSize = 14,
        Font = Enum.Font.GothamBold,
    }, tag)

    local distText = make("TextLabel", {
        Size = UDim2.new(1, 0, 0, 14),
        Position = UDim2.fromOffset(0, 33),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = White,
        TextStrokeColor3 = Color3.new(0, 0, 0),
        TextStrokeTransparency = 0.2,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
    }, tag)

    -- box: size in studs, line widths in px so they stay crisp far away
    local extents = character:GetExtentsSize()
    local boxH = math.clamp(extents.Y + 0.5, 4.5, 9)
    local boxW = boxH * 0.58

    local boxGui = make("BillboardGui", {
        Name = plr.Name .. "_Box",
        Adornee = root,
        AlwaysOnTop = true,
        LightInfluence = 0,
        Size = UDim2.fromScale(boxW, boxH),
        StudsOffset = Vector3.new(0, 0.1, 0),
        MaxDistance = 1000,
        ResetOnSpawn = false,
        Enabled = barsEnabled and espOptions.Box,
    }, barsFolder)

    local boxColor = teamColor(plr)
    local boxParts = {}

    local outlineFrame = make("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, boxGui)
    local outlineStroke = make("UIStroke", {
        Color = boxColor,
        Thickness = 1,
        Transparency = 0.55,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, outlineFrame)
    table.insert(boxParts, { inst = outlineStroke, prop = "Color" })

    local function bracket(cornerX, cornerY)
        local anchor = Vector2.new(cornerX, cornerY)
        local pos = UDim2.fromScale(cornerX, cornerY)
        local pieces = {
            make("Frame", {
                AnchorPoint = anchor,
                Position = pos,
                Size = UDim2.new(0.3, 0, 0, 3),
                BackgroundColor3 = boxColor,
                BorderSizePixel = 0,
            }, boxGui),
            make("Frame", {
                AnchorPoint = anchor,
                Position = pos,
                Size = UDim2.new(0, 3, 0.2, 0),
                BackgroundColor3 = boxColor,
                BorderSizePixel = 0,
            }, boxGui),
        }
        for _, piece in ipairs(pieces) do
            make("UIStroke", {
                Color = Color3.new(0, 0, 0),
                Thickness = 1,
                Transparency = 0.35,
                ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            }, piece)
            table.insert(boxParts, { inst = piece, prop = "BackgroundColor3" })
        end
    end
    bracket(0, 0)
    bracket(1, 0)
    bracket(0, 1)
    bracket(1, 1)

    local hpBg = make("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(0, -6, 0, 0),
        Size = UDim2.new(0, 4, 1, 0),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 0.3,
        BorderSizePixel = 0,
    }, boxGui)
    make("UIStroke", {
        Color = Color3.new(0, 0, 0),
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, hpBg)
    local hpFill = make("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Green,
        BorderSizePixel = 0,
    }, hpBg)

    t.bar, t.fill, t.outline, t.tag, t.tagText = bar, fill, outline, tag, tagText
    t.distText, t.root, t.boxGui, t.boxHpFill, t.boxParts = distText, root, boxGui, hpFill, boxParts
    applyEsp(t)

    local function updateHealth()
        local pct = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
        tween(fill, 0.15, { Size = UDim2.fromScale(pct, 1) })
        if hpFill and hpFill.Parent then
            local hpColor = Color3.fromRGB(255, 70, 70):Lerp(Green, pct)
            tween(hpFill, 0.15, { Size = UDim2.fromScale(1, pct), BackgroundColor3 = hpColor })
        end
    end
    updateHealth()

    table.insert(t.charConns, humanoid.HealthChanged:Connect(updateHealth))
    table.insert(t.charConns, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(updateHealth))
end

local function trackPlayer(plr)
    if plr == player or trackers[plr] then return end
    -- buildBar fills in the rest when a character spawns, clearCharacter nils them again
    local t = {
        conns = {}, charConns = {}, rebuilding = false,
        bar = nil :: any, fill = nil :: any, outline = nil :: any, tag = nil :: any, tagText = nil :: any,
        distText = nil :: any, root = nil :: any, boxGui = nil :: any, boxHpFill = nil :: any, boxParts = nil :: any,
    }
    trackers[plr] = t

    local function recolor()
        local color = teamColor(plr)
        if t.fill then t.fill.BackgroundColor3 = color end
        if t.tagText then t.tagText.TextColor3 = color end
        if t.outline then
            t.outline.OutlineColor = color
            t.outline.FillColor = color
        end
        if t.boxParts then
            for _, part in ipairs(t.boxParts) do
                part.inst[part.prop] = color
            end
        end
    end

    table.insert(t.conns, plr.CharacterAdded:Connect(function(char)
        task.spawn(buildBar, plr, char)
    end))
    table.insert(t.conns, plr.CharacterRemoving:Connect(function()
        clearCharacter(t)
    end))
    table.insert(t.conns, plr:GetPropertyChangedSignal("Team"):Connect(recolor))
    table.insert(t.conns, plr:GetPropertyChangedSignal("TeamColor"):Connect(recolor))
    table.insert(t.conns, plr:GetPropertyChangedSignal("Neutral"):Connect(recolor))

    if plr.Character then
        task.spawn(buildBar, plr, plr.Character)
    end
end

local function untrackPlayer(plr)
    local t = trackers[plr]
    if not t then return end
    for _, c in ipairs(t.conns) do c:Disconnect() end
    clearCharacter(t)
    trackers[plr] = nil
end

local function setBarsEnabled(on)
    barsEnabled = on
    for _, t in pairs(trackers) do applyEsp(t) end
end

local function setEspOption(name, on)
    espOptions[name] = on
    for _, t in pairs(trackers) do applyEsp(t) end
end

task.spawn(function()
    while gui.Parent do
        task.wait(0.1)
        if barsEnabled then
            local myChar = player.Character
            local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
            local cam = workspace.CurrentCamera
            local from = (myRoot and myRoot.Position) or (cam and cam.CFrame.Position)

            if from then
                for _, t in pairs(trackers) do
                    if t.distText and t.root and t.root.Parent then
                        t.distText.Text = math.floor((t.root.Position - from).Magnitude + 0.5) .. " studs"
                    end
                end
            end

            -- cheater detector flags on the name tag: [SUS] / [CHEAT] / [KNOWN] after the name
            local det = app.cheat
            for plr, t in pairs(trackers) do
                if t.tagText then
                    if t.baseRef ~= t.tagText then
                        t.baseRef, t.baseLabel = t.tagText, t.tagText.Text
                    end
                    local tag = det and det.tag(plr)
                    local want = t.baseLabel .. (tag and ("  [" .. tag .. "]") or "")
                    if t.tagText.Text ~= want then t.tagText.Text = want end
                end
            end

            -- self-repair: rounds that respawn or rebuild characters can leave the ESP pointing at
            -- parts that are gone without firing CharacterAdded, so rebuild anything that went stale.
            -- a respawn can also clear the folder the bars live in: make it again first
            if not barsFolder.Parent then
                barsFolder = make("Folder", { Name = NAMES.barsFolder }, playerGui)
            end
            for plr, t in pairs(trackers) do
                local char = plr.Character
                if char and not t.rebuilding then
                    local root = char:FindFirstChild("HumanoidRootPart")
                    local stale = not t.root or t.root ~= root or not t.root.Parent
                        or not t.outline or t.outline.Parent ~= char
                        or not t.bar or t.bar.Parent ~= barsFolder
                    if stale and root and char:FindFirstChildOfClass("Humanoid") then
                        t.rebuilding = true
                        task.spawn(function()
                            local ok, err = pcall(buildBar, plr, char)
                            if not ok then warn(LOG .. "esp rebuild for " .. plr.Name .. ": " .. tostring(err)) end
                            t.rebuilding = false
                        end)
                    end
                end
            end
        end
    end
end)

for _, plr in ipairs(Players:GetPlayers()) do trackPlayer(plr) end
track(Players.PlayerAdded:Connect(trackPlayer))
track(Players.PlayerRemoving:Connect(untrackPlayer))

gui.Destroying:Connect(function()
    local plrs = {}
    for plr in pairs(trackers) do table.insert(plrs, plr) end
    for _, plr in ipairs(plrs) do untrackPlayer(plr) end
    barsFolder:Destroy()
end)

-- pages
local pages = {}

-- Dashboard
do
    local p = newPage("Dashboard")
    pages.Dashboard = p

    local profile = make("Frame", {
        Name = "ProfileCard",
        Size = UDim2.new(1, 0, 0, 84),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        LayoutOrder = 1,
    }, p)
    corner(profile, 12)

    make("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(78, 36, 122)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(22, 10, 38)),
        }),
        Rotation = 20,
    }, profile)

    local function shine(parent, thickness)
        local s = stroke(parent, 0, thickness)
        s.Color = Color3.new(1, 1, 1)
        local g = make("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 50, 150)),
                ColorSequenceKeypoint.new(0.5, White),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(100, 50, 150)),
            }),
        }, s)
        TweenService:Create(g,
            TweenInfo.new(3.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
            { Rotation = 360 }
        ):Play()
    end
    shine(profile, 1.5)

    local avatar = make("ImageLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 14, 0.5, 0),
        Size = UDim2.fromOffset(60, 60),
        BackgroundColor3 = Dark,
        BorderSizePixel = 0,
        Image = "",
    }, profile)
    corner(avatar, 30)
    shine(avatar, 2)

    task.spawn(function()
        local ok, image = pcall(function()
            return Players:GetUserThumbnailAsync(
                player.UserId,
                Enum.ThumbnailType.HeadShot,
                Enum.ThumbnailSize.Size150x150
            )
        end)
        if ok then
            avatar.Image = image
        else
            warn(LOG .. "couldn't load avatar: " .. tostring(image))
        end
    end)

    label(profile, {
        Size = UDim2.new(1, -200, 0, 22),
        Position = UDim2.fromOffset(88, 13),
        Text = player.DisplayName,
        TextSize = 18,
        Font = Enum.Font.GothamBold,
        TextWrapped = false,
        TextTruncate = Enum.TextTruncate.AtEnd,
    })

    label(profile, {
        Size = UDim2.new(1, -200, 0, 18),
        Position = UDim2.fromOffset(88, 35),
        Text = "@" .. player.Name,
        TextColor3 = Purple,
        Font = Enum.Font.GothamSemibold,
        TextWrapped = false,
        TextTruncate = Enum.TextTruncate.AtEnd,
    })

    label(profile, {
        Size = UDim2.new(1, -200, 0, 16),
        Position = UDim2.fromOffset(88, 55),
        Text = ("ID %d  |  %d days old"):format(player.UserId, player.AccountAge),
        TextColor3 = Muted,
        TextSize = 11,
        TextWrapped = false,
        TextTruncate = Enum.TextTruncate.AtEnd,
    })

    local fpsValue = label(profile, {
        AnchorPoint = Vector2.new(1, 0),
        Size = UDim2.fromOffset(96, 24),
        Position = UDim2.new(1, -16, 0, 16),
        Text = "-- FPS",
        TextSize = 18,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextWrapped = false,
    })

    local pingValue = label(profile, {
        AnchorPoint = Vector2.new(1, 0),
        Size = UDim2.fromOffset(96, 20),
        Position = UDim2.new(1, -16, 0, 44),
        Text = "-- ms",
        TextColor3 = Purple,
        TextSize = 15,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextWrapped = false,
    })

    local frames = 0
    track(RunService.RenderStepped:Connect(function() frames += 1 end))

    task.spawn(function()
        local last = os.clock()
        while gui.Parent do
            task.wait(1)
            local now = os.clock()
            fpsValue.Text = math.floor(frames / (now - last) + 0.5) .. " FPS"
            frames, last = 0, now

            local ok, ping = pcall(function() return player:GetNetworkPing() end)
            pingValue.Text = ok and (math.floor(ping * 1000) .. " ms") or "n/a"
        end
    end)
end

-- low graphics for bot accounts. everything is local to this client and every original value is
-- saved, so setLow(false) or stop() puts the world back. never touches UserGameSettings: that
-- one is saved per PC and would drag the main account's graphics down too
function app.makeLowGraphics()
    local Lighting = game:GetService("Lighting")
    local sethidden = sethiddenproperty or set_hidden_property or set_hidden_prop
    local gethidden = gethiddenproperty or get_hidden_property or get_hidden_prop
    local saved = setmetatable({}, { __mode = "k" })   -- Instance -> { [prop] = original }
    local hidden = {}                                   -- { inst, prop, original } via sethiddenproperty
    local st = { low = false, conns = {}, quality = nil, meshDetail = nil, render3dOff = false, token = 0 }
    local api = {}

    local function put(inst, prop, value)
        local ok, cur = pcall(function() return inst[prop] end)
        if not ok or cur == value then return end
        local s = saved[inst]
        if not s then
            s = {}
            saved[inst] = s
        end
        if s[prop] == nil then s[prop] = cur end
        pcall(function() inst[prop] = value end)
    end

    local function putHidden(inst, prop, value)
        if not sethidden or not gethidden then return end
        local ok, cur = pcall(gethidden, inst, prop)
        if not ok or cur == nil or cur == value then return end
        if pcall(sethidden, inst, prop, value) then
            table.insert(hidden, { inst, prop, cur })
        end
    end

    local function strip(inst)
        if inst:IsA("BasePart") then
            put(inst, "Material", Enum.Material.SmoothPlastic)
            put(inst, "Reflectance", 0)
            put(inst, "CastShadow", false)
        elseif inst:IsA("Decal") then   -- Texture is a Decal too
            put(inst, "Transparency", 1)
        elseif inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam")
        or inst:IsA("Smoke") or inst:IsA("Fire") or inst:IsA("Sparkles") or inst:IsA("PostEffect") then
            put(inst, "Enabled", false)
        elseif inst:IsA("Atmosphere") then
            put(inst, "Density", 0)
            put(inst, "Haze", 0)
            put(inst, "Glare", 0)
        elseif inst:IsA("Clouds") then
            put(inst, "Enabled", false)
        end
    end

    local function onAdded(inst)
        if st.low then strip(inst) end
    end

    -- big maps get walked in slices so turning it on doesn't freeze the bot
    local function stripAll(root, token)
        local list = root:GetDescendants()
        for i, inst in ipairs(list) do
            if st.token ~= token then return end
            strip(inst)
            if i % 3000 == 0 then task.wait() end
        end
    end

    function api.setLow(on)
        if on == st.low then return end
        st.low = on
        st.token += 1
        if on then
            put(Lighting, "GlobalShadows", false)
            put(Lighting, "FogEnd", 1e9)
            put(Lighting, "ShadowSoftness", 0)
            put(Lighting, "EnvironmentDiffuseScale", 0)
            put(Lighting, "EnvironmentSpecularScale", 0)
            local terrain = workspace:FindFirstChildOfClass("Terrain")
            if terrain then
                put(terrain, "WaterWaveSize", 0)
                put(terrain, "WaterWaveSpeed", 0)
                put(terrain, "WaterReflectance", 0)
                put(terrain, "WaterTransparency", 0)
                putHidden(terrain, "Decoration", false)
            end
            pcall(function()
                local rendering = settings().Rendering
                st.quality = st.quality or rendering.QualityLevel
                rendering.QualityLevel = Enum.QualityLevel.Level01
            end)
            pcall(function()
                local rendering = settings().Rendering
                st.meshDetail = st.meshDetail or rendering.MeshPartDetailLevel
                rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level04
            end)
            table.insert(st.conns, workspace.DescendantAdded:Connect(onAdded))
            table.insert(st.conns, Lighting.DescendantAdded:Connect(onAdded))
            local token = st.token
            task.spawn(function()
                for _, inst in ipairs(Lighting:GetChildren()) do strip(inst) end
                stripAll(workspace, token)
            end)
        else
            for _, c in ipairs(st.conns) do c:Disconnect() end
            table.clear(st.conns)
            for inst, props in pairs(saved) do
                for prop, value in pairs(props) do
                    pcall(function() inst[prop] = value end)
                end
            end
            table.clear(saved)
            for _, h in ipairs(hidden) do pcall(sethidden, h[1], h[2], h[3]) end
            table.clear(hidden)
            if st.quality then
                pcall(function() settings().Rendering.QualityLevel = st.quality end)
                st.quality = nil
            end
            if st.meshDetail then
                pcall(function() settings().Rendering.MeshPartDetailLevel = st.meshDetail end)
                st.meshDetail = nil
            end
        end
    end

    -- on = no 3D drawing at all. physics, scripts and the GUI keep running
    function api.set3dOff(on)
        st.render3dOff = on
        local ok, err = pcall(function() RunService:Set3dRenderingEnabled(not on) end)
        if not ok then warn(LOG .. "low graphics: couldn't switch 3D rendering (" .. tostring(err) .. ")") end
    end

    function api.stop()
        api.setLow(false)
        if st.render3dOff then api.set3dOff(false) end
    end

    return api
end

-- cheater detector, shared by every game (Prison Life puts it on Home, MM2 on its own tab).
-- watches other players' movement on your screen and scores anything a normal player can't do.
-- it only sees what the server replicates to you, so it's strong evidence, not proof.
-- every number in LIMIT is an untuned starting guess
function app.buildCheatDetector(col, order, opts)
    opts = opts or {}
    local LIMIT = {                  -- "Normal" sensitivity; Relaxed / Strict scale these
        SPEED = opts.speed or 30,    -- studs/s across the ground (raised automatically if the game is faster)
        SPEED_WINDOW = 1,
        SPEED_TIME = 1.2,
        CFRAME_MIN = 22,             -- CFrame speed: moving at least this fast...
        CFRAME_RATIO = 1.8,          -- ...and this many times faster than their physics velocity
        CFRAME_TIME = 1.5,
        TELEPORT = 60,               -- studs between two checks
        FLY_TIME = 2.5,
        FLY_HEIGHT = 8,              -- studs above where they'd stand
        HIGH_JUMP = 16,              -- studs above take-off (a normal jump is about 7)
        AIR_JUMPS = 2,               -- jumps started in mid-air before landing
        FLING_VEL = 160,
        FLING_SPIN = 60,             -- rad/s
        SPIN = 15,                   -- rad/s around the up axis...
        SPIN_TIME = 1.5,             -- ...held this long
        NOCLIP_HITS = 2,
        NOCLIP_WINDOW = 10,
        UNDER_TIME = 1.5,            -- nothing below them, floor above them, not falling
        AIM_ANGLE = 3,               -- facing within this many degrees of someone...
        AIM_SWEEP = 25,              -- ...who moves across their view this fast (deg/s)...
        AIM_TIME = 2.5,              -- ...for this long in total
        AIM_RANGE = 250,
        FAR = 800,
        HIGH_PING = 350,
    }
    local SENS = { Relaxed = 1.35, Normal = 1, Strict = 0.8 }
    local CHECKS = {
        { key = "speed",    name = "Speed",        weight = 18, color = Color3.fromRGB(90, 200, 255) },
        { key = "cframe",   name = "CFrame speed", weight = 22, color = Color3.fromRGB(120, 150, 255) },
        { key = "teleport", name = "Teleport",     weight = 30, color = Color3.fromRGB(200, 120, 255) },
        { key = "fly",      name = "Fly",          weight = 25, color = Color3.fromRGB(140, 235, 255) },
        { key = "jump",     name = "High jump",    weight = 15, color = Color3.fromRGB(255, 224, 90) },
        { key = "airjump",  name = "Air jump",     weight = 22, color = Color3.fromRGB(255, 180, 110) },
        { key = "noclip",   name = "Noclip",       weight = 30, color = Color3.fromRGB(255, 120, 200) },
        { key = "under",    name = "Under map",    weight = 30, color = Color3.fromRGB(190, 150, 120) },
        { key = "fling",    name = "Fling",        weight = 35, color = Color3.fromRGB(255, 95, 110) },
        { key = "spin",     name = "Spinbot",      weight = 20, color = Color3.fromRGB(120, 255, 200) },
        { key = "aim",      name = "Aim lock",     weight = 20, color = Color3.fromRGB(255, 140, 90) },
    }
    local CHECK = {}
    for _, c in ipairs(CHECKS) do CHECK[c.key] = c end
    local YELLOW = Color3.fromRGB(255, 224, 90)
    local INK = Color3.fromRGB(14, 9, 24)
    local PANEL = Color3.fromRGB(16, 9, 28)
    local RAISED = Color3.fromRGB(32, 18, 54)
    local DECAY = 1.5
    local FORGET = 120
    local TICK = 0.1

    local state = {
        on = true, inEsp = true, alerts = true, remember = true,
        sens = 1, ping = 0, speedLimit = LIMIT.SPEED, learned = false,
        checks = {}, players = {}, flagsByCheck = {},
    }
    for _, c in ipairs(CHECKS) do
        state.checks[c.key] = true
        state.flagsByCheck[c.key] = 0
    end
    app.cheat = state
    local conns = {}

    ------------------------------------------------------------------ records + levels
    local function record(plr)
        local p = state.players[plr]
        if not p then
            p = {
                score = 0, reasons = {}, kinds = 0, events = {}, flags = 0,
                last = 0, first = os.clock(), level = nil, known = nil,
            }
            state.players[plr] = p
        end
        return p
    end
    -- Cheating needs two different kinds of evidence, or the same one four times
    local function levelOf(p)
        if p.score >= 80 then
            local strong = p.kinds >= 2
            if not strong then
                for _, r in pairs(p.reasons) do
                    if r.count >= 4 then strong = true break end
                end
            end
            if strong then return "Cheating", Red end
            return "Suspicious", Amber
        end
        if p.score >= 50 then return "Suspicious", Amber end
        if p.known then return "Known", Amber end
        if p.score >= 20 then return "Watching", YELLOW end
        return nil
    end
    local function confidence(p)
        return (p.kinds >= 3 and "High") or (p.kinds == 2 and "Medium") or "Low"
    end
    function state.info(plr)
        local p = state.players[plr]
        if not state.on or not p then return nil end
        local name, color = levelOf(p)
        if not name then return nil end
        return name, color, p.score
    end
    local TAGS = { Cheating = "CHEAT", Suspicious = "SUS", Known = "KNOWN" }
    function state.tag(plr)
        if not state.inEsp then return nil end
        local name, color = state.info(plr)
        local tag = name and TAGS[name]
        if tag then return tag, color end
        return nil
    end
    local function ago(sec)
        sec = math.max(0, math.floor(sec))
        if sec < 60 then return sec .. "s" end
        if sec < 3600 then return math.floor(sec / 60) .. "m" end
        if sec < 86400 then return math.floor(sec / 3600) .. "h" end
        return math.floor(sec / 86400) .. "d"
    end
    local function sortedReasons(p)
        local list = {}
        for key, r in pairs(p.reasons) do table.insert(list, { key = key, r = r }) end
        table.sort(list, function(a, b) return a.r.points > b.r.points end)
        return list
    end
    local function topReasons(p, n)
        local parts = {}
        for i, e in ipairs(sortedReasons(p)) do
            if i > (n or 2) then break end
            table.insert(parts, e.r.text .. (e.r.count > 1 and (" x" .. e.r.count) or ""))
        end
        return table.concat(parts, ", ")
    end

    ------------------------------------------------------------------ saved cheaters + check settings
    local FILE = NAMES.cheatFile
    local canFile = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
    local saved = {}
    pcall(function()
        local env = getgenv()
        env[FILE] = env[FILE] or {}
        saved = env[FILE]
    end)
    local savedChecks = nil
    if canFile then
        local ok, data = pcall(function()
            return isfile(FILE) and HttpService:JSONDecode(readfile(FILE)) or nil
        end)
        if ok and type(data) == "table" then
            if type(data.players) == "table" then
                for id, rec in pairs(data.players) do
                    if type(rec) == "table" and type(rec.name) == "string" and type(rec.when) == "number" then
                        saved[tostring(id)] = {
                            name = rec.name, when = rec.when,
                            why = type(rec.why) == "string" and rec.why or "",
                            times = tonumber(rec.times) or 1,
                        }
                    end
                end
            end
            if type(data.checks) == "table" then savedChecks = data.checks end
        elseif not ok then
            warn(LOG .. "cheater list unreadable, starting fresh: " .. tostring(data))
        end
    end
    if savedChecks then
        for _, c in ipairs(CHECKS) do
            if type(savedChecks[c.key]) == "boolean" then state.checks[c.key] = savedChecks[c.key] end
        end
    end
    local function writeSaved()
        if not canFile then return end
        local ok, err = pcall(function()
            writefile(FILE, HttpService:JSONEncode({ version = 2, players = saved, checks = state.checks }))
        end)
        if not ok then warn(LOG .. "cheater list save failed: " .. tostring(err)) end
    end
    local function countSaved()
        local n = 0
        for _ in pairs(saved) do n += 1 end
        return n
    end

    ------------------------------------------------------------------ small ui pieces
    local function txt(parent, props)
        props.TextWrapped = props.TextWrapped or false
        if props.TextTruncate == nil and not props.AutomaticSize then props.TextTruncate = Enum.TextTruncate.AtEnd end
        return label(parent, props)
    end
    local function pillButton(parent, text, props)
        local b = make("TextButton", {
            BackgroundColor3 = Purple,
            BackgroundTransparency = 0.35,
            Text = text,
            TextColor3 = White,
            TextSize = 12,
            Font = Enum.Font.GothamBold,
            AutoButtonColor = false,
        }, parent)
        for k, v in pairs(props or {}) do b[k] = v end
        corner(b, 8)
        hoverFade(b)
        return b
    end
    local function avatar(parent, size, pos)
        local img = make("ImageLabel", {
            Size = UDim2.fromOffset(size, size),
            Position = pos,
            BackgroundColor3 = RAISED,
            Image = "",
            ScaleType = Enum.ScaleType.Crop,
        }, parent)
        make("UICorner", { CornerRadius = UDim.new(1, 0) }, img)
        local ring = make("UIStroke", { Color = Purple, Thickness = 2, Transparency = 0.1 }, img)
        return img, ring
    end
    local function setAvatar(img, plr)
        if img:GetAttribute("uid") == plr.UserId then return end
        img:SetAttribute("uid", plr.UserId)
        img.Image = ""
        if app.loadThumb then app.loadThumb(plr.UserId, img) end
    end
    local function meter(parent, pos, size)
        local bg = make("Frame", {
            Position = pos, Size = size,
            BackgroundColor3 = Color3.fromRGB(60, 40, 90),
            BorderSizePixel = 0,
        }, parent)
        make("UICorner", { CornerRadius = UDim.new(1, 0) }, bg)
        local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = YELLOW, BorderSizePixel = 0 }, bg)
        make("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
        return fill, bg
    end
    -- four counters (Cheating / Suspicious / Watching / Known) with a proportion bar under them
    local SUMMARY = {
        { key = "Cheating", text = "Cheating", color = Red }, { key = "Suspicious", text = "Suspect", color = Amber },
        { key = "Watching", text = "Watching", color = YELLOW }, { key = "Known", text = "Known", color = Color3.fromRGB(255, 160, 60) },
    }
    local summaries = {}
    local function summaryStrip(parent, pos, width)
        local holder = make("Frame", {
            Position = pos, Size = UDim2.new(width, 0, 0, 56),
            BackgroundTransparency = 1,
        }, parent)
        local s = { tiles = {}, segs = {} }
        local tileRow = make("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 }, holder)
        make("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
        }, tileRow)
        for i, item in ipairs(SUMMARY) do
            local tile = make("Frame", {
                Size = UDim2.new(1 / 4, -4.5, 1, 0),
                BackgroundColor3 = RAISED,
                BackgroundTransparency = 0.25,
                BorderSizePixel = 0,
                LayoutOrder = i,
            }, tileRow)
            corner(tile, 9)
            make("Frame", {
                Position = UDim2.fromOffset(0, 10), Size = UDim2.fromOffset(3, 24),
                BackgroundColor3 = item.color, BorderSizePixel = 0,
            }, tile)
            local num = txt(tile, {
                Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -12, 0, 22),
                Text = "0", TextSize = 19, Font = Enum.Font.GothamBlack, TextColor3 = item.color,
            })
            txt(tile, {
                Position = UDim2.fromOffset(10, 25), Size = UDim2.new(1, -12, 0, 14),
                Text = item.text, TextSize = 10, Font = Enum.Font.GothamSemibold, TextColor3 = Muted,
            })
            s.tiles[item.key] = num
        end
        local bar = make("Frame", {
            Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 4),
            BackgroundColor3 = Color3.fromRGB(60, 40, 90), BorderSizePixel = 0, ClipsDescendants = true,
        }, holder)
        make("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
        make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder }, bar)
        for i, item in ipairs(SUMMARY) do
            s.segs[item.key] = make("Frame", {
                Size = UDim2.fromScale(0, 1), BackgroundColor3 = item.color, BorderSizePixel = 0, LayoutOrder = i,
            }, bar)
        end
        table.insert(summaries, s)
        return holder
    end

    ------------------------------------------------------------------ alert pill
    local alertGui = make("ScreenGui", {
        Name = NAMES.cheatAlert, IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 8,
    }, playerGui)
    local pill = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, -60),
        Size = UDim2.fromOffset(0, 40),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = INK,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Visible = false,
    }, alertGui)
    make("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)
    local pillEdge = make("UIStroke", { Color = Amber, Thickness = 1.5, Transparency = 0.2 }, pill)
    make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 16) }, pill)
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, pill)
    local pillFace, pillRing = avatar(pill, 30, nil)
    pillFace.LayoutOrder = 0
    local pillLevel = make("TextLabel", {
        Size = UDim2.fromOffset(0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Amber,
        Text = "",
        TextColor3 = INK,
        TextSize = 10,
        Font = Enum.Font.GothamBlack,
        LayoutOrder = 1,
    }, pill)
    make("UICorner", { CornerRadius = UDim.new(0, 5) }, pillLevel)
    make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, pillLevel)
    local pillText = make("TextLabel", {
        Size = UDim2.fromOffset(0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = Color3.fromRGB(245, 240, 255),
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        LayoutOrder = 2,
    }, pill)
    local alertToken = 0
    local function showAlert(plr, level, color, text)
        if not state.alerts then return end
        alertToken += 1
        local token = alertToken
        pillLevel.Text = level:upper()
        pillLevel.BackgroundColor3 = color
        pillEdge.Color = color
        pillRing.Color = color
        pillFace.Visible = plr ~= nil
        if plr then setAvatar(pillFace, plr) end
        pillText.Text = text
        pill.Visible = true
        pill.Position = UDim2.new(0.5, 0, 0, -60)
        tween(pill, 0.3, { Position = UDim2.new(0.5, 0, 0, 96) }, Enum.EasingStyle.Back)
        task.delay(4.5, function()
            if token ~= alertToken or not pill.Parent then return end
            tween(pill, 0.25, { Position = UDim2.new(0.5, 0, 0, -60) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            task.delay(0.26, function() if token == alertToken then pill.Visible = false end end)
        end)
    end

    ------------------------------------------------------------------ detector window
    local WIN_W, WIN_H = 660, 480
    local winGui = make("ScreenGui", {
        Name = NAMES.cheatWindow, IgnoreGuiInset = true, ResetOnSpawn = false,
        DisplayOrder = 7, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, playerGui)
    local win = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(WIN_W, WIN_H),
        BackgroundColor3 = PANEL,
        BackgroundTransparency = 0.03,
        BorderSizePixel = 0,
        Active = true,
    }, winGui)
    corner(win, 16)
    local winEdge = stroke(win, 0.2, 1.2)
    make("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(205, 160, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 55, 140)),
        }),
    }, winEdge)
    make("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(175, 165, 200)),
        }),
    }, win)
    local winScale = make("UIScale", {}, win)
    local function fitWindow()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        winScale.Scale = math.clamp(math.min((vp.X - 24) / WIN_W, (vp.Y - 24) / WIN_H), 0.5, 1)
    end
    fitWindow()

    -- header: radar mark, title, live status, server threat, close
    local header = make("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, Active = true }, win)
    local mark = make("Frame", {
        Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(32, 32),
        BackgroundColor3 = Purple, BorderSizePixel = 0,
    }, header)
    corner(mark, 9)
    make("UIGradient", {
        Rotation = 45,
        Color = ColorSequence.new(Color3.fromRGB(205, 150, 255), Color3.fromRGB(120, 60, 200)),
    }, mark)
    for _, ring in ipairs({ { 22, 0.35 }, { 12, 0.1 } }) do
        local r = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(ring[1], ring[1]), BackgroundTransparency = 1,
        }, mark)
        make("UICorner", { CornerRadius = UDim.new(1, 0) }, r)
        make("UIStroke", { Color = White, Thickness = 1.5, Transparency = ring[2] }, r)
    end
    local blip = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 6, 0.5, -6),
        Size = UDim2.fromOffset(5, 5), BackgroundColor3 = White, BorderSizePixel = 0,
    }, mark)
    make("UICorner", { CornerRadius = UDim.new(1, 0) }, blip)
    txt(header, {
        Position = UDim2.fromOffset(58, 11), Size = UDim2.new(1, -260, 0, 18),
        Text = "Cheater Detector", TextSize = 16, Font = Enum.Font.GothamBold,
    })
    local winStatus = txt(header, {
        Position = UDim2.fromOffset(58, 30), Size = UDim2.new(1, -260, 0, 14),
        Text = "", TextSize = 11, TextColor3 = Muted,
    })
    local threat = make("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -54, 0.5, 0),
        Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Green, BackgroundTransparency = 0.82,
        Text = "Server clean", TextColor3 = Green, TextSize = 12, Font = Enum.Font.GothamBold,
    }, header)
    make("UICorner", { CornerRadius = UDim.new(1, 0) }, threat)
    make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, threat)
    local threatEdge = make("UIStroke", { Color = Green, Thickness = 1, Transparency = 0.4 }, threat)
    local closeBtn = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.fromOffset(30, 30), BackgroundColor3 = RAISED, BackgroundTransparency = 0.2,
        Text = "", AutoButtonColor = false,
    }, header)
    corner(closeBtn, 9)
    for _, rot in ipairs({ 45, -45 }) do
        make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(13, 2), Rotation = rot, BackgroundColor3 = White, BorderSizePixel = 0,
        }, closeBtn)
    end
    local headerLine = make("Frame", {
        Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Purple, BorderSizePixel = 0,
    }, win)
    make("UIGradient", {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.4), NumberSequenceKeypoint.new(1, 1),
        }),
    }, headerLine)

    -- drag by the header
    do
        local dragging, startPos, startInput
        header.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging, startPos, startInput = input, win.Position, input.Position
            end
        end)
        table.insert(conns, UIS.InputChanged:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging then
                local d = input.Position - startInput
                win.Position = startPos + UDim2.fromOffset(d.X, d.Y)
            end
        end))
        table.insert(conns, UIS.InputEnded:Connect(function(input)
            if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = nil end
        end))
    end

    -- left pane: summary + player list
    local LEFT_W = 250
    local left = make("Frame", {
        Position = UDim2.fromOffset(14, 68), Size = UDim2.new(0, LEFT_W, 1, -82),
        BackgroundTransparency = 1,
    }, win)
    summaryStrip(left, UDim2.fromOffset(0, 0), 1)
    local list = make("ScrollingFrame", {
        Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 1, -66),
        BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = Purple,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
    }, left)
    make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    make("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 1), PaddingLeft = UDim.new(0, 1) }, list)
    local listEmpty = txt(list, {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        Text = "", TextColor3 = Muted, TextSize = 12, LayoutOrder = 0,
    })

    -- right pane: the selected player's evidence
    local right = make("Frame", {
        Position = UDim2.fromOffset(LEFT_W + 26, 68), Size = UDim2.new(1, -(LEFT_W + 40), 1, -82),
        BackgroundColor3 = Color3.fromRGB(26, 14, 44), BackgroundTransparency = 0.25, BorderSizePixel = 0,
    }, win)
    corner(right, 12)
    stroke(right, 0.75, 1)
    make("UIPadding", {
        PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14),
        PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14),
    }, right)
    local rightEmpty = txt(right, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, -20, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Muted, TextSize = 13,
        Text = "Pick a player on the left to see their evidence.",
    })
    local D = {}   -- detail widgets
    D.root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, right)
    D.face, D.ring = avatar(D.root, 58, UDim2.fromOffset(0, 0))
    D.name = txt(D.root, {
        Position = UDim2.fromOffset(72, 2), Size = UDim2.new(1, -160, 0, 20),
        Text = "", TextSize = 17, Font = Enum.Font.GothamBold,
    })
    D.sub = txt(D.root, {
        Position = UDim2.fromOffset(72, 23), Size = UDim2.new(1, -160, 0, 14),
        Text = "", TextSize = 11, TextColor3 = Muted,
    })
    D.badge = make("TextLabel", {
        Position = UDim2.fromOffset(72, 41), Size = UDim2.fromOffset(0, 17), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Red, Text = "", TextColor3 = INK, TextSize = 10, Font = Enum.Font.GothamBlack,
    }, D.root)
    make("UICorner", { CornerRadius = UDim.new(0, 5) }, D.badge)
    make("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, D.badge)
    D.score = txt(D.root, {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, -4), Size = UDim2.fromOffset(84, 36),
        Text = "0", TextSize = 34, Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Right,
    })
    txt(D.root, {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 32), Size = UDim2.fromOffset(84, 14),
        Text = "score / 100", TextSize = 10, TextColor3 = Muted, TextXAlignment = Enum.TextXAlignment.Right,
    })
    D.meter = meter(D.root, UDim2.fromOffset(0, 68), UDim2.new(1, 0, 0, 5))
    D.stats = {}
    local statRow = make("Frame", { Position = UDim2.fromOffset(0, 84), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1 }, D.root)
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
    }, statRow)
    for i, name in ipairs({ "Confidence", "Checks hit", "Flags", "Watched for" }) do
        local tile = make("Frame", {
            Size = UDim2.new(1 / 4, -4.5, 1, 0), LayoutOrder = i,
            BackgroundColor3 = RAISED, BackgroundTransparency = 0.3, BorderSizePixel = 0,
        }, statRow)
        corner(tile, 8)
        D.stats[i] = txt(tile, {
            Position = UDim2.fromOffset(9, 4), Size = UDim2.new(1, -12, 0, 18),
            Text = "-", TextSize = 14, Font = Enum.Font.GothamBold,
        })
        txt(tile, {
            Position = UDim2.fromOffset(9, 22), Size = UDim2.new(1, -12, 0, 13),
            Text = name, TextSize = 10, TextColor3 = Muted,
        })
    end
    D.known = txt(D.root, {
        Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, 0, 0, 14),
        Text = "", TextSize = 11, TextColor3 = Amber, Visible = false,
    })
    txt(D.root, {
        Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 0, 14),
        Text = "Evidence by check", TextSize = 11, Font = Enum.Font.GothamBold, TextColor3 = Muted,
    })
    D.bars = {}
    for i = 1, 4 do
        local y = 168 + (i - 1) * 19
        local nameL = txt(D.root, {
            Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(92, 14),
            Text = "", TextSize = 11, Font = Enum.Font.GothamSemibold,
        })
        local fill, bg = meter(D.root, UDim2.fromOffset(98, y + 4), UDim2.new(1, -140, 0, 6))
        local countL = txt(D.root, {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, y), Size = UDim2.fromOffset(36, 14),
            Text = "", TextSize = 11, Font = Enum.Font.RobotoMono, TextColor3 = Muted,
            TextXAlignment = Enum.TextXAlignment.Right,
        })
        D.bars[i] = { name = nameL, fill = fill, bg = bg, count = countL }
    end
    txt(D.root, {
        Position = UDim2.fromOffset(0, 248), Size = UDim2.new(1, 0, 0, 14),
        Text = "Timeline", TextSize = 11, Font = Enum.Font.GothamBold, TextColor3 = Muted,
    })
    D.timeline = make("ScrollingFrame", {
        Position = UDim2.fromOffset(0, 266), Size = UDim2.new(1, 0, 1, -266 - 38),
        BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = Purple,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, D.root)
    make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, D.timeline)
    D.lines = {}
    for i = 1, 20 do
        local row = make("Frame", { Size = UDim2.new(1, -6, 0, 16), BackgroundTransparency = 1, LayoutOrder = i, Visible = false }, D.timeline)
        local dot = make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(6, 6),
            BackgroundColor3 = Purple, BorderSizePixel = 0,
        }, row)
        make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
        local when = txt(row, {
            Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(34, 16),
            Text = "", TextSize = 11, Font = Enum.Font.RobotoMono, TextColor3 = Muted,
        })
        local what = txt(row, {
            Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -96, 1, 0),
            Text = "", TextSize = 12, Font = Enum.Font.GothamSemibold,
        })
        local over = txt(row, {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(46, 16),
            Text = "", TextSize = 11, Font = Enum.Font.RobotoMono, TextXAlignment = Enum.TextXAlignment.Right,
        })
        D.lines[i] = { row = row, dot = dot, when = when, what = what, over = over }
    end
    D.actions = make("Frame", {
        AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 30),
        BackgroundTransparency = 1,
    }, D.root)
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
    }, D.actions)
    D.spec = pillButton(D.actions, "Spectate", { Size = UDim2.new(0.25, -4.5, 1, 0), LayoutOrder = 1 })
    D.trail = pillButton(D.actions, "Show path", { Size = UDim2.new(0.25, -4.5, 1, 0), LayoutOrder = 2 })
    D.copy = pillButton(D.actions, "Copy name", { Size = UDim2.new(0.25, -4.5, 1, 0), LayoutOrder = 3 })
    D.clear = pillButton(D.actions, "Clear", {
        Size = UDim2.new(0.25, -4.5, 1, 0), LayoutOrder = 4,
        BackgroundColor3 = RAISED, BackgroundTransparency = 0.1,
    })

    ------------------------------------------------------------------ section in the tab
    local box = section(col, "Cheater Detector", order, 470)
    do
        local c = make("Frame", {
            Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, LayoutOrder = 1,
        }, box)
        summaryStrip(c, UDim2.fromOffset(0, 0), 1)
    end
    local tabStatus = txt(box, {
        Size = UDim2.new(1, 0, 0, 14), Text = "Starting...", TextColor3 = Muted, TextSize = 11, LayoutOrder = 2,
    })
    local openRow = card(box, 3)
    txt(openRow, {
        Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -130, 1, 0),
        Text = "Detector window", Font = Enum.Font.GothamSemibold,
    })
    local openBtn = pillButton(openRow, "Open", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(100, 28),
        TextSize = 13,
    })
    toggleRow(box, "Cheater detector", true, 4, function(on) state.on = on end)
    toggleRow(box, "Show flags in ESP", true, 5, function(on) state.inEsp = on end)
    toggleRow(box, "Cheater alerts", true, 6, function(on) state.alerts = on end)
    toggleRow(box, canFile and "Remember cheaters" or "Remember cheaters (this session)", true, 7,
        function(on) state.remember = on end)
    cycleRow(box, "Sensitivity", { "Relaxed", "Normal", "Strict" }, "Normal", 8, function(v) state.sens = SENS[v] or 1 end)
    txt(box, {
        Size = UDim2.new(1, 0, 0, 14), Text = "Checks (tap to turn one off, saved)", TextColor3 = Muted,
        TextSize = 11, LayoutOrder = 9,
    })
    local grid = make("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 10,
    }, box)
    make("UIGridLayout", {
        CellSize = UDim2.new(1 / 3, -4, 0, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)
    local chipCounts = {}
    for i, c in ipairs(CHECKS) do
        local b = make("TextButton", {
            BackgroundColor3 = RAISED, BackgroundTransparency = 0.15, Text = "", AutoButtonColor = false, LayoutOrder = i,
        }, grid)
        corner(b, 8)
        local edge = make("UIStroke", { Color = c.color, Thickness = 1, Transparency = 0.45 }, b)
        local dot = make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(6, 6),
            BackgroundColor3 = c.color, BorderSizePixel = 0,
        }, b)
        make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
        local nameL = txt(b, {
            Position = UDim2.fromOffset(19, 0), Size = UDim2.new(1, -44, 1, 0),
            Text = c.name, TextSize = 11, Font = Enum.Font.GothamBold,
        })
        chipCounts[c.key] = txt(b, {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -7, 0, 0), Size = UDim2.new(0, 24, 1, 0),
            Text = "", TextSize = 11, Font = Enum.Font.RobotoMono, TextColor3 = Muted,
            TextXAlignment = Enum.TextXAlignment.Right,
        })
        local function paint()
            local on = state.checks[c.key]
            b.BackgroundTransparency = on and 0.15 or 0.6
            edge.Transparency = on and 0.45 or 0.85
            dot.BackgroundTransparency = on and 0 or 0.7
            nameL.TextColor3 = on and White or Muted
            nameL.Text = on and c.name or (c.name .. " (off)")
        end
        paint()
        b.MouseButton1Click:Connect(function()
            state.checks[c.key] = not state.checks[c.key]
            paint()
            writeSaved()
        end)
    end

    local function copyText(text)
        local fn = setclipboard or toclipboard or (syn and syn.write_clipboard)
        if type(fn) ~= "function" then error("no clipboard function in this executor") end
        fn(text)
    end
    buttonRow(box, "Report of everyone flagged", "Copy report", 11, function()
        local entries = {}
        for plr, p in pairs(state.players) do
            if plr.Parent and (p.flags > 0 or p.known) then table.insert(entries, { plr = plr, p = p }) end
        end
        table.sort(entries, function(a, b) return a.p.score > b.p.score end)
        local out = { ("zinware cheater report  |  place %d  |  %s"):format(game.PlaceId, os.date("%Y-%m-%d %H:%M")) }
        for _, e in ipairs(entries) do
            table.insert(out, ("@%s (%d)  %s, score %d, confidence %s, %d flags: %s%s"):format(
                e.plr.Name, e.plr.UserId, levelOf(e.p) or "Clean", math.floor(e.p.score), confidence(e.p),
                e.p.flags, topReasons(e.p, 5), e.p.known and "  [saved before]" or ""))
        end
        if #entries == 0 then table.insert(out, "no one flagged") end
        copyText(table.concat(out, "\n"))
    end)
    buttonRow(box, "Forget saved cheaters", "Clear", 12, function()
        for id in pairs(saved) do saved[id] = nil end
        writeSaved()
        for _, p in pairs(state.players) do p.known = nil end
    end)
    bodyText(box, "Open the window for the full view: every flagged player with their avatar, score, "
        .. "evidence per check and a timeline. Cheating needs two different checks (or one check four times), "
        .. "scores cool down, and the speed limit raises itself if this game is just fast. "
        .. "Cheaters get saved and you're told when they're in your server again. Movement only, so lag can "
        .. "trip it: use Relaxed if it flags too much.", 13)

    local function setWindow(open)
        winGui.Enabled = open
        openBtn.Text = open and "Close" or "Open"
        if open then
            fitWindow()
            win.Size = UDim2.fromOffset(WIN_W * 0.96, WIN_H * 0.96)
            tween(win, 0.18, { Size = UDim2.fromOffset(WIN_W, WIN_H) }, Enum.EasingStyle.Back)
        end
    end
    openBtn.MouseButton1Click:Connect(function() setWindow(not winGui.Enabled) end)
    closeBtn.MouseButton1Click:Connect(function() setWindow(false) end)

    ------------------------------------------------------------------ path trail (client-only parts)
    local trail = { folder = nil, parts = {}, plr = nil }
    local function trailFolder()
        if not (trail.folder and trail.folder.Parent) then
            trail.folder = make("Folder", { Name = NAMES.cheatWindow .. "Path" }, workspace)
            trail.parts = {}
        end
        return trail.folder
    end
    local function clearTrail()
        for _, part in ipairs(trail.parts) do part.Transparency = 1 end
    end
    local samples = {}
    local function drawTrail()
        if not trail.plr then return clearTrail() end
        local s = samples[trail.plr]
        local p = state.players[trail.plr]
        local _, color = p and levelOf(p)
        color = color or Purple
        local hist = s and s.hist or {}
        local folder = trailFolder()
        local n = 0
        for i = 2, #hist do
            local a, b = hist[i - 1].pos, hist[i].pos
            local len = (b - a).Magnitude
            if len > 0.05 then
                n += 1
                local part = trail.parts[n]
                if not part then
                    part = make("Part", {
                        Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
                        CastShadow = false, Material = Enum.Material.Neon, Size = Vector3.new(0.25, 0.25, 1),
                    }, folder)
                    trail.parts[n] = part
                end
                local gap = len > 15
                part.Size = Vector3.new(gap and 0.35 or 0.22, gap and 0.35 or 0.22, len)
                part.CFrame = CFrame.lookAt((a + b) / 2, b)
                part.Color = gap and Red or color
                part.Transparency = 0.15 + 0.7 * (1 - i / #hist)
            end
        end
        for i = n + 1, #trail.parts do trail.parts[i].Transparency = 1 end
    end

    ------------------------------------------------------------------ flagging
    local function flag(plr, kind, text, ratio)
        local p = record(plr)
        local c = CHECK[kind]
        ratio = math.clamp(ratio or 1, 1, 3)
        local points = (c and c.weight or 15) * math.min(ratio, 2)
        local r = p.reasons[kind]
        if not r then
            r = { count = 0, text = text, points = 0 }
            p.reasons[kind] = r
            p.kinds += 1
        end
        r.count += 1
        r.text = text
        r.points += points
        p.flags += 1
        p.last = os.clock()
        p.score = math.min(100, p.score + points)
        state.flagsByCheck[kind] = (state.flagsByCheck[kind] or 0) + 1
        table.insert(p.events, { t = p.last, text = text, kind = kind, ratio = ratio })
        if #p.events > 20 then table.remove(p.events, 1) end

        local lvName, lvColor = levelOf(p)
        if (lvName == "Suspicious" or lvName == "Cheating") and lvName ~= p.level then
            p.level = lvName
            showAlert(plr, lvName, lvColor, "@" .. plr.Name .. "  " .. text)
        end
        if lvName == "Cheating" and state.remember and not p.savedThisServer then
            p.savedThisServer = true
            local id = tostring(plr.UserId)
            local old = saved[id]
            saved[id] = { name = plr.Name, when = os.time(), why = topReasons(p, 3), times = (old and old.times or 0) + 1 }
            writeSaved()
        end
    end
    local function checkKnown(plr, announce)
        local rec = saved[tostring(plr.UserId)]
        if not rec or plr == player then return false end
        local p = record(plr)
        p.known = rec
        if announce then
            showAlert(plr, "Known cheater", Amber, "@" .. plr.Name .. "  saved " .. ago(os.time() - rec.when) .. " ago"
                .. (rec.why ~= "" and (": " .. rec.why) or ""))
        end
        return true
    end

    ------------------------------------------------------------------ refresh
    local selected, spectating = nil, nil
    local rowPool = {}
    local function myHumanoid()
        return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    end
    local function stopSpectating()
        spectating = nil
        local cam, mine = workspace.CurrentCamera, myHumanoid()
        if cam and mine then cam.CameraSubject = mine end
    end
    local function flash(btn, text)
        local original = btn.Text
        btn.Text = text
        task.delay(1.5, function() if btn.Parent and btn.Text == text then btn.Text = original end end)
    end
    local refreshAll
    local function newRow(i)
        local b = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = RAISED, BackgroundTransparency = 0.2,
            Text = "", AutoButtonColor = false, LayoutOrder = i,
        }, list)
        corner(b, 10)
        local r = { btn = b }
        r.edge = make("UIStroke", { Color = Purple, Thickness = 1.5, Transparency = 1 }, b)
        r.face, r.ring = avatar(b, 34, UDim2.fromOffset(9, 9))
        r.name = txt(b, {
            Position = UDim2.fromOffset(52, 8), Size = UDim2.new(1, -112, 0, 16),
            Text = "", TextSize = 13, Font = Enum.Font.GothamBold,
        })
        r.why = txt(b, {
            Position = UDim2.fromOffset(52, 25), Size = UDim2.new(1, -132, 0, 14),
            Text = "", TextSize = 11, TextColor3 = Muted,
        })
        r.score = txt(b, {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(52, 20),
            Text = "", TextSize = 18, Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Right,
        })
        r.level = txt(b, {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 26), Size = UDim2.fromOffset(70, 13),
            Text = "", TextSize = 10, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Right,
        })
        r.meter = meter(b, UDim2.new(0, 52, 1, -8), UDim2.new(1, -62, 0, 3))
        b.MouseButton1Click:Connect(function()
            if not r.plr then return end
            selected = (selected ~= r.plr) and r.plr or nil
            refreshAll()
        end)
        rowPool[i] = r
        return r
    end

    local function refreshDetail()
        local p = selected and state.players[selected]
        if not (p and selected.Parent) then
            selected = nil
            D.root.Visible = false
            rightEmpty.Visible = true
            return
        end
        D.root.Visible = true
        rightEmpty.Visible = false
        local lvName, lvColor = levelOf(p)
        local color = lvColor or Muted
        setAvatar(D.face, selected)
        D.ring.Color = color
        D.name.Text = "@" .. selected.Name
        D.sub.Text = (selected.DisplayName ~= selected.Name and (selected.DisplayName .. "  |  ") or "")
            .. "id " .. selected.UserId .. (selected.Team and ("  |  " .. selected.Team.Name) or "")
        D.badge.Text = (lvName or "Clean"):upper()
        D.badge.BackgroundColor3 = color
        D.score.Text = tostring(math.floor(p.score))
        D.score.TextColor3 = color
        D.meter.Size = UDim2.fromScale(math.clamp(p.score / 100, 0, 1), 1)
        D.meter.BackgroundColor3 = color
        local conf = confidence(p)
        D.stats[1].Text = p.kinds > 0 and conf or "-"
        D.stats[1].TextColor3 = (conf == "High" and Red) or (conf == "Medium" and Amber) or White
        D.stats[2].Text = p.kinds .. " / " .. #CHECKS
        D.stats[3].Text = tostring(p.flags)
        D.stats[4].Text = ago(os.clock() - p.first)
        if p.known then
            D.known.Visible = true
            D.known.Text = "Saved as a cheater " .. ago(os.time() - p.known.when) .. " ago"
                .. (p.known.why ~= "" and (": " .. p.known.why) or "")
        else
            D.known.Visible = false
        end
        local reasons = sortedReasons(p)
        local top = reasons[1] and reasons[1].r.points or 1
        for i = 1, 4 do
            local bar, e = D.bars[i], reasons[i]
            local show = e ~= nil
            bar.name.Visible, bar.bg.Visible, bar.count.Visible = show, show, show
            if e then
                local c = CHECK[e.key]
                bar.name.Text = c and c.name or e.key
                bar.fill.BackgroundColor3 = c and c.color or Purple
                bar.fill.Size = UDim2.fromScale(math.clamp(e.r.points / math.max(top, 1), 0.04, 1), 1)
                bar.count.Text = "x" .. e.r.count
            end
        end
        if #reasons == 0 then
            D.bars[1].name.Visible = true
            D.bars[1].name.Text = "No flags this server yet."
        end
        local now = os.clock()
        for i = 1, 20 do
            local line, e = D.lines[i], p.events[#p.events - i + 1]
            line.row.Visible = e ~= nil
            if e then
                local c = CHECK[e.kind]
                line.dot.BackgroundColor3 = c and c.color or Purple
                line.when.Text = ago(now - e.t)
                line.what.Text = e.text
                line.over.Text = e.ratio > 1.05 and ("x" .. string.format("%.1f", e.ratio)) or ""
                line.over.TextColor3 = e.ratio >= 2 and Red or Amber
            end
        end
        D.spec.Text = (spectating == selected) and "Stop" or "Spectate"
        D.trail.Text = (trail.plr == selected) and "Hide path" or "Show path"
    end

    local function serverThreat(counts)
        if counts.Cheating > 0 then return "Server hostile", Red end
        if counts.Suspicious > 0 or counts.Known > 0 then return "Server risky", Amber end
        return "Server clean", Green
    end

    function refreshAll(watched)
        if watched then state.watched = watched else watched = state.watched or 0 end
        local entries = {}
        local counts = { Cheating = 0, Suspicious = 0, Watching = 0, Known = 0 }
        for plr, p in pairs(state.players) do
            if plr.Parent then
                local lv = levelOf(p)
                if lv then
                    counts[lv] += 1
                    table.insert(entries, { plr = plr, p = p, lv = lv })
                end
            end
        end
        table.sort(entries, function(a, b)
            if a.p.score ~= b.p.score then return a.p.score > b.p.score end
            return a.plr.Name < b.plr.Name
        end)

        -- counters + proportion bar, in the tab and in the window
        local total = #entries
        for _, s in ipairs(summaries) do
            for _, item in ipairs(SUMMARY) do
                s.tiles[item.key].Text = tostring(counts[item.key])
                s.segs[item.key].Size = UDim2.fromScale(total > 0 and counts[item.key] / total or 0, 1)
            end
        end
        local tName, tColor = serverThreat(counts)
        threat.Text, threat.TextColor3, threat.BackgroundColor3 = tName, tColor, tColor
        threatEdge.Color = tColor

        -- player list
        listEmpty.Visible = total == 0
        listEmpty.Text = state.on and ("Nobody flagged. Watching " .. (watched or 0) .. " players.") or "Detector is off."
        for i, e in ipairs(entries) do
            local r = rowPool[i] or newRow(i)
            r.plr = e.plr
            r.btn.Visible = true
            local _, color = levelOf(e.p)
            setAvatar(r.face, e.plr)
            r.ring.Color = color
            r.name.Text = (spectating == e.plr and "[viewing] " or "") .. "@" .. e.plr.Name
            local why = topReasons(e.p, 2)
            r.why.Text = why ~= "" and why or (e.p.known and ("Saved " .. ago(os.time() - e.p.known.when) .. " ago") or "")
            r.score.Text = tostring(math.floor(e.p.score))
            r.score.TextColor3 = color
            r.level.Text = e.lv
            r.level.TextColor3 = color
            r.meter.Size = UDim2.fromScale(math.clamp(e.p.score / 100, 0, 1), 1)
            r.meter.BackgroundColor3 = color
            r.edge.Transparency = (selected == e.plr) and 0.05 or 1
        end
        for i = #entries + 1, #rowPool do
            rowPool[i].plr = nil
            rowPool[i].btn.Visible = false
        end
        for key, l in pairs(chipCounts) do
            local n = state.flagsByCheck[key] or 0
            l.Text = n > 0 and tostring(n) or ""
        end
        refreshDetail()
    end

    D.spec.MouseButton1Click:Connect(function()
        if not selected then return end
        if spectating == selected then
            stopSpectating()
        else
            local hum = selected.Character and selected.Character:FindFirstChildOfClass("Humanoid")
            local cam = workspace.CurrentCamera
            if not (hum and cam) then return flash(D.spec, "No body") end
            spectating = selected
            cam.CameraSubject = hum
        end
        refreshAll()
    end)
    D.trail.MouseButton1Click:Connect(function()
        if not selected then return end
        trail.plr = (trail.plr ~= selected) and selected or nil
        drawTrail()
        refreshDetail()
    end)
    D.copy.MouseButton1Click:Connect(function()
        if not selected then return end
        local ok, err = pcall(copyText, selected.Name)
        if ok then flash(D.copy, "Copied") else flash(D.copy, "Can't copy"); warn(LOG .. tostring(err)) end
    end)
    D.clear.MouseButton1Click:Connect(function()
        local p = selected and state.players[selected]
        if p then
            -- this server's flags only; a saved record stays until "Forget saved cheaters"
            p.score, p.reasons, p.kinds, p.events, p.flags, p.level = 0, {}, 0, {}, 0, nil
        end
        refreshAll()
    end)

    ------------------------------------------------------------------ watching
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.RespectCanCollide = true
    table.insert(conns, Players.PlayerRemoving:Connect(function(plr)
        samples[plr] = nil
        state.players[plr] = nil
        if spectating == plr then stopSpectating() end
        if selected == plr then selected = nil end
        if trail.plr == plr then trail.plr = nil; clearTrail() end
    end))
    local function watchPlayer(plr)
        table.insert(conns, plr:GetPropertyChangedSignal("Team"):Connect(function()
            local s = samples[plr]
            if s then s.grace = os.clock() + 4 end
        end))
    end
    for _, plr in ipairs(Players:GetPlayers()) do watchPlayer(plr) end
    table.insert(conns, Players.PlayerAdded:Connect(function(plr)
        watchPlayer(plr)
        if state.on then checkKnown(plr, true) end
    end))
    table.insert(conns, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(fitWindow))
    task.defer(function()
        local cam = workspace.CurrentCamera
        if cam then table.insert(conns, cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitWindow)) end
        local here = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if checkKnown(plr, false) then table.insert(here, plr) end
        end
        if #here == 1 then
            checkKnown(here[1], true)
        elseif #here > 1 then
            showAlert(here[1], "Known cheaters", Amber, #here .. " saved cheaters here: @" .. here[1].Name .. " and more")
        end
    end)

    local function readPing()
        local ok, v = pcall(function()
            return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
        end)
        return ok and tonumber(v) or 0
    end
    local function angleBetween(a, b)
        return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
    end
    -- the game's own normal speed, learned from players who aren't flagged, so fast games don't flag everyone
    local speedPool, speedIdx = {}, 0
    local function learnSpeed(v)
        speedIdx = speedIdx % 400 + 1
        speedPool[speedIdx] = v
    end
    local function relearn()
        if #speedPool < 120 then return end
        local sorted = table.clone(speedPool)
        table.sort(sorted)
        local p95 = sorted[math.max(1, math.floor(#sorted * 0.95))]
        local limit = math.clamp(p95 * 1.25, LIMIT.SPEED, LIMIT.SPEED * 2)
        state.speedLimit = limit
        state.learned = limit > LIMIT.SPEED + 0.5
    end

    task.spawn(function()
        local lastTick, lastUi, lastPing, lastLearn = os.clock(), 0, 0, 0
        while gui.Parent do
            local ok, err = pcall(function()
                local now = os.clock()
                local loopDt = now - lastTick
                lastTick = now
                local hitch = loopDt > 0.35
                local sens = state.sens
                if now - lastPing >= 2 then
                    lastPing = now
                    state.ping = readPing()
                end
                if now - lastLearn >= 10 then
                    lastLearn = now
                    relearn()
                end
                local laggy = state.ping > LIMIT.HIGH_PING

                for plr, p in pairs(state.players) do
                    p.score = math.max(0, p.score - DECAY * loopDt)
                    local lv = levelOf(p)
                    if lv ~= "Suspicious" and lv ~= "Cheating" then p.level = nil end
                    if p.score <= 0 and not p.known and now - p.last > FORGET and selected ~= plr then
                        state.players[plr] = nil
                    end
                end

                if spectating then
                    local hum = spectating.Parent and spectating.Character
                        and spectating.Character:FindFirstChildOfClass("Humanoid")
                    local cam = workspace.CurrentCamera
                    if not hum then
                        if not spectating.Parent then stopSpectating() end
                    elseif cam and cam.CameraSubject ~= hum then
                        cam.CameraSubject = hum
                    end
                end

                local watched = 0
                if state.on then
                    local chars, heads = {}, {}
                    for _, plr in ipairs(Players:GetPlayers()) do
                        local char = plr.Character
                        if char then
                            table.insert(chars, char)
                            local head = char:FindFirstChild("Head")
                            if head then table.insert(heads, { plr = plr, pos = head.Position }) end
                        end
                    end
                    if trail.folder then table.insert(chars, trail.folder) end
                    rayParams.FilterDescendantsInstances = chars
                    local cam = workspace.CurrentCamera
                    local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                    local myPos = (myRoot and myRoot.Position) or (cam and cam.CFrame.Position) or Vector3.zero

                    local moved, jumped, counted = {}, 0, 0
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if plr ~= player then
                            local char = plr.Character
                            local hum = char and char:FindFirstChildOfClass("Humanoid")
                            local root = char and char:FindFirstChild("HumanoidRootPart")
                            local s = samples[plr]
                            if not (hum and root and hum.Health > 0) then
                                samples[plr] = nil
                            elseif not s or s.char ~= char then
                                samples[plr] = {
                                    char = char, pos = root.Position, t = now, grace = now + 3,
                                    hist = {}, fastFor = 0, cfFor = 0, airFor = 0, stillFor = 0,
                                    spinFor = 0, underFor = 0,
                                    groundY = root.Position.Y, jumped = false, falling = false, airJumps = 0,
                                    wallHits = {}, aimFor = 0, aimTarget = nil, aimDir = nil, lastTp = 0,
                                }
                            else
                                local dt = now - s.t
                                if dt > 0 then
                                    local d = root.Position - s.pos
                                    counted += 1
                                    if d.Magnitude > LIMIT.TELEPORT * sens then jumped += 1 end
                                    table.insert(moved, { plr = plr, s = s, char = char, root = root, hum = hum, dt = dt, d = d })
                                end
                            end
                        end
                    end
                    watched = counted
                    local massMove = counted >= 3 and jumped >= math.max(2, counted * 0.5)

                    for _, m in ipairs(moved) do
                        local s, root, hum, plr = m.s, m.root, m.hum, m.plr
                        local pos = root.Position
                        local step = m.d.Magnitude
                        local vel = root.AssemblyLinearVelocity
                        local spinV = root.AssemblyAngularVelocity
                        local seated = hum.Sit or hum.SeatPart ~= nil
                        local far = (pos - myPos).Magnitude > LIMIT.FAR

                        local standH = (hum.RigType == Enum.HumanoidRigType.R6 and 2 or hum.HipHeight) + root.Size.Y / 2
                        local down = workspace:Raycast(pos, Vector3.new(0, -300, 0), rayParams)
                        local height = down and (pos.Y - down.Position.Y - standH) or 300
                        local grounded = height < 1.5
                        local look = root.CFrame.LookVector
                        local onWall = workspace:Raycast(pos, Vector3.new(look.X, 0, look.Z) * 3, rayParams) ~= nil

                        table.insert(s.hist, { t = now, pos = pos, v = Vector3.new(vel.X, 0, vel.Z).Magnitude })
                        while #s.hist > 0 and now - s.hist[1].t > 6 do table.remove(s.hist, 1) end

                        local judge = now >= s.grace and not massMove and not hitch and not seated
                        if judge then
                            local tpLimit = LIMIT.TELEPORT * sens * (1 + math.clamp(state.ping / 1000, 0, 1))
                                * (s.stillFor >= 1 and 2 or 1)
                            if step > tpLimit then
                                s.lastTp = now
                                if state.checks.teleport then
                                    flag(plr, "teleport", "Teleport " .. math.floor(step) .. " st", step / tpLimit)
                                end
                            end

                            -- speed over the last second, skipped right after a teleport
                            local ref
                            for i = #s.hist, 1, -1 do
                                if now - s.hist[i].t >= LIMIT.SPEED_WINDOW then ref = i break end
                            end
                            if ref and now - s.lastTp > 2 then
                                local h = s.hist[ref]
                                local flat = Vector3.new(pos.X - h.pos.X, 0, pos.Z - h.pos.Z).Magnitude / (now - h.t)
                                local vSum, vN = 0, 0
                                for i = ref, #s.hist do vSum += s.hist[i].v; vN += 1 end
                                local physics = vSum / math.max(1, vN)
                                local limit = state.speedLimit * sens

                                if grounded and (state.players[plr] == nil or state.players[plr].score < 20) then
                                    learnSpeed(flat)
                                end
                                if state.checks.speed and flat > limit then
                                    s.fastFor += m.dt
                                    if s.fastFor >= LIMIT.SPEED_TIME then
                                        flag(plr, "speed", "Speed " .. math.floor(flat) .. " st/s", flat / limit)
                                        s.fastFor = 0
                                    end
                                else
                                    s.fastFor = 0
                                end

                                local cfNeed = math.max(LIMIT.CFRAME_MIN * sens, physics * LIMIT.CFRAME_RATIO * sens)
                                if state.checks.cframe and not far and not laggy and flat > cfNeed then
                                    s.cfFor += m.dt
                                    if s.cfFor >= LIMIT.CFRAME_TIME then
                                        flag(plr, "cframe", "CFrame speed " .. math.floor(flat) .. " st/s", flat / cfNeed)
                                        s.cfFor = 0
                                    end
                                else
                                    s.cfFor = 0
                                end
                            end

                            if state.checks.fly and not grounded and not onWall and math.abs(vel.Y) < 3
                                and height > LIMIT.FLY_HEIGHT * sens and height < 300 then
                                s.airFor += m.dt
                                if s.airFor >= LIMIT.FLY_TIME * sens then
                                    flag(plr, "fly", "Fly " .. math.floor(height) .. " st up", height / (LIMIT.FLY_HEIGHT * sens * 2))
                                    s.airFor = 0
                                end
                            else
                                s.airFor = 0
                            end

                            -- under the map: nothing below, a floor above, and not just falling through
                            if state.checks.under and not down and vel.Y > -20 then
                                local up = workspace:Raycast(pos, Vector3.new(0, 80, 0), rayParams)
                                if up then
                                    s.underFor += m.dt
                                    if s.underFor >= LIMIT.UNDER_TIME then
                                        flag(plr, "under", "Under the map " .. math.floor(up.Distance) .. " st")
                                        s.underFor = 0
                                    end
                                else
                                    s.underFor = 0
                                end
                            else
                                s.underFor = 0
                            end

                            if grounded or onWall then
                                s.groundY, s.jumped, s.falling, s.airJumps = pos.Y, false, false, 0
                            else
                                local rise = pos.Y - s.groundY
                                if state.checks.jump and not s.jumped and rise > LIMIT.HIGH_JUMP * sens then
                                    s.jumped = true
                                    flag(plr, "jump", "High jump " .. math.floor(rise) .. " st", rise / (LIMIT.HIGH_JUMP * sens))
                                end
                                if m.d.Y < -0.3 then
                                    s.falling = true
                                elseif s.falling and m.d.Y > 1.2 and height > 4 then
                                    s.falling = false
                                    s.airJumps += 1
                                    if state.checks.airjump and s.airJumps >= LIMIT.AIR_JUMPS then
                                        flag(plr, "airjump", "Air jump x" .. s.airJumps)
                                        s.airJumps = 0
                                    end
                                end
                            end

                            if state.checks.noclip and not far and not laggy
                                and step > 1 and step <= tpLimit and math.abs(m.d.Y) < 3 then
                                local hit = workspace:Raycast(s.pos, m.d, rayParams)
                                if hit and hit.Distance < step - 1 then
                                    table.insert(s.wallHits, now)
                                    local recent = {}
                                    for _, t in ipairs(s.wallHits) do
                                        if now - t <= LIMIT.NOCLIP_WINDOW then table.insert(recent, t) end
                                    end
                                    s.wallHits = recent
                                    if #recent >= LIMIT.NOCLIP_HITS then
                                        flag(plr, "noclip", "Noclip through " .. (hit.Instance and hit.Instance.Name or "a wall"))
                                        s.wallHits = {}
                                    end
                                end
                            end

                            local side = Vector3.new(vel.X, 0, vel.Z).Magnitude
                            local spinAll = spinV.Magnitude
                            if state.checks.fling and (side > LIMIT.FLING_VEL * sens or spinAll > LIMIT.FLING_SPIN * sens) then
                                flag(plr, "fling", "Fling", math.max(side / (LIMIT.FLING_VEL * sens), spinAll / (LIMIT.FLING_SPIN * sens)))
                            end

                            -- spinbot: steady fast spinning around the up axis, below fling level
                            local yaw = math.abs(spinV.Y)
                            if state.checks.spin and yaw > LIMIT.SPIN * sens and spinAll <= LIMIT.FLING_SPIN * sens then
                                s.spinFor += m.dt
                                if s.spinFor >= LIMIT.SPIN_TIME then
                                    flag(plr, "spin", "Spinbot " .. math.floor(math.deg(yaw)) .. " deg/s", yaw / (LIMIT.SPIN * sens))
                                    s.spinFor = 0
                                end
                            else
                                s.spinFor = 0
                            end

                            if state.checks.aim and not far and not laggy and m.char:FindFirstChildOfClass("Tool") then
                                local flatLook = Vector3.new(look.X, 0, look.Z)
                                if flatLook.Magnitude > 0.5 then
                                    flatLook = flatLook.Unit
                                    local best, bestAng, bestDir = nil, math.huge, nil
                                    for _, other in ipairs(heads) do
                                        if other.plr ~= plr then
                                            local to = Vector3.new(other.pos.X - pos.X, 0, other.pos.Z - pos.Z)
                                            local dist = to.Magnitude
                                            if dist > 6 and dist < LIMIT.AIM_RANGE then
                                                local ang = angleBetween(flatLook, to.Unit)
                                                if ang < bestAng then best, bestAng, bestDir = other.plr, ang, to.Unit end
                                            end
                                        end
                                    end
                                    if best ~= s.aimTarget then s.aimFor = 0 end
                                    if best and bestAng <= LIMIT.AIM_ANGLE / sens and s.aimTarget == best and s.aimDir then
                                        local sweep = angleBetween(bestDir, s.aimDir) / m.dt
                                        if sweep >= LIMIT.AIM_SWEEP then s.aimFor += m.dt end
                                        if s.aimFor >= LIMIT.AIM_TIME * sens then
                                            flag(plr, "aim", "Aim lock on @" .. best.Name)
                                            s.aimFor = 0
                                        end
                                    elseif not best or bestAng > LIMIT.AIM_ANGLE * 2 then
                                        s.aimFor = math.max(0, s.aimFor - m.dt)
                                    end
                                    s.aimTarget, s.aimDir = best, bestDir
                                end
                            else
                                s.aimFor, s.aimTarget, s.aimDir = 0, nil, nil
                            end
                        else
                            s.fastFor, s.cfFor, s.airFor, s.aimFor, s.spinFor, s.underFor = 0, 0, 0, 0, 0, 0
                            if grounded or seated or onWall then
                                s.groundY, s.jumped, s.falling, s.airJumps = pos.Y, false, false, 0
                            end
                        end

                        s.stillFor = (step < 0.1) and (s.stillFor + m.dt) or 0
                        s.pos, s.t = pos, now
                        if massMove then s.grace = now + 3 end
                    end
                end

                if now - lastUi >= 0.5 then
                    lastUi = now
                    local status = (state.on and ("Watching " .. watched .. " players") or "Detector off")
                        .. "  |  ping " .. math.floor(state.ping) .. " ms" .. (laggy and " (fine checks paused)" or "")
                        .. "  |  speed limit " .. math.floor(state.speedLimit) .. (state.learned and " (learned)" or "")
                        .. "  |  " .. countSaved() .. " saved"
                    tabStatus.Text = status
                    tabStatus.TextColor3 = laggy and Amber or Muted
                    winStatus.Text = status
                    blip.BackgroundColor3 = laggy and Amber or White
                    refreshAll(watched)
                    if trail.plr then drawTrail() end
                end
            end)
            if not ok then warn(LOG .. "cheater detector: " .. tostring(err)) end
            task.wait(TICK)
        end
    end)

    gui.Destroying:Connect(function()
        for _, c in ipairs(conns) do c:Disconnect() end
        if spectating then stopSpectating() end
        alertGui:Destroy()
        winGui:Destroy()
        if trail.folder then trail.folder:Destroy() end
        app.cheat = nil
    end)
    return state
end

-- Home
do
    local p = newPage("Home")
    pages.Home = p

    local leftCol, rightCol = twoColumns(p, 1)

    local left = section(leftCol, "ESP", 1)
    toggleRow(left, "ESP", false, 1, setBarsEnabled)
    toggleRow(left, "Box", false, 2, function(on) setEspOption("Box", on) end)
    toggleRow(left, "Outline", true, 3, function(on) setEspOption("Outline", on) end)
    toggleRow(left, "Health bar", true, 4, function(on) setEspOption("Health", on) end)
    toggleRow(left, "Name", true, 5, function(on) setEspOption("Name", on) end)
    toggleRow(left, "Distance", true, 6, function(on) setEspOption("Distance", on) end)

    -- noclip
    local noclipConns = {}

    local hooked = pcall(function()
        local oldNewIndex
        oldNewIndex = hookmetamethod(game, "__newindex", newcclosure(function(self, key, value)
            -- don't let the game turn collision back on while we're holding it
            if key == "CanCollide" and value == true and app.alive and next(app.holds) ~= nil and not checkcaller() then
                local character = player.Character
                if character and typeof(self) == "Instance" and self:IsA("BasePart")
                and self:IsDescendantOf(character) then
                    return
                end
            end
            return oldNewIndex(self, key, value)
        end))
    end)
    if not hooked then
        warn(LOG .. "no clip: couldn't hook property writes, using the basic method only")
    end

    local function applyNoclip()
        local character = player.Character
        if character then app.ghostParts(character) end
    end

    local function setNoclip(on)
        if on then
            if #noclipConns > 0 then return end
            app.holdCollision("noclip", true)
            local ok, preSim = pcall(function() return RunService.PreSimulation end)
            table.insert(noclipConns, (ok and preSim or RunService.Stepped):Connect(applyNoclip))
            table.insert(noclipConns, player.CharacterAdded:Connect(function()
                task.wait(0.1)
                applyNoclip()
            end))
            applyNoclip()
        else
            for _, c in ipairs(noclipConns) do c:Disconnect() end
            table.clear(noclipConns)
            app.holdCollision("noclip", false)
        end
    end

    local right = section(rightCol, "Movement", 1)
    toggleRow(right, "No clip", false, 1, setNoclip)
    bodyText(right, "Lets you walk through walls and other solid parts. You will fall through the floor too, so turn it off when you're done.", 2)

    if GAME == "pl" then
        local macro = section(rightCol, "Fake Macro", 2)
        local setMacro = toggleRow(macro, "Fake macro", false, 1, function(on) autoSwitch = on end)
        sliderRow(macro, "Switch speed", 1, 20, switchSpeed, "/s", 2, function(v) switchSpeed = v end)
        bodyText(macro, "Turns itself off when you get tased or arrested.", 3)

        -- macro turns itself off when tased or arrested
        do
            local humConns = {}
            local function macroOff(reason)
                if autoSwitch then
                    setMacro(false)
                    print(LOG .. "fake macro off: " .. reason)
                end
            end

            -- arrested = moved to Inmates
            track(player:GetPropertyChangedSignal("Team"):Connect(function()
                if player.Team and player.Team.Name == "Inmates" then macroOff("arrested") end
            end))

            -- tase check: WalkSpeed 0 or PlatformStand. unconfirmed, check in dex if it misfires
            local function watchHumanoid(character)
                for _, c in ipairs(humConns) do c:Disconnect() end
                table.clear(humConns)
                local hum = character:WaitForChild("Humanoid", 10)
                if not hum or player.Character ~= character then return end
                local function check()
                    if hum.WalkSpeed <= 0 or hum.PlatformStand then macroOff("tased") end
                end
                table.insert(humConns, hum:GetPropertyChangedSignal("WalkSpeed"):Connect(check))
                table.insert(humConns, hum:GetPropertyChangedSignal("PlatformStand"):Connect(check))
            end
            if player.Character then task.spawn(watchHumanoid, player.Character) end
            track(player.CharacterAdded:Connect(watchHumanoid))
            gui.Destroying:Connect(function()
                for _, c in ipairs(humConns) do c:Disconnect() end
            end)
        end
    end   -- GAME == "pl"
    if GAME == "pl" then app.buildCheatDetector(rightCol, 3, { speed = 30 }) end

    gui.Destroying:Connect(function() setNoclip(false) end)
end

-- small helpers shared by several tabs (outside Combat so MM2 mode has them too)
function app.chevronIcon(parent, color, anchorX, posOffsetX)
    local holder = make("Frame", {
        AnchorPoint = Vector2.new(anchorX or 1, 0.5),
        Position = UDim2.new(anchorX or 1, posOffsetX or -8, 0.5, 0),
        Size = UDim2.fromOffset(12, 12),
        BackgroundTransparency = 1,
        ZIndex = 4,
    }, parent)
    for _, side in ipairs({ { 3.6, 45 }, { 8.4, -45 } }) do
        local bar = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(side[1], 6.5),
            Size = UDim2.fromOffset(7.5, 2),
            Rotation = side[2],
            BackgroundColor3 = color or White,
            BorderSizePixel = 0,
            ZIndex = 4,
        }, holder)
        corner(bar, 1)
    end
    return holder
end

app.thumbCache = {}
function app.loadThumb(userId, image)
    if app.thumbCache[userId] then
        image.Image = app.thumbCache[userId]
        return
    end
    task.spawn(function()
        local ok, img = pcall(Players.GetUserThumbnailAsync, Players, userId,
            Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
        if ok then
            app.thumbCache[userId] = img
            if image.Parent then image.Image = img end
        end
    end)
end

-- Combat (Prison Life only)
if GAME == "pl" then
    local p = newPage("Combat")
    pages.Combat = p

    local leftCol, rightCol = twoColumns(p, 1)

    local aim = section(leftCol, "Silent Aim", 1)
    toggleRow(aim, "Silent aim", false, 1, function(on)
        saSettings.Enabled = on
        if saFovCircle then saFovCircle.Visible = on and saSettings.FOVEnabled end
    end)
    toggleRow(aim, "Auto shoot", false, 2, function(on) autoShootEnabled = on end)
    cycleRow(aim, "Target part", {"Head", "Torso", "Random"}, saSettings.TargetPart, 3, function(v)
        saSettings.TargetPart = v
    end)
    toggleRow(aim, "Show FOV circle", true, 4, function(on)
        saSettings.FOVEnabled = on
        if saFovCircle then saFovCircle.Visible = saSettings.Enabled and on end
    end)
    sliderRow(aim, "FOV radius", 10, 500, saSettings.FOVRadius, " px", 5, function(v)
        saSettings.FOVRadius = v
        if saFovCircle then saFovCircle.Size = UDim2.new(0, v * 2, 0, v * 2) end
    end)
    sliderRow(aim, "Max range", 50, 2000, saSettings.SilentAimRange, " studs", 6, function(v)
        saSettings.SilentAimRange = v
    end)

    -- punch aura
    local function buildPunchAura()
        local MELEE_NAME   = "meleeEvent"
        local MELEE_ARGS   = { 1, 1 }

        local PUNCH_INTERVAL = 0.2  -- seconds between meleeEvent fires
        local JITTER_RADIUS  = 2.5  -- studs the bot vibrates while waiting out a target's force field
        local AURA_RANGE     = 10   -- studs, guessed. tune to the real melee range
        local auraEnabled = false
        local lockEnabled = false
        local targetMode = nil      -- nil | "nearest" | Player
        local sinceLast = 0

        local sethidden = sethiddenproperty or set_hidden_property or set_hidden_prop
        local lastSyncedRoot = nil
        local syncHandle, syncHandleFor = nil, nil
        local warnedNoHandle = false

        local function clearPhysicsSync(root)
            if lastSyncedRoot and lastSyncedRoot.Parent and sethidden then
                pcall(sethidden, lastSyncedRoot, "PhysicsRepRootPart", nil)
                pcall(sethidden, lastSyncedRoot, "PhysicsRepRootRef", nil)
            end
            if root and root.Parent and sethidden then
                pcall(sethidden, root, "PhysicsRepRootPart", nil)
                pcall(sethidden, root, "PhysicsRepRootRef", nil)
            end
            lastSyncedRoot = nil
            syncHandle, syncHandleFor = nil, nil
        end

        local function meleeRemote()
            local ev = ReplicatedStorage:FindFirstChild(MELEE_NAME)
            if ev and ev:IsA("RemoteEvent") then return ev end
            return nil
        end

        local function livingRoot(plr)
            local char = plr and plr.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 then return root end
            return nil
        end

        local whitelist = {}        -- userId -> true
        app.whitelist = whitelist
        local function isWhitelisted(plr)
            return plr ~= nil and (whitelist[plr.UserId] == true or app.isBotTeam(plr))
        end
        -- whitelist plus anyone a bot is defending right now. only the hitting code uses this
        local function isSafe(plr)
            return isWhitelisted(plr) or (plr ~= nil and app.punchSafe[plr] == true)
        end

        local function nearestOther(myRoot, maxDist)
            local best, bestDist = nil, maxDist or math.huge
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= player and not isSafe(plr) then
                    local root = livingRoot(plr)
                    if root then
                        local d = (root.Position - myRoot.Position).Magnitude
                        if d <= bestDist then best, bestDist = plr, d end
                    end
                end
            end
            return best
        end

        local function resolveTarget(myRoot)
            if targetMode == "nearest" then
                return nearestOther(myRoot)
            elseif typeof(targetMode) == "Instance" and targetMode.Parent == Players then
                if isSafe(targetMode) then return nil end
                return targetMode
            end
            return nil
        end

        local function setGhost(character, on)
            if on then
                app.holdCollision("punch", true)
                app.ghostParts(character)
            elseif app.holds.punch then
                app.holdCollision("punch", false)
            end
        end

        local currentTargetPlr = nil
        local lockWaitingFF = false   -- locked target still has a force field, hold fire and jitter
        local jitterN = 0
        local function attachStep()
            local character = player.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")

            if not lockEnabled then
                if lastSyncedRoot then clearPhysicsSync(root) end
                lockWaitingFF = false
                return
            end

            local myHum = character and character:FindFirstChildOfClass("Humanoid")
            if not myHum or myHum.Health <= 0 or not root then
                if lastSyncedRoot then clearPhysicsSync(root) end
                lockWaitingFF = false
                return
            end

            local plr = resolveTarget(root)
            local tr = livingRoot(plr)
            currentTargetPlr = tr and plr or nil

            if not tr then
                setGhost(character, false)
                if lastSyncedRoot then clearPhysicsSync(root) end
                lockWaitingFF = false
                return
            end

            if myHum.SeatPart then myHum.Sit = false end
            setGhost(character, true)

            -- force field check: if the picked opponent is still shielded, don't commit yet.
            -- stay on them and jitter until it drops, so we strike the instant they're vulnerable
            local shielded = saSettings.ForceFieldCheck
                and typeof(targetMode) == "Instance"
                and plr.Character ~= nil
                and plr.Character:FindFirstChildOfClass("ForceField") ~= nil
            lockWaitingFF = shielded

            local targetCF = tr.CFrame
            if shielded then
                jitterN += 1
                local ang = jitterN * 2.3
                targetCF = targetCF + Vector3.new(math.cos(ang), 0, math.sin(ang)) * JITTER_RADIUS
            end
            character:PivotTo(targetCF)
            root.CFrame = targetCF
            root.AssemblyLinearVelocity = tr.AssemblyLinearVelocity
            root.AssemblyAngularVelocity = Vector3.zero

            if sethidden then
                if syncHandleFor ~= tr then
                    local okHandle, h = pcall(function() return InstanceHandle.new(tr) end)
                    if okHandle then
                        syncHandle = h
                    else
                        syncHandle = nil
                        if not warnedNoHandle then
                            warnedNoHandle = true
                            warn(LOG .. "punch aura sync: InstanceHandle.new failed: " .. tostring(h))
                        end
                    end
                    syncHandleFor = tr
                end
                pcall(sethidden, root, "PhysicsRepRootPart", tr)
                pcall(sethidden, root, "PhysicsRepRootRef", syncHandle)
                lastSyncedRoot = root
            end
        end

        local function punchStep(dt)
            if not lockEnabled and not auraEnabled then
                return
            end
            sinceLast += dt
            if sinceLast < PUNCH_INTERVAL then return end
            sinceLast = 0

            local victim
            if lockEnabled and currentTargetPlr then
                if lockWaitingFF then return end
                victim = currentTargetPlr
            elseif auraEnabled then
                local character = player.Character
                local myHum = character and character:FindFirstChildOfClass("Humanoid")
                local myRoot = character and character:FindFirstChild("HumanoidRootPart")
                if myHum and myHum.Health > 0 and myRoot then
                    victim = nearestOther(myRoot, AURA_RANGE)
                end
            end
            if not victim or isSafe(victim) then return end

            local ev = meleeRemote()
            if ev then
                pcall(ev.FireServer, ev, victim, table.unpack(MELEE_ARGS))
            end
        end

        local function signal(name, fallback)
            local ok, ev = pcall(function() return RunService[name] end)
            return ok and ev or fallback
        end
        local preSim = signal("PreSimulation", RunService.Stepped)
        local postSim = signal("PostSimulation", RunService.Heartbeat)
        -- pin before and after physics so we don't drift before replication
        track(preSim:Connect(attachStep))
        track(postSim:Connect(function(dt)
            attachStep()
            punchStep(dt)
        end))

        local punch = section(rightCol, "Punch Aura", 1)
        toggleRow(punch, "Punch aura", false, 1, function(on)
            auraEnabled = on
        end)
        toggleRow(punch, "Target lock", false, 2, function(on)
            lockEnabled = on
            currentTargetPlr = nil
            if not on then
                local char = player.Character
                if char then
                    setGhost(char, false)
                    clearPhysicsSync(char:FindFirstChild("HumanoidRootPart"))
                else
                    clearPhysicsSync(nil)
                end
            end
        end)

        local chevronIcon, loadThumb = app.chevronIcon, app.loadThumb

        local onWhitelistChanged   -- set by the target picker, called by the whitelist

        -- target picker
        local function buildTargetUI()
            local rows   = {}
            local open   = false

            local head = card(punch, 3)
            head.Size = UDim2.new(1, 0, 0, 56)

            local avatarRing = make("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 10, 0.5, 0),
                Size = UDim2.fromOffset(38, 38),
                BackgroundColor3 = Purple,
                BackgroundTransparency = 0.6,
                BorderSizePixel = 0,
            }, head)
            corner(avatarRing, 19)
            local avatar = make("ImageLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(32, 32),
                BackgroundColor3 = Dark,
                BorderSizePixel = 0,
                Image = "",
            }, avatarRing)
            corner(avatar, 16)
            -- shown instead of a face for None / Nearest
            local glyph = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(14, 14),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
            }, avatar)
            corner(glyph, 7)
            local glyphStroke = make("UIStroke", { Color = Purple, Thickness = 2 }, glyph)
            local glyphDot = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(4, 4),
                BackgroundColor3 = Purple,
                BorderSizePixel = 0,
            }, glyph)
            corner(glyphDot, 2)

            label(head, {
                Size = UDim2.new(1, -150, 0, 12),
                Position = UDim2.fromOffset(58, 8),
                Text = "TARGET",
                TextColor3 = Muted,
                TextSize = 10,
                Font = Enum.Font.GothamBold,
                TextWrapped = false,
            })
            local title = label(head, {
                Size = UDim2.new(1, -150, 0, 18),
                Position = UDim2.fromOffset(58, 20),
                Text = "None",
                Font = Enum.Font.GothamBold,
                TextSize = 14,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            local subtitle = label(head, {
                Size = UDim2.new(1, -150, 0, 14),
                Position = UDim2.fromOffset(58, 38),
                Text = "",
                TextColor3 = Muted,
                TextSize = 11,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })

            local change = make("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Size = UDim2.fromOffset(82, 28),
                Position = UDim2.new(1, -10, 0.5, 0),
                BackgroundColor3 = Purple,
                BackgroundTransparency = 0.35,
                Text = "Change     ",
                TextColor3 = White,
                TextSize = 12,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
            }, head)
            corner(change, 8)
            local chevron = chevronIcon(change, White)
            hoverFade(change)

            local panel = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = Dark,
                BackgroundTransparency = 0.25,
                BorderSizePixel = 0,
                Visible = false,
                LayoutOrder = 4,
            }, punch)
            corner(panel, 12)
            stroke(panel, 0.7, 1)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
                PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
            }, panel)
            make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, panel)

            local search = searchBox(panel, 1)

            -- None / Nearest segmented control
            local modes = make("Frame", {
                Size = UDim2.new(1, 0, 0, 30),
                BackgroundColor3 = PanelCol,
                BackgroundTransparency = 0.5,
                BorderSizePixel = 0,
                LayoutOrder = 2,
            }, panel)
            corner(modes, 9)
            local function modeButton(text, xScale, xOffset)
                local b = make("TextButton", {
                    Size = UDim2.new(0.5, -4, 1, -6),
                    Position = UDim2.new(xScale, xOffset, 0, 3),
                    BackgroundColor3 = Purple,
                    BackgroundTransparency = 1,
                    Text = text,
                    TextColor3 = Muted,
                    TextSize = 12,
                    Font = Enum.Font.GothamBold,
                    AutoButtonColor = false,
                }, modes)
                corner(b, 7)
                return b
            end
            local noneBtn    = modeButton("None", 0, 3)
            local nearestBtn = modeButton("Nearest player", 0.5, 1)

            local rowHolder = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                LayoutOrder = 3,
            }, panel)
            make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, rowHolder)

            local emptyText = label(panel, {
                Size = UDim2.new(1, 0, 0, 22),
                Text = "",
                TextColor3 = Muted,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Center,
                Visible = false,
                LayoutOrder = 4,
            })

            local function selectedPlayer()
                if typeof(targetMode) == "Instance" then return targetMode end
                return nil
            end

            local function refreshHeader()
                local plr = selectedPlayer()
                if plr then
                    glyph.Visible = false
                    avatar.Image = ""
                    loadThumb(plr.UserId, avatar)
                    title.Text = plr.DisplayName
                    title.TextColor3 = teamColor(plr)
                    if isWhitelisted(plr) then
                        subtitle.Text = "Whitelisted, won't be attacked"
                        subtitle.TextColor3 = Amber
                        tween(avatarRing, 0.2, { BackgroundColor3 = Amber, BackgroundTransparency = 0.4 })
                    else
                        subtitle.Text = "@" .. plr.Name
                        subtitle.TextColor3 = Muted
                        tween(avatarRing, 0.2, { BackgroundColor3 = Purple, BackgroundTransparency = 0.3 })
                    end
                else
                    avatar.Image = ""
                    glyph.Visible = true
                    local nearest = targetMode == "nearest"
                    glyphStroke.Color = nearest and Purple or Muted
                    glyphDot.Visible = nearest
                    title.Text = nearest and "Nearest player" or "None"
                    title.TextColor3 = White
                    subtitle.Text = nearest and "Closest player not on your whitelist" or "Pick someone to lock onto"
                    subtitle.TextColor3 = Muted
                    tween(avatarRing, 0.2, { BackgroundColor3 = Purple, BackgroundTransparency = nearest and 0.3 or 0.75 })
                end

                for btn, active in pairs({ [noneBtn] = targetMode == nil, [nearestBtn] = targetMode == "nearest" }) do
                    tween(btn, 0.15, { BackgroundTransparency = active and 0.2 or 1,
                                       TextColor3 = active and White or Muted })
                end
            end

            local function refreshRow(row, animate)
                local selected = targetMode == row.plr
                local protected = isWhitelisted(row.plr)
                local goals = {
                    { row.frame, { BackgroundColor3 = selected and Purple or ButtonCol,
                                   BackgroundTransparency = selected and 0.45 or (protected and 0.85 or 0.7) } },
                    { row.stroke, { Transparency = selected and 0.15 or 1 } },
                    { row.dot, { Size = selected and UDim2.fromOffset(10, 10) or UDim2.fromOffset(0, 0) } },
                }
                for _, g in ipairs(goals) do
                    if animate then
                        tween(g[1], 0.18, g[2])
                    else
                        for k, v in pairs(g[2]) do g[1][k] = v end
                    end
                end
                row.name.TextColor3 = teamColor(row.plr)
                row.name.TextTransparency = protected and 0.45 or 0
                row.avatar.ImageTransparency = protected and 0.5 or 0
                row.tag.Text = protected and "PROTECTED" or ""
                row.radio.Visible = not protected
            end

            local function applyFilter()
                local query = search.Text:lower()
                local list_ = {}
                for plr in pairs(rows) do table.insert(list_, plr) end
                table.sort(list_, function(a, b)
                    local pa, pb = isWhitelisted(a), isWhitelisted(b)
                    if pa ~= pb then return pb end   -- whitelisted go last
                    return a.DisplayName:lower() < b.DisplayName:lower()
                end)
                local shown = 0
                for i, plr in ipairs(list_) do
                    local row = rows[plr]
                    local match = query == ""
                        or plr.Name:lower():find(query, 1, true) ~= nil
                        or plr.DisplayName:lower():find(query, 1, true) ~= nil
                    row.frame.LayoutOrder = i
                    row.frame.Visible = match
                    if match then shown += 1 end
                end
                emptyText.Visible = shown == 0
                emptyText.Text = (#list_ == 0) and "No one else is in this server" or "No players match your search"
            end

            local function refreshAll(animate)
                refreshHeader()
                for _, row in pairs(rows) do refreshRow(row, animate) end
                applyFilter()
            end

            local function setOpen(state)
                open = state
                panel.Visible = state
                tween(chevron, 0.2, { Rotation = state and 180 or 0 })
                if state then refreshAll(false) end
            end

            local function setTarget(mode)
                targetMode = mode
                currentTargetPlr = nil
                local char = player.Character
                clearPhysicsSync(char and char:FindFirstChild("HumanoidRootPart"))
                refreshAll(true)
                setOpen(false)
            end

            local function addRow(plr)
                if plr == player or rows[plr] then return end

                local frame = make("Frame", {
                    Size = UDim2.new(1, 0, 0, 44),
                    BackgroundColor3 = ButtonCol,
                    BackgroundTransparency = 0.7,
                    BorderSizePixel = 0,
                }, rowHolder)
                corner(frame, 10)
                local rowStroke = make("UIStroke", {
                    Color = Purple, Thickness = 1.5, Transparency = 1,
                    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
                }, frame)

                local rowAvatar = make("ImageLabel", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 8, 0.5, 0),
                    Size = UDim2.fromOffset(30, 30),
                    BackgroundColor3 = Dark,
                    BorderSizePixel = 0,
                    Image = "",
                }, frame)
                corner(rowAvatar, 15)
                loadThumb(plr.UserId, rowAvatar)

                local name = label(frame, {
                    Size = UDim2.new(1, -130, 0, 18),
                    Position = UDim2.fromOffset(46, 5),
                    Text = plr.DisplayName,
                    Font = Enum.Font.GothamSemibold,
                    TextSize = 13,
                    TextWrapped = false,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                label(frame, {
                    Size = UDim2.new(1, -130, 0, 14),
                    Position = UDim2.fromOffset(46, 23),
                    Text = "@" .. plr.Name,
                    TextColor3 = Muted,
                    TextSize = 11,
                    TextWrapped = false,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                local tag = label(frame, {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Size = UDim2.fromOffset(80, 14),
                    Position = UDim2.new(1, -12, 0.5, 0),
                    Text = "",
                    TextColor3 = Green,
                    TextSize = 10,
                    Font = Enum.Font.GothamBold,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    TextWrapped = false,
                })

                local radio = make("Frame", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Size = UDim2.fromOffset(20, 20),
                    Position = UDim2.new(1, -12, 0.5, 0),
                    BackgroundColor3 = Dark,
                    BorderSizePixel = 0,
                }, frame)
                corner(radio, 10)
                stroke(radio, 0.3, 1.5)
                local dot = make("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(0.5, 0.5),
                    Size = UDim2.fromOffset(0, 0),
                    BackgroundColor3 = White,
                    BorderSizePixel = 0,
                }, radio)
                corner(dot, 5)

                local hit = make("TextButton", {
                    Size = UDim2.fromScale(1, 1),
                    BackgroundTransparency = 1,
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 3,
                }, frame)

                local row = {
                    plr = plr, frame = frame, stroke = rowStroke, dot = dot, radio = radio,
                    name = name, avatar = rowAvatar, tag = tag,
                }
                rows[plr] = row
                refreshRow(row, false)

                hit.MouseEnter:Connect(function()
                    if targetMode ~= plr and not isWhitelisted(plr) then
                        tween(frame, 0.12, { BackgroundTransparency = 0.5 })
                    end
                end)
                hit.MouseLeave:Connect(function()
                    if targetMode ~= plr then refreshRow(row, true) end
                end)
                hit.MouseButton1Click:Connect(function()
                    if isWhitelisted(plr) then return end
                    setTarget(plr)
                end)

                if open then applyFilter() end
            end

            local function removeRow(plr)
                local row = rows[plr]
                if row then
                    row.frame:Destroy()
                    rows[plr] = nil
                end
                if targetMode == plr then
                    setTarget(nil)
                elseif open then
                    applyFilter()
                end
            end

            noneBtn.MouseButton1Click:Connect(function() setTarget(nil) end)
            nearestBtn.MouseButton1Click:Connect(function() setTarget("nearest") end)
            change.MouseButton1Click:Connect(function() setOpen(not open) end)
            search:GetPropertyChangedSignal("Text"):Connect(applyFilter)

            onWhitelistChanged = function() refreshAll(true) end
            app.setPunchTarget = setTarget   -- nil | "nearest" | Player
        app.lockWaitingFF = function() return lockWaitingFF end

            for _, plr in ipairs(Players:GetPlayers()) do addRow(plr) end
            track(Players.PlayerAdded:Connect(addRow))
            track(Players.PlayerRemoving:Connect(removeRow))
            refreshHeader()
        end
        buildTargetUI()

        -- whitelist
        local function buildWhitelistUI()
            local GREEN_BG   = Color3.fromRGB(28, 78, 52)
            local rows       = {}   -- [Player] = row
            local open       = false

            local head = card(punch, 5)
            head.Size = UDim2.new(1, 0, 0, 52)

            label(head, {
                Size = UDim2.new(1, -150, 0, 20),
                Position = UDim2.fromOffset(12, 8),
                Text = "Whitelist",
                Font = Enum.Font.GothamBold,
                TextWrapped = false,
            })
            label(head, {
                Size = UDim2.new(1, -150, 0, 14),
                Position = UDim2.fromOffset(12, 29),
                Text = "Never punched or locked onto",
                TextColor3 = Muted,
                TextSize = 11,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })

            local badge = make("TextLabel", {
                AnchorPoint = Vector2.new(1, 0.5),
                Size = UDim2.fromOffset(30, 22),
                Position = UDim2.new(1, -96, 0.5, 0),
                BackgroundColor3 = Dark,
                Text = "0",
                TextColor3 = Muted,
                TextSize = 12,
                Font = Enum.Font.GothamBold,
            }, head)
            corner(badge, 11)
            local badgeStroke = stroke(badge, 0.5, 1)

            local manage = make("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Size = UDim2.fromOffset(78, 28),
                Position = UDim2.new(1, -10, 0.5, 0),
                BackgroundColor3 = Purple,
                BackgroundTransparency = 0.35,
                Text = "Manage     ",
                TextColor3 = White,
                TextSize = 12,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
            }, head)
            corner(manage, 8)
            local chevron = chevronIcon(manage, White)
            hoverFade(manage)

            local panel = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = Dark,
                BackgroundTransparency = 0.25,
                BorderSizePixel = 0,
                Visible = false,
                LayoutOrder = 6,
            }, punch)
            corner(panel, 12)
            stroke(panel, 0.7, 1)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
                PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
            }, panel)
            make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, panel)

            local search = searchBox(panel, 1)

            local actions = make("Frame", {
                Size = UDim2.new(1, 0, 0, 28),
                BackgroundTransparency = 1,
                LayoutOrder = 2,
            }, panel)

            local function actionButton(text, color, xScale, xOffset)
                local b = make("TextButton", {
                    Size = UDim2.new(0.5, -3, 1, 0),
                    Position = UDim2.new(xScale, xOffset, 0, 0),
                    BackgroundColor3 = color,
                    BackgroundTransparency = 0.6,
                    Text = text,
                    TextColor3 = White,
                    TextSize = 12,
                    Font = Enum.Font.GothamBold,
                    AutoButtonColor = false,
                }, actions)
                corner(b, 8)
                b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundTransparency = 0.3 }) end)
                b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundTransparency = 0.6 }) end)
                return b
            end
            local friendsBtn = actionButton("+ Add friends", Purple, 0, 0)
            local clearBtn   = actionButton("Clear all", Red, 0.5, 3)

            local rowHolder = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                LayoutOrder = 3,
            }, panel)
            make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, rowHolder)

            local emptyText = label(panel, {
                Size = UDim2.new(1, 0, 0, 22),
                Text = "",
                TextColor3 = Muted,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Center,
                Visible = false,
                LayoutOrder = 4,
            })

            local function countWhitelisted()
                local n = 0
                for _ in pairs(whitelist) do n += 1 end
                return n
            end

            local function updateBadge()
                local n = countWhitelisted()
                badge.Text = tostring(n)
                tween(badge, 0.2, { BackgroundColor3 = n > 0 and GREEN_BG or Dark,
                                    TextColor3 = n > 0 and Green or Muted })
                badgeStroke.Color = n > 0 and Green or Purple
            end

            local function refreshRow(row, animate)
                local on = isWhitelisted(row.plr)
                local goals = {
                    { row.frame, { BackgroundColor3 = on and GREEN_BG or ButtonCol,
                                   BackgroundTransparency = on and 0.35 or 0.7 } },
                    { row.stroke, { Transparency = on and 0.25 or 1 } },
                    { row.box, { BackgroundColor3 = on and Green or Dark } },
                    { row.checkScale, { Scale = on and 1 or 0 } },
                }
                for _, g in ipairs(goals) do
                    if animate then
                        tween(g[1], 0.18, g[2])
                    else
                        for k, v in pairs(g[2]) do g[1][k] = v end
                    end
                end
                row.status.Text = on and "Protected" or ""
                row.name.TextColor3 = teamColor(row.plr)
            end

            local function applyFilter()
                local query = search.Text:lower()
                local list_ = {}
                for plr in pairs(rows) do table.insert(list_, plr) end
                table.sort(list_, function(a, b)
                    local wa, wb = isWhitelisted(a), isWhitelisted(b)
                    if wa ~= wb then return wa end
                    return a.DisplayName:lower() < b.DisplayName:lower()
                end)
                local shown = 0
                for i, plr in ipairs(list_) do
                    local row = rows[plr]
                    local match = query == ""
                        or plr.Name:lower():find(query, 1, true) ~= nil
                        or plr.DisplayName:lower():find(query, 1, true) ~= nil
                    row.frame.LayoutOrder = i
                    row.frame.Visible = match
                    if match then shown += 1 end
                end
                emptyText.Visible = shown == 0
                emptyText.Text = (#list_ == 0) and "No one else is in this server" or "No players match your search"
            end

            local function setWhitelisted(plr, on)
                whitelist[plr.UserId] = on or nil
                if on and currentTargetPlr == plr then currentTargetPlr = nil end
                if onWhitelistChanged then onWhitelistChanged() end
                app.markDirty()
            end

            local function addRow(plr)
                if plr == player or rows[plr] then return end

                local frame = make("Frame", {
                    Size = UDim2.new(1, 0, 0, 44),
                    BackgroundColor3 = ButtonCol,
                    BackgroundTransparency = 0.7,
                    BorderSizePixel = 0,
                }, rowHolder)
                corner(frame, 10)
                local rowStroke = make("UIStroke", {
                    Color = Green, Thickness = 1, Transparency = 1,
                    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
                }, frame)

                local avatar = make("ImageLabel", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 8, 0.5, 0),
                    Size = UDim2.fromOffset(30, 30),
                    BackgroundColor3 = Dark,
                    BorderSizePixel = 0,
                    Image = "",
                }, frame)
                corner(avatar, 15)
                loadThumb(plr.UserId, avatar)

                local name = label(frame, {
                    Size = UDim2.new(1, -120, 0, 18),
                    Position = UDim2.fromOffset(46, 5),
                    Text = plr.DisplayName,
                    Font = Enum.Font.GothamSemibold,
                    TextSize = 13,
                    TextWrapped = false,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                label(frame, {
                    Size = UDim2.new(1, -120, 0, 14),
                    Position = UDim2.fromOffset(46, 23),
                    Text = "@" .. plr.Name,
                    TextColor3 = Muted,
                    TextSize = 11,
                    TextWrapped = false,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                local status = label(frame, {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Size = UDim2.fromOffset(64, 14),
                    Position = UDim2.new(1, -42, 0.5, 0),
                    Text = "",
                    TextColor3 = Green,
                    TextSize = 10,
                    Font = Enum.Font.GothamBold,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    TextWrapped = false,
                })

                local box = make("Frame", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Size = UDim2.fromOffset(22, 22),
                    Position = UDim2.new(1, -12, 0.5, 0),
                    BackgroundColor3 = Dark,
                    BorderSizePixel = 0,
                }, frame)
                corner(box, 6)
                stroke(box, 0.4, 1)
                local checkHolder = make("Frame", {
                    Size = UDim2.fromScale(1, 1),
                    BackgroundTransparency = 1,
                }, box)
                local checkScale = make("UIScale", { Scale = 0 }, checkHolder)
                make("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromOffset(8, 12),
                    Size = UDim2.fromOffset(7, 3),
                    Rotation = 45,
                    BackgroundColor3 = Dark,
                    BorderSizePixel = 0,
                }, checkHolder)
                make("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromOffset(13, 10),
                    Size = UDim2.fromOffset(12, 3),
                    Rotation = -50,
                    BackgroundColor3 = Dark,
                    BorderSizePixel = 0,
                }, checkHolder)

                local hit = make("TextButton", {
                    Size = UDim2.fromScale(1, 1),
                    BackgroundTransparency = 1,
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 3,
                }, frame)

                local row = {
                    plr = plr, frame = frame, stroke = rowStroke, box = box,
                    checkScale = checkScale, name = name, status = status,
                }
                rows[plr] = row
                refreshRow(row, false)

                hit.MouseEnter:Connect(function()
                    if not isWhitelisted(plr) then tween(frame, 0.12, { BackgroundTransparency = 0.5 }) end
                end)
                hit.MouseLeave:Connect(function()
                    if not isWhitelisted(plr) then tween(frame, 0.12, { BackgroundTransparency = 0.7 }) end
                end)
                hit.MouseButton1Click:Connect(function()
                    local on = not isWhitelisted(plr)
                    setWhitelisted(plr, on)
                    if on then playToggleSound() end
                    refreshRow(row, true)
                    updateBadge()
                    applyFilter()
                end)

                if open then applyFilter() end
            end

            local function removeRow(plr)
                local row = rows[plr]
                if not row then return end
                row.frame:Destroy()
                rows[plr] = nil
                if open then applyFilter() end
            end

            local function refreshAll(animate)
                for _, row in pairs(rows) do refreshRow(row, animate) end
                updateBadge()
                applyFilter()
            end

            friendsBtn.MouseButton1Click:Connect(function()
                local added = 0
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= player and not isWhitelisted(plr) and app.isFriend(plr) then
                        setWhitelisted(plr, true)
                        added += 1
                    end
                end
                if added > 0 then playToggleSound() end
                refreshAll(true)
                friendsBtn.Text = added > 0 and ("Added " .. added) or "No friends here"
                task.delay(1.5, function()
                    if friendsBtn.Parent then friendsBtn.Text = "+ Add friends" end
                end)
            end)

            clearBtn.MouseButton1Click:Connect(function()
                table.clear(whitelist)
                refreshAll(true)
                if onWhitelistChanged then onWhitelistChanged() end
                app.markDirty()
            end)

            app.whitelistLoaded = function()
                refreshAll(false)
                if onWhitelistChanged then onWhitelistChanged() end
            end

            manage.MouseButton1Click:Connect(function()
                open = not open
                panel.Visible = open
                tween(chevron, 0.2, { Rotation = open and 180 or 0 })
                if open then refreshAll(false) end
            end)

            search:GetPropertyChangedSignal("Text"):Connect(applyFilter)

            for _, plr in ipairs(Players:GetPlayers()) do addRow(plr) end
            track(Players.PlayerAdded:Connect(addRow))
            track(Players.PlayerRemoving:Connect(removeRow))
            updateBadge()
        end
        buildWhitelistUI()

        gui.Destroying:Connect(function()
            local char = player.Character
            clearPhysicsSync(char and char:FindFirstChild("HumanoidRootPart"))
            if app.holds.punch then app.holdCollision("punch", false) end
        end)

        bodyText(punch, "Punch aura punches the nearest player in reach without moving you. Target lock attaches you to the picked Target (or Nearest) and punches them. Neither ever targets you or anyone on the Whitelist.", 7)
    end
    buildPunchAura()

    -- silent aim target filters
    local function buildAimFilters()
        local chevronIcon = app.chevronIcon

        local filters = section(leftCol, "Target Filters", 2)
        toggleRow(filters, "Team check", true, 1, function(on) saSettings.TeamCheck = on end)
        toggleRow(filters, "Friend check", true, 2, function(on) saSettings.FriendCheck = on end)
        toggleRow(filters, "Wall check", false, 3, function(on) saSettings.WallCheck = on end)
        toggleRow(filters, "Force field check", true, 4, function(on) saSettings.ForceFieldCheck = on end)

        local function headerCard(order, kicker, buttonText)
            local head = card(filters, order)
            head.Size = UDim2.new(1, 0, 0, 56)

            local ring = make("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 10, 0.5, 0),
                Size = UDim2.fromOffset(38, 38),
                BackgroundColor3 = Purple,
                BackgroundTransparency = 0.6,
                BorderSizePixel = 0,
            }, head)
            corner(ring, 19)
            local avatar = make("ImageLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(32, 32),
                BackgroundColor3 = Dark,
                BorderSizePixel = 0,
                Image = "",
            }, ring)
            corner(avatar, 16)
            local glyph = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(14, 14),
                BackgroundTransparency = 1,
            }, avatar)
            corner(glyph, 7)
            local glyphStroke = make("UIStroke", { Color = Purple, Thickness = 2 }, glyph)
            local glyphDot = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(4, 4),
                BackgroundColor3 = Purple,
                BorderSizePixel = 0,
            }, glyph)
            corner(glyphDot, 2)

            label(head, {
                Size = UDim2.new(1, -150, 0, 12),
                Position = UDim2.fromOffset(58, 8),
                Text = kicker,
                TextColor3 = Muted,
                TextSize = 10,
                Font = Enum.Font.GothamBold,
                TextWrapped = false,
            })
            local title = label(head, {
                Size = UDim2.new(1, -150, 0, 18),
                Position = UDim2.fromOffset(58, 20),
                Text = "",
                Font = Enum.Font.GothamBold,
                TextSize = 14,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            local subtitle = label(head, {
                Size = UDim2.new(1, -150, 0, 14),
                Position = UDim2.fromOffset(58, 38),
                Text = "",
                TextColor3 = Muted,
                TextSize = 11,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })

            local button = make("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Size = UDim2.fromOffset(82, 28),
                Position = UDim2.new(1, -10, 0.5, 0),
                BackgroundColor3 = Purple,
                BackgroundTransparency = 0.35,
                Text = buttonText .. "     ",
                TextColor3 = White,
                TextSize = 12,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
            }, head)
            corner(button, 8)
            local chevron = chevronIcon(button, White)
            hoverFade(button)

            return {
                ring = ring, avatar = avatar, glyph = glyph, glyphStroke = glyphStroke,
                glyphDot = glyphDot, title = title, subtitle = subtitle,
                button = button, chevron = chevron,
            }
        end

        local function panelFrame(order, withSearch)
            local panel = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = Dark,
                BackgroundTransparency = 0.25,
                BorderSizePixel = 0,
                Visible = false,
                LayoutOrder = order,
            }, filters)
            corner(panel, 12)
            stroke(panel, 0.7, 1)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
                PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
            }, panel)
            make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, panel)

            local search
            if withSearch then
                search = searchBox(panel, 1)
            end

            local rowHolder = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                LayoutOrder = 3,
            }, panel)
            make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, rowHolder)

            local emptyText = label(panel, {
                Size = UDim2.new(1, 0, 0, 22),
                Text = "",
                TextColor3 = Muted,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Center,
                Visible = false,
                LayoutOrder = 4,
            })
            return panel, search, rowHolder, emptyText
        end

        -- kind = "radio" (single pick) or "check" (multi pick)
        local function optionRow(holder, text, sub, kind)
            local frame = make("Frame", {
                Size = UDim2.new(1, 0, 0, sub and 44 or 36),
                BackgroundColor3 = ButtonCol,
                BackgroundTransparency = 0.7,
                BorderSizePixel = 0,
            }, holder)
            corner(frame, 10)
            local rowStroke = make("UIStroke", {
                Color = kind == "check" and Green or Purple, Thickness = 1.5, Transparency = 1,
                ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            }, frame)

            local textX = 12
            local avatar
            if sub then
                avatar = make("ImageLabel", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 8, 0.5, 0),
                    Size = UDim2.fromOffset(30, 30),
                    BackgroundColor3 = Dark,
                    BorderSizePixel = 0,
                    Image = "",
                }, frame)
                corner(avatar, 15)
                textX = 46
            end

            local name = label(frame, {
                Size = UDim2.new(1, -(textX + 84), 0, 18),
                Position = sub and UDim2.fromOffset(textX, 5) or UDim2.new(0, textX, 0.5, -9),
                Text = text,
                Font = Enum.Font.GothamSemibold,
                TextSize = 13,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            if sub then
                label(frame, {
                    Size = UDim2.new(1, -(textX + 84), 0, 14),
                    Position = UDim2.fromOffset(textX, 23),
                    Text = sub,
                    TextColor3 = Muted,
                    TextSize = 11,
                    TextWrapped = false,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
            end
            local tag = label(frame, {
                AnchorPoint = Vector2.new(1, 0.5),
                Size = UDim2.fromOffset(70, 14),
                Position = UDim2.new(1, -40, 0.5, 0),
                Text = "",
                TextColor3 = Green,
                TextSize = 10,
                Font = Enum.Font.GothamBold,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextWrapped = false,
            })

            local box = make("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                Size = UDim2.fromOffset(kind == "check" and 22 or 20, kind == "check" and 22 or 20),
                Position = UDim2.new(1, -12, 0.5, 0),
                BackgroundColor3 = Dark,
                BorderSizePixel = 0,
            }, frame)
            corner(box, kind == "check" and 6 or 10)
            stroke(box, 0.3, 1.5)

            local mark
            if kind == "check" then
                mark = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, box)
                make("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(8, 12),
                    Size = UDim2.fromOffset(7, 3), Rotation = 45,
                    BackgroundColor3 = Dark, BorderSizePixel = 0,
                }, mark)
                make("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(13, 10),
                    Size = UDim2.fromOffset(12, 3), Rotation = -50,
                    BackgroundColor3 = Dark, BorderSizePixel = 0,
                }, mark)
            else
                mark = make("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
                    Size = UDim2.fromOffset(10, 10), BackgroundColor3 = White, BorderSizePixel = 0,
                }, box)
                corner(mark, 5)
            end
            local markScale = make("UIScale", { Scale = 0 }, mark)

            local hit = make("TextButton", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Text = "",
                AutoButtonColor = false,
                ZIndex = 3,
            }, frame)

            local row = {
                frame = frame, stroke = rowStroke, box = box, markScale = markScale,
                name = name, avatar = avatar, tag = tag, kind = kind, hit = hit,
            }
            function row.set(active, animate, dimmed)
                local goals = {
                    { frame, { BackgroundColor3 = active and (kind == "check" and Color3.fromRGB(28, 78, 52) or Purple) or ButtonCol,
                               BackgroundTransparency = active and (kind == "check" and 0.35 or 0.45) or (dimmed and 0.85 or 0.7) } },
                    { rowStroke, { Transparency = active and 0.2 or 1 } },
                    { markScale, { Scale = active and 1 or 0 } },
                }
                if kind == "check" then
                    table.insert(goals, { box, { BackgroundColor3 = active and Green or Dark } })
                end
                for _, g in ipairs(goals) do
                    if animate then tween(g[1], 0.18, g[2])
                    else for k, v in pairs(g[2]) do g[1][k] = v end end
                end
                name.TextTransparency = dimmed and 0.45 or 0
                if avatar then avatar.ImageTransparency = dimmed and 0.5 or 0 end
            end
            hit.MouseEnter:Connect(function()
                if frame.BackgroundTransparency >= 0.7 then tween(frame, 0.12, { BackgroundTransparency = 0.5 }) end
            end)
            hit.MouseLeave:Connect(function()
                if frame.BackgroundTransparency <= 0.5 and rowStroke.Transparency >= 1 then
                    tween(frame, 0.12, { BackgroundTransparency = 0.7 })
                end
            end)
            return row
        end

        local function setGlyph(h, mode)   -- "ring" | "empty" | nil to show the face
            h.glyph.Visible = mode ~= nil
            if mode then
                h.avatar.Image = ""
                h.glyphStroke.Color = mode == "ring" and Purple or Muted
                h.glyphDot.Visible = mode == "ring"
            end
        end

        -- team filter
        do
            local OPTIONS = {
                { "Everyone",      "Aim at every team" },
                { "No prisoners",  "Skip the Inmates team" },
                { "No guards",     "Skip the Guards team" },
                { "No criminals",  "Skip the Criminals team" },
                { "Hostile only",  "Inmates only when they're hostile" },
            }
            local h = headerCard(7, "TEAM FILTER", "Change")
            local panel, _, holder = panelFrame(8, false)
            local open = false
            local current = "Everyone"
            local rows = {}

            local function apply(v)
                current = v
                saSettings.TargetTeams.Inmates   = v ~= "No prisoners"
                saSettings.TargetTeams.Guards    = v ~= "No guards"
                saSettings.TargetTeams.Criminals = v ~= "No criminals"
                saSettings.HostileCheck          = v == "Hostile only"
            end

            local function refresh(animate)
                setGlyph(h, current == "Everyone" and "empty" or "ring")
                h.title.Text = current
                for _, opt in ipairs(OPTIONS) do
                    if opt[1] == current then h.subtitle.Text = opt[2] end
                end
                for name, row in pairs(rows) do row.set(name == current, animate, false) end
            end

            local function setOpen(state)
                open = state
                panel.Visible = state
                tween(h.chevron, 0.2, { Rotation = state and 180 or 0 })
                if state then refresh(false) end
            end

            for i, opt in ipairs(OPTIONS) do
                local row = optionRow(holder, opt[1], nil, "radio")
                row.frame.LayoutOrder = i
                rows[opt[1]] = row
                row.hit.MouseButton1Click:Connect(function()
                    apply(opt[1])
                    refresh(true)
                    setOpen(false)
                    app.markDirty()
                end)
            end
            h.button.MouseButton1Click:Connect(function() setOpen(not open) end)
            apply(current)
            refresh(false)

            app.controls.teamFilter = {
                get = function() return current end,
                set = function(v)
                    for _, opt in ipairs(OPTIONS) do
                        if opt[1] == v then
                            apply(v)
                            refresh(false)
                            return
                        end
                    end
                end,
            }
        end
    end
    buildAimFilters()
end

-- Settings
do
    local p = newPage("Settings")
    pages.Settings = p

    local server = section(p, "Server", 1)
    buttonRow(server, "Rejoin server", "Rejoin", 1, rejoin)
    buttonRow(server, "Server hop", "Hop", 2, serverHop)

    -- protection: anti kick (client kicks, ownership drop, car guard, fling guard) and anti sit.
    -- own function so its locals don't count toward the main chunk
    app.buildProtection = function(page, order)
        local sethidden = sethiddenproperty or set_hidden_property or set_hidden_prop
        local gethidden = gethiddenproperty or get_hidden_property or get_hidden_prop
        local ownsPart = isnetworkowner or is_network_owner
        local ak = { on = false, blocked = 0, radiusConn = nil, saved = nil, warnedRadius = false }
        local sit = { on = false, conns = {}, seats = {}, seatConn = nil, humConns = {} }

        -- runs inside hooks, so log off-thread and never yield here
        local function noteBlocked(how, ...)
            ak.blocked += 1
            local reason = select("#", ...) > 0 and tostring((...)) or "(no message)"
            local count = ak.blocked
            task.defer(print, LOG .. "anti kick: blocked " .. how .. " kick #" .. count .. ": " .. reason)
        end

        local function myHumanoid()
            local character = player.Character
            return character and character:FindFirstChildOfClass("Humanoid")
        end

        -- player:Kick(...)
        local okNc, ncErr = pcall(function()
            local oldNc
            oldNc = hookmetamethod(game, "__namecall", newcclosure(function(...)
                if ak.on and app.alive and not checkcaller() then
                    local method = getnamecallmethod()
                    if (method == "Kick" or method == "kick") and (...) == player then
                        noteBlocked("namecall", select(2, ...))
                        return
                    end
                end
                return oldNc(...)
            end))
        end)
        if not okNc then
            warn(LOG .. "anti kick: couldn't hook namecall (" .. tostring(ncErr) .. "), player:Kick() won't be blocked")
        end

        -- player.Kick(player, ...) and cached references to Kick skip namecall
        local okFn, fnErr = pcall(function()
            if type(hookfunction) ~= "function" then error("hookfunction not available") end
            local oldKick
            oldKick = hookfunction(player.Kick, newcclosure(function(self, ...)
                if ak.on and app.alive and not checkcaller() and self == player then
                    noteBlocked("direct", ...)
                    return
                end
                return oldKick(self, ...)
            end))
        end)
        if not okFn then
            warn(LOG .. "anti kick: couldn't hook Kick directly (" .. tostring(fnErr) .. "), only namecall kicks are blocked")
        end

        -- game scripts setting humanoid.Sit = true on us. our own writes pass (checkcaller)
        local okNi, niErr = pcall(function()
            local oldNi
            oldNi = hookmetamethod(game, "__newindex", newcclosure(function(self, key, value)
                if key == "Sit" and value == true and sit.on and app.alive and not checkcaller()
                and typeof(self) == "Instance" and self == myHumanoid() then
                    return
                end
                return oldNi(self, key, value)
            end))
        end)
        if not okNi then
            warn(LOG .. "anti sit: couldn't hook property writes (" .. tostring(niErr) .. "), using the state lock only")
        end

        ---------------------------------------------------------------- ownership drop
        -- radius 0 = we stop simulating unanchored parts around us, the server takes them back.
        -- our own character stays ours, the server assigns that explicitly
        local function readRadius(name)
            if not gethidden then return nil end
            local ok, v = pcall(gethidden, player, name)
            if ok and type(v) == "number" and v == v and v >= 0 and v < 1e7 then return v end
            return nil
        end

        local function pinRadius()
            pcall(sethidden, player, "SimulationRadius", 0)
            pcall(sethidden, player, "MaximumSimulationRadius", 0)
        end

        local function setOwnershipDrop(on)
            if on then
                if ak.radiusConn then return end
                if not sethidden then
                    warn(LOG .. "anti kick: sethiddenproperty not available, network ownership drop is off (rest of anti kick still on)")
                    return
                end
                ak.saved = {
                    SimulationRadius = readRadius("SimulationRadius"),
                    MaximumSimulationRadius = readRadius("MaximumSimulationRadius"),
                }
                pinRadius()
                -- the engine keeps growing the radius back, so hold it every step
                ak.radiusConn = RunService.Heartbeat:Connect(pinRadius)
                task.delay(1, function()
                    if not ak.radiusConn or ak.warnedRadius then return end
                    local now = readRadius("SimulationRadius")
                    if now ~= nil and now > 0 then
                        ak.warnedRadius = true
                        warn(LOG .. "anti kick: SimulationRadius reads " .. now .. " after pinning to 0, this client may be ignoring the write")
                    end
                end)
            else
                if ak.radiusConn then ak.radiusConn:Disconnect() end
                ak.radiusConn = nil
                local saved = ak.saved
                ak.saved = nil
                if saved and sethidden then
                    for prop, v in pairs(saved) do
                        if v ~= nil then pcall(sethidden, player, prop, v) end
                    end
                end
            end
        end

        ---------------------------------------------------------------- car guard
        -- cars someone else simulates get CanCollide/CanTouch off on our side only. our character
        -- is simulated here, so a car we can't touch locally can't shove or fling us. cars we
        -- drive or own keep collision so they don't drop through the map
        local CAR_RANGE = 120     -- studs from our root, only nearby cars get processed
        local MAX_CLIMB = 8       -- model levels walked up from a VehicleSeat
        local car = {
            seats = {},           -- VehicleSeat -> car root Model
            ghosted = {},         -- car root -> { [part] = { collide, touch } }
            conns = {},
            warnedNoOwner = false,
        }

        local function countVehicleSeats(model, stopAt)
            local n = 0
            for _, d in ipairs(model:GetDescendants()) do
                if d:IsA("VehicleSeat") then
                    n += 1
                    if n >= stopAt then break end
                end
            end
            return n
        end

        -- the biggest model around this seat that still holds only this one VehicleSeat
        local function carRootOf(seat)
            local m = seat.Parent
            while m and not m:IsA("Model") do m = m.Parent end
            if not m or m == workspace or m:IsA("Workspace") then return nil end
            for _ = 1, MAX_CLIMB do
                local parent = m.Parent
                if not parent or parent == workspace or not parent:IsA("Model")
                or countVehicleSeats(parent, 2) > 1 then
                    break
                end
                m = parent
            end
            if Players:GetPlayerFromCharacter(m) then return nil end
            return m
        end

        local function trackSeat(inst)
            if not inst:IsA("VehicleSeat") or car.seats[inst] then return end
            local root = carRootOf(inst)
            if root then car.seats[inst] = root end
        end

        local function unghostCar(root)
            local saved = car.ghosted[root]
            if not saved then return end
            car.ghosted[root] = nil
            for part, was in pairs(saved) do
                if part.Parent then
                    part.CanCollide = was[1]
                    part.CanTouch = was[2]
                end
            end
        end

        local function ghostCar(root)
            local saved = car.ghosted[root]
            if not saved then
                saved = {}
                car.ghosted[root] = saved
            end
            -- re-applied every step: parts the car spawns later and game writes both get caught
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("BasePart") then
                    if not saved[d] then saved[d] = { d.CanCollide, d.CanTouch } end
                    if d.CanCollide then d.CanCollide = false end
                    if d.CanTouch then d.CanTouch = false end
                end
            end
        end

        -- true when another machine simulates this car, so collision with it can only hurt us
        local function foreignCar(seat, myHum)
            local occupant = seat.Occupant
            if occupant and occupant == myHum then return false end
            if ownsPart then
                local ok, mine = pcall(ownsPart, seat)
                if ok and type(mine) == "boolean" then return not mine end
            elseif not car.warnedNoOwner then
                car.warnedNoOwner = true
                warn(LOG .. "anti kick: isnetworkowner not available, car guard only covers cars someone is driving")
            end
            return occupant ~= nil
        end

        local function carStep()
            local character = player.Character
            local myRoot = character and character:FindFirstChild("HumanoidRootPart")
            local myHum = character and character:FindFirstChildOfClass("Humanoid")
            local want = {}
            if myRoot then
                local here = myRoot.Position
                for seat, root in pairs(car.seats) do
                    if not seat.Parent or not root.Parent or not seat:IsDescendantOf(root) then
                        car.seats[seat] = nil
                    elseif (seat.Position - here).Magnitude <= CAR_RANGE and foreignCar(seat, myHum) then
                        want[root] = true
                    end
                end
            end
            for root in pairs(car.ghosted) do
                if not want[root] then unghostCar(root) end
            end
            for root in pairs(want) do ghostCar(root) end
        end

        ---------------------------------------------------------------- fling guard
        -- whatever still reaches us (car we couldn't classify, thrown part, other exploit):
        -- impossible velocity gets zeroed and we go back to the last calm spot
        local FLING_SPEED = 160   -- studs/s sideways or upward, uncalibrated
        local FLING_SPIN  = 35    -- rad/s, uncalibrated
        local fling = { lastSafe = nil, lastNote = 0, states = {} }
        local GUARDED_STATES = { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll }

        local function finite(v)
            return v.X == v.X and v.Y == v.Y and v.Z == v.Z
                and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
        end

        local function lockStates(hum, on)
            for _, st in ipairs(GUARDED_STATES) do
                if on then
                    if fling.states[st] == nil then fling.states[st] = hum:GetStateEnabled(st) end
                    hum:SetStateEnabled(st, false)
                elseif fling.states[st] ~= nil then
                    hum:SetStateEnabled(st, fling.states[st])
                end
            end
            if not on then table.clear(fling.states) end
        end

        local function flingStep()
            local character = player.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local hum = character and character:FindFirstChildOfClass("Humanoid")
            -- seated, dead, or one of our own movers (noclip/punch/orbit/attach) driving the root
            if not root or not hum or hum.Health <= 0 or hum.SeatPart or next(app.holds) ~= nil then
                fling.lastSafe = nil
                return
            end
            if fling.states[GUARDED_STATES[1]] == nil then
                lockStates(hum, true)
            end

            local v, w = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
            local limit = math.max(FLING_SPEED, hum.WalkSpeed * 2)
            local flung = not finite(v) or not finite(w)
                or Vector3.new(v.X, 0, v.Z).Magnitude > limit
                or v.Y > math.max(FLING_SPEED, hum.JumpPower * 2)
                or w.Magnitude > FLING_SPIN
            if not flung then
                fling.lastSafe = root.CFrame
                return
            end

            for _, part in ipairs(character:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.AssemblyLinearVelocity = Vector3.zero
                    part.AssemblyAngularVelocity = Vector3.zero
                end
            end
            if fling.lastSafe then character:PivotTo(fling.lastSafe) end
            if os.clock() - fling.lastNote > 1 then
                fling.lastNote = os.clock()
                print(LOG .. "anti kick: fling caught (speed " .. math.floor(v.Magnitude)
                    .. ", spin " .. math.floor(w.Magnitude) .. "), put back")
            end
        end

        local function setCarGuard(on)
            if on then
                if #car.conns > 0 then return end
                for _, d in ipairs(workspace:GetDescendants()) do trackSeat(d) end
                table.insert(car.conns, workspace.DescendantAdded:Connect(trackSeat))
                local ok, preSim = pcall(function() return RunService.PreSimulation end)
                table.insert(car.conns, (ok and preSim or RunService.Stepped):Connect(carStep))
                table.insert(car.conns, RunService.Heartbeat:Connect(flingStep))
                table.insert(car.conns, player.CharacterAdded:Connect(function()
                    fling.lastSafe = nil
                    table.clear(fling.states)
                end))
            else
                for _, c in ipairs(car.conns) do c:Disconnect() end
                table.clear(car.conns)
                for root in pairs(car.ghosted) do unghostCar(root) end
                table.clear(car.seats)
                local hum = myHumanoid()
                if hum then lockStates(hum, false) end
                table.clear(fling.states)
                fling.lastSafe = nil
            end
        end

        local function setAntiKick(on)
            ak.on = on
            setOwnershipDrop(on)
            setCarGuard(on)
        end

        ---------------------------------------------------------------- anti sit
        local function blockSeat(inst)
            if not (inst:IsA("Seat") or inst:IsA("VehicleSeat")) or sit.seats[inst] ~= nil then return end
            sit.seats[inst] = inst.CanTouch
            inst.CanTouch = false
        end

        local function standUp(hum)
            local character = hum.Parent
            -- seat welds come from the server; dropping ours locally frees our side right away
            local seatPart = hum.SeatPart
            if seatPart then
                for _, d in ipairs(seatPart:GetChildren()) do
                    if d:IsA("JointInstance") and d.Name == "SeatWeld" and d.Part1
                    and character and d.Part1:IsDescendantOf(character) then
                        pcall(d.Destroy, d)
                    end
                end
            end
            if hum.Sit then hum.Sit = false end
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end

        local function watchSitHumanoid(character)
            for _, c in ipairs(sit.humConns) do c:Disconnect() end
            table.clear(sit.humConns)
            local hum = character:WaitForChild("Humanoid", 10)
            if not sit.on or not hum or player.Character ~= character then return end
            hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
            if hum.Sit or hum.SeatPart then standUp(hum) end
            local function check()
                if sit.on and (hum.Sit or hum.SeatPart) then standUp(hum) end
            end
            table.insert(sit.humConns, hum:GetPropertyChangedSignal("Sit"):Connect(check))
            table.insert(sit.humConns, hum:GetPropertyChangedSignal("SeatPart"):Connect(check))
        end

        local function setAntiSit(on)
            if on == sit.on then return end
            sit.on = on
            if on then
                for _, d in ipairs(workspace:GetDescendants()) do blockSeat(d) end
                table.insert(sit.conns, workspace.DescendantAdded:Connect(blockSeat))
                table.insert(sit.conns, player.CharacterAdded:Connect(watchSitHumanoid))
                if player.Character then task.spawn(watchSitHumanoid, player.Character) end
            else
                for _, c in ipairs(sit.conns) do c:Disconnect() end
                table.clear(sit.conns)
                for _, c in ipairs(sit.humConns) do c:Disconnect() end
                table.clear(sit.humConns)
                for seat, was in pairs(sit.seats) do
                    if seat.Parent then seat.CanTouch = was end
                end
                table.clear(sit.seats)
                local hum = myHumanoid()
                if hum then hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end
            end
        end

        ---------------------------------------------------------------- ui
        local prot = section(page, "Protection", order)
        toggleRow(prot, "Anti kick", false, 1, setAntiKick)
        bodyText(prot, "Blocks kicks the game fires from your own client, drops network ownership of loose parts, "
            .. "turns off collision and touch with cars other people drive, and snaps you back if something flings you. "
            .. "Kicks done by the server can't be stopped from here.", 2)
        toggleRow(prot, "Anti sit", false, 3, setAntiSit)
        bodyText(prot, "Seats and car seats can't grab you. You can't drive or sit while it's on, the bot sit command included.", 4)

        gui.Destroying:Connect(function()
            setAntiKick(false)
            setAntiSit(false)
        end)
    end
    app.buildProtection(p, 2)

    -- keybinds
    local keys = section(p, "Keybinds", 3)
    local hideCard = card(keys, 1)
    label(hideCard, {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        Text = "Hide GUI",
        Font = Enum.Font.GothamSemibold,
    })
    app.keyChip(hideCard, "Hide GUI", UDim2.new(1, -12, 0.5, 0))
    app.bindActions["Hide GUI"] = function() gui.Enabled = not gui.Enabled end
    bodyText(keys, "Click a key box, then press a key. Esc or Backspace clears it. Every toggle has its own key box next to the switch.", 2)

    -- config
    local cfg = section(p, "Config", 4)
    buttonRow(cfg, "Reset to defaults", "Reset", 1, function()
        if type(delfile) ~= "function" or type(isfile) ~= "function" then
            error("delfile/isfile not available in this executor")
        end
        app.cfgReady = false   -- stop autosave from writing it straight back
        if isfile(app.CONFIG_FILE) then delfile(app.CONFIG_FILE) end
    end)
    bodyText(cfg, "Everything saves automatically to " .. app.CONFIG_FILE
        .. ". After a reset, rejoin to start from defaults.", 2)
end

-- Players
do
    -- own function so its locals don't count toward the main chunk
    local function buildPlayersPage()
        local p = newPage("Players")
        pages.Players = p

        local TP_COL = Color3.fromRGB(110, 150, 255)
        local SORTS = { "A-Z", "Nearest", "Team" }
        local NO_TEAM = "none"

        local rows = {}
        local sortMode = "A-Z"
        local teamFilter = nil      -- nil = everyone, NO_TEAM, or a Team
        local spectating = nil
        local spectateConns = {}
        local refreshList, refreshPills, refreshBanner

        local function keys(...)
            local list, args = {}, { ... }
            for i, c in ipairs(args) do
                table.insert(list, ColorSequenceKeypoint.new((i - 1) / (#args - 1), c))
            end
            return ColorSequence.new(list)
        end

        local function spin(parent, seq, seconds)
            local g = make("UIGradient", { Color = seq }, parent)
            TweenService:Create(g, TweenInfo.new(seconds, Enum.EasingStyle.Linear,
                Enum.EasingDirection.InOut, -1), { Rotation = 360 }):Play()
            return g
        end

        local function rootOf(plr)
            local char = plr and plr.Character
            return char and char:FindFirstChild("HumanoidRootPart")
        end

        local function distanceTo(plr)
            local root = rootOf(plr)
            if not root then return nil end
            local mine = rootOf(player)
            local cam = workspace.CurrentCamera
            local from = (mine and mine.Position) or (cam and cam.CFrame.Position)
            if not from then return nil end
            return math.floor((root.Position - from).Magnitude + 0.5)
        end

        local function inFilter(plr)
            if teamFilter == nil then return true end
            if teamFilter == NO_TEAM then return plr.Team == nil or plr.Neutral end
            return plr.Team == teamFilter and not plr.Neutral
        end

        -- header: count + team pills
        local header = make("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = Color3.new(1, 1, 1),
            BorderSizePixel = 0,
            LayoutOrder = 1,
        }, p)
        corner(header, 14)
        make("UIGradient", { Rotation = 20, Color = keys(Color3.fromRGB(78, 36, 122), Color3.fromRGB(22, 10, 38)) }, header)
        stroke(header, 0.55, 1)
        make("UIPadding", {
            PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12),
            PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14),
        }, header)
        make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, header)

        local top = make("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = 1 }, header)
        make("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 12),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, top)
        local countLabel = label(top, {
            Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X,
            Text = "0",
            TextSize = 36,
            Font = Enum.Font.GothamBlack,
            TextWrapped = false,
            LayoutOrder = 1,
        })
        make("UIGradient", { Rotation = 90, Color = keys(White, Color3.fromRGB(205, 160, 255)) }, countLabel)
        local info = make("Frame", { Size = UDim2.new(1, -80, 1, 0), BackgroundTransparency = 1, LayoutOrder = 2 }, top)
        label(info, {
            Size = UDim2.new(1, 0, 0, 12),
            Position = UDim2.fromOffset(0, 5),
            Text = "PLAYERS ONLINE",
            TextColor3 = Pink,
            TextSize = 10,
            Font = Enum.Font.GothamBlack,
            TextWrapped = false,
        })
        local infoSub = label(info, {
            Size = UDim2.new(1, 0, 0, 16),
            Position = UDim2.fromOffset(0, 19),
            Text = "",
            TextColor3 = Muted,
            TextSize = 12,
            TextWrapped = false,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })

        local pillRow = make("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            LayoutOrder = 2,
        }, header)
        make("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            Wraps = true,
            Padding = UDim.new(0, 6),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, pillRow)

        refreshPills = function()
            for _, child in ipairs(pillRow:GetChildren()) do
                if child:IsA("TextButton") then child:Destroy() end
            end
            local counts, total, loose = {}, 0, 0
            for plr in pairs(rows) do
                total += 1
                if plr.Team and not plr.Neutral then
                    counts[plr.Team] = (counts[plr.Team] or 0) + 1
                else
                    loose += 1
                end
            end
            local entries = { { key = nil, text = "All", n = total, color = Purple } }
            local teams = game:GetService("Teams"):GetTeams()
            table.sort(teams, function(a, b) return a.Name < b.Name end)
            for _, team in ipairs(teams) do
                if counts[team] then
                    table.insert(entries, { key = team, text = team.Name, n = counts[team], color = team.TeamColor.Color })
                end
            end
            if loose > 0 and #teams > 0 then
                table.insert(entries, { key = NO_TEAM, text = "No team", n = loose, color = Grey })
            end
            -- filter's team emptied out, fall back to everyone
            if teamFilter ~= nil then
                local still = false
                for _, e in ipairs(entries) do if e.key == teamFilter then still = true end end
                if not still then teamFilter = nil end
            end

            for i, e in ipairs(entries) do
                local active = e.key == teamFilter
                local pill = make("TextButton", {
                    Size = UDim2.new(0, 0, 0, 24),
                    AutomaticSize = Enum.AutomaticSize.X,
                    BackgroundColor3 = e.color,
                    BackgroundTransparency = active and 0.3 or 0.82,
                    Text = ("%s  %d"):format(e.text, e.n),
                    TextColor3 = active and White or Muted,
                    TextSize = 11,
                    Font = Enum.Font.GothamBold,
                    AutoButtonColor = false,
                    LayoutOrder = i,
                }, pillRow)
                corner(pill, 12)
                make("UIPadding", { PaddingLeft = UDim.new(0, 22), PaddingRight = UDim.new(0, 10) }, pill)
                local dot = make("Frame", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, -13, 0.5, 0),
                    Size = UDim2.fromOffset(7, 7),
                    BackgroundColor3 = e.color,
                    BorderSizePixel = 0,
                }, pill)
                corner(dot, 4)
                local edge = make("UIStroke", {
                    Color = e.color,
                    Thickness = 1,
                    Transparency = active and 0.1 or 0.6,
                    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
                }, pill)
                pill.MouseEnter:Connect(function()
                    if not active then tween(edge, 0.12, { Transparency = 0.2 }) end
                end)
                pill.MouseLeave:Connect(function()
                    if not active then tween(edge, 0.12, { Transparency = 0.6 }) end
                end)
                pill.MouseButton1Click:Connect(function()
                    if teamFilter == e.key then
                        teamFilter = nil
                    else
                        teamFilter = e.key
                    end
                    refreshPills()
                    refreshList()
                end)
            end
        end

        -- now viewing banner
        local banner = make("Frame", {
            Size = UDim2.new(1, 0, 0, 64),
            BackgroundColor3 = Color3.new(1, 1, 1),
            BorderSizePixel = 0,
            Visible = false,
            LayoutOrder = 2,
        }, p)
        corner(banner, 14)
        make("UIGradient", { Rotation = 0, Color = keys(Color3.fromRGB(96, 34, 120), Color3.fromRGB(40, 16, 66), Color3.fromRGB(24, 10, 40)) }, banner)
        local bannerEdge = make("UIStroke", { Color = White, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, banner)
        spin(bannerEdge, keys(Purple, Pink, White, Color3.fromRGB(135, 165, 255), Purple), 3)

        local bannerRing = make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 12, 0.5, 0),
            Size = UDim2.fromOffset(44, 44),
            BackgroundTransparency = 1,
        }, banner)
        corner(bannerRing, 22)
        make("UIStroke", { Color = Pink, Thickness = 2 }, bannerRing)
        local bannerAvatar = make("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(38, 38),
            BackgroundColor3 = Dark,
            BorderSizePixel = 0,
            Image = "",
        }, bannerRing)
        corner(bannerAvatar, 19)

        local liveDot = make("Frame", {
            Position = UDim2.fromOffset(68, 13),
            Size = UDim2.fromOffset(6, 6),
            BackgroundColor3 = Red,
            BorderSizePixel = 0,
        }, banner)
        corner(liveDot, 3)
        TweenService:Create(liveDot, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
            { BackgroundTransparency = 0.8 }):Play()
        label(banner, {
            Size = UDim2.new(1, -170, 0, 12),
            Position = UDim2.fromOffset(80, 10),
            Text = "NOW VIEWING",
            TextColor3 = Pink,
            TextSize = 10,
            Font = Enum.Font.GothamBlack,
            TextWrapped = false,
        })
        local bannerName = label(banner, {
            Size = UDim2.new(1, -170, 0, 18),
            Position = UDim2.fromOffset(68, 23),
            Text = "",
            TextSize = 15,
            Font = Enum.Font.GothamBold,
            TextWrapped = false,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local bannerSub = label(banner, {
            Size = UDim2.new(1, -170, 0, 14),
            Position = UDim2.fromOffset(68, 42),
            Text = "",
            TextColor3 = Muted,
            TextSize = 11,
            TextWrapped = false,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local stopBtn = make("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(78, 32),
            BackgroundColor3 = Red,
            BackgroundTransparency = 0.45,
            Text = "Stop",
            TextColor3 = White,
            TextSize = 13,
            Font = Enum.Font.GothamBold,
            AutoButtonColor = false,
        }, banner)
        corner(stopBtn, 9)
        stopBtn.MouseEnter:Connect(function() tween(stopBtn, 0.12, { BackgroundTransparency = 0.15 }) end)
        stopBtn.MouseLeave:Connect(function() tween(stopBtn, 0.12, { BackgroundTransparency = 0.45 }) end)

        -- search + sort
        local controls = make("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, LayoutOrder = 3 }, p)
        local search = searchBox(controls, 0)
        search.Size = UDim2.new(1, -122, 1, 0)
        local sortBtn = make("TextButton", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, 0, 0, 0),
            Size = UDim2.new(0, 114, 1, 0),
            BackgroundColor3 = PanelCol,
            BackgroundTransparency = 0.4,
            Text = "",
            AutoButtonColor = false,
        }, controls)
        corner(sortBtn, 8)
        local sortEdge = stroke(sortBtn, 0.75, 1)
        label(sortBtn, {
            Size = UDim2.new(0, 40, 1, 0),
            Position = UDim2.fromOffset(10, 0),
            Text = "SORT",
            TextColor3 = Muted,
            TextSize = 10,
            Font = Enum.Font.GothamBlack,
            TextWrapped = false,
        })
        local sortValue = label(sortBtn, {
            AnchorPoint = Vector2.new(1, 0),
            Size = UDim2.new(0, 64, 1, 0),
            Position = UDim2.new(1, -10, 0, 0),
            Text = sortMode,
            TextSize = 12,
            Font = Enum.Font.GothamBold,
            TextXAlignment = Enum.TextXAlignment.Right,
            TextWrapped = false,
        })
        sortBtn.MouseEnter:Connect(function() tween(sortEdge, 0.12, { Transparency = 0.1 }) end)
        sortBtn.MouseLeave:Connect(function() tween(sortEdge, 0.12, { Transparency = 0.75 }) end)

        local emptyText = label(p, {
            Size = UDim2.new(1, 0, 0, 40),
            Text = "",
            TextColor3 = Muted,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Center,
            Visible = false,
            LayoutOrder = 4,
        })

        local list = make("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            LayoutOrder = 5,
        }, p)
        make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)

        -- spectate
        local function clearSpectateConns()
            for _, c in ipairs(spectateConns) do c:Disconnect() end
            table.clear(spectateConns)
        end

        local function aimCamera(plr)
            local hum = plr and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
            local cam = workspace.CurrentCamera
            if not hum or not cam then return false end
            cam.CameraSubject = hum
            return true
        end

        local function paintAll()
            for _, row in pairs(rows) do row.paint() end
        end

        local function stopSpectate()
            if not spectating then return end
            clearSpectateConns()
            spectating = nil
            aimCamera(player)
            refreshBanner()
            paintAll()
        end

        local function startSpectate(plr)
            if spectating == plr then return true end
            if not aimCamera(plr) then return false end
            clearSpectateConns()
            spectating = plr
            -- stay on them through respawns
            table.insert(spectateConns, plr.CharacterAdded:Connect(function(char)
                char:WaitForChild("Humanoid", 10)
                if spectating == plr then aimCamera(plr) end
            end))
            refreshBanner()
            paintAll()
            return true
        end

        refreshBanner = function()
            local plr = spectating
            banner.Visible = plr ~= nil
            if not plr then return end
            bannerAvatar.Image = ""
            app.loadThumb(plr.UserId, bannerAvatar)
            bannerName.Text = plr.DisplayName
            bannerName.TextColor3 = teamColor(plr)
            bannerSub.Text = "@" .. plr.Name
        end

        stopBtn.MouseButton1Click:Connect(stopSpectate)

        local function goToPlayer(target)
            local character, humanoid, root = getCharacterParts()
            leaveSeat(humanoid)
            local targetRoot = rootOf(target)
            if not targetRoot then
                error(target.Name .. " has no character, or it isn't loaded for you")
            end
            moveTo(character, root, targetRoot.CFrame * CFrame.new(0, 0, 3))
        end

        -- rows
        local EYE_BITMAP = {
            "0000000000000000",
            "0000000000000000",
            "0000000000000000",
            "0000012332100000",
            "0000344444430000",
            "0014421331244100",
            "0143014444103410",
            "1420034444300241",
            "1420034444300241",
            "0143014444103410",
            "0014421331244100",
            "0000344444430000",
            "0000012332100000",
            "0000000000000000",
            "0000000000000000",
            "0000000000000000",
        }
        local PIN_BITMAP = {
            "0000000000000000",
            "0000001221000000",
            "0000134444310000",
            "0000444444440000",
            "0002444224442000",
            "0003441001443000",
            "0003441001443000",
            "0002442002442000",
            "0001444444441000",
            "0000244444420000",
            "0000024444200000",
            "0000003443000000",
            "0000001441000000",
            "0000000330000000",
            "0000000110000000",
            "0000000000000000",
        }

        -- icon + word pill, so it reads as a button at a glance
        local function actionButton(parent, xOffset, width, text, bitmap, color)
            local b = make("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, xOffset, 0.5, 0),
                Size = UDim2.fromOffset(width, 30),
                BackgroundColor3 = color,
                BackgroundTransparency = 0.55,
                Text = "",
                AutoButtonColor = false,
            }, parent)
            corner(b, 9)
            local edge = make("UIStroke", { Color = color, Thickness = 1, Transparency = 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
            make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 175, 215)) }, b)

            local icon = newIcon(b)
            icon.holder.AnchorPoint = Vector2.new(0, 0.5)
            icon.holder.Position = UDim2.new(0, 9, 0.5, 0)
            icon.holder.Size = UDim2.fromOffset(16, 16)
            iconBitmap(icon, bitmap)
            tintIcon(icon, White, false)

            local word = label(b, {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 30, 0.5, 0),
                Size = UDim2.new(1, -36, 1, 0),
                Text = text,
                TextSize = 12,
                Font = Enum.Font.GothamBold,
                TextWrapped = false,
            })
            return b, edge, word, icon
        end

        local function addRow(plr)
            if plr == player or rows[plr] then return end
            app.isFriend(plr)

            local frame = make("Frame", {
                Size = UDim2.new(1, 0, 0, 60),
                BackgroundColor3 = ButtonCol,
                BackgroundTransparency = 0.74,
                BorderSizePixel = 0,
            }, list)
            corner(frame, 12)
            local edge = make("UIStroke", { Color = Purple, Thickness = 1, Transparency = 0.82, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)

            local accent = make("Frame", {
                Position = UDim2.fromOffset(6, 12),
                Size = UDim2.new(0, 3, 1, -24),
                BackgroundColor3 = White,
                BorderSizePixel = 0,
            }, frame)
            corner(accent, 2)

            local ring = make("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 18, 0.5, 0),
                Size = UDim2.fromOffset(42, 42),
                BackgroundTransparency = 1,
            }, frame)
            corner(ring, 21)
            local ringStroke = make("UIStroke", { Color = White, Thickness = 2, Transparency = 0.15 }, ring)
            local avatar = make("ImageLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(36, 36),
                BackgroundColor3 = Dark,
                BorderSizePixel = 0,
                Image = "",
            }, ring)
            corner(avatar, 18)
            app.loadThumb(plr.UserId, avatar)
            local aliveDot = make("Frame", {
                AnchorPoint = Vector2.new(1, 1),
                Position = UDim2.new(1, 1, 1, 1),
                Size = UDim2.fromOffset(11, 11),
                BackgroundColor3 = Green,
                BorderSizePixel = 0,
                ZIndex = 2,
            }, ring)
            corner(aliveDot, 6)
            make("UIStroke", { Color = Dark, Thickness = 2 }, aliveDot)

            local nameRow = make("Frame", {
                Position = UDim2.fromOffset(70, 9),
                Size = UDim2.new(1, -290, 0, 18),
                BackgroundTransparency = 1,
                ClipsDescendants = true,
            }, frame)
            make("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                Padding = UDim.new(0, 6),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }, nameRow)
            local nameLabel = label(nameRow, {
                Size = UDim2.new(0, 0, 1, 0),
                AutomaticSize = Enum.AutomaticSize.X,
                Text = plr.DisplayName,
                TextSize = 14,
                Font = Enum.Font.GothamBold,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
                LayoutOrder = 1,
            })
            make("UISizeConstraint", { MaxSize = Vector2.new(160, 18) }, nameLabel)

            local function chip(text, color, order)
                local c = make("TextLabel", {
                    Size = UDim2.new(0, 0, 0, 15),
                    AutomaticSize = Enum.AutomaticSize.X,
                    BackgroundColor3 = color,
                    BackgroundTransparency = 0.78,
                    Text = text,
                    TextColor3 = color,
                    TextSize = 9,
                    Font = Enum.Font.GothamBlack,
                    Visible = false,
                    LayoutOrder = order,
                }, nameRow)
                corner(c, 4)
                make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5) }, c)
                return c
            end
            local friendChip = chip("FRIEND", Pink, 2)
            local botChip = chip("BOT", Color3.fromRGB(205, 160, 255), 3)
            local viewChip = chip("VIEWING", Green, 4)

            local subLabel = label(frame, {
                Position = UDim2.fromOffset(70, 27),
                Size = UDim2.new(1, -290, 0, 14),
                Text = "",
                TextColor3 = Muted,
                TextSize = 11,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })

            local hpBack = make("Frame", {
                Position = UDim2.fromOffset(70, 45),
                Size = UDim2.new(1, -290, 0, 4),
                BackgroundColor3 = Dark,
                BackgroundTransparency = 0.2,
                BorderSizePixel = 0,
            }, frame)
            corner(hpBack, 2)
            local hpFill = make("Frame", {
                Size = UDim2.fromScale(1, 1),
                BackgroundColor3 = Green,
                BorderSizePixel = 0,
            }, hpBack)
            corner(hpFill, 2)

            local distLabel = label(frame, {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -150, 0.5, 0),
                Size = UDim2.fromOffset(64, 30),
                Text = "--",
                RichText = true,
                TextSize = 16,
                Font = Enum.Font.Code,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextWrapped = false,
            })

            local goBtn, goEdge = actionButton(frame, -10, 56, "TP", PIN_BITMAP, TP_COL)
            local viewBtn, viewEdge, viewWord = actionButton(frame, -72, 70, "View", EYE_BITMAP, Purple)

            local row = { plr = plr, frame = frame, dist = math.huge }

            function row.paint()
                local color = teamColor(plr)
                local viewing = spectating == plr
                accent.BackgroundColor3 = color
                ringStroke.Color = viewing and Pink or color
                nameLabel.TextColor3 = viewing and Pink or White
                subLabel.Text = "@" .. plr.Name .. ((plr.Team and not plr.Neutral) and ("  |  " .. plr.Team.Name) or "")
                friendChip.Visible = app.friends[plr.UserId] == true
                botChip.Visible = app.isBotTeam(plr)
                viewChip.Visible = viewing
                frame.BackgroundColor3 = viewing and Purple or ButtonCol
                frame.BackgroundTransparency = viewing and 0.5 or 0.74
                edge.Color = viewing and Pink or Purple
                edge.Thickness = viewing and 1.5 or 1
                edge.Transparency = viewing and 0.1 or 0.82
                viewBtn.BackgroundColor3 = viewing and Pink or Purple
                viewBtn.BackgroundTransparency = viewing and 0.2 or 0.55
                viewEdge.Color = viewing and Pink or Purple
                viewWord.Text = viewing and "Stop" or "View"
            end

            function row.live()
                local char = plr.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local alive = hum ~= nil and rootOf(plr) ~= nil and hum.Health > 0
                aliveDot.BackgroundColor3 = alive and Green or Grey
                local pct = alive and math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1) or 0
                hpFill.Size = UDim2.fromScale(pct, 1)
                hpFill.BackgroundColor3 = Red:Lerp(Green, pct)
                local d = distanceTo(plr)
                row.dist = d or math.huge
                distLabel.Text = d and ('%d<font size="10" color="#BEA5DC"> st</font>'):format(d)
                    or '<font color="#786E8C">--</font>'
                distLabel.TextColor3 = (d and d <= 50) and Pink or White
                friendChip.Visible = app.friends[plr.UserId] == true
            end

            frame.MouseEnter:Connect(function()
                if spectating ~= plr then tween(edge, 0.12, { Transparency = 0.4 }) end
            end)
            frame.MouseLeave:Connect(function()
                if spectating ~= plr then tween(edge, 0.12, { Transparency = 0.82 }) end
            end)
            for _, pair in ipairs({ { viewBtn, viewEdge }, { goBtn, goEdge } }) do
                pair[1].MouseEnter:Connect(function() tween(pair[2], 0.12, { Transparency = 0 }) end)
                pair[1].MouseLeave:Connect(function() tween(pair[2], 0.12, { Transparency = 0.4 }) end)
            end

            viewBtn.MouseButton1Click:Connect(function()
                if spectating == plr then
                    stopSpectate()
                elseif not startSpectate(plr) then
                    tween(viewBtn, 0.1, { BackgroundColor3 = Red, BackgroundTransparency = 0.3 })
                    task.delay(0.6, function() if viewBtn.Parent then row.paint() end end)
                end
            end)

            local busy = false
            goBtn.MouseButton1Click:Connect(function()
                if busy then return end
                busy = true
                local ok, err = pcall(goToPlayer, plr)
                if not ok then warn(LOG .. "go to player failed: " .. tostring(err)) end
                tween(goBtn, 0.1, { BackgroundColor3 = ok and Green or Red, BackgroundTransparency = 0.3 })
                task.wait(0.7)
                if goBtn.Parent then
                    tween(goBtn, 0.25, { BackgroundColor3 = TP_COL, BackgroundTransparency = 0.55 })
                end
                busy = false
            end)

            local function teamChanged()
                row.paint()
                refreshPills()
                refreshList()
            end
            row.conns = {
                plr:GetPropertyChangedSignal("Team"):Connect(teamChanged),
                plr:GetPropertyChangedSignal("TeamColor"):Connect(teamChanged),
                plr:GetPropertyChangedSignal("Neutral"):Connect(teamChanged),
            }

            rows[plr] = row
            row.paint()
            row.live()
            refreshPills()
            refreshList()
        end

        local function removeRow(plr)
            local row = rows[plr]
            if not row then return end
            if spectating == plr then stopSpectate() end
            for _, c in ipairs(row.conns) do c:Disconnect() end
            row.frame:Destroy()
            rows[plr] = nil
            refreshPills()
            refreshList()
        end

        refreshList = function()
            local query = search.Text:lower()
            local list_ = {}
            for plr in pairs(rows) do table.insert(list_, plr) end
            table.sort(list_, function(a, b)
                if sortMode == "Nearest" then
                    local da, db = rows[a].dist, rows[b].dist
                    if da ~= db then return da < db end
                elseif sortMode == "Team" then
                    local ta = (a.Team and not a.Neutral) and a.Team.Name or "~"
                    local tb = (b.Team and not b.Neutral) and b.Team.Name or "~"
                    if ta ~= tb then return ta < tb end
                end
                return a.DisplayName:lower() < b.DisplayName:lower()
            end)

            local shown = 0
            for i, plr in ipairs(list_) do
                local match = inFilter(plr) and (query == ""
                    or plr.Name:lower():find(query, 1, true) ~= nil
                    or plr.DisplayName:lower():find(query, 1, true) ~= nil)
                local frame = rows[plr].frame
                frame.LayoutOrder = i
                frame.Visible = match
                if match then shown += 1 end
            end

            countLabel.Text = tostring(#list_)
            infoSub.Text = (shown == #list_) and "in this server" or ("in this server  |  showing " .. shown)
            emptyText.Visible = shown == 0
            emptyText.Text = (#list_ == 0) and "Just you in here." or "Nobody matches that."
        end

        sortBtn.MouseButton1Click:Connect(function()
            sortMode = SORTS[(table.find(SORTS, sortMode) or 0) % #SORTS + 1]
            sortValue.Text = sortMode
            refreshList()
        end)
        search:GetPropertyChangedSignal("Text"):Connect(refreshList)

        track(Players.PlayerAdded:Connect(addRow))
        track(Players.PlayerRemoving:Connect(removeRow))
        track(game:GetService("Teams").ChildAdded:Connect(function() task.defer(refreshPills) end))
        track(game:GetService("Teams").ChildRemoved:Connect(function() task.defer(refreshPills) end))

        -- our own respawn resets the camera, put it back on whoever we're viewing
        track(player.CharacterAdded:Connect(function(char)
            char:WaitForChild("Humanoid", 10)
            task.wait(0.2)
            if spectating then aimCamera(spectating) end
        end))

        -- distance / health, only while the page is open
        task.spawn(function()
            local lastSort = 0
            while gui.Parent do
                if p.Visible and gui.Enabled and main.Visible then
                    for _, row in pairs(rows) do row.live() end
                    local plr = spectating
                    if plr and rows[plr] then
                        local d = rows[plr].dist
                        bannerSub.Text = "@" .. plr.Name .. (d ~= math.huge and ("  |  " .. d .. " studs away") or "")
                    end
                    if sortMode == "Nearest" and os.clock() - lastSort > 1 then
                        lastSort = os.clock()
                        refreshList()
                    end
                end
                task.wait(0.25)
            end
        end)

        gui.Destroying:Connect(function()
            stopSpectate()
            for _, row in pairs(rows) do
                for _, c in ipairs(row.conns) do c:Disconnect() end
            end
        end)

        for _, plr in ipairs(Players:GetPlayers()) do addRow(plr) end
        refreshPills()
        refreshList()
    end
    buildPlayersPage()
end

-- Bots (Prison Life only)
if GAME == "pl" then
    local p = newPage("Bots")
    pages.Bots = p

    local function buildBots()
        local TextChatService = game:GetService("TextChatService")
        local PREFIX = "."
        local SEND_GAP = 0.8   -- seconds between our chat sends, untuned vs the chat rate limit
        local lastSend = 0
        local CMD_MAX_AGE_MS = 15000
        local CMD_MAX_SKEW_MS = 60000
        local DESTRUCTIVE = { reset = true, rejoin = true, hop = true }   -- double click to send
        local SET_BLOCKED = { ["no clip"] = true, ["accept commands"] = true }

        local function sameName(a, b) return a:lower() == b:lower() end

        -- chat tags runs of digits, so numbers go over chat as letters: zq + a-j for 0-9,
        -- p for the point, m for minus. "-2.5" -> "zqmcpf"
        local function encodeNumber(tok)
            if not (tok:match("^%-?%d+%.?%d*$") or tok:match("^%-?%.%d+$")) then return tok end
            return "zq" .. tok:gsub(".", function(c)
                if c == "." then return "p" end
                if c == "-" then return "m" end
                return string.char(97 + tonumber(c))
            end)
        end
        local function decodeNumber(tok)
            local body = tok:match("^zq([a-jpm]+)$")
            if not body then return tok end
            local digits = body:gsub(".", function(c)
                if c == "p" then return "." end
                if c == "m" then return "-" end
                return tostring(c:byte() - 97)
            end)
            return tonumber(digits) and digits or tok
        end

        -- emotes every default Animate script carries, R6 and R15
        local EMOTES = { "dance", "dance2", "dance3", "wave", "point", "cheer", "laugh" }
        local function playerNamed(name)
            for _, plr in ipairs(Players:GetPlayers()) do
                if sameName(plr.Name, name) then return plr end
            end
            return nil
        end

        -- work out what this account is from the account list
        local function computeRole()
            if BOT_CONTROLLER == "" then return "Off", 1 end
            if sameName(player.Name, BOT_CONTROLLER) then return "Controller", 1 end
            for i, name in ipairs(BOT_ALTS) do
                if sameName(player.Name, name) then return "Bot", i end
            end
            return "Off", 1
        end
        local role, slot = computeRole()
        local botListListeners = {}   -- called after the Accounts panel changes the list

        -- role panel gets rebuilt when the account list changes, accounts doesn't
        local roleHolder = make("Frame", {
            Name = "RoleHolder",
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            LayoutOrder = 1,
        }, p)
        make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, roleHolder)

        -- unregistered on teardown
        local ROLE_CONTROLS = {
            toggles = { "Accept commands", "Anti AFK", "Disable 3D rendering" },
            cycles  = { "Send via" },
        }

        -- where each bot stands relative to who it's following, +z = behind them. i = slot - 1, n = alt count
        local FORMATIONS = {
            Grid = function(i)
                return ((i % 4) - 1.5) * 3, 4 + math.floor(i / 4) * 3
            end,
            Line = function(i, n)
                return (i - (n - 1) / 2) * 3.5, 4
            end,
            Column = function(i)
                return 0, 4 + i * 3.5
            end,
            Wedge = function(i)
                local k = i + 1
                local depth = math.ceil(k / 2)
                return (k % 2 == 0 and 1 or -1) * depth * 2.5, 2 + depth * 3
            end,
            Ring = function(i, n)
                local a = i / math.max(n, 1) * math.pi * 2
                return math.cos(a) * 6, math.sin(a) * 6
            end,
        }
        local FORMATION_ORDER = { "Grid", "Line", "Column", "Wedge", "Ring" }

        local scope = nil   -- { alive, conns, onStop } for the role part currently built

        local function usesTextChat()
            return TextChatService.ChatVersion == Enum.ChatVersion.TextChatService
        end

        local function sendChat(text)
            -- claim the slot before waiting so overlapping sends queue
            local now = os.clock()
            local at = math.max(now, lastSend + SEND_GAP)
            lastSend = at
            if at > now then task.wait(at - now) end
            if usesTextChat() then
                local channels = TextChatService:FindFirstChild("TextChannels")
                local general = channels and channels:FindFirstChild("RBXGeneral")
                if not general then error("no RBXGeneral text channel") end
                general:SendAsync(text)
            else
                local events = ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
                local say = events and events:FindFirstChild("SayMessageRequest")
                if not say then error("no legacy SayMessageRequest remote") end
                say:FireServer(text, "All")
            end
        end

        local function rootOf(plr)
            local char = plr and plr.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 then return root end
            return nil
        end

        -- bot side
        local function buildBotSide(scope)
            local function own(conn)
                table.insert(scope.conns, conn)
                return conn
            end
            local followTarget = nil
            local orbitTarget, orbitRadius, orbitSpeed = nil, 8, 1.2   -- studs, radians/sec
            -- defend: follow someone, and fight whoever hurts them (or comes near, in near mode)
            local defend = { target = nil :: any, foe = nil :: any, radius = 15, near = false, token = 0 }
            local status
            local acceptCommands = true

            -- orbit/attach set our CFrame every step; PhysicsRepRoot* makes it replicate relative to
            -- the part we ride. only one runs at a time so they share this
            local sethidden = sethiddenproperty or set_hidden_property or set_hidden_prop
            local repSync = { root = nil, part = nil, handle = nil, warned = false }

            local function clearRepSync()
                local root = repSync.root
                if root and root.Parent and sethidden then
                    pcall(sethidden, root, "PhysicsRepRootPart", nil)
                    pcall(sethidden, root, "PhysicsRepRootRef", nil)
                end
                repSync.root, repSync.part, repSync.handle = nil, nil, nil
            end

            local function applyRepSync(root, part)
                if not sethidden then return end
                if repSync.root and repSync.root ~= root then clearRepSync() end
                -- new handle whenever the part changes (they respawned, or we switched target)
                if repSync.part ~= part then
                    repSync.part, repSync.handle = part, nil
                    local ok, handle = pcall(function() return InstanceHandle.new(part) end)
                    if ok then
                        repSync.handle = handle
                    elseif not repSync.warned then
                        repSync.warned = true
                        warn(LOG .. "bot sync: InstanceHandle.new failed: " .. tostring(handle))
                    end
                end
                pcall(sethidden, root, "PhysicsRepRootPart", part)
                pcall(sethidden, root, "PhysicsRepRootRef", repSync.handle)
                repSync.root = root
            end

            -- pinned to a player at slotOffset() every physics step, no walking. set by spot
            local attachTarget = nil
            local function stopAttach()
                if not attachTarget then return end
                attachTarget = nil
                clearRepSync()
                if app.holds.attach then app.holdCollision("attach", false) end
                local char = player.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if root then
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end
            end

            -- emotes: Animate's PlayEmote if it has one, else load the Animate folder's animation (R6, custom)
            local emoteTrack, emoteName = nil, nil
            local function emoteIds(character)
                local ids = {}
                local animate = character and character:FindFirstChild("Animate")
                for _, name in ipairs(EMOTES) do
                    local holder = animate and animate:FindFirstChild(name)
                    for _, a in ipairs(holder and holder:GetChildren() or {}) do
                        if a:IsA("Animation") then ids[a.AnimationId] = name end
                    end
                end
                return ids
            end
            local function stopEmote()
                if emoteTrack then pcall(function() emoteTrack:Stop(0.2) end) end
                emoteTrack = nil
                -- emotes Animate started don't hand us a track, so stop anything playing an emote id
                local char = player.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local animator = hum and hum:FindFirstChildOfClass("Animator")
                if animator and emoteName then
                    local ids = emoteIds(char)
                    for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
                        if track.Animation and ids[track.Animation.AnimationId] then track:Stop(0.2) end
                    end
                end
                emoteName = nil
            end

            local walkGoal = nil   -- set by walkto until we arrive

            -- every movement command goes through here, so it drops attach, emotes and walkto too
            local function stopOrbit()
                stopEmote()
                walkGoal = nil
                stopAttach()
                orbitTarget = nil
                if app.holds.orbit then app.holdCollision("orbit", false) end
                clearRepSync()
            end

            local function num(text, lo, hi, default)
                local n = tonumber(text)
                if not n or n ~= n then return default end
                return math.clamp(n, lo, hi)
            end

            -- #userId, me, exact name, or a prefix that only matches one player
            local function findPlayer(query, from)
                if not query or query == "" then return nil end
                local id = query:match("^#(%d+)$")
                if id then return Players:GetPlayerByUserId(tonumber(id)) end
                query = query:lower()
                if query == "me" then return from end
                local exact = playerNamed(query)
                if exact then return exact end
                local hit = nil
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr.Name:lower():sub(1, #query) == query
                    or plr.DisplayName:lower():sub(1, #query) == query then
                        if hit and hit ~= plr then
                            error(query .. " matches more than one player, type more of the name", 0)
                        end
                        hit = plr
                    end
                end
                return hit
            end

            local formation = "Grid"
            local spacing = 1   -- multiplier on the formation's stud offsets
            local customSpot = nil   -- Vector2 studs from the follow target (x right, y = +z behind), set by dragging on the map

            local height = 0   -- studs above the target while attached or orbiting

            -- ground = true for walking: you can't walk to a point in the air
            local function slotOffset(ground)
                local y = ground and 0 or height
                if customSpot then return CFrame.new(customSpot.X, y, customSpot.Y) end
                local x, z = FORMATIONS[formation](slot - 1, math.max(#BOT_ALTS, 1))
                return CFrame.new(x * spacing, y, z * spacing)
            end

            local function lockOff()
                local ctl = app.controls.toggles["Target lock"]
                if ctl and ctl.get() then ctl.set(false) end
            end

            -- other commands end the guarding but the person stays protected from our hits.
            -- only defend off (unprotect = true) or them leaving lifts it
            local function stopDefend(unprotect)
                if unprotect then table.clear(app.punchSafe) end
                if not defend.target then return end
                defend.target, defend.foe = nil, nil
                defend.token += 1
                if app.setPunchTarget then pcall(app.setPunchTarget, nil) end
                lockOff()
            end

            local function teleportNear(plr)
                local targetRoot = rootOf(plr)
                if not targetRoot then error("target has no living character") end
                stopDefend()
                stopOrbit()
                lockOff()
                local character, humanoid, root = getCharacterParts()
                leaveSeat(humanoid)
                moveTo(character, root, targetRoot.CFrame * slotOffset(true))
            end

            local commands = {}
            commands.follow = function(args, from)
                stopDefend()
                stopOrbit()
                lockOff()
                followTarget = findPlayer(args[1] or "me", from)
                    or error("no player matches " .. tostring(args[1]))
            end
            commands.stop = function()
                stopDefend()
                followTarget = nil
                stopOrbit()
                lockOff()
                local char = player.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if hum and root then
                    root.AssemblyLinearVelocity = Vector3.zero
                    hum:MoveTo(root.Position)
                end
            end
            -- orbit <player> [radius 2-50] [speed -10..10 rad/s, negative = other way]
            commands.orbit = function(args, from)
                local target = findPlayer(args[1] or "me", from)
                    or error("no player matches " .. tostring(args[1]))
                if target == player then error("can't orbit myself") end
                stopDefend()
                orbitRadius = num(args[2], 2, 50, 8)
                orbitSpeed = num(args[3], -10, 10, 1.2)
                followTarget = nil
                stopAttach()
                lockOff()
                local _, humanoid = getCharacterParts()
                leaveSeat(humanoid)
                orbitTarget = target
            end
            local function punchToggle(name, on)
                local ctl = app.controls.toggles[name]
                if not ctl then error("punch aura isn't loaded") end
                ctl.set(on)
            end
            -- punch on|off: the in-reach aura, doesn't move us
            commands.punch = function(args)
                local state = args[1] and args[1]:lower()
                if state ~= "on" and state ~= "off" then error("punch needs on/off") end
                punchToggle("Punch aura", state == "on")
            end
            -- lock <player>|nearest|off: target lock pins us to them, so it replaces follow/orbit
            commands.lock = function(args, from)
                local q = args[1] and args[1]:lower()
                if not q or q == "" then error("lock needs a player, nearest or off") end
                if not app.setPunchTarget then error("punch aura isn't loaded") end
                stopDefend()
                if q == "off" then
                    punchToggle("Target lock", false)
                    app.setPunchTarget(nil)
                    return
                end
                local mode
                if q == "nearest" then
                    mode = "nearest"
                else
                    mode = findPlayer(args[1], from) or error("no player matches " .. tostring(args[1]))
                    if mode == player or app.isBotTeam(mode) then error("won't lock onto the bot team") end
                    if app.punchSafe[mode] then error("won't lock onto someone I'm protecting, send defend off first", 0) end
                end
                followTarget = nil
                stopOrbit()
                app.setPunchTarget(mode)
                punchToggle("Target lock", true)
            end

            commands.bring = function(_, from) teleportNear(from) end
            commands["goto"] = function(args, from)
                teleportNear(findPlayer(args[1], from) or error("no player matches " .. tostring(args[1])))
            end
            commands.say = function(args) sendChat(table.concat(args, " ")) end
            commands.jump = function()
                local _, hum = getCharacterParts()
                hum.Jump = true
            end
            commands.sit = function()
                local _, hum = getCharacterParts()
                hum.Sit = true
            end
            commands.reset = function()
                local _, hum = getCharacterParts()
                hum.Health = 0
            end
            commands.rejoin = function() rejoin() end
            commands.hop = function() serverHop() end
            -- set <toggle name> on|off, any toggle row in zinware
            commands.set = function(args)
                local state = table.remove(args)
                state = state and state:lower()
                if state ~= "on" and state ~= "off" then error("set needs on/off at the end") end
                local want = table.concat(args, " "):lower()
                if SET_BLOCKED[want] then error(want .. " can't be set remotely", 0) end
                for name, ctl in pairs(app.controls.toggles) do
                    if name:lower() == want then
                        ctl.set(state == "on")
                        return
                    end
                end
                error("no toggle called " .. want)
            end

            -- defend <player|off> [radius 5-60] [near]. any order. default reacts when they lose health:
            -- the closest outsider to them gets locked. near also goes after anyone inside the radius
            local function isOutsider(plr)
                return plr ~= player and plr ~= defend.target and not app.isBotTeam(plr)
            end
            local function closestOutsider(pos, within)
                local best, bestDist = nil, within
                for _, plr in ipairs(Players:GetPlayers()) do
                    if isOutsider(plr) then
                        local r = rootOf(plr)
                        local d = r and (r.Position - pos).Magnitude
                        if d and d <= bestDist then best, bestDist = plr, d end
                    end
                end
                return best
            end
            local function engage(foe)
                defend.foe = foe
                followTarget = nil
                app.setPunchTarget(foe)
                punchToggle("Target lock", true)
            end
            local function disengage()
                defend.foe = nil
                app.setPunchTarget(nil)
                lockOff()
                followTarget = defend.target
            end
            commands.defend = function(args, from)
                local query, radius, near = nil, 15, false
                for _, a in ipairs(args) do
                    local low = a:lower()
                    if low == "off" then
                        local had = next(app.punchSafe) ~= nil
                        stopDefend(true)
                        followTarget = nil
                        return had and "Not defending, protection lifted" or "Not defending"
                    elseif low == "near" then
                        near = true
                    elseif low == "hit" then
                        near = false
                    elseif tonumber(a) then
                        radius = num(a, 5, 60, 15)
                    else
                        query = a
                    end
                end
                if not app.setPunchTarget or not app.controls.toggles["Target lock"] then
                    error("punch aura isn't loaded")
                end
                local target = findPlayer(query or "me", from) or error("no player matches " .. tostring(query))
                if target == player then error("can't defend myself") end
                stopDefend()
                stopOrbit()
                stopAttach()
                defend.target, defend.radius, defend.near = target, radius, near
                app.punchSafe[target] = true
                defend.token += 1
                local token = defend.token
                followTarget = target
                punchToggle("Punch aura", true)

                task.spawn(function()
                    local lastHum, lastHealth = nil, nil
                    while scope.alive and defend.token == token do
                        local ok, err = pcall(function()
                            if target.Parent ~= Players then
                                app.punchSafe[target] = nil
                                stopDefend()
                                followTarget = nil
                                return
                            end
                            local tRoot = rootOf(target)
                            local char = target.Character
                            local hum = char and char:FindFirstChildOfClass("Humanoid")
                            if not tRoot or not hum then
                                if defend.foe then disengage() end
                                lastHum = nil
                                return
                            end
                            -- respawned: new humanoid, new baseline
                            if hum ~= lastHum then lastHum, lastHealth = hum, hum.Health end
                            local hurt = hum.Health < lastHealth - 0.5
                            lastHealth = hum.Health

                            local foe = defend.foe
                            if foe then
                                local fRoot = foe.Parent == Players and rootOf(foe)
                                local fHum = fRoot and foe.Character:FindFirstChildOfClass("Humanoid")
                                if not fRoot or not fHum or fHum.Health <= 0
                                or (fRoot.Position - tRoot.Position).Magnitude > defend.radius * 2 then
                                    disengage()
                                    foe = nil
                                end
                            end
                            if not foe then
                                local pick = nil
                                if hurt then pick = closestOutsider(tRoot.Position, defend.radius * 1.5) end
                                if not pick and defend.near then pick = closestOutsider(tRoot.Position, defend.radius) end
                                if pick then engage(pick) end
                            elseif hurt then
                                -- someone closer may be the one hitting them now
                                local pick = closestOutsider(tRoot.Position, defend.radius * 1.5)
                                if pick and pick ~= foe then engage(pick) end
                            end
                        end)
                        if not ok then warn(LOG .. "defend: " .. tostring(err)) end
                        RunService.Heartbeat:Wait()
                    end
                end)
                return ("Defending %s, radius %g%s"):format(target.DisplayName, radius, near and ", near mode" or "")
            end

            local function panic()
                stopDefend()
                followTarget = nil
                stopOrbit()
                if app.setPunchTarget then pcall(app.setPunchTarget, nil) end
                for _, name in ipairs({ "Target lock", "Punch aura" }) do
                    local ctl = app.controls.toggles[name]
                    if ctl and ctl.get() then pcall(ctl.set, false) end
                end
                pcall(commands.stop)
            end
            commands.panic = function()
                panic()
                return "Stopped everything"
            end
            scope.onStop = panic
            -- re-execute / gui gone: the step connections outlive the gui, so drop attach and orbit now
            own(gui.Destroying:Connect(function() pcall(panic) end))

            -- spot <x> <z> [player]: attach to them at this offset. spot clear = back to the formation slot (still attached)
            commands.spot = function(args, from)
                stopDefend()
                if args[1] and args[1]:lower() == "clear" then
                    customSpot = nil
                    return "Back to formation spot"
                end
                local x, z = tonumber(args[1]), tonumber(args[2])
                if not x or not z or x ~= x or z ~= z then error("spot needs x z", 0) end
                local target = findPlayer(args[3] or "me", from)
                    or error("no player matches " .. tostring(args[3]))
                if target == player then error("can't follow myself", 0) end
                stopOrbit()
                lockOff()
                customSpot = Vector2.new(math.clamp(x, -50, 50), math.clamp(z, -50, 50))
                followTarget = nil
                local _, humanoid = getCharacterParts()
                leaveSeat(humanoid)
                attachTarget = target
                return ("Attached to %s at %.1f, %.1f"):format(target.DisplayName, customSpot.X, customSpot.Y)
            end

            -- formation <grid|line|column|wedge|ring> [spacing 0.5-3, default 1]
            commands.formation = function(args)
                local want = args[1] and args[1]:lower() or ""
                for _, name in ipairs(FORMATION_ORDER) do
                    if name:lower() == want then
                        formation = name
                        spacing = num(args[2], 0.5, 3, 1)
                        customSpot = nil
                        return ("Formation: %s x%g"):format(name, spacing)
                    end
                end
                error("formation is grid, line, column, wedge or ring", 0)
            end

            -- height <studs -10..30>: how far above the target we ride while attached or orbiting
            commands.height = function(args)
                height = num(args[1], -10, 30, 0)
                return ("Height %g"):format(height)
            end

            -- walkto <x> <z> [player]: walk to that offset from them once, no following
            commands.walkto = function(args, from)
                stopDefend()
                local x, z = tonumber(args[1]), tonumber(args[2])
                if not x or not z or x ~= x or z ~= z then error("walkto needs x z", 0) end
                local target = findPlayer(args[3] or "me", from)
                    or error("no player matches " .. tostring(args[3]))
                local targetRoot = rootOf(target) or error("target has no living character")
                stopOrbit()
                lockOff()
                followTarget = nil
                local character, humanoid, root = getCharacterParts()
                leaveSeat(humanoid)
                local goal = targetRoot.CFrame * CFrame.new(math.clamp(x, -50, 50), 0, math.clamp(z, -50, 50))
                if (goal.Position - root.Position).Magnitude > 60 then
                    moveTo(character, root, goal)
                else
                    walkGoal = goal.Position
                    humanoid:MoveTo(walkGoal)
                end
                return ("Walking to %.1f, %.1f"):format(x, z)
            end

            -- emote <name|stop> [server time to start]: everyone starts on the same frame
            commands.emote = function(args)
                local want = args[1] and args[1]:lower() or ""
                if want == "stop" then
                    stopEmote()
                    return "Emote stopped"
                end
                if not table.find(EMOTES, want) then
                    error("emote is " .. table.concat(EMOTES, ", ") .. " or stop", 0)
                end
                local character, humanoid = getCharacterParts()
                stopEmote()
                leaveSeat(humanoid)
                -- emotes refuse to start mid-move, so stand still first
                humanoid:Move(Vector3.zero)
                local root = character:FindFirstChild("HumanoidRootPart")
                if root then humanoid:MoveTo(root.Position) end

                local at = tonumber(args[2])
                local wait = at and (at - workspace:GetServerTimeNow()) or 0
                if wait > 0 and wait < 5 then task.wait(wait) end

                local animate = character:FindFirstChild("Animate")
                local playEmote = animate and animate:FindFirstChild("PlayEmote")
                if playEmote and playEmote:IsA("BindableFunction") then
                    local ok, played = pcall(playEmote.Invoke, playEmote, want)
                    if ok and played == true then
                        emoteName = want
                        return "Emote " .. want
                    end
                end
                local holder = animate and animate:FindFirstChild(want)
                local anim = holder and holder:FindFirstChildWhichIsA("Animation")
                if not anim then error("this game's avatars have no " .. want .. " emote", 0) end
                local animator = humanoid:FindFirstChildOfClass("Animator") or error("no Animator")
                local track = animator:LoadAnimation(anim)
                track.Priority = Enum.AnimationPriority.Action
                if want:sub(1, 5) == "dance" then track.Looped = true end
                track:Play(0.15)
                emoteTrack, emoteName = track, want
                return "Emote " .. want
            end

            -- what this bot reports back to the controller
            local last = { cmd = nil, ok = nil, msg = nil, at = 0 }
            local writeStatus   -- set further down

            local function currentTask()
                if not acceptCommands then return "Manual control" end
                if walkGoal then return "Walking to a spot" end
                if emoteName then return "Emote: " .. emoteName end
                if defend.target then
                    return "Defending " .. defend.target.DisplayName
                        .. (defend.foe and (", fighting " .. defend.foe.DisplayName) or "")
                end
                local guarded = next(app.punchSafe)
                local base = (attachTarget and ("Attached to " .. attachTarget.DisplayName))
                    or (orbitTarget and ("Orbiting " .. orbitTarget.DisplayName))
                    or (followTarget and ("Following " .. followTarget.DisplayName))
                if guarded and base then return base .. ", protecting " .. guarded.DisplayName end
                if attachTarget then return "Attached to " .. attachTarget.DisplayName end
                if orbitTarget then return "Orbiting " .. orbitTarget.DisplayName end
                if followTarget then return "Following " .. followTarget.DisplayName end
                local lock = app.controls.toggles["Target lock"]
                if lock and lock.get() then
                    if app.lockWaitingFF and app.lockWaitingFF() then return "Waiting out force field" end
                    return "Target lock"
                end
                local aura = app.controls.toggles["Punch aura"]
                if aura and aura.get() then return "Punch aura on" end
                return "Idle"
            end

            local function handleMessage(from, text)
                if not acceptCommands then return end
                if BOT_CONTROLLER == "" then return end
                if not from or type(text) ~= "string" or not sameName(from.Name, BOT_CONTROLLER) then return end
                if text:sub(1, #PREFIX) ~= PREFIX then return end
                local words = {}
                for w in text:sub(#PREFIX + 1):gmatch("%S+") do table.insert(words, w) end
                -- @name, or @a,b,c for several alts
                if words[1] and words[1]:sub(1, 1) == "@" then
                    local mine = false
                    for name in table.remove(words, 1):sub(2):gmatch("[^,]+") do
                        if sameName(name, player.Name) then mine = true end
                    end
                    if not mine then return end
                end
                local cmd = table.remove(words, 1)
                if cmd and cmd:lower() ~= "say" then
                    for i, w in ipairs(words) do words[i] = decodeNumber(w) end
                end
                local handler = cmd and commands[cmd:lower()]
                if not handler then return end
                task.spawn(function()
                    local ok, err = pcall(handler, words, from)
                    if not ok then warn(LOG .. "bot " .. cmd .. ": " .. tostring(err)) end
                    local msg = err ~= nil and tostring(err):gsub("^.-:%d+: ", "") or nil
                    last.cmd, last.ok, last.at = cmd:lower(), ok, DateTime.now().UnixTimestampMillis
                    last.msg = (not ok or type(err) == "string") and msg or nil
                    if ok and type(err) == "string" then
                        status.Text = err
                    else
                        status.Text = (ok and "Last command: " or "Failed: ") .. cmd .. (ok and "" or (" (" .. msg .. ")"))
                    end
                    if writeStatus then writeStatus() end
                end)
            end

            if usesTextChat() then
                own(TextChatService.MessageReceived:Connect(function(msg)
                    local src = msg.TextSource
                    if src then handleMessage(Players:GetPlayerByUserId(src.UserId), msg.Text) end
                end))
            else
                local events = ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
                local filtered = events and events:FindFirstChild("OnMessageDoneFiltering")
                if filtered then
                    own(filtered.OnClientEvent:Connect(function(data)
                        if type(data) ~= "table" then return end
                        local from = type(data.SpeakerUserId) == "number"
                            and Players:GetPlayerByUserId(data.SpeakerUserId)
                            or (type(data.FromSpeaker) == "string" and playerNamed(data.FromSpeaker))
                            or nil
                        handleMessage(from, data.Message)
                    end))
                else
                    warn(LOG .. "bots: couldn't find a chat to listen on")
                end
            end

            -- local file channel: the controller on this PC writes commands to
            -- BOT_CMD_FILE, we poll it. only takes entries meant for our server
            if type(readfile) == "function" and type(isfile) == "function" then
                task.spawn(function()
                    -- nil until the first good read so old commands get skipped.
                    -- bad reads (half written file) don't touch it
                    local lastId = nil
                    while scope.alive and gui.Parent do
                        local ok, data = pcall(function()
                            if not isfile(BOT_CMD_FILE) then return false end
                            return HttpService:JSONDecode(readfile(BOT_CMD_FILE))
                        end)
                        if ok and data == false then
                            lastId = lastId or 0
                        elseif ok and type(data) == "table" and type(data.queue) == "table" then
                            local ctlPlr = BOT_CONTROLLER ~= "" and playerNamed(BOT_CONTROLLER) or nil
                            local nowMs = DateTime.now().UnixTimestampMillis
                            local maxId = lastId or 0
                            for _, e in ipairs(data.queue) do
                                if type(e) == "table" and type(e.id) == "number" and e.id == e.id
                                and e.id <= nowMs + CMD_MAX_SKEW_MS then
                                    if lastId and e.id > lastId
                                    and e.job == game.JobId
                                    and type(e.text) == "string"
                                    and ctlPlr and e.from == ctlPlr.UserId
                                    and nowMs - e.id <= CMD_MAX_AGE_MS then
                                        handleMessage(ctlPlr, e.text)
                                    end
                                    if e.id > maxId then maxId = e.id end
                                end
                            end
                            lastId = maxId
                        end
                        -- every frame: a command lands on the next frame after the controller writes it
                        RunService.Heartbeat:Wait()
                    end
                end)
            end

            -- walk after the follow target, snap over if they get far away
            task.spawn(function()
                while scope.alive and gui.Parent do
                    RunService.Heartbeat:Wait()
                    if followTarget and followTarget.Parent ~= Players then followTarget = nil end
                    local targetRoot = followTarget and rootOf(followTarget)
                    local char = player.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    local root = char and char:FindFirstChild("HumanoidRootPart")
                    if walkGoal and root and (root.Position - walkGoal).Magnitude < 3 then walkGoal = nil end
                    if targetRoot and hum and root and hum.Health > 0 then
                        local goal = targetRoot.CFrame * slotOffset(true)
                        local flat = goal.Position - root.Position
                        local dist = Vector3.new(flat.X, 0, flat.Z).Magnitude
                        if dist > 60 then
                            moveTo(char, root, goal)
                        elseif dist > 2 then
                            hum:MoveTo(goal.Position)
                        end
                    end
                end
            end)

            local WALK_TRACKS = { walk = true, run = true, walkanim = true, runanim = true }

            local function stopWalkAnims(hum)
                local animator = hum:FindFirstChildOfClass("Animator")
                if not animator then return end
                for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
                    local n = track.Name:lower()
                    local animName = track.Animation and track.Animation.Name:lower() or ""
                    if WALK_TRACKS[n] or WALK_TRACKS[animName] then track:Stop(0.1) end
                end
            end

            -- living parts for a pinned step, or nil (dead or respawning: drop the sync until we're back)
            local function pinnedParts(target)
                local targetRoot = rootOf(target)
                local char = player.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if not targetRoot or not hum or not root or hum.Health <= 0 then
                    if repSync.root then clearRepSync() end
                    return nil
                end
                return targetRoot, char, hum, root
            end

            -- circle the target, slots spread evenly round the ring, always facing in
            local function orbitStep()
                if not orbitTarget then return end
                if orbitTarget.Parent ~= Players then
                    stopOrbit()
                    return
                end
                local targetRoot, char, hum, root = pinnedParts(orbitTarget)
                if not targetRoot then return end
                app.holdCollision("orbit", true)
                app.ghostParts(char)

                local phase = (slot - 1) / math.max(#BOT_ALTS, 1) * math.pi * 2
                local angle = workspace:GetServerTimeNow() * orbitSpeed + phase
                local center = targetRoot.Position
                local pos = center + Vector3.new(math.cos(angle) * orbitRadius, height, math.sin(angle) * orbitRadius)

                root.CFrame = CFrame.lookAt(pos, Vector3.new(center.X, pos.Y, center.Z))
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
                hum:Move(Vector3.zero)
                stopWalkAnims(hum)
                applyRepSync(root, targetRoot)
            end

            -- ride along at slotOffset() from the target instead of walking. collision is held
            -- off so we never shove them
            local function attachStep()
                if not attachTarget then return end
                if attachTarget.Parent ~= Players then
                    stopAttach()
                    return
                end
                local targetRoot, char, hum, root = pinnedParts(attachTarget)
                if not targetRoot then return end

                if hum.SeatPart then hum.Sit = false end
                app.holdCollision("attach", true)
                app.ghostParts(char)
                root.CFrame = targetRoot.CFrame * slotOffset()
                root.AssemblyLinearVelocity = targetRoot.AssemblyLinearVelocity
                root.AssemblyAngularVelocity = Vector3.zero
                hum:Move(Vector3.zero)
                stopWalkAnims(hum)
                applyRepSync(root, targetRoot)
            end

            local function stepSignal(name, fallback)
                local ok, ev = pcall(function() return RunService[name] end)
                return ok and ev or fallback
            end
            for _, step in ipairs({ orbitStep, attachStep }) do
                own(stepSignal("PreSimulation", RunService.Stepped):Connect(step))
                own(stepSignal("PostSimulation", RunService.Heartbeat):Connect(step))
            end

            local box = section(roleHolder, "Bot", 1)
            local intro = bodyText(box, "", 1)
            scope.onSlot = function()
                intro.Text = ("Bot #%d, taking commands from %s.")
                    :format(slot, BOT_CONTROLLER)
            end
            scope.onSlot()
            status = bodyText(box, "Waiting for a command", 2)
            status.TextColor3 = White

            local controls = section(roleHolder, "Controls", 2)
            toggleRow(controls, "Accept commands", true, 1, function(on)
                acceptCommands = on
                if not on then
                    panic()
                    status.Text = "Ignoring commands, you have control"
                else
                    status.Text = "Waiting for a command"
                end
            end)
            buttonRow(controls, "Stop everything", "Stop", 2, function()
                panic()
                status.Text = "Stopped from this panel"
            end)

            -- controller left, stop everything
            own(Players.PlayerRemoving:Connect(function(plr)
                app.punchSafe[plr] = nil
                if BOT_CONTROLLER ~= "" and sameName(plr.Name, BOT_CONTROLLER) then
                    panic()
                    status.Text = "Controller left, stopped everything"
                end
            end))

            -- anti afk: answer Idled with a VirtualUser click. doesn't touch the character
            local VirtualUser = game:GetService("VirtualUser")
            local antiAfk = true
            local nudges = 0
            local afkStatus

            local function nudge()
                local ok, err = pcall(function()
                    VirtualUser:CaptureController()
                    VirtualUser:ClickButton2(Vector2.zero)
                end)
                if ok then
                    nudges += 1
                    afkStatus.Text = ("Kept alive %d time%s"):format(nudges, nudges == 1 and "" or "s")
                else
                    afkStatus.Text = "Input failed, check console (F9)"
                    warn(LOG .. "anti afk nudge failed: " .. tostring(err))
                end
            end

            own(player.Idled:Connect(function()
                if antiAfk then nudge() end
            end))

            local afkBox = section(roleHolder, "Anti AFK", 3)
            toggleRow(afkBox, "Anti AFK", true, 1, function(on) antiAfk = on end)
            afkStatus = bodyText(afkBox, "Waiting, Roblox hasn't flagged us idle yet", 2)

            -- bots always run on low graphics, no switch. put back only on role change or unload
            local lowGfx = app.makeLowGraphics()
            table.insert(scope.cleanup, lowGfx.stop)
            own(gui.Destroying:Connect(lowGfx.stop))
            lowGfx.setLow(true)
            local perfBox = section(roleHolder, "Performance", 4)
            bodyText(perfBox, "Low graphics is always on for bots: materials, shadows, textures and effects are stripped on this client only.", 1)
            toggleRow(perfBox, "Disable 3D rendering", false, 2, lowGfx.set3dOff)
            bodyText(perfBox, "Stops drawing the world completely for the least lag, the bot still moves and takes commands.", 3)

            -- frame rate for the status file, smoothed
            local fps = 60
            own(RunService.RenderStepped:Connect(function(dt)
                if dt > 0 then fps += (1 / dt - fps) * 0.05 end
            end))

            -- heartbeat to the controller: once a second, and right after every command
            if type(writefile) == "function" then
                local statusFile = NAMES.botStatus(player.Name)
                writeStatus = function()
                    if not scope.alive then return end
                    local char = player.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    local hp = (hum and hum.MaxHealth > 0) and math.clamp(hum.Health / hum.MaxHealth, 0, 1) or 0
                    local ok, err = pcall(writefile, statusFile, HttpService:JSONEncode({
                        t = DateTime.now().UnixTimestampMillis,
                        job = game.JobId,
                        slot = slot,
                        task = currentTask(),
                        accept = acceptCommands,
                        formation = formation,
                        spacing = spacing,
                        height = height,
                        spot = customSpot and { x = customSpot.X, z = customSpot.Y } or nil,
                        orbit = orbitTarget and { target = orbitTarget.Name, r = orbitRadius } or nil,
                        ping = (function()
                            local okP, v = pcall(function() return player:GetNetworkPing() end)
                            return okP and type(v) == "number" and math.floor(v * 1000 + 0.5) or nil
                        end)(),
                        fps = math.floor(fps + 0.5),
                        hp = hp,
                        cmd = last.cmd,
                        ok = last.ok,
                        msg = last.msg,
                        at = last.at,
                    }))
                    if not ok then warn(LOG .. "bot status write failed: " .. tostring(err)) end
                end
                task.spawn(function()
                    while scope.alive and gui.Parent do
                        writeStatus()
                        task.wait(1)
                    end
                end)
            end
        end

        -- formation window, docked next to main while Bots is open. +z = behind, same as FORMATIONS
        local function buildFormationPanel(scope, api)
            local W, H, TAB_W, GAP = 440, app.mainFullSize.Y.Offset, 34, 8
            local PAD = 10
            local MAP_X, MAP_Y, MAP_W, MAP_H = PAD, 40, 272, 262
            local MAP_TOP = 16
            local SIDE_X, SIDE_W = MAP_X + MAP_W + 10, W - 4 - (MAP_X + MAP_W + 10) - PAD
            local TOOL_Y = MAP_Y + MAP_H + 8
            local FOOT_Y = TOOL_Y + 32
            local IN_POS = 2.5                 -- studs off slot that still counts; follow stops walking inside 2
            local FAR = 60                     -- live boxes past this don't drive auto fit
            local SP_MIN, SP_MAX, SP_STEP = 0.5, 3, 0.25
            local H_MIN, H_MAX = -10, 30
            local GRID_STEPS = { 1, 2, 5, 10, 20, 50 }
            local TRAIL_LEN, TRAIL_EVERY = 14, 0.12

            -- camera: behind and above the focus point, tipped down. FOCAL = DIST so one world px
            -- at the focus is one screen px
            local PITCH = math.rad(40)
            local SIN_P, COS_P = math.sin(PITCH), math.cos(PITCH)
            local DIST = 420
            local FOCAL = DIST
            local CX0, CY0 = MAP_W / 2, MAP_TOP + (MAP_H - MAP_TOP) * 0.52

            local view = {
                live = true, auto = true, pps = 9, panX = 0, panZ = 0,
                picked = nil, shown = "Grid", spacing = 1, sentSpacing = 1,
                height = 0, sentHeight = 0, gridStep = 2,
            }
            local state = {
                collapsed = app.formationCollapsed == true, side = "right", open = false,
                hovered = nil, drag = nil, trayDrag = nil, boxPressAt = 0, footNote = nil,
                statusClock = 1, labelClock = 1, loop = nil, anyAttached = false,
            }
            local entries = {}
            local orbitRadii = {}

            local function round(parent)
                return make("UICorner", { CornerRadius = UDim.new(1, 0) }, parent)
            end
            local function fmtNum(v)
                return (("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", ""))
            end

            -- world studs -> map px and a size factor, nil when behind the camera
            local function project(x, y, z)
                local X = (x - view.panX) * view.pps
                local Y = y * view.pps
                local Z = (z - view.panZ) * view.pps
                local depth = DIST - Y * SIN_P - Z * COS_P
                if depth < 40 then return nil end
                local up = Y * COS_P - Z * SIN_P
                return CX0 + FOCAL * X / depth, CY0 - FOCAL * up / depth, DIST / depth
            end

            -- map px -> studs on the plane at height h. nil above the horizon
            local function unproject(sx, sy, h)
                local dx = sx - CX0
                local dy = -FOCAL * SIN_P - (sy - CY0) * COS_P
                local dz = -FOCAL * COS_P + (sy - CY0) * SIN_P
                if dy > -1e-3 then return nil end
                local t = ((h or 0) * view.pps - DIST * SIN_P) / dy
                if t <= 0 then return nil end
                return t * dx / view.pps + view.panX, (DIST * COS_P + t * dz) / view.pps + view.panZ
            end

            local function snap(v, lo, hi)
                return math.clamp(math.floor(v * 2 + 0.5) / 2, lo, hi)
            end

            local function setLink(f, ax, ay, bx, by)
                local dx, dy = bx - ax, by - ay
                f.Position = UDim2.fromOffset((ax + bx) / 2, (ay + by) / 2)
                f.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), f.Size.Y.Offset)
                f.Rotation = math.deg(math.atan2(dy, dx))
            end

            local function slotPos(name, i, n)
                local x, z = FORMATIONS[name](i - 1, n)
                return x * view.spacing, z * view.spacing
            end

            -- frame
            local dock = make("Frame", {
                Name = "FormationDock",
                Size = UDim2.fromOffset(state.collapsed and TAB_W or W, H),
                BackgroundTransparency = 1,
                ClipsDescendants = true,
                Visible = false,
            }, gui)
            local dockScale = make("UIScale", { Scale = uiScale.Scale }, dock)
            table.insert(scope.cleanup, function() dock:Destroy() end)

            local slide = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, dock)
            local panel = make("Frame", {
                Position = UDim2.fromOffset(2, 2),
                Size = UDim2.new(1, -4, 1, -4),
                BackgroundColor3 = Dark,
                BackgroundTransparency = 0.1,
                BorderSizePixel = 0,
            }, slide)
            corner(panel, 16)
            make("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 175)),
            }, panel)
            local edgeGrad = make("UIGradient", {
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0,    Purple),
                    ColorSequenceKeypoint.new(0.35, Pink),
                    ColorSequenceKeypoint.new(0.5,  White),
                    ColorSequenceKeypoint.new(0.65, Color3.fromRGB(135, 165, 255)),
                    ColorSequenceKeypoint.new(1,    Purple),
                }),
            }, stroke(panel, 0.1, 2))
            TweenService:Create(edgeGrad,
                TweenInfo.new(6, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
                { Rotation = 360 }):Play()

            -- collapsed: a slim tab
            local tabStrip = make("TextButton", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Text = "",
                AutoButtonColor = false,
                Visible = state.collapsed,
            }, panel)
            local stripChevron = app.chevronIcon(tabStrip, White, 0.5, 0)
            stripChevron.AnchorPoint = Vector2.new(0.5, 0)
            stripChevron.Position = UDim2.new(0.5, 0, 0, 14)
            label(tabStrip, {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(200, 16),
                Rotation = 90,
                Text = "FORMATION",
                TextColor3 = Muted,
                TextSize = 11,
                Font = Enum.Font.GothamBlack,
                TextXAlignment = Enum.TextXAlignment.Center,
                TextWrapped = false,
            })

            local body = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = not state.collapsed }, panel)

            -- header, same pill + title as every zinware page
            local pill = make("Frame", {
                Position = UDim2.fromOffset(PAD, 13),
                Size = UDim2.fromOffset(4, 18),
                BackgroundColor3 = White,
                BorderSizePixel = 0,
            }, body)
            corner(pill, 2)
            make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Pink, Purple) }, pill)
            local headTitle = label(body, {
                Position = UDim2.fromOffset(PAD + 12, 10),
                Size = UDim2.fromOffset(150, 24),
                Text = "FORMATION",
                TextSize = 16,
                Font = Enum.Font.GothamBlack,
                TextWrapped = false,
            })
            make("UIGradient", { Color = ColorSequence.new(White, Color3.fromRGB(205, 160, 255)) }, headTitle)
            local onlineText = label(body, {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -(PAD + 32), 0, 16),
                Size = UDim2.fromOffset(120, 12),
                Text = "",
                TextColor3 = Muted,
                TextSize = 10,
                Font = Enum.Font.GothamBold,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextWrapped = false,
            })
            local collapseBtn = make("TextButton", {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -PAD, 0, 10),
                Size = UDim2.fromOffset(24, 24),
                BackgroundColor3 = Purple,
                BackgroundTransparency = 0.35,
                Text = "",
                AutoButtonColor = false,
            }, body)
            corner(collapseBtn, 7)
            hoverFade(collapseBtn)
            local collapseChevron = app.chevronIcon(collapseBtn, White, 0.5, 0)

            -- map
            local map = make("Frame", {
                Position = UDim2.fromOffset(MAP_X, MAP_Y),
                Size = UDim2.fromOffset(MAP_W, MAP_H),
                BackgroundColor3 = Color3.fromRGB(10, 5, 20),
                BackgroundTransparency = 0.05,
                BorderSizePixel = 0,
                ClipsDescendants = true,
                Active = true,
            }, body)
            corner(map, 12)
            stroke(map, 0.55, 1)
            -- a little haze toward the horizon
            make("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.fromRGB(150, 120, 200), Color3.new(1, 1, 1)),
            }, map)
            local function layer(z)
                return make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z }, map)
            end
            local gridLayer, linkLayer = layer(1), layer(2)
            local slotLayer, liveLayer, overlay = layer(3), layer(4), layer(5)

            label(overlay, {
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.new(0.5, 0, 0, 3),
                Size = UDim2.fromOffset(60, 12),
                Text = "FRONT",
                TextColor3 = Pink,
                TextSize = 9,
                Font = Enum.Font.GothamBlack,
                TextXAlignment = Enum.TextXAlignment.Center,
                TextWrapped = false,
            })
            local viewName = label(overlay, {
                Position = UDim2.fromOffset(8, 3),
                Size = UDim2.fromOffset(100, 12),
                Text = "",
                TextColor3 = Muted,
                TextSize = 9,
                Font = Enum.Font.GothamBlack,
                TextWrapped = false,
            })
            local modeText = label(overlay, {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -8, 0, 3),
                Size = UDim2.fromOffset(70, 12),
                Text = "",
                TextColor3 = Muted,
                TextSize = 9,
                Font = Enum.Font.GothamBlack,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextWrapped = false,
            })
            local gridText = label(overlay, {
                Position = UDim2.new(0, 8, 1, -16),
                Size = UDim2.fromOffset(80, 12),
                Text = "",
                TextColor3 = Muted,
                TextSize = 9,
                Font = Enum.Font.Code,
                TextWrapped = false,
            })
            local emptyText = label(overlay, {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.8),
                Size = UDim2.new(1, -20, 0, 14),
                Text = "No alts yet, add one on the right",
                TextColor3 = Muted,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Center,
                TextWrapped = false,
                Visible = false,
            })
            local dragText = label(overlay, {
                AnchorPoint = Vector2.new(0.5, 1),
                Size = UDim2.fromOffset(110, 12),
                Text = "",
                TextSize = 10,
                Font = Enum.Font.Code,
                TextStrokeColor3 = Dark,
                TextStrokeTransparency = 0.2,
                TextXAlignment = Enum.TextXAlignment.Center,
                TextWrapped = false,
                Visible = false,
                ZIndex = 9,
            })

            -- rounded square with a Roblox headshot inside
            local function avatarBox(parent, size, z, bg)
                local box = make("TextButton", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Size = UDim2.fromOffset(size, size),
                    BackgroundColor3 = bg or Dark,
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = z,
                }, parent)
                corner(box, 5)
                local ring = make("UIStroke", {
                    Color = Grey, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
                }, box)
                local face = make("ImageLabel", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(0.5, 0.5),
                    Size = UDim2.new(1, -4, 1, -4),
                    BackgroundTransparency = 1,
                    Image = "",
                }, box)
                corner(face, 3)
                return box, ring, face
            end
            local function numberBadge(parent, i)
                local badge = make("TextLabel", {
                    AnchorPoint = Vector2.new(1, 1),
                    Position = UDim2.new(1, 4, 1, 4),
                    Size = UDim2.fromOffset(12, 12),
                    BackgroundColor3 = Purple,
                    Text = tostring(i),
                    TextColor3 = White,
                    TextSize = 8,
                    Font = Enum.Font.GothamBlack,
                    ZIndex = 2,
                }, parent)
                corner(badge, 3)
                make("UIStroke", { Color = Dark, Thickness = 1 }, badge)
                return badge
            end
            local function lineFrame(parent, color, thickness)
                return make("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Size = UDim2.fromOffset(1, thickness or 1),
                    BackgroundColor3 = color,
                    BorderSizePixel = 0,
                    Visible = false,
                }, parent)
            end

            local you, youRing, youFace = avatarBox(slotLayer, 26, 6, Pink)
            youRing.Color = Pink
            youRing.Thickness = 2.5
            app.loadThumb(player.UserId, youFace)
            local youArrow = app.chevronIcon(you, Pink, 0.5, 0)
            youArrow.AnchorPoint = Vector2.new(0.5, 1)
            youArrow.Position = UDim2.new(0.5, 0, 0, -2)
            youArrow.Rotation = 180

            -- hover card
            local tip = make("Frame", {
                Size = UDim2.fromOffset(156, 64),
                BackgroundColor3 = Dark,
                BackgroundTransparency = 0.05,
                BorderSizePixel = 0,
                Visible = false,
                ZIndex = 10,
            }, overlay)
            corner(tip, 8)
            stroke(tip, 0.4, 1)
            local tipName = label(tip, {
                Position = UDim2.fromOffset(8, 5), Size = UDim2.new(1, -76, 0, 14), Text = "",
                TextSize = 12, Font = Enum.Font.GothamBold, TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            local tipPill = label(tip, {
                AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 7),
                Size = UDim2.fromOffset(66, 10), Text = "", TextSize = 8, Font = Enum.Font.GothamBlack,
                TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false,
            })
            local tipTask = label(tip, {
                Position = UDim2.fromOffset(8, 21), Size = UDim2.new(1, -16, 0, 12), Text = "",
                TextColor3 = Muted, TextSize = 10, TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            local tipInfo = label(tip, {
                Position = UDim2.fromOffset(8, 35), Size = UDim2.new(1, -16, 0, 12), Text = "",
                TextSize = 10, Font = Enum.Font.Code, TextWrapped = false,
            })
            local tipHpBack = make("Frame", {
                Position = UDim2.new(0, 8, 1, -10), Size = UDim2.new(1, -16, 0, 3),
                BackgroundColor3 = PanelCol, BorderSizePixel = 0,
            }, tip)
            local tipHp = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Green, BorderSizePixel = 0 }, tipHpBack)

            -- toolbar under the map
            local modeSeg = make("Frame", {
                Position = UDim2.fromOffset(MAP_X, TOOL_Y),
                Size = UDim2.fromOffset(96, 24),
                BackgroundColor3 = PanelCol,
                BackgroundTransparency = 0.5,
                BorderSizePixel = 0,
            }, body)
            corner(modeSeg, 7)
            local function segButton(text, xScale, xOffset)
                local b = make("TextButton", {
                    Size = UDim2.new(0.5, -3, 1, -4),
                    Position = UDim2.new(xScale, xOffset, 0, 2),
                    BackgroundColor3 = Purple,
                    BackgroundTransparency = 1,
                    Text = text,
                    TextColor3 = Muted,
                    TextSize = 11,
                    Font = Enum.Font.GothamBold,
                    AutoButtonColor = false,
                }, modeSeg)
                corner(b, 6)
                return b
            end
            local liveBtn = segButton("Live", 0, 2)
            local planBtn = segButton("Plan", 0.5, 1)
            local centerLabel = label(body, {
                Position = UDim2.fromOffset(MAP_X + 102, TOOL_Y),
                Size = UDim2.fromOffset(MAP_W - 102 - 94, 24),
                Text = "",
                TextColor3 = Muted,
                TextSize = 10,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            local function toolButton(text, x, width)
                local b = make("TextButton", {
                    Position = UDim2.fromOffset(x, TOOL_Y),
                    Size = UDim2.fromOffset(width, 24),
                    BackgroundColor3 = Purple,
                    BackgroundTransparency = 0.55,
                    Text = text,
                    TextColor3 = White,
                    TextSize = 13,
                    Font = Enum.Font.GothamBold,
                    AutoButtonColor = false,
                }, body)
                corner(b, 7)
                return b
            end
            local minusBtn = toolButton("-", MAP_X + MAP_W - 90, 24)
            local plusBtn = toolButton("+", MAP_X + MAP_W - 62, 24)
            local fitBtn = toolButton("Fit", MAP_X + MAP_W - 34, 34)
            hoverFade(minusBtn)
            hoverFade(plusBtn)

            local footText = label(body, {
                Position = UDim2.fromOffset(MAP_X, FOOT_Y),
                Size = UDim2.fromOffset(MAP_W, 12),
                Text = "",
                TextColor3 = Muted,
                TextSize = 10,
                Font = Enum.Font.GothamSemibold,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            local footBack = make("Frame", {
                Position = UDim2.fromOffset(MAP_X, FOOT_Y + 16),
                Size = UDim2.fromOffset(MAP_W, 3),
                BackgroundColor3 = PanelCol,
                BorderSizePixel = 0,
            }, body)
            corner(footBack, 2)
            local footFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Green, BorderSizePixel = 0 }, footBack)
            corner(footFill, 2)

            -- side column
            local function sideLabel(y, text)
                return label(body, {
                    Position = UDim2.fromOffset(SIDE_X, y),
                    Size = UDim2.fromOffset(SIDE_W, 12),
                    Text = text,
                    TextColor3 = Muted,
                    TextSize = 9,
                    Font = Enum.Font.GothamBlack,
                    TextWrapped = false,
                })
            end
            local function sideButton(text, x, y, w, h)
                local b = make("TextButton", {
                    Position = UDim2.fromOffset(x, y),
                    Size = UDim2.fromOffset(w, h or 24),
                    BackgroundColor3 = Purple,
                    BackgroundTransparency = 0.35,
                    Text = text,
                    TextColor3 = White,
                    TextSize = 12,
                    Font = Enum.Font.GothamBold,
                    AutoButtonColor = false,
                }, body)
                corner(b, 7)
                hoverFade(b)
                return b
            end
            local function sideBox(x, y, w, placeholder)
                local tb = make("TextBox", {
                    Position = UDim2.fromOffset(x, y),
                    Size = UDim2.fromOffset(w, 24),
                    BackgroundColor3 = PanelCol,
                    BackgroundTransparency = 0.4,
                    BorderSizePixel = 0,
                    Text = "",
                    PlaceholderText = placeholder,
                    PlaceholderColor3 = Muted,
                    TextColor3 = White,
                    TextSize = 12,
                    Font = Enum.Font.Gotham,
                    ClearTextOnFocus = false,
                }, body)
                corner(tb, 7)
                stroke(tb, 0.75, 1)
                return tb
            end

            sideLabel(MAP_Y, "DRAG BOTS IN")
            local tray = make("ScrollingFrame", {
                Position = UDim2.fromOffset(SIDE_X, MAP_Y + 16),
                Size = UDim2.fromOffset(SIDE_W, 120),
                BackgroundColor3 = PanelCol,
                BackgroundTransparency = 0.6,
                BorderSizePixel = 0,
                ScrollBarThickness = 3,
                ScrollBarImageColor3 = Purple,
                CanvasSize = UDim2.new(),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
            }, body)
            corner(tray, 8)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6),
                PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
            }, tray)
            make("UIGridLayout", {
                CellSize = UDim2.fromOffset(36, 50),
                CellPadding = UDim2.fromOffset(5, 4),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }, tray)

            local addBox = sideBox(SIDE_X, MAP_Y + 144, SIDE_W - 30, "add bot name")
            local addBtn = sideButton("+", SIDE_X + SIDE_W - 26, MAP_Y + 144, 26)

            sideLabel(MAP_Y + 178, "HEIGHT")
            local heightMinus = sideButton("-", SIDE_X, MAP_Y + 192, 26)
            local heightBox = sideBox(SIDE_X + 30, MAP_Y + 192, SIDE_W - 60, "0")
            heightBox.TextXAlignment = Enum.TextXAlignment.Center
            local heightPlus = sideButton("+", SIDE_X + SIDE_W - 26, MAP_Y + 192, 26)

            sideLabel(MAP_Y + 226, "SPACING")
            local spValue = label(body, {
                Position = UDim2.fromOffset(SIDE_X, MAP_Y + 226),
                Size = UDim2.fromOffset(SIDE_W, 12),
                Text = "",
                TextSize = 10,
                Font = Enum.Font.GothamBold,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextWrapped = false,
            })
            local spHit = make("TextButton", {
                Position = UDim2.fromOffset(SIDE_X, MAP_Y + 240),
                Size = UDim2.fromOffset(SIDE_W, 16),
                BackgroundTransparency = 1,
                Text = "",
                AutoButtonColor = false,
            }, body)
            local spBar = make("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.fromScale(0, 0.5),
                Size = UDim2.new(1, 0, 0, 4),
                BackgroundColor3 = PanelCol,
                BorderSizePixel = 0,
            }, spHit)
            corner(spBar, 2)
            local spFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = White, BorderSizePixel = 0 }, spBar)
            corner(spFill, 2)
            make("UIGradient", { Color = ColorSequence.new(Purple, Pink) }, spFill)
            local spKnob = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0, 0.5),
                Size = UDim2.fromOffset(12, 12),
                BackgroundColor3 = White,
                BorderSizePixel = 0,
                ZIndex = 2,
            }, spBar)
            round(spKnob)
            make("UIStroke", { Color = Purple, Thickness = 2 }, spKnob)

            local enableBtn = sideButton("ENABLE", SIDE_X, MAP_Y + 268, SIDE_W, 34)
            enableBtn.Font = Enum.Font.GothamBlack
            enableBtn.TextSize = 13
            label(body, {
                Position = UDim2.fromOffset(SIDE_X, MAP_Y + 308),
                Size = UDim2.fromOffset(SIDE_W, 40),
                Text = "click a bot to pick it, drag it to place it. height works while attached or orbiting",
                TextColor3 = Muted,
                TextSize = 10,
                TextYAlignment = Enum.TextYAlignment.Top,
            })

            -- pooled drawing
            local linePool, lineUsed = {}, 0
            local function nextLine()
                lineUsed += 1
                local f = linePool[lineUsed]
                if not f then
                    f = lineFrame(gridLayer, White, 1)
                    linePool[lineUsed] = f
                end
                f.Visible = true
                return f
            end

            local function drawGrid()
                lineUsed = 0
                local stepS = GRID_STEPS[#GRID_STEPS]
                for _, s in ipairs(GRID_STEPS) do
                    if s * view.pps >= 16 then
                        stepS = s
                        break
                    end
                end
                view.gridStep = stepS
                -- the ground the map can see: unproject its corners
                local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
                for _, c in ipairs({ { 0, MAP_TOP }, { MAP_W, MAP_TOP }, { 0, MAP_H }, { MAP_W, MAP_H } }) do
                    local wx, wz = unproject(c[1], c[2], 0)
                    if wx then
                        minX, maxX = math.min(minX, wx), math.max(maxX, wx)
                        minZ, maxZ = math.min(minZ, wz), math.max(maxZ, wz)
                    end
                end
                if minX == math.huge then return end
                local function seg(x0, z0, x1, z1, axis, major)
                    local ax, ay = project(x0, 0, z0)
                    local bx, by = project(x1, 0, z1)
                    if not ax or not bx then return end
                    local f = nextLine()
                    setLink(f, ax, ay, bx, by)
                    f.BackgroundColor3 = axis and Purple or White
                    f.BackgroundTransparency = axis and 0.25 or (major and 0.72 or 0.86)
                end
                local count = 0
                for k = math.ceil(minX / stepS), math.floor(maxX / stepS) do
                    count += 1
                    if count > 40 then break end
                    seg(k * stepS, minZ, k * stepS, maxZ, k == 0, k % 5 == 0)
                end
                count = 0
                for k = math.ceil(minZ / stepS), math.floor(maxZ / stepS) do
                    count += 1
                    if count > 40 then break end
                    seg(minX, k * stepS, maxX, k * stepS, k == 0, k % 5 == 0)
                end
                for i = lineUsed + 1, #linePool do linePool[i].Visible = false end
                gridText.Text = ("grid %d st"):format(stepS)
            end

            -- orbit rings as polylines on the ground
            local ORBIT_SEGS = 28
            local orbitLines = {}
            for k = 1, 3 * ORBIT_SEGS do orbitLines[k] = lineFrame(linkLayer, Cyan, 2) end
            local function drawOrbits(centerRoot)
                local used = 0
                if view.live and centerRoot then
                    for _, r in ipairs(orbitRadii) do
                        local px, py
                        for k = 0, ORBIT_SEGS do
                            local a = k / ORBIT_SEGS * math.pi * 2
                            local sx, sy = project(math.cos(a) * r, view.height, math.sin(a) * r)
                            if sx and px then
                                used += 1
                                setLink(orbitLines[used], px, py, sx, sy)
                                orbitLines[used].Visible = true
                            end
                            px, py = sx, sy
                        end
                    end
                end
                for k = used + 1, #orbitLines do orbitLines[k].Visible = false end
            end

            local drawn = nil
            local function redraw(force)
                if not force and drawn and math.abs(drawn.pps - view.pps) < 0.002
                and math.abs(drawn.x - view.panX) < 0.005 and math.abs(drawn.z - view.panZ) < 0.005 then
                    return
                end
                drawn = { pps = view.pps, x = view.panX, z = view.panZ }
                drawGrid()
                local yx, yy = project(0, 0, 0)
                if yx then you.Position = UDim2.fromOffset(yx, yy) end
            end

            local function zoomAt(factor, lx, ly)
                lx, ly = lx or CX0, ly or CY0
                local bx, bz = unproject(lx, ly, 0)
                view.pps = math.clamp(view.pps * factor, 1.5, 40)
                local ax, az = unproject(lx, ly, 0)
                if bx and ax then
                    view.panX += bx - ax
                    view.panZ += bz - az
                end
                view.auto = false
            end

            -- painting helpers
            local function paintTools()
                for btn, on in pairs({ [liveBtn] = view.live, [planBtn] = not view.live }) do
                    btn.BackgroundTransparency = on and 0.2 or 1
                    btn.TextColor3 = on and White or Muted
                end
                fitBtn.BackgroundTransparency = view.auto and 0.2 or 0.6
                fitBtn.TextColor3 = view.auto and White or Muted
                modeText.Text = view.live and "LIVE" or "PLAN"
                modeText.TextColor3 = view.live and Green or Muted
            end

            local function renderSpacing()
                local a = (view.spacing - SP_MIN) / (SP_MAX - SP_MIN)
                spFill.Size = UDim2.fromScale(a, 1)
                spKnob.Position = UDim2.fromScale(a, 0.5)
                spValue.Text = "x" .. fmtNum(view.spacing)
                spValue.TextColor3 = view.spacing == view.sentSpacing and White or Amber
            end

            local function renderHeight()
                if not heightBox:IsFocused() then heightBox.Text = fmtNum(view.height) end
                heightBox.TextColor3 = view.height == view.sentHeight and White or Amber
            end

            local function sendFormation(name)
                for _, e in ipairs(entries) do
                    if api.isTargeted(e.name) then
                        e.spot = nil
                        e.pendingAt = os.clock()
                    end
                end
                view.picked = name
                view.shown = name
                view.sentSpacing = view.spacing
                api.send(("formation %s %s"):format(name:lower(), fmtNum(view.spacing)))
                renderSpacing()
            end

            local heightToken = 0
            local function setHeight(v)
                view.height = math.clamp(math.floor(v * 2 + 0.5) / 2, H_MIN, H_MAX)
                renderHeight()
                heightToken += 1
                local token = heightToken
                -- wait for the clicking to stop before sending
                task.delay(0.4, function()
                    if token ~= heightToken or not scope.alive then return end
                    view.sentHeight = view.height
                    api.send("height " .. fmtNum(view.height))
                    renderHeight()
                end)
            end

            local function paintChevrons()
                local towardWindow = state.side == "right" and 90 or -90
                collapseChevron.Rotation = towardWindow
                stripChevron.Rotation = -towardWindow
            end

            local function place()
                local s = uiScale.Scale
                dockScale.Scale = s
                local w = (state.collapsed and TAB_W or W) * s
                local gap = GAP * s
                local ap, as = main.AbsolutePosition, main.AbsoluteSize
                local cam = workspace.CurrentCamera
                local vpX = cam and cam.ViewportSize.X or math.huge
                local right = ap.X + as.X + gap
                state.side = (right + w > vpX and ap.X - gap - w >= 0) and "left" or "right"
                if state.side == "right" then
                    dock.AnchorPoint = Vector2.new(0, 0)
                    dock.Position = UDim2.fromOffset(right, ap.Y)
                else
                    dock.AnchorPoint = Vector2.new(1, 0)
                    dock.Position = UDim2.fromOffset(ap.X - gap, ap.Y)
                end
                paintChevrons()
            end

            local function setCollapsed(on)
                state.collapsed = on
                app.formationCollapsed = on
                body.Visible = not on
                tabStrip.Visible = on
                tip.Visible = false
                state.hovered = nil
                tween(dock, 0.25, { Size = UDim2.fromOffset(on and TAB_W or W, H) }, Enum.EasingStyle.Quart)
                place()
            end

            local function note(text, color)
                state.footNote = { text = text, color = color or White, untilClock = os.clock() + 2.5 }
                state.labelClock = 1
            end

            local function pulse(x, y, color)
                local ring = make("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromOffset(x, y),
                    Size = UDim2.fromOffset(6, 6),
                    BackgroundTransparency = 1,
                    ZIndex = 8,
                }, overlay)
                round(ring)
                local edge = make("UIStroke", { Color = color, Thickness = 2 }, ring)
                tween(ring, 0.5, { Size = UDim2.fromOffset(34, 34) })
                tween(edge, 0.5, { Transparency = 1 })
                task.delay(0.55, function() ring:Destroy() end)
            end

            -- screen position of an input, in map px. touch skips the topbar inset, mouse doesn't
            local function mapLocal(input)
                local s = dockScale.Scale > 0 and dockScale.Scale or 1
                local pos
                if input and input.UserInputType == Enum.UserInputType.Touch then
                    pos = Vector2.new(input.Position.X, input.Position.Y) + game:GetService("GuiService"):GetGuiInset()
                else
                    pos = UIS:GetMouseLocation()
                end
                return (pos.X - map.AbsolutePosition.X) / s, (pos.Y - map.AbsolutePosition.Y) / s
            end

            -- send one alt to a spot: attaches it there
            local function placeBot(e, x, z)
                e.spot = { x = x, z = z }
                e.pendingAt = os.clock()
                api.sendTo(e.name, ("spot %s %s"):format(fmtNum(x), fmtNum(z)), true)
            end

            local function finishDrag(input, ok)
                local d = state.drag
                if not d or d.input ~= input then return end
                state.drag = nil
                dragText.Visible = false
                if not (ok and d.moved) then return end
                d.e.justDragged = true
                task.delay(0.2, function() d.e.justDragged = false end)
                local wx, wz = unproject(d.x, d.y, view.height)
                if wx then placeBot(d.e, snap(wx, -50, 50), snap(wz, -50, 50)) end
            end

            -- entries
            local function buildEntries()
                for _, e in ipairs(entries) do
                    e.slot:Destroy()
                    e.live:Destroy()
                    e.link:Destroy()
                    e.stem:Destroy()
                    e.trayItem:Destroy()
                    for _, dot in ipairs(e.trailDots) do dot:Destroy() end
                end
                table.clear(entries)
                state.hovered = nil
                tip.Visible = false
                for i, name in ipairs(BOT_ALTS) do
                    local slotDot, slotRing, slotFace = avatarBox(slotLayer, 22, 2, Purple)
                    slotRing.Thickness = 1.5
                    api.loadBotAvatar(name, slotFace)
                    local slotBadge = numberBadge(slotDot, i)

                    local liveDot, liveRing, face = avatarBox(liveLayer, 26, 3, Dark)
                    liveDot.Visible = false
                    api.loadBotAvatar(name, face)
                    numberBadge(liveDot, i)
                    local faceHolder = make("Frame", {
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0.5, 0.5),
                        Size = UDim2.new(1, 16, 1, 16),
                        BackgroundTransparency = 1,
                    }, liveDot)
                    local arrow = app.chevronIcon(faceHolder, White, 0.5, 0)
                    arrow.AnchorPoint = Vector2.new(0.5, 1)
                    arrow.Position = UDim2.new(0.5, 0, 1, 0)
                    local farText = label(liveDot, {
                        AnchorPoint = Vector2.new(0.5, 0),
                        Position = UDim2.new(0.5, 0, 1, 5),
                        Size = UDim2.fromOffset(40, 10),
                        Text = "",
                        TextSize = 9,
                        Font = Enum.Font.Code,
                        TextXAlignment = Enum.TextXAlignment.Center,
                        TextWrapped = false,
                        TextStrokeColor3 = Dark,
                        TextStrokeTransparency = 0.3,
                    })
                    local trailDots = {}
                    for k = 1, TRAIL_LEN do
                        local dot = make("Frame", {
                            AnchorPoint = Vector2.new(0.5, 0.5),
                            Size = UDim2.fromOffset(4, 4),
                            BackgroundColor3 = Purple,
                            BorderSizePixel = 0,
                            Visible = false,
                        }, linkLayer)
                        round(dot)
                        trailDots[k] = dot
                    end

                    -- tray: the same alt, ready to drag onto the ground
                    local trayItem = make("TextButton", {
                        BackgroundTransparency = 1,
                        Text = "",
                        AutoButtonColor = false,
                        LayoutOrder = i,
                    }, tray)
                    -- plain frames, so the press lands on trayItem and not a button inside it
                    local trayBox = make("Frame", {
                        AnchorPoint = Vector2.new(0.5, 0),
                        Position = UDim2.new(0.5, 0, 0, 0),
                        Size = UDim2.fromOffset(34, 34),
                        BackgroundColor3 = Dark,
                        BorderSizePixel = 0,
                    }, trayItem)
                    corner(trayBox, 5)
                    local trayRing = make("UIStroke", {
                        Color = Grey, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
                    }, trayBox)
                    local trayFace = make("ImageLabel", {
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0.5, 0.5),
                        Size = UDim2.new(1, -4, 1, -4),
                        BackgroundTransparency = 1,
                        Image = "",
                    }, trayBox)
                    corner(trayFace, 3)
                    api.loadBotAvatar(name, trayFace)
                    label(trayItem, {
                        Position = UDim2.new(0, -4, 0, 36),
                        Size = UDim2.new(1, 8, 0, 12),
                        Text = name,
                        TextSize = 9,
                        Font = Enum.Font.GothamSemibold,
                        TextXAlignment = Enum.TextXAlignment.Center,
                        TextWrapped = false,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                    })

                    local e = {
                        name = name, index = i,
                        slot = slotDot, slotRing = slotRing, slotFace = slotFace, slotBadge = slotBadge,
                        live = liveDot, liveRing = liveRing, far = farText, faceHolder = faceHolder,
                        link = lineFrame(linkLayer, Amber, 1),
                        stem = lineFrame(linkLayer, White, 1),
                        trayItem = trayItem, trayRing = trayRing,
                        trailDots = trailDots, trail = {}, trailClock = 0,
                        color = Grey, statusText = "OFFLINE", data = nil :: any,
                        sx = nil :: any, sy = nil :: any, lx = nil :: any, ly = nil :: any,
                        px = 0, pz = 0, ax = 0, az = 0, h = 0,
                        rel = nil :: any, off = nil :: any, root = nil :: any,
                        spot = nil :: any, pendingAt = nil :: any,
                        justDragged = false,
                    }
                    e.link.BackgroundTransparency = 0.35

                    local function pickThis()
                        if api.getSelectedBot() == name then
                            api.setSelectedBot(nil)
                        else
                            api.setSelectedBot(name)
                        end
                    end
                    for _, btn in ipairs({ slotDot, liveDot }) do
                        btn.MouseEnter:Connect(function() state.hovered = e end)
                        btn.MouseLeave:Connect(function() if state.hovered == e then state.hovered = nil end end)
                        btn.MouseButton1Click:Connect(function()
                            if e.justDragged then
                                e.justDragged = false
                                return
                            end
                            pickThis()
                        end)
                        btn.InputBegan:Connect(function(input)
                            state.boxPressAt = os.clock()
                            if state.drag then return end
                            if input.UserInputType ~= Enum.UserInputType.MouseButton1
                            and input.UserInputType ~= Enum.UserInputType.Touch then return end
                            local fromX = btn == liveDot and e.lx or e.sx
                            local fromY = btn == liveDot and e.ly or e.sy
                            if not fromX then return end
                            state.drag = { e = e, input = input, startPos = input.Position,
                                fromX = fromX, fromY = fromY, x = fromX, y = fromY, moved = false }
                            local endConn
                            endConn = input.Changed:Connect(function()
                                if input.UserInputState == Enum.UserInputState.End
                                or input.UserInputState == Enum.UserInputState.Cancel then
                                    endConn:Disconnect()
                                    finishDrag(input, input.UserInputState == Enum.UserInputState.End)
                                end
                            end)
                        end)
                    end

                    -- tray: click picks, drag out onto the map places
                    trayItem.InputBegan:Connect(function(input)
                        if input.UserInputType ~= Enum.UserInputType.MouseButton1
                        and input.UserInputType ~= Enum.UserInputType.Touch then return end
                        local ghost, _, ghostFace = avatarBox(body, 30, 20, Dark)
                        api.loadBotAvatar(name, ghostFace)
                        ghost.Visible = false
                        ghost.Active = false
                        state.trayDrag = { e = e, input = input, startPos = input.Position, ghost = ghost, moved = false }
                        local endConn
                        endConn = input.Changed:Connect(function()
                            if input.UserInputState ~= Enum.UserInputState.End
                            and input.UserInputState ~= Enum.UserInputState.Cancel then return end
                            endConn:Disconnect()
                            local td = state.trayDrag
                            if not td or td.input ~= input then return end
                            state.trayDrag = nil
                            ghost:Destroy()
                            if not td.moved then
                                pickThis()
                                return
                            end
                            if input.UserInputState ~= Enum.UserInputState.End then return end
                            local mx, my = mapLocal(input)
                            if mx < 0 or my < MAP_TOP or mx > MAP_W or my > MAP_H then
                                note("Drop it on the grid to place " .. name, Amber)
                                return
                            end
                            local wx, wz = unproject(mx, my, view.height)
                            if not wx then return end
                            wx, wz = snap(wx, -50, 50), snap(wz, -50, 50)
                            placeBot(e, wx, wz)
                            pulse(mx, my, Pink)
                            note(("%s placed at %+.1f, %+.1f"):format(name, wx, wz), Green)
                        end)
                    end)
                    table.insert(entries, e)
                end
                emptyText.Visible = #entries == 0
                state.statusClock = 1
            end

            local function centerPlayer()
                local t = api.getTarget()
                if t and t.Parent == Players then return t end
                return player
            end

            local function refreshStatus()
                local online, attached = 0, false
                local reportedForm, reportedSpacing, reportedHeight
                table.clear(orbitRadii)
                local centreName = centerPlayer().Name
                for _, e in ipairs(entries) do
                    local text, color, data = api.botStatusOf(e.name)
                    e.statusText, e.color, e.data = text, color, data
                    if not e.pendingAt or os.clock() - e.pendingAt > 3 then
                        e.pendingAt = nil
                        if data then
                            local sp = type(data.spot) == "table" and data.spot or nil
                            local sx, sz = sp and tonumber(sp.x), sp and tonumber(sp.z)
                            e.spot = (sx and sz and sx == sx and sz == sz) and { x = sx, z = sz } or nil
                        end
                    end
                    local h = data and tonumber(data.height)
                    e.h = (h and h == h) and h or view.height
                    if text == "ONLINE" or text == "MANUAL" then online += 1 end
                    if data and type(data.task) == "string" and data.task:sub(1, 8) == "Attached" then attached = true end
                    local orb = data and type(data.orbit) == "table" and data.orbit
                    local r = orb and tonumber(orb.r)
                    if r and r == r and type(orb.target) == "string" and sameName(orb.target, centreName)
                    and not table.find(orbitRadii, r) and #orbitRadii < 3 then
                        table.insert(orbitRadii, r)
                    end
                    if not reportedForm and data and text == "ONLINE" and FORMATIONS[data.formation] then
                        reportedForm = data.formation
                        reportedSpacing = tonumber(data.spacing)
                        reportedHeight = h
                    end
                    e.trayRing.Color = api.getSelectedBot() == e.name and Pink or color
                end
                onlineText.Text = ("%d/%d online"):format(online, #entries)
                onlineText.TextColor3 = online > 0 and Green or Muted
                state.anyAttached = attached
                enableBtn.Text = attached and "DISABLE" or "ENABLE"
                enableBtn.BackgroundColor3 = attached and Red or Purple
                -- until you pick something, show what the bots say they're using
                if not view.picked and reportedForm then
                    view.picked = reportedForm
                    view.shown = reportedForm
                    if reportedSpacing and reportedSpacing == reportedSpacing then
                        view.spacing = math.clamp(reportedSpacing, SP_MIN, SP_MAX)
                        view.sentSpacing = view.spacing
                    end
                    if reportedHeight and reportedHeight == reportedHeight then
                        view.height = math.clamp(reportedHeight, H_MIN, H_MAX)
                        view.sentHeight = view.height
                    end
                    renderSpacing()
                    renderHeight()
                end
            end

            -- per frame
            local function step(dt)
                if state.collapsed or not gui.Enabled then return end
                state.statusClock += dt
                if state.statusClock >= 0.5 then
                    state.statusClock = 0
                    refreshStatus()
                end

                local n = math.max(#BOT_ALTS, 1)
                local active = view.picked or "Grid"
                local previewing = view.shown ~= active
                local center = centerPlayer()
                local centerRoot = view.live and rootOf(center) or nil
                local minX, maxX, minZ, maxZ = -2, 2, -2, 2
                local here, inPos = 0, 0

                for _, e in ipairs(entries) do
                    if e.spot then
                        e.ax, e.az = e.spot.x, e.spot.z
                    else
                        e.ax, e.az = slotPos(active, e.index, n)
                    end
                    if previewing then
                        e.px, e.pz = slotPos(view.shown, e.index, n)
                    else
                        e.px, e.pz = e.ax, e.az
                    end
                    minX, maxX = math.min(minX, e.px), math.max(maxX, e.px)
                    minZ, maxZ = math.min(minZ, e.pz), math.max(maxZ, e.pz)
                    e.rel, e.off, e.root = nil, nil, nil
                    if centerRoot then
                        local plr = playerNamed(e.name)
                        local r = plr and rootOf(plr)
                        e.root = r
                        if r and r ~= centerRoot then
                            local rel = centerRoot.CFrame:PointToObjectSpace(r.Position)
                            if rel.X == rel.X and rel.Z == rel.Z then
                                e.rel = rel
                                e.off = Vector2.new(rel.X - e.ax, rel.Z - e.az).Magnitude
                                here += 1
                                if e.off <= IN_POS then inPos += 1 end
                                if Vector2.new(rel.X, rel.Z).Magnitude <= FAR then
                                    minX, maxX = math.min(minX, rel.X), math.max(maxX, rel.X)
                                    minZ, maxZ = math.min(minZ, rel.Z), math.max(maxZ, rel.Z)
                                end
                            end
                        end
                    end
                end

                if view.auto then
                    local spanX, spanZ = math.max(maxX - minX, 2), math.max(maxZ - minZ, 2)
                    local goalPps = math.clamp(math.min((MAP_W - 70) / spanX,
                        (MAP_H - MAP_TOP - 80) / (spanZ * SIN_P)), 1.5, 18)
                    local goalX, goalZ = (minX + maxX) / 2, (minZ + maxZ) / 2
                    local k = math.min(1, dt * 6)
                    view.pps += (goalPps - view.pps) * k
                    view.panX += (goalX - view.panX) * k
                    view.panZ += (goalZ - view.panZ) * k
                    if math.abs(goalPps - view.pps) < 0.001 then view.pps = goalPps end
                    if math.abs(goalX - view.panX) < 0.002 then view.panX = goalX end
                    if math.abs(goalZ - view.panZ) < 0.002 then view.panZ = goalZ end
                end
                redraw(false)
                drawOrbits(centerRoot)

                local k = math.min(1, dt * 14)
                local drag = state.drag
                for _, e in ipairs(entries) do
                    local isSel = api.getSelectedBot() == e.name
                    local h = view.live and e.h or view.height
                    local gx, gy, gs = project(e.px, h, e.pz)
                    if gx then
                        if not e.sx then e.sx, e.sy = gx, gy end
                        if drag and drag.e == e and drag.moved then
                            e.sx, e.sy = drag.x, drag.y
                        else
                            e.sx += (gx - e.sx) * k
                            e.sy += (gy - e.sy) * k
                        end
                        e.slot.Visible = true
                        e.slot.Position = UDim2.fromOffset(e.sx, e.sy)
                        local base = view.live and 20 or 26
                        local size = math.floor((isSel and base + 4 or base) * math.clamp(gs, 0.6, 1.5) + 0.5)
                        e.slot.Size = UDim2.fromOffset(size, size)
                        -- a stem down to the ground shows how high the slot rides
                        local fx, fy = project(e.px, 0, e.pz)
                        if math.abs(h) > 0.3 and fx and not (drag and drag.e == e) then
                            setLink(e.stem, fx, fy, e.sx, e.sy)
                            e.stem.BackgroundTransparency = 0.55
                            e.stem.Visible = true
                        else
                            e.stem.Visible = false
                        end
                    else
                        e.slot.Visible = false
                        e.stem.Visible = false
                    end
                    local seated = e.off ~= nil and e.off <= IN_POS and not previewing
                    if view.live then
                        e.slot.BackgroundColor3 = seated and Green or Purple
                        e.slot.BackgroundTransparency = seated and 0.55 or 0.88
                        e.slotFace.ImageTransparency = 0.75
                        e.slotBadge.BackgroundTransparency = 0.5
                        e.slotBadge.TextTransparency = 0.3
                        e.slotRing.Transparency = 0.35
                        e.slotRing.Color = isSel and Pink or (seated and Green or Muted)
                    else
                        e.slot.BackgroundColor3 = Dark
                        e.slot.BackgroundTransparency = 0
                        e.slotFace.ImageTransparency = 0
                        e.slotBadge.BackgroundTransparency = 0
                        e.slotBadge.TextTransparency = 0
                        e.slotRing.Transparency = 0
                        e.slotRing.Color = isSel and Pink or e.color
                    end

                    local lx, ly, ls = nil, nil, nil
                    if e.rel then lx, ly, ls = project(e.rel.X, e.rel.Y, e.rel.Z) end
                    if lx then
                        local cx = math.clamp(lx, 16, MAP_W - 16)
                        local cy = math.clamp(ly, MAP_TOP + 14, MAP_H - 22)
                        local clamped = cx ~= lx or cy ~= ly
                        if not e.lx or math.abs(cx - e.lx) + math.abs(cy - e.ly) > 120 then
                            e.lx, e.ly = cx, cy
                        else
                            e.lx += (cx - e.lx) * k
                            e.ly += (cy - e.ly) * k
                        end
                        e.live.Visible = true
                        e.live.Position = UDim2.fromOffset(e.lx, e.ly)
                        local size = math.floor((isSel and 30 or 26) * math.clamp(ls, 0.6, 1.5) + 0.5)
                        e.live.Size = UDim2.fromOffset(size, size)
                        e.liveRing.Color = isSel and Pink or e.color
                        e.liveRing.Thickness = isSel and 2.5 or 2
                        e.far.Text = clamped and (math.floor(Vector2.new(e.rel.X, e.rel.Z).Magnitude + 0.5) .. "st") or ""
                        -- facing: project a point a couple of studs ahead and point at it
                        if e.root then
                            local ahead = e.rel + centerRoot.CFrame:VectorToObjectSpace(e.root.CFrame.LookVector) * 2
                            local hx, hy = project(ahead.X, ahead.Y, ahead.Z)
                            if hx then
                                e.faceHolder.Rotation = math.deg(math.atan2(hy - ly, hx - lx)) - 90
                            end
                            e.faceHolder.Visible = not clamped
                            e.trailClock += dt
                            if e.trailClock >= TRAIL_EVERY then
                                e.trailClock = 0
                                table.insert(e.trail, 1, e.root.Position)
                                if #e.trail > TRAIL_LEN then table.remove(e.trail) end
                            end
                        end
                        for idx, dot in ipairs(e.trailDots) do
                            local wp = e.trail[idx]
                            local tx, ty
                            if wp and idx > 1 then
                                local rp = centerRoot.CFrame:PointToObjectSpace(wp)
                                tx, ty = project(rp.X, rp.Y, rp.Z)
                            end
                            if tx and tx > 4 and tx < MAP_W - 4 and ty > MAP_TOP and ty < MAP_H - 4 then
                                dot.Visible = true
                                dot.Position = UDim2.fromOffset(tx, ty)
                                dot.BackgroundTransparency = 0.25 + 0.7 * (idx / TRAIL_LEN)
                            else
                                dot.Visible = false
                            end
                        end
                        local dragging = drag and drag.e == e and drag.moved
                        if dragging then
                            setLink(e.link, e.lx, e.ly, e.sx, e.sy)
                            e.link.Visible = true
                        elseif not previewing and not clamped and e.off > IN_POS and e.slot.Visible then
                            setLink(e.link, e.lx, e.ly, e.sx, e.sy)
                            e.link.Visible = true
                        else
                            e.link.Visible = false
                        end
                    else
                        e.live.Visible = false
                        e.link.Visible = false
                        e.lx, e.ly = nil, nil
                        table.clear(e.trail)
                        for _, dot in ipairs(e.trailDots) do dot.Visible = false end
                    end
                end

                -- tray ghost follows the finger
                local td = state.trayDrag
                if td and td.moved then
                    local mx, my = mapLocal(td.input)
                    td.ghost.Position = UDim2.fromOffset(mx + MAP_X, my + MAP_Y)
                    td.ghost.Visible = true
                end

                -- hover card
                local hv = not (drag and drag.moved) and state.hovered or nil
                if hv and hv.slot.Parent then
                    local dx, dy
                    if hv.live.Visible then dx, dy = hv.lx, hv.ly else dx, dy = hv.sx, hv.sy end
                    local d = hv.data
                    tipName.Text = ("#%d  %s"):format(hv.index, hv.name)
                    tipPill.Text = hv.statusText
                    tipPill.TextColor3 = hv.color
                    tipTask.Text = (d and type(d.task) == "string" and d.task)
                        or (hv.statusText == "NO SCRIPT" and ("In server, " .. NAMES.title .. " isn't running"))
                        or "Not in this server"
                    if hv.rel then
                        tipInfo.Text = ("%d st away  |  %.1f off slot"):format(
                            math.floor(Vector2.new(hv.rel.X, hv.rel.Z).Magnitude + 0.5), hv.off)
                        tipInfo.TextColor3 = hv.off <= IN_POS and Green or Amber
                    else
                        tipInfo.Text = (hv.spot and "spot  " or "slot  ") .. ("%+.1f, %+.1f"):format(hv.px, hv.pz)
                        tipInfo.TextColor3 = Muted
                    end
                    local hp = math.clamp(d and tonumber(d.hp) or 0, 0, 1)
                    if hp ~= hp then hp = 0 end
                    tipHp.Size = UDim2.fromScale(hp, 1)
                    tipHp.BackgroundColor3 = Color3.fromRGB(255, 70, 70):Lerp(Green, hp)
                    local tx = (dx or 0) + 16
                    if tx + 156 > MAP_W - 4 then tx = (dx or 0) - 16 - 156 end
                    tip.Position = UDim2.fromOffset(math.max(tx, 4), math.clamp((dy or 0) - 32, MAP_TOP, MAP_H - 68))
                    tip.Visible = true
                else
                    tip.Visible = false
                end

                state.labelClock += dt
                if state.labelClock >= 0.25 then
                    state.labelClock = 0
                    viewName.Text = view.shown:upper() .. "  x" .. fmtNum(view.spacing)
                        .. (previewing and "  |  PREVIEW" or "")
                    centerLabel.Text = "around " .. (center == player and "you" or ("@" .. center.Name))
                    if state.footNote and os.clock() < state.footNote.untilClock then
                        footText.Text = state.footNote.text
                        footText.TextColor3 = state.footNote.color
                    elseif not view.live then
                        footText.Text = "Plan view, live positions hidden"
                        footText.TextColor3 = Muted
                        footFill.Size = UDim2.fromScale(0, 1)
                    elseif #entries == 0 then
                        footText.Text = "No alts in the list"
                        footText.TextColor3 = Muted
                        footFill.Size = UDim2.fromScale(0, 1)
                    elseif not centerRoot then
                        footText.Text = (center == player and "You have" or (center.DisplayName .. " has"))
                            .. " no character to measure from"
                        footText.TextColor3 = Amber
                        footFill.Size = UDim2.fromScale(0, 1)
                    else
                        local frac = inPos / #entries
                        footText.Text = ("%d/%d in position"):format(inPos, #entries)
                            .. (here < #entries and ("  |  %d not here"):format(#entries - here) or "")
                        footText.TextColor3 = frac >= 1 and Green or White
                        tween(footFill, 0.2, {
                            Size = UDim2.fromScale(frac, 1),
                            BackgroundColor3 = Amber:Lerp(Green, frac),
                        })
                    end
                end
            end

            local function stopLoop()
                if state.loop then
                    state.loop:Disconnect()
                    state.loop = nil
                end
            end
            local function startLoop()
                if state.loop then return end
                state.loop = RunService.RenderStepped:Connect(function(dt)
                    local ok, err = pcall(step, dt)
                    if not ok then
                        warn(LOG .. "formation map: " .. tostring(err))
                        stopLoop()
                    end
                end)
            end

            local function wanted()
                return scope.alive and app.currentTab == "Bots" and main.Visible
                    and main.Size == app.mainFullSize
            end
            local function sync()
                local want = wanted()
                if want == state.open then
                    if want then place() end
                    return
                end
                state.open = want
                if want then
                    place()
                    dock.Visible = true
                    slide.Position = UDim2.fromOffset(state.side == "right" and -W or W, 0)
                    tween(slide, 0.35, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quart)
                    state.statusClock, state.labelClock = 1, 1
                    redraw(true)
                    startLoop()
                else
                    dock.Visible = false
                    tip.Visible = false
                    stopLoop()
                end
            end

            -- input
            map.InputChanged:Connect(function(input)
                if input.UserInputType ~= Enum.UserInputType.MouseWheel then return end
                local z = input.Position.Z
                if z == 0 then return end
                local mx, my = mapLocal(nil)
                zoomAt(z > 0 and 1.2 or 1 / 1.2, mx, my)
                paintTools()
            end)

            -- a plain click on empty ground: the picked bot walks there
            local function mapClick(input)
                if os.clock() - state.boxPressAt < 0.7 or state.hovered then return end
                local mx, my = mapLocal(input)
                if mx < 0 or my < MAP_TOP or mx > MAP_W or my > MAP_H then return end
                if not view.live then
                    note("Switch to Live to send bots by clicking", Amber)
                    return
                end
                if not api.getSelectedBot() then
                    note("Pick a bot first, then click the ground", Amber)
                    return
                end
                local wx, wz = unproject(mx, my, 0)
                if not wx then return end
                wx, wz = snap(wx, -50, 50), snap(wz, -50, 50)
                pulse(mx, my, Green)
                api.send(("walkto %s %s"):format(fmtNum(wx), fmtNum(wz)), true)
                note(("Walking to %+.1f, %+.1f"):format(wx, wz), Green)
            end

            local pan = nil   -- { input, startX, startZ, fromX, fromZ, moved, downAt }
            map.InputBegan:Connect(function(input)
                if input.UserInputType ~= Enum.UserInputType.MouseButton1
                and input.UserInputType ~= Enum.UserInputType.Touch then return end
                local mx, my = mapLocal(input)
                local wx, wz = unproject(mx, my, 0)
                pan = { input = input, startPos = input.Position, startX = wx, startZ = wz,
                    fromX = view.panX, fromZ = view.panZ, moved = false, downAt = os.clock() }
                local endConn
                endConn = input.Changed:Connect(function()
                    if input.UserInputState ~= Enum.UserInputState.End
                    and input.UserInputState ~= Enum.UserInputState.Cancel then return end
                    endConn:Disconnect()
                    local p = pan
                    if p and p.input == input then pan = nil end
                    if p and input.UserInputState == Enum.UserInputState.End and not p.moved
                    and not state.drag and os.clock() - p.downAt < 0.6 then
                        mapClick(input)
                    end
                end)
            end)

            api.own(UIS.InputChanged:Connect(function(input)
                local isMove = input.UserInputType == Enum.UserInputType.MouseMovement
                    or input.UserInputType == Enum.UserInputType.Touch
                if not isMove then return end
                local s = dockScale.Scale > 0 and dockScale.Scale or 1

                local td = state.trayDrag
                if td and (input.UserInputType == Enum.UserInputType.MouseMovement or input == td.input) then
                    local dlt = input.Position - td.startPos
                    if math.abs(dlt.X) + math.abs(dlt.Y) >= 4 then td.moved = true end
                    return
                end

                local drag = state.drag
                if drag then
                    if input.UserInputType == Enum.UserInputType.Touch and input ~= drag.input then return end
                    local dlt = input.Position - drag.startPos
                    if not drag.moved and math.abs(dlt.X) + math.abs(dlt.Y) < 4 then return end
                    drag.moved = true
                    drag.x = math.clamp(drag.fromX + dlt.X / s, 8, MAP_W - 8)
                    drag.y = math.clamp(drag.fromY + dlt.Y / s, MAP_TOP + 8, MAP_H - 8)
                    local wx, wz = unproject(drag.x, drag.y, view.height)
                    if wx then
                        dragText.Text = ("%+.1f, %+.1f st"):format(snap(wx, -50, 50), snap(wz, -50, 50))
                        dragText.Position = UDim2.fromOffset(drag.x, drag.y - 18)
                        dragText.Visible = true
                    end
                    if view.auto then
                        view.auto = false
                        paintTools()
                    end
                    return
                end

                local p = pan
                if not p or not p.startX then return end
                if input.UserInputType == Enum.UserInputType.Touch and input ~= p.input then return end
                local dlt = input.Position - p.startPos
                if not p.moved and math.abs(dlt.X) + math.abs(dlt.Y) < 4 then return end
                p.moved = true
                -- keep the ground point you grabbed under the cursor
                view.panX, view.panZ = p.fromX, p.fromZ
                local mx, my = mapLocal(input)
                local wx, wz = unproject(mx, my, 0)
                if wx then
                    view.panX = p.fromX + (p.startX - wx)
                    view.panZ = p.fromZ + (p.startZ - wz)
                end
                if view.auto then
                    view.auto = false
                    paintTools()
                end
            end))

            -- spacing slider, sent on release
            local spDrag = nil
            local function spacingFromX(x)
                local wpx = spBar.AbsoluteSize.X
                if wpx <= 0 then return end
                local a = math.clamp((x - spBar.AbsolutePosition.X) / wpx, 0, 1)
                local v = SP_MIN + math.floor(a * (SP_MAX - SP_MIN) / SP_STEP + 0.5) * SP_STEP
                if v ~= view.spacing then
                    view.spacing = v
                    renderSpacing()
                end
            end
            spHit.InputBegan:Connect(function(input)
                if input.UserInputType ~= Enum.UserInputType.MouseButton1
                and input.UserInputType ~= Enum.UserInputType.Touch then return end
                spDrag = input
                spacingFromX(input.Position.X)
                local endConn
                endConn = input.Changed:Connect(function()
                    if input.UserInputState ~= Enum.UserInputState.End
                    and input.UserInputState ~= Enum.UserInputState.Cancel then return end
                    endConn:Disconnect()
                    if spDrag == input then
                        spDrag = nil
                        if view.spacing ~= view.sentSpacing then sendFormation(view.picked or "Grid") end
                    end
                end)
            end)
            api.own(UIS.InputChanged:Connect(function(input)
                if not spDrag then return end
                if input.UserInputType == Enum.UserInputType.MouseMovement or input == spDrag then
                    spacingFromX(input.Position.X)
                end
            end))

            -- height
            heightMinus.MouseButton1Click:Connect(function() setHeight(view.height - 1) end)
            heightPlus.MouseButton1Click:Connect(function() setHeight(view.height + 1) end)
            heightBox.FocusLost:Connect(function()
                local v = tonumber(heightBox.Text)
                if v and v == v then setHeight(v) else renderHeight() end
            end)

            -- add an alt straight from here
            local function addFromBox()
                local name = addBox.Text:match("^%s*(.-)%s*$")
                if name == "" then return end
                local ok, msg = api.addAlt(name)
                note(msg, ok and Green or Amber)
                if ok then addBox.Text = "" end
            end
            addBtn.MouseButton1Click:Connect(addFromBox)
            addBox.FocusLost:Connect(function(enter) if enter then addFromBox() end end)

            -- enable: attach everyone the next command reaches at their spot on the grid.
            -- disable: let them go
            enableBtn.MouseButton1Click:Connect(function()
                if state.anyAttached then
                    api.send("stop")
                    note("Released", Muted)
                    return
                end
                local n = math.max(#BOT_ALTS, 1)
                local list = {}
                for _, e in ipairs(entries) do
                    if api.isTargeted(e.name) then table.insert(list, e) end
                end
                if #list == 0 then return end
                task.spawn(function()
                    for _, e in ipairs(list) do
                        local x, z
                        if e.spot then
                            x, z = e.spot.x, e.spot.z
                        else
                            x, z = slotPos(view.picked or "Grid", e.index, n)
                        end
                        placeBot(e, snap(x, -50, 50), snap(z, -50, 50))
                    end
                end)
                if view.height ~= view.sentHeight then setHeight(view.height) end
                note(("Attaching %d alt%s"):format(#list, #list == 1 and "" or "s"), Green)
            end)

            local function toolClick(btn, fn)
                btn.MouseButton1Click:Connect(function()
                    fn()
                    paintTools()
                end)
            end
            toolClick(liveBtn, function() view.live = true end)
            toolClick(planBtn, function() view.live = false end)
            toolClick(fitBtn, function() view.auto = true end)
            toolClick(plusBtn, function() zoomAt(1.25) end)
            toolClick(minusBtn, function() zoomAt(0.8) end)
            you.MouseButton1Click:Connect(function() api.setSelectedBot(nil) end)
            collapseBtn.MouseButton1Click:Connect(function() setCollapsed(true) end)
            tabStrip.MouseButton1Click:Connect(function() setCollapsed(false) end)

            -- show / hide / follow the window
            local key = {}
            app.tabListeners[key] = sync
            table.insert(scope.cleanup, function()
                app.tabListeners[key] = nil
                stopLoop()
            end)
            local function replace() if state.open then place() end end
            api.own(main:GetPropertyChangedSignal("Visible"):Connect(sync))
            api.own(main:GetPropertyChangedSignal("Size"):Connect(sync))
            api.own(main:GetPropertyChangedSignal("AbsolutePosition"):Connect(replace))
            api.own(main:GetPropertyChangedSignal("AbsoluteSize"):Connect(replace))
            api.own(uiScale:GetPropertyChangedSignal("Scale"):Connect(replace))
            api.onListChanged(buildEntries)

            buildEntries()
            paintTools()
            renderSpacing()
            renderHeight()
            redraw(true)
            sync()

            -- what the presets list drives
            return {
                pick = function(name)
                    view.shown = name
                    sendFormation(name)
                end,
                preview = function(name) view.shown = name or view.picked or "Grid" end,
                toggle = function() setCollapsed(not state.collapsed) end,
            }
        end

        local function buildControllerSide(scope)
            local function own(conn)
                table.insert(scope.conns, conn)
                return conn
            end
            local leftCol, rightCol = twoColumns(roleHolder, 1)
            local selectedBot = nil      -- alt username, nil = all bots
            local selectedTarget = nil   -- Player, nil = me
            local botState = {}          -- lower name -> last decoded status file
            local formation              -- what the formation window hands back
            local refreshBots, paintTarget, say   -- set further down
            app.botIds = app.botIds or {}

            -- status files
            local function readBotStatus(name)
                if type(readfile) ~= "function" or type(isfile) ~= "function" then return nil end
                local ok, data = pcall(function()
                    local f = NAMES.botStatus(name)
                    if not isfile(f) then return nil end
                    return HttpService:JSONDecode(readfile(f))
                end)
                return ok and type(data) == "table" and data or nil
            end

            local function botStatusOf(name)
                local data = botState[name:lower()]
                local now = DateTime.now().UnixTimestampMillis
                local fresh = data and type(data.t) == "number" and now - data.t <= 4000
                if fresh and data.job == game.JobId then
                    if data.accept == false then return "MANUAL", Amber, data end
                    return "ONLINE", Green, data
                elseif fresh then
                    return "OTHER SERVER", Amber, data
                elseif playerNamed(name) then
                    -- had a heartbeat recently, then it stopped: frozen, crashed script or a lag spike
                    if data and type(data.t) == "number" and data.job == game.JobId and now - data.t <= 60000 then
                        return "STALE", Amber, data
                    end
                    return "NO SCRIPT", Muted, nil
                end
                return "OFFLINE", Grey, nil
            end

            local function loadBotAvatar(name, image)
                local key = name:lower()
                local plr = playerNamed(name)
                if plr then app.botIds[key] = plr.UserId end
                local id = app.botIds[key]
                if id then
                    app.loadThumb(id, image)
                    return
                end
                task.spawn(function()
                    local ok, found = pcall(Players.GetUserIdFromNameAsync, Players, name)
                    if ok and type(found) == "number" then
                        app.botIds[key] = found
                        if image.Parent then app.loadThumb(found, image) end
                    end
                end)
            end

            local function isTargeted(name)
                return not selectedBot or sameName(selectedBot, name)
            end

            -- sending
            local canFileSend = type(writefile) == "function" and type(readfile) == "function"
                and type(isfile) == "function"
            local sendVia = canFileSend and "Local file" or "Public chat"
            local pending = {}   -- commands still waiting on answers, oldest first
            local lastAck = {}   -- lower name -> status "at" already credited

            local function fileSend(text)
                if not canFileSend then error("executor can't read/write files") end
                local queue = {}
                pcall(function()
                    if not isfile(BOT_CMD_FILE) then return end
                    local d = HttpService:JSONDecode(readfile(BOT_CMD_FILE))
                    if type(d) == "table" and type(d.queue) == "table" then queue = d.queue end
                end)
                -- wall clock ms, bumped past anything already queued, so ids only go up
                local id = DateTime.now().UnixTimestampMillis
                for _, e in ipairs(queue) do
                    if type(e) == "table" and type(e.id) == "number" and e.id >= id then id = e.id + 1 end
                end
                table.insert(queue, { id = id, job = game.JobId, from = player.UserId, text = text })
                while #queue > 20 do table.remove(queue, 1) end
                writefile(BOT_CMD_FILE, HttpService:JSONEncode({ queue = queue }))
            end

            local function transmit(text, shown, bots)
                local viaFile = sendVia == "Local file"
                local words = {}
                for w in text:gmatch("%S+") do table.insert(words, w) end
                local addressed = words[1] and words[1]:sub(#PREFIX + 1, #PREFIX + 1) == "@"
                local cmdWord = ((addressed and words[2]) or (words[1] and words[1]:sub(#PREFIX + 1)) or ""):lower()
                local wire = text
                if not viaFile and cmdWord ~= "say" then
                    -- the chat filter eats digits; the bots turn these back into numbers
                    for i = (addressed and 3 or 2), #words do words[i] = encodeNumber(words[i]) end
                    wire = table.concat(words, " ")
                end
                local ok, err = pcall(viaFile and fileSend or sendChat, wire)
                if not ok then
                    warn(LOG .. "bots send: " .. tostring(err))
                    say("send failed: " .. tostring(err):gsub("^.-:%d+: ", ""), Red)
                    return
                end
                say("> " .. shown:sub(#PREFIX + 1) .. (viaFile and "" or "   (chat)"), White)
                local results = {}
                for _, n in ipairs(bots or BOT_ALTS) do results[n:lower()] = n end
                table.insert(pending, { at = DateTime.now().UnixTimestampMillis, clock = os.clock(),
                    cmd = cmdWord, results = results })
                while #pending > 20 do table.remove(pending, 1) end
            end

            local function send(cmd, withTarget, onlyBot)
                local viaFile = sendVia == "Local file"
                local bots = onlyBot and { onlyBot } or (selectedBot and { selectedBot }) or nil
                local text = PREFIX .. (bots and ("@" .. table.concat(bots, ",") .. " ") or "") .. cmd
                local shown = text
                if withTarget then
                    if selectedTarget and selectedTarget.Parent == Players then
                        -- user ids over the file, names over chat (the filter tags numbers)
                        text ..= " " .. (viaFile and ("#" .. selectedTarget.UserId) or selectedTarget.Name)
                        shown ..= " " .. selectedTarget.Name
                    else
                        text ..= " me"
                        shown ..= " me"
                    end
                end
                transmit(text, shown, bots)
            end

            -- presets
            local presetBox = section(leftCol, "Presets", 1, 250)

            local targetRow = make("Frame", {
                Size = UDim2.new(1, 0, 0, 28),
                BackgroundTransparency = 1,
                LayoutOrder = 1,
            }, presetBox)
            local targetInput = make("TextBox", {
                Size = UDim2.new(1, -50, 1, 0),
                BackgroundColor3 = PanelCol,
                BackgroundTransparency = 0.4,
                BorderSizePixel = 0,
                Text = "",
                PlaceholderText = "player or me",
                PlaceholderColor3 = Muted,
                TextColor3 = White,
                TextSize = 12,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                ClearTextOnFocus = false,
            }, targetRow)
            corner(targetInput, 7)
            stroke(targetInput, 0.75, 1)
            make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, targetInput)
            local meBtn = make("TextButton", {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, 0, 0, 0),
                Size = UDim2.fromOffset(44, 28),
                BackgroundColor3 = Purple,
                BackgroundTransparency = 0.35,
                Text = "me",
                TextColor3 = White,
                TextSize = 12,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
            }, targetRow)
            corner(meBtn, 7)
            hoverFade(meBtn)
            local onLine = label(presetBox, {
                Size = UDim2.new(1, 0, 0, 14),
                Text = "",
                TextColor3 = Muted,
                TextSize = 11,
                Font = Enum.Font.GothamSemibold,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
                LayoutOrder = 2,
            })
            paintTarget = function()
                local to = selectedBot and selectedBot or ("all bots (" .. #BOT_ALTS .. ")")
                local at = (selectedTarget and selectedTarget.Parent == Players) and ("@" .. selectedTarget.Name) or "you"
                onLine.Text = ("to: %s   on: %s"):format(to, at)
                onLine.TextColor3 = selectedBot and Pink or Muted
                if not targetInput:IsFocused() then
                    targetInput.Text = (selectedTarget and selectedTarget.Parent == Players) and selectedTarget.Name or ""
                end
            end

            -- player by exact name, or a prefix of name or display name that only matches one
            local function findTarget(query)
                query = query:lower()
                if query == "" or query == "me" then return nil, nil end
                local hit
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= player then
                        if plr.Name:lower() == query then return plr, nil end
                        if plr.Name:lower():sub(1, #query) == query or plr.DisplayName:lower():sub(1, #query) == query then
                            if hit and hit ~= plr then return nil, "more than one player matches " .. query end
                            hit = plr
                        end
                    end
                end
                return hit, (not hit) and ("no player matches " .. query) or nil
            end
            targetInput.FocusLost:Connect(function()
                local plr, problem = findTarget(targetInput.Text:match("^%s*(.-)%s*$"))
                if problem then say(problem, Amber) end
                if not problem then selectedTarget = plr end
                paintTarget()
            end)
            meBtn.MouseButton1Click:Connect(function()
                selectedTarget = nil
                paintTarget()
            end)

            local DESTRUCTIVE_LABEL = "sure?"
            local presetOrder = 3
            local function presetGroup(title, buttons, onHover)
                label(presetBox, {
                    Size = UDim2.new(1, 0, 0, 14),
                    Text = title,
                    TextColor3 = Pink,
                    TextSize = 9,
                    Font = Enum.Font.GothamBlack,
                    TextWrapped = false,
                    LayoutOrder = presetOrder,
                })
                local grid = make("Frame", {
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1,
                    LayoutOrder = presetOrder + 1,
                }, presetBox)
                presetOrder += 2
                make("UIGridLayout", {
                    CellSize = UDim2.new(0.5, -3, 0, 26),
                    CellPadding = UDim2.fromOffset(6, 5),
                    SortOrder = Enum.SortOrder.LayoutOrder,
                }, grid)
                for i, b in ipairs(buttons) do
                    local btn = make("TextButton", {
                        BackgroundColor3 = b.danger and Red or Dark,
                        BackgroundTransparency = b.danger and 0.45 or 0.35,
                        Text = b[1],
                        TextColor3 = White,
                        TextSize = 12,
                        Font = Enum.Font.GothamSemibold,
                        AutoButtonColor = false,
                        LayoutOrder = i,
                    }, grid)
                    corner(btn, 7)
                    local edge = stroke(btn, (b.cmd and DESTRUCTIVE[b.cmd]) and 0.2 or 0.6, 1)
                    if b.cmd and DESTRUCTIVE[b.cmd] then edge.Color = Amber end
                    btn.MouseEnter:Connect(function()
                        tween(btn, 0.12, { BackgroundColor3 = b.danger and Red or Purple })
                        if onHover then onHover(b) end
                    end)
                    btn.MouseLeave:Connect(function()
                        tween(btn, 0.12, { BackgroundColor3 = b.danger and Red or Dark })
                        if onHover then onHover(nil) end
                    end)
                    local armedUntil = 0
                    btn.MouseButton1Click:Connect(function()
                        if b.cmd and DESTRUCTIVE[b.cmd] and os.clock() > armedUntil then
                            armedUntil = os.clock() + 2.5
                            btn.Text = DESTRUCTIVE_LABEL
                            task.delay(2.5, function()
                                if btn.Parent and os.clock() >= armedUntil then btn.Text = b[1] end
                            end)
                            return
                        end
                        armedUntil = 0
                        btn.Text = b[1]
                        if b.run then b.run() else send(b.cmd, b.target) end
                    end)
                end
            end

            -- emotes start on a shared server time, so every alt moves on the same frame
            local function emoteAt()
                return ("%.2f"):format(workspace:GetServerTimeNow() + (sendVia == "Local file" and 0.2 or 1.6))
            end

            presetGroup("MOVE", {
                { "follow", cmd = "follow", target = true },
                { "go to", cmd = "goto", target = true },
                { "orbit", cmd = "orbit", target = true },
                { "bring", cmd = "bring" },
                { "stop", cmd = "stop" },
                { "jump", cmd = "jump" },
            })
            local formButtons = {}
            for _, name in ipairs(FORMATION_ORDER) do
                table.insert(formButtons, { name:lower(), form = name, run = function()
                    if formation then formation.pick(name) end
                end })
            end
            presetGroup("FORMATION", formButtons, function(b)
                if formation then formation.preview(b and b.form) end
            end)
            local EMOTE_LABELS = {
                dance = "dance", dance2 = "dance 2", dance3 = "dance 3", wave = "wave",
                point = "point", cheer = "cheer", laugh = "laugh",
            }
            local emoteButtons = {}
            for _, name in ipairs(EMOTES) do
                table.insert(emoteButtons, { EMOTE_LABELS[name] or name, run = function()
                    send("emote " .. name .. " " .. emoteAt())
                end })
            end
            table.insert(emoteButtons, { "stop emote", cmd = "emote stop" })
            presetGroup("EMOTES", emoteButtons)
            presetGroup("COMBAT", {
                { "aura on", cmd = "punch on" },
                { "aura off", cmd = "punch off" },
                { "lock target", run = function()
                    if not selectedTarget then
                        say("type a target first (not me)", Amber)
                        return
                    end
                    if app.isBotTeam(selectedTarget) then
                        say("that's one of your bots, pick someone else", Amber)
                        return
                    end
                    send("lock", true)
                end },
                { "lock nearest", cmd = "lock nearest" },
                { "unlock", cmd = "lock off" },
                { "defend", cmd = "defend", target = true },
                { "defend near", cmd = "defend near", target = true },
                { "stop defend", cmd = "defend off" },
            })
            presetGroup("ACCOUNT", {
                { "sit", cmd = "sit" },
                { "reset", cmd = "reset" },
                { "rejoin", cmd = "rejoin" },
                { "hop", cmd = "hop" },
                { "stop everything", cmd = "panic", danger = true },
            })

            -- bots list
            local botBox = section(leftCol, "Bots", 2, 220)
            local rows = {}

            local function botRow(order, name)
                local r = make("TextButton", {
                    Size = UDim2.new(1, 0, 0, name and 40 or 28),
                    BackgroundColor3 = Dark,
                    BackgroundTransparency = 0.45,
                    Text = "",
                    AutoButtonColor = false,
                    LayoutOrder = order,
                }, botBox)
                corner(r, 8)
                local row = { btn = r, name = name, edge = stroke(r, 0.85, 1) }
                row.dot = make("Frame", {
                    Position = UDim2.fromOffset(10, name and 9 or 10),
                    Size = UDim2.fromOffset(8, 8),
                    BackgroundColor3 = name and Grey or Purple,
                    BorderSizePixel = 0,
                }, r)
                corner(row.dot, 4)
                row.title = label(r, {
                    Position = UDim2.fromOffset(24, name and 4 or 0),
                    Size = UDim2.new(1, -110, 0, name and 16 or 28),
                    Text = name and ("#%d  %s"):format(order - 1, name) or "all bots",
                    TextSize = 12,
                    Font = Enum.Font.GothamBold,
                    TextWrapped = false,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                row.right = label(r, {
                    AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.new(1, -8, 0, name and 5 or 0),
                    Size = UDim2.fromOffset(90, name and 14 or 28),
                    Text = "",
                    TextColor3 = Muted,
                    TextSize = 10,
                    Font = Enum.Font.Code,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    TextWrapped = false,
                })
                if name then
                    row.task = label(r, {
                        Position = UDim2.fromOffset(24, 21),
                        Size = UDim2.new(1, -32, 0, 14),
                        Text = "",
                        TextColor3 = Muted,
                        TextSize = 11,
                        TextWrapped = false,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                    })
                end
                r.MouseButton1Click:Connect(function()
                    selectedBot = name or nil
                    refreshBots()
                end)
                return row
            end

            local function ago(ms)
                local s = math.max(0, math.floor(ms / 1000))
                return ("%d:%02d ago"):format(math.floor(s / 60), s % 60)
            end

            refreshBots = function()
                if paintTarget then paintTarget() end
                local online = 0
                local now = DateTime.now().UnixTimestampMillis
                for _, row in ipairs(rows) do
                    local sel = row.name == selectedBot
                    row.btn.BackgroundColor3 = sel and Purple or Dark
                    row.btn.BackgroundTransparency = sel and 0.45 or 0.45
                    row.edge.Color = sel and Pink or Purple
                    row.edge.Transparency = sel and 0.15 or 0.85
                    if row.name then
                        local text, color, data = botStatusOf(row.name)
                        if text == "ONLINE" or text == "MANUAL" then online += 1 end
                        row.dot.BackgroundColor3 = color
                        if (text == "ONLINE" or text == "MANUAL") and data then
                            local ping, fps = tonumber(data.ping), tonumber(data.fps)
                            row.right.Text = (ping and (ping .. "ms") or "") .. (ping and fps and " " or "")
                                .. (fps and (fps .. "fps") or "")
                            row.right.TextColor3 = (ping and ping > 250 or fps and fps < 20) and Amber or Muted
                        elseif data and type(data.t) == "number" then
                            row.right.Text = ago(now - data.t)
                            row.right.TextColor3 = Amber
                        else
                            row.right.Text = text:lower()
                            row.right.TextColor3 = color
                        end
                        if text == "STALE" then
                            row.task.Text = "heartbeat stopped"
                        elseif data then
                            local t = type(data.task) == "string" and data.task:lower() or "idle"
                            local h = tonumber(data.height)
                            row.task.Text = t .. ((h and h ~= 0) and ("  |  height " .. h) or "")
                        elseif text == "NO SCRIPT" then
                            row.task.Text = "in server, " .. NAMES.title .. " isn't running"
                        else
                            row.task.Text = text == "OTHER SERVER" and "in another server" or "not in this server"
                        end
                    end
                end
                local all = rows[1]
                if all and not all.name then
                    all.right.Text = ("%d/%d online"):format(online, #BOT_ALTS)
                    all.right.TextColor3 = online > 0 and Green or Muted
                    all.dot.BackgroundColor3 = online > 0 and Green or Purple
                end
            end

            local noAltsHint = bodyText(botBox, "No alts yet. Add them in the formation window or in Accounts below.", 100)
            local function rebuildBotRows()
                for _, row in ipairs(rows) do row.btn:Destroy() end
                table.clear(rows)
                if selectedBot and not table.find(BOT_ALTS, selectedBot) then selectedBot = nil end
                table.insert(rows, botRow(1, nil))
                for i, name in ipairs(BOT_ALTS) do table.insert(rows, botRow(i + 1, name)) end
                noAltsHint.Visible = #BOT_ALTS == 0
                refreshBots()
            end

            -- console
            local consoleBox = section(rightCol, "Console", 1, 2000)
            local consoleBar = make("Frame", {
                Size = UDim2.new(1, 0, 0, 24),
                BackgroundTransparency = 1,
                LayoutOrder = 1,
            }, consoleBox)
            make("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                HorizontalAlignment = Enum.HorizontalAlignment.Right,
                Padding = UDim.new(0, 5),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }, consoleBar)
            local function barButton(text, order, width)
                local b = make("TextButton", {
                    Size = UDim2.fromOffset(width, 24),
                    BackgroundColor3 = Dark,
                    BackgroundTransparency = 0.3,
                    Text = text,
                    TextColor3 = White,
                    TextSize = 11,
                    Font = Enum.Font.GothamSemibold,
                    AutoButtonColor = false,
                    LayoutOrder = order,
                }, consoleBar)
                corner(b, 6)
                stroke(b, 0.55, 1)
                b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundColor3 = Purple }) end)
                b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundColor3 = Dark }) end)
                return b
            end
            local mapBtn = barButton("map", 1, 44)
            local viaBtn = barButton("", 2, 64)
            local clearBtn = barButton("clear", 3, 50)

            local logList = make("ScrollingFrame", {
                Size = UDim2.new(1, 0, 0, 300),
                BackgroundColor3 = Color3.fromRGB(10, 5, 20),
                BackgroundTransparency = 0.25,
                BorderSizePixel = 0,
                ScrollBarThickness = 3,
                ScrollBarImageColor3 = Purple,
                CanvasSize = UDim2.new(),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                LayoutOrder = 2,
            }, consoleBox)
            corner(logList, 8)
            stroke(logList, 0.7, 1)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
                PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
            }, logList)
            make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, logList)
            local lines, lineOrder = {}, 0
            say = function(text, color)
                lineOrder += 1
                local l = label(logList, {
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Text = text,
                    TextColor3 = color or Muted,
                    TextSize = 11,
                    Font = Enum.Font.Code,
                    LayoutOrder = lineOrder,
                })
                table.insert(lines, l)
                while #lines > 80 do table.remove(lines, 1):Destroy() end
                -- stick to the bottom; CanvasPosition clamps to the real end
                task.defer(function()
                    if logList.Parent then logList.CanvasPosition = Vector2.new(0, 1e6) end
                end)
            end

            local input = make("TextBox", {
                Size = UDim2.new(1, 0, 0, 30),
                BackgroundColor3 = Color3.fromRGB(10, 5, 20),
                BackgroundTransparency = 0.25,
                BorderSizePixel = 0,
                Text = "",
                PlaceholderText = "type a command, enter to send",
                PlaceholderColor3 = Muted,
                TextColor3 = White,
                TextSize = 12,
                Font = Enum.Font.Code,
                TextXAlignment = Enum.TextXAlignment.Left,
                ClearTextOnFocus = false,
                LayoutOrder = 3,
            }, consoleBox)
            corner(input, 8)
            stroke(input, 0.7, 1)
            make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, input)
            input.FocusLost:Connect(function(enter)
                local text = input.Text:match("^%s*(.-)%s*$")
                if not enter or text == "" then return end
                input.Text = ""
                send(text)
            end)
            bodyText(consoleBox, "follow, goto, orbit <name> <radius> <speed>, formation <name> [spacing], "
                .. "height <studs>, walkto <x> <z>, defend <player|off> [radius] [near], emote <name|stop>, say <text>, set <toggle> on/off. "
                .. "file reaches alts on this PC in your server, chat reaches them anywhere.", 4)

            local function paintVia()
                viaBtn.Text = sendVia == "Local file" and "via file" or "via chat"
            end
            local function setVia(v)
                if v == "Local file" and not canFileSend then return end
                if v ~= "Local file" and v ~= "Public chat" then return end
                sendVia = v
                paintVia()
                app.markDirty()
            end
            -- registered like a cycle row so the config file keeps it
            app.controls.cycles["Send via"] = {
                get = function() return sendVia end,
                set = function(v)
                    if v == "Local file" and not canFileSend then return end
                    if v ~= "Local file" and v ~= "Public chat" then return end
                    sendVia = v
                    paintVia()
                end,
            }
            viaBtn.MouseButton1Click:Connect(function()
                setVia(sendVia == "Local file" and "Public chat" or "Local file")
                say("sending via " .. (sendVia == "Local file" and "local file" or "public chat"), Muted)
            end)
            clearBtn.MouseButton1Click:Connect(function()
                for _, l in ipairs(lines) do l:Destroy() end
                table.clear(lines)
            end)
            mapBtn.MouseButton1Click:Connect(function()
                if formation then formation.toggle() end
            end)
            paintVia()
            say("ready. pick a bot, or leave it on all bots, then hit a preset.", Green)

            -- formation window
            formation = buildFormationPanel(scope, {
                own = own,
                send = send,
                sendTo = function(bot, cmd, withTarget) send(cmd, withTarget, bot) end,
                botStatusOf = botStatusOf,
                loadBotAvatar = loadBotAvatar,
                getTarget = function() return selectedTarget end,
                getSelectedBot = function() return selectedBot end,
                setSelectedBot = function(name)
                    selectedBot = name
                    refreshBots()
                end,
                isTargeted = isTargeted,
                addAlt = function(name)
                    if not app.addBotAlt then return false, "Accounts isn't loaded" end
                    return app.addBotAlt(name)
                end,
                onListChanged = function(fn) table.insert(botListListeners, fn) end,
            })

            rebuildBotRows()
            table.insert(botListListeners, rebuildBotRows)

            -- poll the status files while the tab is open, and match answers to what we sent
            for _, name in ipairs(BOT_ALTS) do
                local d = readBotStatus(name)
                lastAck[name:lower()] = d and tonumber(d.at) or 0
            end
            task.spawn(function()
                while scope.alive and gui.Parent do
                    if p.Visible and gui.Enabled then
                        for _, name in ipairs(BOT_ALTS) do
                            local key = name:lower()
                            local d = readBotStatus(name)
                            botState[key] = d
                            local at = d and tonumber(d.at)
                            if at and at > (lastAck[key] or 0) and type(d.cmd) == "string" then
                                for _, e in ipairs(pending) do
                                    if e.results[key] and e.cmd == d.cmd and at >= e.at - 2000 then
                                        e.results[key] = nil
                                        if d.ok then
                                            say(("  %s  ok%s"):format(name,
                                                type(d.msg) == "string" and ("  |  " .. d.msg:lower()) or ""), Green)
                                        else
                                            say(("  %s  failed: %s"):format(name,
                                                type(d.msg) == "string" and d.msg or "?"), Red)
                                        end
                                        break
                                    end
                                end
                                lastAck[key] = at
                            end
                        end
                        refreshBots()
                    end
                    -- anyone who never answered
                    for i = #pending, 1, -1 do
                        local e = pending[i]
                        if os.clock() - e.clock > 6 then
                            local silent = {}
                            for _, n in pairs(e.results) do table.insert(silent, n) end
                            if #silent > 0 then say("  no reply: " .. table.concat(silent, ", "), Muted) end
                            table.remove(pending, i)
                        end
                    end
                    task.wait(0.5)
                end
            end)

            own(Players.PlayerAdded:Connect(function() refreshBots() end))
            own(Players.PlayerRemoving:Connect(function(plr)
                task.defer(function()
                    if selectedTarget == plr then
                        selectedTarget = nil
                        say(plr.Name .. " left, target is you again", Amber)
                    end
                    refreshBots()
                end)
            end))
            paintTarget()
        end

        local function teardownRole()
            if not scope then return end
            local old = scope
            scope = nil
            old.alive = false
            if old.onStop then
                local ok, err = pcall(old.onStop)
                if not ok then warn(LOG .. "bots: stop on role change failed: " .. tostring(err)) end
            end
            for _, c in ipairs(old.conns) do c:Disconnect() end
            table.clear(old.conns)
            for _, fn in ipairs(old.cleanup) do
                local ok, err = pcall(fn)
                if not ok then warn(LOG .. "bots: cleanup on role change failed: " .. tostring(err)) end
            end
            table.clear(old.cleanup)
            table.clear(botListListeners)
            for kind, names in pairs(ROLE_CONTROLS) do
                for _, name in ipairs(names) do
                    if app.controls[kind] then app.controls[kind][name] = nil end
                    app.bindChips[name] = nil
                    app.bindActions[name] = nil
                end
            end
            if app.capturing and not app.bindChips[app.capturing] then app.capturing = nil end
            for _, child in ipairs(roleHolder:GetChildren()) do
                if not child:IsA("UIListLayout") then child:Destroy() end
            end
        end

        local function buildRole()
            scope = { alive = true, conns = {}, cleanup = {} }
            role, slot = computeRole()
            local ok, err = pcall(function()
                if role == "Bot" then
                    buildBotSide(scope)
                elseif role == "Controller" then
                    buildControllerSide(scope)
                else
                    local box = section(roleHolder, "Bots", 1)
                    bodyText(box, BOT_CONTROLLER == ""
                        and "Bots are off. Set a controller and add alts in Accounts below."
                        or "This account isn't the controller or an alt. Hit Use me or Add me in Accounts below.", 1)
                end
            end)
            if not ok then
                warn(LOG .. "bots: building the " .. role .. " panel failed: " .. tostring(err))
                bodyText(section(roleHolder, "Bots", 99), "Couldn't build the " .. role
                    .. " panel, see console (F9).", 1)
            end
        end

        local function applyRole()
            local nowRole, nowSlot = computeRole()
            if scope and nowRole == role then
                if nowSlot ~= slot then slot = nowSlot end
                if scope.onSlot then pcall(scope.onSlot) end
                return false
            end
            teardownRole()
            buildRole()
            return true
        end

        local accountsRefresh   -- set by buildAccounts

        local function afterListChange()
            local switched = applyRole()
            if not switched then
                for _, fn in ipairs(botListListeners) do pcall(fn) end
            end
            return switched
        end

        -- pick up list changes made on other accounts
        task.spawn(function()
            while gui.Parent do
                task.wait(2)
                local raw = botFile.read()
                if type(raw) == "string" and raw ~= botFile.raw and botFile.apply(raw) then
                    botFile.raw = raw
                    afterListChange()
                    if accountsRefresh then accountsRefresh("Updated from another account.") end
                end
            end
        end)

        -- accounts editor, shown on every account
        local function buildAccounts(order)
            local box = section(p, "Accounts", order)
            local canSave = type(writefile) == "function"

            local function inputBox(parent, placeholder, size, position)
                local tb = make("TextBox", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Size = size,
                    Position = position,
                    BackgroundColor3 = Dark,
                    BackgroundTransparency = 0.3,
                    BorderSizePixel = 0,
                    Text = "",
                    PlaceholderText = placeholder,
                    PlaceholderColor3 = Muted,
                    TextColor3 = White,
                    TextSize = 12,
                    Font = Enum.Font.Gotham,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ClearTextOnFocus = false,
                }, parent)
                corner(tb, 6)
                stroke(tb, 0.7, 1)
                make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, tb)
                return tb
            end

            local function smallButton(parent, text, width, position, color)
                local b = make("TextButton", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Size = UDim2.fromOffset(width, 26),
                    Position = position,
                    BackgroundColor3 = color or Purple,
                    BackgroundTransparency = 0.35,
                    Text = text,
                    TextColor3 = White,
                    TextSize = 12,
                    Font = Enum.Font.GothamBold,
                    AutoButtonColor = false,
                }, parent)
                corner(b, 7)
                hoverFade(b)
                return b
            end

            local note = bodyText(box, "", 1)
            local function flash(text)
                note.Text = text
                note.TextColor3 = Amber
            end

            -- controller row
            local ctlCard = card(box, 2)
            label(ctlCard, {
                Size = UDim2.fromOffset(80, 44),
                Position = UDim2.fromOffset(12, 0),
                Text = "Controller",
                Font = Enum.Font.GothamSemibold,
                TextWrapped = false,
            })
            local ctlInput = inputBox(ctlCard, "Main's username", UDim2.new(1, -170, 0, 26), UDim2.new(1, -78, 0.5, 0))
            local useMe = smallButton(ctlCard, "Use me", 60, UDim2.new(1, -10, 0.5, 0))

            -- alt rows
            local altHolder = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                LayoutOrder = 3,
            }, box)
            make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, altHolder)

            -- add row
            local addCard = card(box, 4)
            local addInput = inputBox(addCard, "Alt username", UDim2.new(1, -150, 0, 26), UDim2.new(1, -140, 0.5, 0))
            addInput.AnchorPoint = Vector2.new(0, 0.5)
            addInput.Position = UDim2.new(0, 10, 0.5, 0)
            local addBtn = smallButton(addCard, "Add", 52, UDim2.new(1, -74, 0.5, 0))
            local addMe = smallButton(addCard, "Add me", 60, UDim2.new(1, -10, 0.5, 0))

            local function inList(name)
                for i, alt in ipairs(BOT_ALTS) do
                    if sameName(alt, name) then return i end
                end
                return nil
            end

            local renderAlts
            local function changed(what)
                local saved = saveBotList()
                renderAlts()
                ctlInput.Text = BOT_CONTROLLER
                local switched = afterListChange()

                local msg = what .. (saved and ", saved." or ", not saved (no writefile here).")
                if switched then
                    msg ..= (" This account is now %s."):format(
                        role == "Bot" and ("bot #" .. slot) or role:lower())
                end
                flash(msg)
            end

            local function moveAlt(i, dir)
                local j = i + dir
                if j < 1 or j > #BOT_ALTS then return end
                BOT_ALTS[i], BOT_ALTS[j] = BOT_ALTS[j], BOT_ALTS[i]
                changed("Moved " .. BOT_ALTS[j])
            end

            renderAlts = function()
                for _, child in ipairs(altHolder:GetChildren()) do
                    if child:IsA("Frame") then child:Destroy() end
                end
                for i, name in ipairs(BOT_ALTS) do
                    local row = card(altHolder, i)
                    row.Size = UDim2.new(1, 0, 0, 36)
                    label(row, {
                        Size = UDim2.new(1, -230, 1, 0),
                        Position = UDim2.fromOffset(12, 0),
                        Text = ("#%d  %s"):format(i, name),
                        Font = Enum.Font.GothamSemibold,
                        TextSize = 13,
                        TextWrapped = false,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                    })
                    local here = playerNamed(name) ~= nil
                    label(row, {
                        AnchorPoint = Vector2.new(1, 0.5),
                        Size = UDim2.fromOffset(70, 14),
                        Position = UDim2.new(1, -150, 0.5, 0),
                        Text = here and "IN SERVER" or "NOT HERE",
                        TextColor3 = here and Green or Muted,
                        TextSize = 10,
                        Font = Enum.Font.GothamBold,
                        TextXAlignment = Enum.TextXAlignment.Right,
                        TextWrapped = false,
                    })
                    local up = smallButton(row, "Up", 34, UDim2.new(1, -108, 0.5, 0))
                    local down = smallButton(row, "Dn", 34, UDim2.new(1, -70, 0.5, 0))
                    local remove = smallButton(row, "X", 26, UDim2.new(1, -8, 0.5, 0), Red)
                    up.Size, down.Size, remove.Size = UDim2.fromOffset(34, 24), UDim2.fromOffset(34, 24), UDim2.fromOffset(26, 24)
                    up.MouseButton1Click:Connect(function() moveAlt(i, -1) end)
                    down.MouseButton1Click:Connect(function() moveAlt(i, 1) end)
                    remove.MouseButton1Click:Connect(function()
                        local idx = inList(name)
                        if idx then table.remove(BOT_ALTS, idx) end
                        changed("Removed " .. name)
                    end)
                end
            end

            local function addAlt(name)
                name = (name or ""):match("^%s*@?(.-)%s*$")
                local problem = (not validUsername(name) and "That isn't a valid username")
                    or (sameName(name, BOT_CONTROLLER) and (name .. " is the controller, can't be an alt too"))
                    or (inList(name) and (name .. " is already an alt"))
                    or (#BOT_ALTS >= 12 and "12 alts max")
                if problem then
                    flash(problem)
                    return
                end
                -- use the real capitalisation if they're in the server
                local plr = playerNamed(name)
                table.insert(BOT_ALTS, plr and plr.Name or name)
                addInput.Text = ""
                changed("Added " .. (plr and plr.Name or name))
            end
            -- same checks, for the formation window's add box
            app.addBotAlt = function(name)
                name = (name or ""):match("^%s*@?(.-)%s*$")
                local problem = (not validUsername(name) and "That isn't a valid username")
                    or (sameName(name, BOT_CONTROLLER) and (name .. " is the controller, can't be an alt too"))
                    or (inList(name) and (name .. " is already an alt"))
                    or (#BOT_ALTS >= 12 and "12 alts max")
                if problem then return false, problem end
                local plr = playerNamed(name)
                local added = plr and plr.Name or name
                table.insert(BOT_ALTS, added)
                changed("Added " .. added)
                return true, "Added " .. added
            end

            local function setController(name)
                name = (name or ""):match("^%s*@?(.-)%s*$")
                if name ~= "" and not validUsername(name) then
                    ctlInput.Text = BOT_CONTROLLER
                    flash("That isn't a valid username")
                    return
                end
                local plr = name ~= "" and playerNamed(name)
                name = plr and plr.Name or name
                if sameName(name, BOT_CONTROLLER) then
                    ctlInput.Text = BOT_CONTROLLER
                    return
                end
                local idx = name ~= "" and inList(name)
                if idx then table.remove(BOT_ALTS, idx) end   -- can't be both
                BOT_CONTROLLER = name
                changed(name == "" and "Bots turned off" or ("Controller set to " .. name))
            end

            ctlInput.Text = BOT_CONTROLLER
            ctlInput.FocusLost:Connect(function() setController(ctlInput.Text) end)
            useMe.MouseButton1Click:Connect(function() setController(player.Name) end)
            addInput.FocusLost:Connect(function(enter) if enter then addAlt(addInput.Text) end end)
            addBtn.MouseButton1Click:Connect(function() addAlt(addInput.Text) end)
            addMe.MouseButton1Click:Connect(function() addAlt(player.Name) end)

            track(Players.PlayerAdded:Connect(function() renderAlts() end))
            track(Players.PlayerRemoving:Connect(function() task.defer(renderAlts) end))

            accountsRefresh = function(msg)
                renderAlts()
                if not ctlInput:IsFocused() then ctlInput.Text = BOT_CONTROLLER end
                if msg then flash(msg) end
            end

            renderAlts()
            note.Text = canSave
                and ("Saved to " .. BOT_FILE .. ", shared with every account on this PC.")
                or "Your executor can't write files, changes only last until you leave."
            bodyText(box, "New alt: run " .. NAMES.title .. " and hit Add me, or add it from your main.", 5)
        end

        buildRole()
        buildAccounts(2)
    end
    buildBots()
end

-- MM2
if GAME == "mm2" then
    -- own function so its locals don't count toward the main chunk
    local function buildMM2Page()
        local p = newPage("MM2")
        pages.MM2 = p

        -- MM2 names. common knowledge, NOT confirmed on the current game build.
        -- if a feature keeps saying it found nothing, check these names in Dex and fix them here
        local MM2 = {
            KNIFE    = "Knife",        -- Tool the murderer carries
            GUN      = "Gun",          -- Tool the sheriff (or a hero who picked it up) carries
            GUN_DROP = "GunDrop",      -- BasePart that spawns where the sheriff died
            COIN     = "Coin_Server",  -- BasePart for each coin on the map
            -- RemoteFunction that returns everyone's round data, roles included, from the moment the
            -- round starts (before weapons are handed out). expected shape: { [username] = { Role = "Murderer" } }
            ROLE_REMOTE = "GetPlayerData",
        }
        local LEAD = 0.12   -- seconds of murderer movement to aim ahead by. untuned
        local SHERIFF_COL = Color3.fromRGB(110, 150, 255)
        local ROLE_COL = { Murderer = Red, Sheriff = SHERIFF_COL, Innocent = Green }
        local touch = firetouchinterest
        local conns = {}
        local function own(c) table.insert(conns, c) return c end

        -- roles come from who carries the knife and the gun, in their hands or their backpack
        local function holds(plr, toolName)
            for _, holder in ipairs({ plr.Character, plr:FindFirstChildOfClass("Backpack") }) do
                local t = holder and holder:FindFirstChild(toolName)
                if t and t:IsA("Tool") then return true end
            end
            return false
        end
        -- roles the game itself reports, refreshed every second, so roles show during the countdown
        -- before anyone has their weapon. weapons still win when they're out (a hero who picks up the gun)
        local serverRoles, serverRolesAt = {}, 0
        local ROLE_NAMES = { Murderer = "Murderer", Sheriff = "Sheriff", Hero = "Sheriff", Innocent = "Innocent" }
        task.spawn(function()
            local RS = game:GetService("ReplicatedStorage")
            local remote, lastLook, warned = nil, 0, false
            while gui.Parent do
                if not (remote and remote.Parent) and os.clock() - lastLook > 5 then
                    lastLook = os.clock()
                    local found = RS:FindFirstChild(MM2.ROLE_REMOTE, true)
                    remote = (found and found:IsA("RemoteFunction")) and found or nil
                    if not remote and not warned then
                        warned = true
                        warn(LOG .. "mm2: role data '" .. MM2.ROLE_REMOTE .. "' not found, roles show once weapons are out")
                    end
                end
                if remote then
                    local ok, data = pcall(remote.InvokeServer, remote)
                    if ok and type(data) == "table" then
                        local fresh = {}
                        for name, info in pairs(data) do
                            local r = type(info) == "table" and ROLE_NAMES[info.Role]
                            if type(name) == "string" and r then fresh[name] = r end
                        end
                        serverRoles, serverRolesAt = fresh, os.clock()
                    end
                end
                task.wait(1)
            end
        end)

        local function roleOf(plr)
            if holds(plr, MM2.KNIFE) then return "Murderer" end
            if holds(plr, MM2.GUN) then return "Sheriff" end
            if os.clock() - serverRolesAt < 3 then
                local r = serverRoles[plr.Name]
                if r then return r end
            end
            return "Innocent"
        end
        -- a round is on when anyone has a weapon, or the game's own data has a murderer in it
        local function roundFromServer()
            if os.clock() - serverRolesAt >= 3 then return false end
            for _, r in pairs(serverRoles) do
                if r == "Murderer" then return true end
            end
            return false
        end
        local function liveRoot(plr)
            local char = plr and plr.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 then return root end
            return nil
        end

        -- gun drop + coins: found once, then kept up to date as the map changes
        local drops, coins, visited = {}, {}, {}
        local function trackPart(d)
            if not d:IsA("BasePart") then return end
            if d.Name == MM2.GUN_DROP then drops[d] = true
            elseif d.Name == MM2.COIN then coins[d] = true end
        end
        task.spawn(function()
            for i, d in ipairs(workspace:GetDescendants()) do
                trackPart(d)
                if i % 4000 == 0 then task.wait() end
            end
        end)
        own(workspace.DescendantAdded:Connect(trackPart))
        local function currentDrop()
            for part in pairs(drops) do
                if part.Parent and part:IsDescendantOf(workspace) then return part end
                drops[part] = nil
            end
            return nil
        end

        local leftCol, rightCol = twoColumns(p, 1)
        local murdererPlr = nil   -- refreshed 4 times a second by the live loop below

        ---------------------------------------------------------------- round
        local round = section(leftCol, "Round", 1)
        local info = card(round, 1)
        info.Size = UDim2.new(1, 0, 0, 104)
        local rows = {}
        for i, name in ipairs({ "Murderer", "Sheriff", "Gun", "You" }) do
            label(info, {
                Position = UDim2.fromOffset(12, 8 + (i - 1) * 23),
                Size = UDim2.fromOffset(80, 20),
                Text = name,
                TextColor3 = Muted,
                TextSize = 12,
                Font = Enum.Font.GothamBold,
                TextWrapped = false,
            })
            rows[name] = label(info, {
                Position = UDim2.fromOffset(92, 8 + (i - 1) * 23),
                Size = UDim2.new(1, -104, 0, 20),
                Text = "-",
                TextSize = 13,
                Font = Enum.Font.GothamSemibold,
                TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
        end

        local espOn = false
        toggleRow(round, "Role ESP", false, 2, function(on) espOn = on end)

        -- what each ESP tag shows. any change re-applies to every tag on the next update
        local marks = {}   -- Player -> { tag, box, card, name, row, chip, dot, dist, hl, shown }
        local style = { glow = true, card = true, user = true, dist = true, chip = true, innocents = true, size = 100 }
        local function restyle()
            for _, m in pairs(marks) do m.shown = {} end
        end
        local styleBox = section(leftCol, "ESP Style", 2, 260)
        local function styleToggle(name, key, order)
            toggleRow(styleBox, name, style[key], order, function(on)
                style[key] = on
                restyle()
            end)
        end
        styleToggle("ESP glow", "glow", 1)
        styleToggle("ESP card", "card", 2)
        styleToggle("ESP username", "user", 3)
        styleToggle("ESP distance", "dist", 4)
        styleToggle("ESP role tag", "chip", 5)
        styleToggle("ESP innocents", "innocents", 6)
        sliderRow(styleBox, "ESP tag size", 50, 150, style.size, "%", 7, function(v)
            style.size = v
            restyle()
        end)
        -- color pickers: a row of swatches per role. saved like any other option (by color name)
        local SWATCHES = {
            { "Red",    Color3.fromRGB(255, 95, 110) },  { "Pink",   Color3.fromRGB(255, 125, 225) },
            { "Orange", Color3.fromRGB(255, 160, 64) },  { "Yellow", Color3.fromRGB(255, 224, 90) },
            { "Green",  Color3.fromRGB(90, 255, 130) },  { "Cyan",   Color3.fromRGB(110, 210, 255) },
            { "Blue",   Color3.fromRGB(110, 150, 255) }, { "Purple", Color3.fromRGB(175, 100, 255) },
            { "White",  Color3.fromRGB(245, 240, 255) },
        }
        local function colorRow(name, roleKey, default, order)
            local c = card(styleBox, order)
            c.Size = UDim2.new(1, 0, 0, 58)
            label(c, {
                Position = UDim2.fromOffset(12, 6),
                Size = UDim2.new(1, -24, 0, 18),
                Text = name,
                Font = Enum.Font.GothamSemibold,
                TextWrapped = false,
            })
            local strip = make("Frame", {
                Position = UDim2.fromOffset(12, 30),
                Size = UDim2.new(1, -24, 0, 20),
                BackgroundTransparency = 1,
            }, c)
            make("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                Padding = UDim.new(0, 4),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }, strip)
            local current = default
            local rings = {}
            local function pick(colorName, fromUser)
                local found = nil
                for _, sw in ipairs(SWATCHES) do
                    if sw[1] == colorName then found = sw[2] end
                end
                if not found then return end
                current = colorName
                ROLE_COL[roleKey] = found
                for nm, ring in pairs(rings) do ring.Enabled = nm == colorName end
                restyle()
                if fromUser then app.markDirty() end
            end
            for i, sw in ipairs(SWATCHES) do
                local b = make("TextButton", {
                    Size = UDim2.fromOffset(16, 16),
                    BackgroundColor3 = sw[2],
                    Text = "",
                    AutoButtonColor = false,
                    LayoutOrder = i,
                }, strip)
                make("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
                rings[sw[1]] = make("UIStroke", {
                    Color = White, Thickness = 2, Enabled = false,
                    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
                }, b)
                b.MouseButton1Click:Connect(function() pick(sw[1], true) end)
            end
            pick(default, false)
            app.controls.cycles[name] = {
                get = function() return current end,
                set = function(v) if v ~= current then pick(v, false) end end,
            }
        end
        colorRow("Murderer color", "Murderer", "Red", 8)
        colorRow("Sheriff color", "Sheriff", "Blue", 9)
        colorRow("Innocent color", "Innocent", "Green", 10)

        bodyText(styleBox, "Turn off the card for plain outlined text, or turn off everything but the username "
            .. "for just names. Innocents off shows only the murderer and sheriff. Colors apply to the glow, "
            .. "card border and role tag.", 11)
        bodyText(round, "Roles show from the start of the round, during the countdown, and stay right when the gun changes hands. "
            .. "The murderer glows red, the sheriff blue and innocents green.", 3)

        ---------------------------------------------------------------- silent aim
        -- every gun shot goes to the murderer, wherever you aim. no circle, no range limit
        local silentBox = section(leftCol, "Silent Aim", 3)
        local silent = { on = false, head = false, lead = true }
        toggleRow(silentBox, "Silent aim", false, 1, function(on) silent.on = on end)
        cycleRow(silentBox, "Aim at", { "Body", "Head" }, "Body", 2, function(v) silent.head = v == "Head" end)
        toggleRow(silentBox, "Lead moving targets", true, 3, function(on) silent.lead = on end)
        bodyText(silentBox, "Every shot from the gun goes to the murderer, wherever you're aiming. "
            .. "It never targets anyone else, so you can't shoot an innocent by accident.", 4)

        ---------------------------------------------------------------- sheriff
        local sheriffBox = section(rightCol, "Sheriff", 1)
        local sharp = false
        local mbBusy = false        -- true while a magic bullet shot is in flight
        local aimPoint = nil        -- where redirected shots go, refreshed every frame
        toggleRow(sheriffBox, "Sharp shooter", false, 1, function(on) sharp = on end)

        local mbCard = card(sheriffBox, 2)
        local mbLabel = label(mbCard, {
            Size = UDim2.new(1, -180, 1, 0),
            Position = UDim2.fromOffset(12, 0),
            Text = "Magic bullet",
            Font = Enum.Font.GothamSemibold,
            TextWrapped = false,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        app.keyChip(mbCard, "Magic bullet", UDim2.new(1, -78, 0.5, 0))
        local fireBtn = make("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            Size = UDim2.fromOffset(60, 28),
            Position = UDim2.new(1, -10, 0.5, 0),
            BackgroundColor3 = Purple,
            BackgroundTransparency = 0.35,
            Text = "Fire",
            TextColor3 = White,
            TextSize = 13,
            Font = Enum.Font.GothamBold,
            AutoButtonColor = false,
        }, mbCard)
        corner(fireBtn, 8)
        hoverFade(fireBtn)
        bodyText(sheriffBox, "Sharp shooter sends every shot you fire to the murderer, aiming a little ahead of where "
            .. "they're running. Magic bullet hops you right behind the murderer, fires, and puts you back, so walls "
            .. "don't matter. Both need you to have the gun.", 3)

        -- where the next shot should land, worked out every frame: the murderer, while you hold the gun
        local function aimPart(plr)
            local char = plr.Character
            if silent.head then
                local h = char and char:FindFirstChild("Head")
                if h and liveRoot(plr) then return h end
            end
            return liveRoot(plr)
        end

        own(RunService.RenderStepped:Connect(function()
            aimPoint = nil
            if not (silent.on or sharp or mbBusy) then return end
            local char = player.Character
            local tool = char and char:FindFirstChildOfClass("Tool")
            local murderer = murdererPlr
            if not tool or tool.Name ~= MM2.GUN or not murderer or murderer == player then return end
            local part = aimPart(murderer)
            local root = liveRoot(murderer)
            if not part or not root then return end
            aimPoint = silent.lead and (part.Position + root.AssemblyLinearVelocity * LEAD) or part.Position
        end))

        -- rewrite the aim position in whatever remote the gun fires. assumes the shot remote lives
        -- inside the Gun tool (unconfirmed): if shots aren't redirected, spy the remote the gun fires
        -- inside a namecall hook every ':' call overwrites the method name the game used, so this hook
        -- only uses dot calls, and puts the name back before handing the call on
        local setMethod = setnamecallmethod
        local findChild, isDescendant = game.FindFirstChild, game.IsDescendantOf
        local hooked, hookErr = pcall(function()
            local oldNc
            oldNc = hookmetamethod(game, "__namecall", newcclosure(function(...)
                if not aimPoint or not app.alive or checkcaller() then return oldNc(...) end
                local method = getnamecallmethod()
                if method ~= "FireServer" and method ~= "InvokeServer" then return oldNc(...) end
                local okArgs, args = pcall(function(...)
                    local remote = ...
                    local char = player.Character
                    local gun = char and findChild(char, MM2.GUN)
                    if not gun or typeof(remote) ~= "Instance" or not isDescendant(remote, gun) then return nil end
                    -- the aim point is the far-away position argument, our own position stays as it is
                    local root = findChild(char, "HumanoidRootPart")
                    local here = root and root.Position
                    local packed = table.pack(...)
                    local changed = false
                    for i = 2, packed.n do
                        local a = packed[i]
                        if typeof(a) == "Vector3" and (not here or (a - here).Magnitude > 4) then
                            packed[i], changed = aimPoint, true
                        elseif typeof(a) == "CFrame" and (not here or (a.Position - here).Magnitude > 4) then
                            packed[i], changed = CFrame.new(aimPoint), true
                        end
                    end
                    return changed and packed or nil
                end, ...)
                if setMethod then setMethod(method) end
                if okArgs and args then return oldNc(table.unpack(args, 1, args.n)) end
                return oldNc(...)
            end))
        end)
        if not hooked then
            warn(LOG .. "mm2 aim: couldn't hook namecall (" .. tostring(hookErr) .. "), shots won't be redirected")
        end

        local function magicBullet()
            if mbBusy then return end
            local target = murdererPlr
            local tRoot = target and target ~= player and liveRoot(target)
            if not tRoot then error("no murderer to shoot yet", 0) end
            local character, humanoid, root = getCharacterParts()
            local gun = character:FindFirstChild(MM2.GUN)
            if not (gun and gun:IsA("Tool")) then
                local bp = player:FindFirstChildOfClass("Backpack")
                gun = bp and bp:FindFirstChild(MM2.GUN)
                if not (gun and gun:IsA("Tool")) then error("you don't have the gun", 0) end
                humanoid:EquipTool(gun)
                task.wait(0.25)
            end
            mbBusy = true
            local ok, err = pcall(function()
                leaveSeat(humanoid)
                local back = root.CFrame
                -- 6 studs behind them (characters face -Z), a stud up, looking at them
                local spot = (tRoot.CFrame * CFrame.new(0, 1, 6)).Position
                moveTo(character, root, CFrame.lookAt(spot, tRoot.Position))
                RunService.Heartbeat:Wait()
                gun:Activate()
                task.wait(0.2)
                if root.Parent then moveTo(character, root, back) end
            end)
            mbBusy = false
            if not ok then error(err, 0) end
        end

        local function fireMagicBullet()
            if mbBusy then return end
            task.spawn(function()
                fireBtn.Text = "..."
                local ok, err = pcall(magicBullet)
                if not ok then
                    local why = tostring(err):gsub("^.-:%d+: ", "")
                    warn(LOG .. "magic bullet: " .. why)
                    mbLabel.Text = "Magic bullet  (" .. why .. ")"
                end
                fireBtn.Text = ok and "Fired" or "Can't"
                task.wait(1.5)
                if fireBtn.Parent then
                    fireBtn.Text = "Fire"
                    mbLabel.Text = "Magic bullet"
                end
            end)
        end
        fireBtn.MouseButton1Click:Connect(fireMagicBullet)
        app.bindActions["Magic bullet"] = fireMagicBullet

        ---------------------------------------------------------------- gun
        local gunBox = section(rightCol, "Gun", 2)
        local grabbing, lastGrab = false, 0
        local function grabGun()
            if grabbing then return end
            local drop = currentDrop()
            if not drop then error("no dropped gun on the map right now", 0) end
            grabbing = true
            lastGrab = os.clock()
            local ok, err = pcall(function()
                local character, humanoid, root = getCharacterParts()
                leaveSeat(humanoid)
                local back = root.CFrame
                moveTo(character, root, CFrame.new(drop.Position + Vector3.new(0, 2, 0)))
                if type(touch) == "function" then
                    pcall(touch, root, drop, 0)
                    task.wait()
                    pcall(touch, root, drop, 1)
                end
                task.wait(0.35)
                if root.Parent then moveTo(character, root, back) end
            end)
            grabbing = false
            if not ok then error(err, 0) end
        end
        buttonRow(gunBox, "Grab dropped gun", "Grab", 1, grabGun)
        local autoGrab = false
        toggleRow(gunBox, "Auto grab gun", false, 2, function(on) autoGrab = on end)
        local alertOn = true
        toggleRow(gunBox, "Gun drop alert", true, 3, function(on) alertOn = on end)
        bodyText(gunBox, "Teleports you to the dropped gun and straight back. Auto grab does it as soon as the gun drops, "
            .. "unless you're the murderer. The alert pops up at the top of your screen the moment the gun drops.", 4)

        -- the alert: a small pill at the top of the screen, slides in, shows live distance, slides out
        local alertGui = make("ScreenGui", {
            Name = NAMES.mm2Alert,
            IgnoreGuiInset = true,
            ResetOnSpawn = false,
            DisplayOrder = 5,
        }, playerGui)
        local pill = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, -60),
            Size = UDim2.fromOffset(0, 40),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = Color3.fromRGB(14, 9, 24),
            BackgroundTransparency = 0.1,
            BorderSizePixel = 0,
            Visible = false,
        }, alertGui)
        make("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)
        make("UIStroke", { Color = Amber, Thickness = 1.5, Transparency = 0.2 }, pill)
        make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 16) }, pill)
        make("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 10),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, pill)
        local beacon = make("Frame", {
            Size = UDim2.fromOffset(10, 10),
            BackgroundColor3 = Amber,
            BorderSizePixel = 0,
            LayoutOrder = 1,
        }, pill)
        make("UICorner", { CornerRadius = UDim.new(1, 0) }, beacon)
        make("TextLabel", {
            Size = UDim2.fromOffset(0, 20),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = 1,
            Text = "Gun dropped",
            TextColor3 = Color3.fromRGB(245, 240, 255),
            TextSize = 15,
            Font = Enum.Font.GothamBold,
            LayoutOrder = 2,
        }, pill)
        local alertDist = make("TextLabel", {
            Size = UDim2.fromOffset(0, 20),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = 1,
            Text = "",
            TextColor3 = Amber,
            TextSize = 13,
            Font = Enum.Font.RobotoMono,
            LayoutOrder = 3,
        }, pill)
        local alertUntil = 0
        local function setAlertDist(d)
            alertDist.Text = d and (d .. " st away") or ""
        end
        local function showGunAlert(d)
            if not alertOn then return end
            setAlertDist(d)
            alertUntil = os.clock() + 4
            pill.Visible = true
            tween(pill, 0.3, { Position = UDim2.new(0.5, 0, 0, 52) }, Enum.EasingStyle.Back)
            task.spawn(function()
                -- beacon blinks while the alert is up
                while os.clock() < alertUntil and pill.Parent do
                    tween(beacon, 0.25, { BackgroundTransparency = 0.7 })
                    task.wait(0.3)
                    tween(beacon, 0.25, { BackgroundTransparency = 0 })
                    task.wait(0.3)
                end
                if not pill.Parent then return end
                tween(pill, 0.25, { Position = UDim2.new(0.5, 0, 0, -60) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                task.wait(0.26)
                if os.clock() >= alertUntil then pill.Visible = false end
            end)
        end
        gui.Destroying:Connect(function() alertGui:Destroy() end)
        local lastDropSeen = nil

        ---------------------------------------------------------------- coins
        local coinBox = section(rightCol, "Coins", 3)
        local collecting, coinDelay = false, 400
        local coinStatus
        toggleRow(coinBox, "Collect coins", false, 1, function(on) collecting = on end)
        sliderRow(coinBox, "Coin delay", 150, 2000, coinDelay, " ms", 2, function(v) coinDelay = v end)
        coinStatus = bodyText(coinBox, "Teleports you from coin to coin. The delay is untuned: "
            .. "raise it if you get pulled back or kicked.", 3)

        task.spawn(function()
            while gui.Parent do
                if not collecting then
                    task.wait(0.25)
                else
                    local ok, err = pcall(function()
                        local character, humanoid, root = getCharacterParts()
                        local best, bestDist = nil, math.huge
                        local now = os.clock()
                        for coin in pairs(coins) do
                            if not coin.Parent or not coin:IsDescendantOf(workspace) then
                                coins[coin] = nil
                                visited[coin] = nil
                            elseif not visited[coin] or now - visited[coin] > 4 then
                                local d = (coin.Position - root.Position).Magnitude
                                if d < bestDist then best, bestDist = coin, d end
                            end
                        end
                        if not best then
                            coinStatus.Text = "No coins to collect right now. Waiting for the next round."
                            task.wait(1)
                            return
                        end
                        coinStatus.Text = "Collecting coins."
                        leaveSeat(humanoid)
                        visited[best] = now
                        moveTo(character, root, CFrame.new(best.Position))
                        if type(touch) == "function" then
                            pcall(touch, root, best, 0)
                            pcall(touch, root, best, 1)
                        end
                        task.wait(coinDelay / 1000)
                    end)
                    if not ok then
                        coinStatus.Text = "Paused: " .. (tostring(err):gsub("^.-:%d+: ", ""))
                        task.wait(1)
                    end
                end
            end
        end)

        ---------------------------------------------------------------- live state
        local espFolder = make("Folder", { Name = NAMES.mm2Folder }, playerGui)
        -- name tags sit directly in PlayerGui with ResetOnSpawn off: a respawn can clear a Folder there,
        -- which used to take every tag with it. leftovers from an older run get cleared first
        local TAG_PREFIX = NAMES.mm2Folder .. "Tag_"
        for _, child in ipairs(playerGui:GetChildren()) do
            if child.Name:sub(1, #TAG_PREFIX) == TAG_PREFIX then child:Destroy() end
        end
        -- one name tag per player that lives for the whole session: rounds only move it to the new
        -- body (Adornee), they never delete it, so the text can't break or flicker between rounds.
        -- the glow lives in the character and is simply made again if the game wipes it
        -- marks (one tag per player) is declared up in the ESP Style section
        local function tagFor(plr)
            local m = marks[plr]
            if m and m.tag.Parent == playerGui then return m end
            -- the old tag and glow (if any) go first, then a fresh entry is built
            if m then
                if m.tag then pcall(m.tag.Destroy, m.tag) end
                if m.hl then pcall(m.hl.Destroy, m.hl) end
            end
            m = {}
            m.tag = make("BillboardGui", {
                Name = TAG_PREFIX .. plr.Name,
                AlwaysOnTop = true,
                LightInfluence = 0,
                Size = UDim2.fromOffset(200, 46),
                StudsOffset = Vector3.new(0, 3.1, 0),
                MaxDistance = 100000,
                ResetOnSpawn = false,
                Enabled = false,
            }, playerGui)

            -- small card that grows to fit the name, sitting on a pointer to the player.
            -- both live in one holder whose UIScale shrinks them toward the player on phones / far away
            m.box = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 1),
                Position = UDim2.fromScale(0.5, 1),
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
            }, m.tag)
            m.scale = make("UIScale", { Scale = 1 }, m.box)
            m.tail = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, 0, 1, -5),
                Size = UDim2.fromOffset(7, 7),
                Rotation = 45,
                BackgroundColor3 = Color3.fromRGB(14, 9, 24),
                BackgroundTransparency = 0.15,
                BorderSizePixel = 0,
            }, m.box)
            m.card = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 1),
                Position = UDim2.new(0.5, 0, 1, -6),
                Size = UDim2.fromOffset(0, 0),
                AutomaticSize = Enum.AutomaticSize.XY,
                BackgroundColor3 = Color3.fromRGB(14, 9, 24),
                BackgroundTransparency = 0.15,
                BorderSizePixel = 0,
            }, m.box)
            make("UICorner", { CornerRadius = UDim.new(0, 7) }, m.card)
            m.edge = make("UIStroke", {
                Color = Green,
                Thickness = 1,
                Transparency = 0.35,
                ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            }, m.card)
            make("UIPadding", {
                PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7),
                PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 4),
            }, m.card)
            make("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                HorizontalAlignment = Enum.HorizontalAlignment.Center,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 1),
            }, m.card)

            -- line 1: @username
            m.name = make("TextLabel", {
                Size = UDim2.fromOffset(0, 14),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundTransparency = 1,
                Text = "@" .. plr.Name,
                TextColor3 = Color3.fromRGB(245, 240, 255),
                TextSize = 12,
                Font = Enum.Font.GothamBold,
                LayoutOrder = 1,
            }, m.card)

            -- line 2: role chip (murderer / sheriff only) and the distance
            local row = make("Frame", {
                Size = UDim2.fromOffset(0, 13),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundTransparency = 1,
                LayoutOrder = 2,
            }, m.card)
            make("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 5),
            }, row)
            m.sus = make("TextLabel", {
                Size = UDim2.fromOffset(0, 12),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = Amber,
                Text = "SUS",
                TextColor3 = Color3.fromRGB(14, 9, 24),
                TextSize = 8,
                Font = Enum.Font.GothamBlack,
                Visible = false,
                LayoutOrder = 0,
            }, row)
            make("UICorner", { CornerRadius = UDim.new(0, 3) }, m.sus)
            make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, m.sus)
            m.chip = make("TextLabel", {
                Size = UDim2.fromOffset(0, 12),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = Red,
                Text = "",
                TextColor3 = Color3.fromRGB(14, 9, 24),
                TextSize = 8,
                Font = Enum.Font.GothamBlack,
                Visible = false,
                LayoutOrder = 1,
            }, row)
            make("UICorner", { CornerRadius = UDim.new(0, 3) }, m.chip)
            make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, m.chip)
            m.dot = make("Frame", {
                Size = UDim2.fromOffset(5, 5),
                BackgroundColor3 = Green,
                BorderSizePixel = 0,
                LayoutOrder = 2,
            }, row)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, m.dot)
            m.dist = make("TextLabel", {
                Size = UDim2.fromOffset(0, 13),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundTransparency = 1,
                Text = "--",
                TextColor3 = Color3.fromRGB(190, 175, 215),
                TextSize = 10,
                Font = Enum.Font.RobotoMono,
                LayoutOrder = 3,
            }, row)
            m.row = row
            m.shown = {}   -- last values written, so nothing is re-set every tick
            marks[plr] = m
            return m
        end
        local function hideMark(plr)
            local m = marks[plr]
            if not m then return end
            m.tag.Enabled = false
            if m.hl then m.hl.Enabled = false end
        end
        local function dropMark(plr)
            local m = marks[plr]
            if not m then return end
            if m.hl then pcall(m.hl.Destroy, m.hl) end
            pcall(m.tag.Destroy, m.tag)
            marks[plr] = nil
        end
        local function showMark(plr, role, dist)
            local char = plr.Character
            local root = liveRoot(plr)
            if not char or not root then
                hideMark(plr)
                return
            end
            local m = tagFor(plr)
            if m.tag.Adornee ~= root then m.tag.Adornee = root end
            m.tag.Enabled = true
            if not m.hl or m.hl.Parent ~= char then
                if m.hl then pcall(m.hl.Destroy, m.hl) end
                m.hl = make("Highlight", {
                    Name = NAMES.mm2Folder,
                    Adornee = char,
                    DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
                    FillTransparency = 0.7,
                    OutlineTransparency = 0,
                }, char)
            end
            m.hl.Enabled = style.glow
            local col = ROLE_COL[role]
            local shown = m.shown

            -- style: what this tag shows and whether it sits on a card or is plain outlined text
            if not shown.styled then
                shown.styled = true
                m.name.Visible = style.user
                m.dist.Visible = style.dist
                m.tail.Visible = style.card
                m.edge.Enabled = style.card
                local outline = style.card and 1 or 0.15
                for _, t in ipairs({ m.name, m.dist }) do
                    t.TextStrokeColor3 = Color3.new(0, 0, 0)
                    t.TextStrokeTransparency = outline
                end
            end

            -- the murderer pops the most, innocents stay calm
            if shown.role ~= role or m.hl.FillColor ~= col then
                shown.role = role
                m.hl.FillColor, m.hl.OutlineColor = col, col
                m.hl.FillTransparency = role == "Murderer" and 0.55 or (role == "Sheriff" and 0.65 or 0.85)
                m.hl.OutlineTransparency = role == "Innocent" and 0.35 or 0
                m.edge.Color = col
                m.dot.BackgroundColor3 = col
                -- on a card the name stays white; as plain text it takes the role color so you can still tell
                m.name.TextColor3 = style.card and Color3.fromRGB(245, 240, 255) or col
                m.chip.Visible = style.chip and role ~= "Innocent"
                m.dot.Visible = style.dist and role == "Innocent" and style.card
                m.row.Visible = m.chip.Visible or style.dist or m.sus.Visible
                if role ~= "Innocent" then
                    m.chip.Text = role:upper()
                    m.chip.BackgroundColor3 = col
                end
            end

            -- distance: whole studs, 1.2k past a thousand. the murderer's turns red up close
            local distText
            if not dist then distText = "--"
            elseif dist >= 1000 then distText = string.format("%.1fk st", dist / 1000)
            else distText = dist .. " st" end
            if shown.dist ~= distText then
                shown.dist = distText
                m.dist.Text = distText
            end
            local danger = role == "Murderer" and dist ~= nil and dist <= 25
            if shown.danger ~= danger then
                shown.danger = danger
                m.dist.TextColor3 = danger and Red or Color3.fromRGB(190, 175, 215)
                m.dist.Font = danger and Enum.Font.GothamBlack or Enum.Font.RobotoMono
            end

            -- cheater detector flag: SUS / CHEAT / KNOWN (saved from an earlier server), nothing while just watching
            local det = app.cheat
            local tagText, lvColor = nil, nil
            if det then tagText, lvColor = det.tag(plr) end
            local sus = tagText or false
            if shown.sus ~= sus then
                shown.sus = sus
                m.sus.Visible = sus ~= false
                if sus then
                    m.sus.Text = sus
                    m.sus.BackgroundColor3 = lvColor
                end
                m.row.Visible = m.chip.Visible or style.dist or m.sus.Visible
            end

            m.tag.Enabled = style.user or m.row.Visible

            -- phones get a smaller card, and far players shrink a little more
            local cam = workspace.CurrentCamera
            local phone = cam and cam.ViewportSize.X < 1000
            local size = (phone and 0.8 or 1) * ((dist and dist > 300) and 0.85 or 1) * (style.size / 100)
            if shown.size ~= size then
                shown.size = size
                m.scale.Scale = size
            end

            -- far away players fade back a little so close ones stand out
            local faded = dist ~= nil and dist > 300
            if shown.faded ~= faded then
                shown.faded = faded
                local bg = style.card and (faded and 0.45 or 0.15) or 1
                m.card.BackgroundTransparency, m.tail.BackgroundTransparency = bg, bg
                m.name.TextTransparency = faded and 0.25 or 0
                m.dist.TextTransparency = faded and 0.25 or 0
                m.edge.Transparency = faded and 0.6 or 0.35
            end
        end

        -- while Role ESP is on, the Home ESP's outline and name tag step aside on every player, so two
        -- glows and two tags never fight over the same body. its health bar and box stay
        local homeMuted = false
        local lastMarkWarn = 0
        local function muteHomeEsp(on)
            for _, t in pairs(trackers) do
                if on then
                    if t.outline then t.outline.Enabled = false end
                    if t.tag then t.tag.Enabled = false end
                else
                    applyEsp(t)
                end
            end
            homeMuted = on
        end

        local gunMark = nil
        local function setGunMark(drop)
            if gunMark and (not drop or gunMark.Adornee ~= drop) then
                gunMark:Destroy()
                gunMark = nil
            end
            if drop and not gunMark then
                gunMark = make("Highlight", {
                    Adornee = drop,
                    DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
                    FillColor = Amber,
                    OutlineColor = Amber,
                    FillTransparency = 0.4,
                }, drop)
            end
        end

        own(Players.PlayerRemoving:Connect(dropMark))

        task.spawn(function()
            while gui.Parent do
                local ok, err = pcall(function()
                    local myRoot = liveRoot(player)
                    local murderer, sheriff = nil, nil
                    local roles = {}
                    for _, plr in ipairs(Players:GetPlayers()) do
                        local role = roleOf(plr)
                        roles[plr] = role
                        if role == "Murderer" then murderer = plr
                        elseif role == "Sheriff" and not sheriff then sheriff = plr end
                    end
                    -- innocents only glow once a round is on (someone has the knife or the gun), not in the lobby
                    local roundOn = murderer ~= nil or sheriff ~= nil or roundFromServer()
                    -- measure from you, or from the camera while you're dead or spectating
                    local cam = workspace.CurrentCamera
                    local fromPos = (myRoot and myRoot.Position) or (cam and cam.CFrame.Position)
                    for plr, role in pairs(roles) do
                        local root = liveRoot(plr)
                        local dist = (fromPos and root and plr ~= player)
                            and math.floor((root.Position - fromPos).Magnitude + 0.5) or nil
                        local show = espOn and plr ~= player
                            and (role ~= "Innocent" or (roundOn and style.innocents))
                        local okMark, markErr = pcall(show and showMark or hideMark, plr, role, dist)
                        if not okMark and os.clock() - lastMarkWarn > 5 then
                            lastMarkWarn = os.clock()
                            warn(LOG .. "mm2 esp (" .. plr.Name .. "): " .. tostring(markErr))
                        end
                    end
                    murdererPlr = murderer
                    if espOn then muteHomeEsp(true) elseif homeMuted then muteHomeEsp(false) end

                    local mRoot = murderer and liveRoot(murderer)
                    local mDist = (mRoot and myRoot and murderer ~= player)
                        and math.floor((mRoot.Position - myRoot.Position).Magnitude + 0.5) or nil
                    if murderer == player then
                        rows.Murderer.Text = "You"
                    elseif murderer then
                        rows.Murderer.Text = murderer.Name .. (mDist and ("  |  " .. mDist .. " studs") or "")
                    else
                        rows.Murderer.Text = "not out yet"
                    end
                    rows.Murderer.TextColor3 = (mDist and mDist <= 25) and Red or (murderer and White or Muted)

                    rows.Sheriff.Text = sheriff and (sheriff == player and "You" or sheriff.Name) or "not out yet"
                    rows.Sheriff.TextColor3 = sheriff and ROLE_COL.Sheriff or Muted

                    local drop = currentDrop()
                    local dropDist = (drop and fromPos) and math.floor((drop.Position - fromPos).Magnitude + 0.5) or nil
                    if drop and drop ~= lastDropSeen then showGunAlert(dropDist) end
                    lastDropSeen = drop
                    if drop and os.clock() < alertUntil then setAlertDist(dropDist) end
                    rows.Gun.Text = drop and "dropped, grab it" or "not dropped"
                    rows.Gun.TextColor3 = drop and Amber or Muted
                    setGunMark(espOn and drop or nil)

                    local mine = roleOf(player)
                    rows.You.Text = mine
                    rows.You.TextColor3 = ROLE_COL[mine]

                    if autoGrab and drop and mine ~= "Murderer" and not grabbing and os.clock() - lastGrab > 2 then
                        task.spawn(function()
                            local okGrab, why = pcall(grabGun)
                            if not okGrab then warn(LOG .. "auto grab gun: " .. tostring(why)) end
                        end)
                    end
                end)
                if not ok then warn(LOG .. "mm2: " .. tostring(err)) end
                task.wait(0.25)
            end
        end)

        ---------------------------------------------------------------- cheater detector
        -- the shared one (same as Prison Life's), its flags show on the role ESP tags
        app.buildCheatDetector(rightCol, 4, { speed = 30 })

        gui.Destroying:Connect(function()
            collecting, autoGrab, sharp, espOn, silent.on = false, false, false, false, false
            for _, c in ipairs(conns) do c:Disconnect() end
            table.clear(conns)
            local plrs = {}
            for plr in pairs(marks) do table.insert(plrs, plr) end
            for _, plr in ipairs(plrs) do dropMark(plr) end
            if gunMark then gunMark:Destroy() end
            espFolder:Destroy()
        end)
    end
    buildMM2Page()
end

-- Blade Ball
if GAME == "bb" then
    -- own function so its locals don't count toward the main chunk
    local function buildBladeBallPage()
        local p = newPage("Blade Ball")
        pages["Blade Ball"] = p
        local leftCol, rightCol = twoColumns(p, 1)

        -- Blade Ball names. common knowledge, NOT confirmed on the current game build.
        -- the Parry method line in the tab says which way of parrying it found; if it says
        -- "F key (fallback)" on a phone, look in Dex for the block button / remote and fix these
        local BB = {
            BALL_FOLDER  = "Balls",     -- workspace folder holding the ball (and sometimes decoys)
            REAL_ATTR    = "realBall",  -- attribute that is true on the real ball
            TARGET_ATTR  = "target",    -- attribute holding the Name of the player the ball is chasing
            ALIVE_FOLDER = "Alive",     -- workspace folder with the characters still in the round
            PARRY_KEY    = Enum.KeyCode.F,
            -- BindableEvent the game's own mobile button fires (path under ReplicatedStorage).
            -- only used if it really is a BindableEvent; a RemoteEvent's arguments are unknown, so it's skipped
            PARRY_EVENT  = { "Remotes", "ParryButtonPress" },
            -- words that mark the game's on-screen block button (name, text, or a label inside it)
            BUTTON_WORDS = { "block", "parry" },
        }
        local conns = {}
        local function own(c) table.insert(conns, c) return c end
        local GOOD, EARLY, LATE = Green, Amber, Red
        local NOPRESS = Color3.fromRGB(255, 120, 200)
        local isTouch = UIS.TouchEnabled and not UIS.KeyboardEnabled

        local cfg = {
            auto = false, clash = true, manual = false, tune = true, curve = true,
            input = "Auto",
            timing = 90,        -- ms of reaction on top of your ping. untuned
            bonus = 4,          -- studs added to the parry distance, at most 60 ms of the ball's travel. untuned
            minRange = 12,      -- always parry inside this when it's coming for you
            spamRate = 20,
            ring = true, esp = true, hud = true, path = true, flash = true, trail = true, effects = true,
        }
        -- what auto-tune learned per ball-speed band: ms on top of the base timing, and how much sooner the
        -- ball really arrives (ratio). kept separately for each kind of server (a profile): the place you're
        -- in, and alone in the server (training) vs a full one. kept across re-injects and in a file
        local bandOffset = { 0, 0, 0 }
        local bandRatio = { 1, 1, 1 }
        local bandGain = { 1, 1, 1 }      -- step size per band: grows on repeated same-way misses, shrinks otherwise
        local bandLast = { 0, 0, 0 }      -- direction of the last correction per band
        local goodArrival = { nil, nil, nil }   -- per band, seconds from press to the ball leaving you
        local LEARN_FILE = NAMES.bbFile
        local canFile = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
        local profiles = {}
        pcall(function()
            local env = getgenv()
            if type(env[LEARN_FILE]) == "table" then profiles = env[LEARN_FILE] end
            env[LEARN_FILE] = profiles
        end)
        if canFile and next(profiles) == nil then
            pcall(function()
                if not isfile(LEARN_FILE) then return end
                local data = HttpService:JSONDecode(readfile(LEARN_FILE))
                if type(data) == "table" and type(data.profiles) == "table" then
                    for key, p in pairs(data.profiles) do
                        if type(key) == "string" and type(p) == "table" then profiles[key] = p end
                    end
                end
            end)
        end
        -- a new profile starts from what the previous version learned (one shared set), not from zero
        local seed = nil
        do
            local old = string.gsub(LEARN_FILE, "_v4", "_v3")
            pcall(function()
                local env = getgenv()
                if type(env[old]) == "table" then
                    seed = { bands = env[old], ratios = type(env[old .. "_ratio"]) == "table" and env[old .. "_ratio"] or nil }
                end
            end)
            if not seed and canFile then
                pcall(function()
                    if not isfile(old) then return end
                    local data = HttpService:JSONDecode(readfile(old))
                    if type(data) == "table" then seed = { bands = data.bands, ratios = data.ratios } end
                end)
            end
        end
        local profileKey = nil
        local function currentProfile()
            local solo = #Players:GetPlayers() <= 1
            return tostring(game.PlaceId) .. (solo and ":solo" or ":full")
        end
        local function storeProfile()
            if not profileKey then return end
            profiles[profileKey] = {
                bands = { bandOffset[1], bandOffset[2], bandOffset[3] },
                ratios = { bandRatio[1], bandRatio[2], bandRatio[3] },
            }
        end
        local function loadProfile(key)
            storeProfile()
            profileKey = key
            local p = profiles[key] or seed
            for i = 1, 3 do
                local v = p and type(p.bands) == "table" and tonumber(p.bands[i])
                local r = p and type(p.ratios) == "table" and tonumber(p.ratios[i])
                bandOffset[i] = v and math.clamp(v, -160, 150) or 0
                bandRatio[i] = r and math.clamp(r, 0.4, 1.5) or 1
                bandGain[i], bandLast[i], goodArrival[i] = 1, 0, nil
            end
        end
        local function saveLearned()
            storeProfile()
            if not canFile then return end
            pcall(function()
                writefile(LEARN_FILE, HttpService:JSONEncode({ version = 4, profiles = profiles }))
            end)
        end
        loadProfile(currentProfile())
        local function profileName()
            local solo = string.find(profileKey or "", ":solo", 1, true) ~= nil
            local place = (game.PlaceId == 13772394625) and "main game" or ("place " .. game.PlaceId)
            return place .. (solo and ", alone" or ", full server")
        end
        -- one observation per judged press: how long the ball really took (press -> it left you, or
        -- press -> the hit) against what was predicted at the press. smoothed, clamped to 0.3-1.5
        local function learnGood(p, arrival)
            if not (p and arrival and arrival > 0 and arrival < 1.5) then return end
            local old = goodArrival[p.band]
            goodArrival[p.band] = old and (old + (arrival - old) * 0.3) or arrival
        end
        local function earlyCut(band, pingMs)
            local g = goodArrival[band]
            if g then return math.max(g + 0.06, pingMs / 1000 + 0.08) end
            return 0.18 + pingMs / 1000
        end
        local function learnArrival(p, arrival)
            if not (p and p.eta and p.eta > 0.05 and p.eta < 1.5 and arrival and arrival > 0) then return end
            -- a ball still curving around at the press makes the prediction meaningless (it said "far",
            -- the curve brought it in fast), and that dragged slow balls down to x0.31. learn only from
            -- balls coming straight at you
            if (p.heading or 0) < 0.6 then return end
            local obs = math.clamp(arrival / p.eta, 0.4, 1.5)
            bandRatio[p.band] = bandRatio[p.band] + (obs - bandRatio[p.band]) * 0.2
            saveLearned()
        end
        local stats = {
            presses = 0, good = 0, early = 0, late = 0, nopress = 0, streak = 0, best = 0, history = {}, lastDist = nil,
        }

        ------------------------------------------------------------ ball + target
        local ballInfo = { count = 0, source = "-" }
        local scanCache, scanAt = {}, 0
        local function candidates()
            local list, real = {}, {}
            local folder = workspace:FindFirstChild(BB.BALL_FOLDER)
            if folder then
                for _, b in ipairs(folder:GetChildren()) do
                    if b:IsA("BasePart") then
                        table.insert(list, b)
                        if b:GetAttribute(BB.REAL_ATTR) == true then table.insert(real, b) end
                    end
                end
            end
            if #list > 0 then
                ballInfo.source = BB.BALL_FOLDER
                return (#real > 0) and real or list
            end
            -- no usual folder: any part in workspace (two levels down) with a target attribute
            local now = os.clock()
            if now - scanAt > 1 then
                scanAt = now
                scanCache = {}
                for _, c in ipairs(workspace:GetChildren()) do
                    if c:IsA("BasePart") and c:GetAttribute(BB.TARGET_ATTR) ~= nil then
                        table.insert(scanCache, c)
                    elseif c:IsA("Folder") or c:IsA("Model") then
                        for _, d in ipairs(c:GetChildren()) do
                            if d:IsA("BasePart") and d:GetAttribute(BB.TARGET_ATTR) ~= nil then table.insert(scanCache, d) end
                        end
                    end
                end
            end
            for i = #scanCache, 1, -1 do
                if not scanCache[i].Parent then table.remove(scanCache, i) end
            end
            ballInfo.source = #scanCache > 0 and "scan" or "-"
            return scanCache
        end
        local function findBall()
            local list = candidates()
            ballInfo.count = #list
            if #list <= 1 then return list[1] end
            -- several balls: the one coming for you, else the closest
            local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            local best, bestD = nil, math.huge
            for _, b in ipairs(list) do
                if b:GetAttribute(BB.TARGET_ATTR) == player.Name then return b end
                local d = myRoot and (b.Position - myRoot.Position).Magnitude or 0
                if d < bestD then best, bestD = b, d end
            end
            return best
        end
        local function inRound(plr)
            local alive = workspace:FindFirstChild(BB.ALIVE_FOLDER)
            if not alive then return plr.Character ~= nil end
            return plr.Character ~= nil and plr.Character.Parent == alive
        end
        local function rootOf(plr)
            local char = plr and plr.Character
            return char and char:FindFirstChild("HumanoidRootPart")
        end

        -- smoothed ball motion: velocity vector, speed, acceleration, and closing speed toward everyone
        local track = {
            ball = nil, lastPos = nil, vel = Vector3.zero, speed = 0, raw = 0, accel = 0, frame = 1 / 60,
            dists = {}, closing = {}, hist = {}, win = 0,
        }
        local function updateTrack(ball, dt)
            dt = math.max(dt, 1e-3)
            if track.ball ~= ball then
                track.ball, track.lastPos, track.vel, track.speed, track.accel = ball, ball.Position, Vector3.zero, 0, 0
                track.hist, track.win, track.gap = {}, 0, nil
                track.dists, track.closing = {}, {}
                return
            end
            local moved = (ball.Position - track.lastPos) / dt
            local physics = ball.AssemblyLinearVelocity
            local raw = physics.Magnitude > moved.Magnitude and physics or moved
            track.vel = track.vel:Lerp(raw, 0.5)
            track.raw = raw.Magnitude
            track.rawVel = raw
            -- the ball's position only updates when the server sends it, so frame-to-frame speed jumps
            -- between 0 and double. measure across the last ~0.1 s of real updates instead
            local t = os.clock()
            local hist = track.hist
            if #hist == 0 or (ball.Position - hist[#hist].pos).Magnitude > 0.01 then
                local prev = hist[#hist]
                if prev then
                    -- smoothed gap between server updates, ignoring pauses (those are lag, handled elsewhere)
                    local gap = t - prev.t
                    if gap < 0.15 then track.gap = (track.gap or gap) + (gap - (track.gap or gap)) * 0.3 end
                end
                table.insert(hist, { t = t, pos = ball.Position })
            end
            while #hist > 2 and t - hist[2].t > 0.3 do table.remove(hist, 1) end
            local newest, ref = hist[#hist], nil
            for i = #hist - 1, 1, -1 do
                if newest.t - hist[i].t >= 0.08 then ref = hist[i] break end
            end
            if ref then track.win = (newest.pos - ref.pos).Magnitude / (newest.t - ref.t) end
            track.frame = track.frame + (dt - track.frame) * 0.1
            local speed = track.vel.Magnitude
            track.accel = track.accel + (((speed - track.speed) / dt) - track.accel) * 0.2
            track.speed = speed
            track.lastPos = ball.Position
            for _, plr in ipairs(Players:GetPlayers()) do
                local root = rootOf(plr)
                if root then
                    local d = (ball.Position - root.Position).Magnitude
                    local last = track.dists[plr]
                    if last then
                        local c = (last - d) / dt
                        local old = track.closing[plr] or c
                        track.closing[plr] = old + (c - old) * 0.5
                    end
                    track.dists[plr] = d
                else
                    track.dists[plr], track.closing[plr] = nil, nil
                end
            end
        end
        local function targetOf(ball)
            local name = ball:GetAttribute(BB.TARGET_ATTR)
            if type(name) == "string" and name ~= "" then return Players:FindFirstChild(name), false end
            local best, bestC = nil, 5
            for plr, c in pairs(track.closing) do
                if plr.Parent and c > bestC and inRound(plr) then best, bestC = plr, c end
            end
            return best, true
        end

        ------------------------------------------------------------ parry methods
        -- phones: a fake key or mouse press flips your controls to keyboard and drops the joystick,
        -- so on touch we use the game's own event or button instead
        local own_ = { [gui] = true }
        local function isOurs(inst)
            for g in pairs(own_) do
                if inst:IsDescendantOf(g) then return true end
            end
            return false
        end
        local function findEvent()
            local node = ReplicatedStorage
            for _, n in ipairs(BB.PARRY_EVENT) do
                node = node and node:FindFirstChild(n)
            end
            return node and node:IsA("BindableEvent") and node or nil
        end
        local function matches(s)
            s = string.lower(s or "")
            for _, w in ipairs(BB.BUTTON_WORDS) do
                if string.find(s, w, 1, true) then return true end
            end
            return false
        end
        local function shown(obj)
            local sg = obj:FindFirstAncestorOfClass("ScreenGui")
            if not (sg and sg.Enabled) then return false end
            local node = obj
            while node and node ~= sg do
                if node:IsA("GuiObject") and not node.Visible then return false end
                node = node.Parent
            end
            return true
        end
        local blockBtn, lastScan = nil, 0
        local function findButton()
            if blockBtn and blockBtn.Parent and shown(blockBtn) then return blockBtn end
            if os.clock() - lastScan < 2 then return nil end
            lastScan = os.clock()
            blockBtn = nil
            for _, d in ipairs(playerGui:GetDescendants()) do
                if d:IsA("GuiButton") and not isOurs(d) and d.AbsoluteSize.X >= 20 and shown(d) then
                    local hit = matches(d.Name) or (d:IsA("TextButton") and matches(d.Text))
                    if not hit then
                        for _, c in ipairs(d:GetChildren()) do
                            if c:IsA("TextLabel") and matches(c.Text) then hit = true break end
                        end
                    end
                    if hit then blockBtn = d break end
                end
            end
            return blockBtn
        end
        local GuiService = game:GetService("GuiService")
        local touchWorks = true
        local function tapButton(btn)
            -- a real tap on the button with its own finger id, so your joystick finger is left alone
            if touchWorks then
                local sg = btn:FindFirstAncestorOfClass("ScreenGui")
                local inset = (sg and sg.IgnoreGuiInset) and Vector2.zero or GuiService:GetGuiInset()
                local at = btn.AbsolutePosition + btn.AbsoluteSize / 2 + inset
                local ok = pcall(function()
                    VirtualInputManager:SendTouchEvent(9, 0, at.X, at.Y)
                    VirtualInputManager:SendTouchEvent(9, 2, at.X, at.Y)
                end)
                if ok then return "button tap" end
                touchWorks = false
            end
            if type(getconnections) == "function" then
                for _, sig in ipairs({ btn.Activated, btn.MouseButton1Click, btn.MouseButton1Down }) do
                    local ok, list = pcall(getconnections, sig)
                    if ok and type(list) == "table" and #list > 0 then
                        for _, c in ipairs(list) do
                            pcall(function()
                                if c.Fire then c:Fire() elseif c.Function then c.Function() end
                            end)
                        end
                        return "button signal"
                    end
                end
            end
            if type(firesignal) == "function" and pcall(firesignal, btn.Activated) then return "button signal" end
            return nil
        end
        local function pressKey()
            VirtualInputManager:SendKeyEvent(true, BB.PARRY_KEY, false, game)
            VirtualInputManager:SendKeyEvent(false, BB.PARRY_KEY, false, game)
        end
        local function pressClick()
            local cam = workspace.CurrentCamera
            local at = cam and cam.ViewportSize / 2 or Vector2.new(400, 300)
            VirtualInputManager:SendMouseButtonEvent(at.X, at.Y, 0, true, game, 0)
            VirtualInputManager:SendMouseButtonEvent(at.X, at.Y, 0, false, game, 0)
        end
        -- phones: a fake key press makes Roblox switch your controls to keyboard, which drops the
        -- joystick. the PlayerModule's ControlModule does that switch, so for a moment around each
        -- press we tell it to ignore the change. if this executor can't reach it, the line in the tab says so
        local joy = { ok = false, cm = nil, until_ = 0 }
        if isTouch then
            local ok, err = pcall(function()
                local scripts = player:WaitForChild("PlayerScripts", 5)
                local pm = scripts and scripts:WaitForChild("PlayerModule", 5)
                local module = pm and pm:WaitForChild("ControlModule", 5)
                local cm = module and require(module)
                if type(cm) == "table" and type(cm.OnLastInputTypeChanged) == "function" then
                    local original = cm.OnLastInputTypeChanged
                    cm.OnLastInputTypeChanged = function(self, newType, ...)
                        if os.clock() < joy.until_ and newType ~= Enum.UserInputType.Touch then return end
                        return original(self, newType, ...)
                    end
                    joy.ok, joy.cm = true, cm
                end
            end)
            if not ok then warn(LOG .. "joystick guard: " .. tostring(err)) end
        end
        local function guardJoystick()
            if joy.ok then joy.until_ = os.clock() + 0.4 end
        end

        -- Auto tries these in order and moves on if one keeps doing nothing (4 presses in a row with
        -- no effect, and it never worked once). F key first: it's the one known to parry
        local LADDER = isTouch and { "F key", "Game button", "Mouse click" } or { "F key", "Mouse click", "Game button" }
        local ladder = { idx = 1, fails = 0, worked = {} }
        local lastMethod, lastMode = "none yet", nil
        local function press()
            local mode = cfg.input
            if mode == "Auto" then mode = LADDER[ladder.idx] end
            lastMode = mode
            if mode == "Game button" then
                local ev = findEvent()
                if ev then
                    ev:Fire()
                    lastMethod = "game event"
                    return
                end
                local btn = findButton()
                local how = btn and tapButton(btn)
                lastMethod = how or "game button not found"
                return
            end
            guardJoystick()
            if mode == "Mouse click" then
                lastMethod = "mouse click"
                pressClick()
            else
                lastMethod = isTouch and (joy.ok and "F key, joystick kept" or "F key, joystick may drop") or "F key"
                pressKey()
            end
        end
        -- feedback from each judged press, so Auto can drop a method that never lands
        local function methodResult(landed)
            if cfg.input ~= "Auto" or not lastMode then return end
            if landed then
                ladder.worked[lastMode] = true
                ladder.fails = 0
            elseif not ladder.worked[lastMode] then
                ladder.fails += 1
                if ladder.fails >= 4 then
                    ladder.idx = ladder.idx % #LADDER + 1
                    ladder.fails = 0
                end
            end
        end
        gui.Destroying:Connect(function()
            -- hand the ControlModule its own method back
            if joy.cm then joy.cm.OnLastInputTypeChanged = nil end
        end)
        local function readPing()
            local ok, v = pcall(function()
                return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
            end)
            return ok and tonumber(v) or 0
        end

        ------------------------------------------------------------ visuals (client-only, nothing replicates)
        -- one table so the page's locals stay low. fx.update runs every frame, fx.feedback after each judged press
        local fx = {}
        local visFolder, hudGui, hud
        do
            local GOLD = Color3.fromRGB(255, 200, 90)
            local HOT = Color3.fromRGB(255, 60, 95)
            local INK = Color3.fromRGB(12, 8, 22)
            visFolder = make("Folder", { Name = NAMES.bbFolder }, workspace)
            local function visPart(props)
                local part = make("Part", {
                    Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
                    CastShadow = false, Material = Enum.Material.Neon, Transparency = 1,
                    Size = Vector3.new(0.2, 0.2, 0.2),
                }, visFolder)
                for k, v in pairs(props or {}) do part[k] = v end
                return part
            end
            local function stateColor(s)
                if s.clash or s.manual then return GOLD end
                if s.mine then return s.inWindow and HOT or Red end
                if s.target then return Amber end
                return Purple
            end

            -- dashed rings on the floor, made of thin neon segments, slowly spinning.
            -- the outer one is your parry window; the inner one is the ball's distance closing in on it
            local SEG = 28
            local function newRing(width)
                local r = { parts = {}, cfs = table.create(SEG), radius = -1, color = nil, tr = 1 }
                for i = 1, SEG do r.parts[i] = visPart({ Size = Vector3.new(width, 0.06, 1) }) end
                return r
            end
            local function hideRing(r)
                if r.tr == 1 then return end
                for _, p in ipairs(r.parts) do p.Transparency = 1 end
                r.tr = 1
            end
            local function placeRing(r, center, radius, spin, color, tr, dash)
                if math.abs(radius - r.radius) > 0.2 then
                    local len = math.max(2 * math.pi * radius / SEG * (dash or 0.62), 0.1)
                    for _, p in ipairs(r.parts) do p.Size = Vector3.new(p.Size.X, 0.06, len) end
                    r.radius = radius
                end
                for i = 1, SEG do
                    local a = i / SEG * 2 * math.pi + spin
                    local pos = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
                    r.cfs[i] = CFrame.lookAt(pos, pos + Vector3.new(-math.sin(a), 0, math.cos(a)))
                end
                workspace:BulkMoveTo(r.parts, r.cfs, Enum.BulkMoveMode.FireCFrameChanged)
                tr = math.floor(tr * 20 + 0.5) / 20
                if r.color ~= color or r.tr ~= tr then
                    for _, p in ipairs(r.parts) do
                        p.Color = color
                        p.Transparency = tr
                    end
                    r.color, r.tr = color, tr
                end
            end
            local windowRing = newRing(0.28)
            local approachRing = newRing(0.16)
            local floorDisc = visPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.ForceField, Size = Vector3.new(0.05, 4, 4) })

            -- the ball: an invisible follower carrying a light, a short trail and a ring + speed tag that shows
            -- through walls. a second follower sits on the target, a third on where the ball will be
            local ballAnchor = visPart()
            local aBall = make("Attachment", {}, ballAnchor)
            local aTop = make("Attachment", { Position = Vector3.new(0, 0.9, 0) }, ballAnchor)
            local aBot = make("Attachment", { Position = Vector3.new(0, -0.9, 0) }, ballAnchor)
            local trail = make("Trail", {
                Attachment0 = aTop, Attachment1 = aBot, Lifetime = 0.22, MinLength = 0.05, FaceCamera = true,
                LightEmission = 1, LightInfluence = 0, Enabled = false,
                WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }),
                Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }),
            }, ballAnchor)
            local ballLight = make("PointLight", { Range = 14, Brightness = 2.5, Shadows = false, Enabled = false }, ballAnchor)
            local ballTag = make("BillboardGui", {
                Adornee = ballAnchor, Size = UDim2.fromScale(5, 5), AlwaysOnTop = true, LightInfluence = 0,
                ResetOnSpawn = false, Enabled = false,
            }, visFolder)
            local ballRingUi = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62),
                BackgroundTransparency = 1,
            }, ballTag)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, ballRingUi)
            local ballRingStroke = make("UIStroke", { Color = White, Thickness = 2.5, Transparency = 0.15 }, ballRingUi)
            local ballSpeed = make("TextLabel", {
                AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.fromOffset(80, 16),
                BackgroundTransparency = 1, Text = "", TextColor3 = White, TextSize = 13, Font = Enum.Font.GothamBlack,
                TextStrokeTransparency = 0.4,
            }, ballTag)
            local ballGlow = make("Highlight", {
                FillTransparency = 0.7, OutlineTransparency = 0.15, FillColor = White, OutlineColor = White,
                DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Enabled = false,
            }, visFolder)

            local targetAnchor = visPart()
            local aTarget = make("Attachment", {}, targetAnchor)
            local tracer = make("Beam", {
                Attachment0 = aBall, Attachment1 = aTarget, FaceCamera = true, LightEmission = 1, LightInfluence = 0,
                Width0 = 0.32, Width1 = 0.1, Segments = 1, Enabled = false,
                Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 0.65) }),
            }, targetAnchor)
            local futureAnchor = visPart()
            local aFuture = make("Attachment", {}, futureAnchor)
            local pathBeam = make("Beam", {
                Attachment0 = aBall, Attachment1 = aFuture, FaceCamera = true, LightEmission = 1, LightInfluence = 0,
                Width0 = 0.7, Width1 = 0.04, Segments = 1, Enabled = false,
                Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
            }, futureAnchor)
            local targetGlow = make("Highlight", {
                FillTransparency = 1, OutlineTransparency = 0.05, OutlineColor = Red,
                DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Enabled = false,
            }, visFolder)
            -- marker over the target's head: "YOU" or the target's name, with a little pointer
            local marker = make("BillboardGui", {
                Adornee = targetAnchor, Size = UDim2.fromOffset(170, 46), StudsOffset = Vector3.new(0, 4.4, 0),
                AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false, Enabled = false,
            }, visFolder)
            local markPill = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(0, 26),
                AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = INK, BackgroundTransparency = 0.15,
            }, marker)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, markPill)
            local markEdge = make("UIStroke", { Color = Red, Thickness = 1.5 }, markPill)
            make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, markPill)
            make("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
                Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
            }, markPill)
            local markDot = make("Frame", { Size = UDim2.fromOffset(7, 7), BackgroundColor3 = Red, LayoutOrder = 1 }, markPill)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, markDot)
            local markText = make("TextLabel", {
                Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1,
                Text = "", TextColor3 = White, TextSize = 13, Font = Enum.Font.GothamBlack, LayoutOrder = 2,
            }, markPill)
            local markArrow = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 31), Size = UDim2.fromOffset(9, 9),
                Rotation = 45, BackgroundColor3 = Red, BorderSizePixel = 0,
            }, marker)

            ------------------------------------------------------------ screen: danger vignette, HUD, toast
            hudGui = make("ScreenGui", {
                Name = NAMES.bbHud, IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 6,
            }, playerGui)
            own_[hudGui] = true
            -- red glow creeping in from every screen edge as the ball closes in (gold during a clash)
            local vignette = {}
            for _, v in ipairs({
                { UDim2.new(1, 0, 0.18, 0), UDim2.fromScale(0, 0), 90 },
                { UDim2.new(1, 0, 0.18, 0), UDim2.fromScale(0, 0.82), -90 },
                { UDim2.new(0.14, 0, 1, 0), UDim2.fromScale(0, 0), 0 },
                { UDim2.new(0.14, 0, 1, 0), UDim2.fromScale(0.86, 0), 180 },
            }) do
                local f = make("Frame", {
                    Size = v[1], Position = v[2], BackgroundColor3 = Red, BackgroundTransparency = 1, BorderSizePixel = 0,
                }, hudGui)
                make("UIGradient", {
                    Rotation = v[3],
                    Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
                }, f)
                table.insert(vignette, f)
            end
            local vigLevel = -1
            local function setVignette(level, color)
                level = math.floor(level * 20 + 0.5) / 20
                if level == vigLevel and (level == 0 or vignette[1].BackgroundColor3 == color) then return end
                vigLevel = level
                for _, f in ipairs(vignette) do
                    f.BackgroundTransparency = 1 - level * 0.7
                    f.BackgroundColor3 = color
                end
            end

            hud = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 56),
                Size = UDim2.fromOffset(344, 102), BackgroundColor3 = INK, BackgroundTransparency = 0.08, BorderSizePixel = 0,
            }, hudGui)
            make("UICorner", { CornerRadius = UDim.new(0, 14) }, hud)
            local hudEdge = make("UIStroke", { Color = Purple, Thickness = 1.4, Transparency = 0.2 }, hud)
            make("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 170)),
            }, hudEdge)
            local hudScale = make("UIScale", {}, hud)
            local accent = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(1, -40, 0, 2),
                BackgroundColor3 = Purple, BorderSizePixel = 0,
            }, hud)
            make("UIGradient", {
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
                }),
            }, accent)
            local face = make("ImageLabel", {
                Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(38, 38),
                BackgroundColor3 = Color3.fromRGB(32, 20, 52), Image = "", ScaleType = Enum.ScaleType.Crop,
            }, hud)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, face)
            local faceRing = make("UIStroke", { Color = Purple, Thickness = 2 }, face)
            local kicker = label(hud, {
                Position = UDim2.fromOffset(60, 13), Size = UDim2.new(1, -190, 0, 12),
                Text = "WAITING", TextSize = 10, Font = Enum.Font.GothamBold, TextColor3 = Muted, TextWrapped = false,
            })
            local who = label(hud, {
                Position = UDim2.fromOffset(60, 26), Size = UDim2.new(1, -190, 0, 22),
                Text = "No ball yet", TextSize = 17, Font = Enum.Font.GothamBlack, TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            local etaBig = label(hud, {
                AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), Size = UDim2.fromOffset(120, 30),
                Text = "--", TextSize = 28, Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Right,
                TextWrapped = false,
            })
            label(hud, {
                AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 38), Size = UDim2.fromOffset(120, 12),
                Text = "until it reaches you", TextSize = 10, TextColor3 = Muted, TextXAlignment = Enum.TextXAlignment.Right,
                TextWrapped = false,
            })
            local pill = make("TextLabel", {
                Position = UDim2.fromOffset(12, 58), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = Purple, Text = "IDLE", TextColor3 = INK, TextSize = 10, Font = Enum.Font.GothamBlack,
            }, hud)
            make("UICorner", { CornerRadius = UDim.new(0, 5) }, pill)
            make("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, pill)
            local numbers = label(hud, {
                Position = UDim2.fromOffset(96, 58), Size = UDim2.new(1, -96 - 94, 0, 18),
                Text = "", TextSize = 12, Font = Enum.Font.RobotoMono, TextColor3 = White, TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            -- speed over the last ~3 s, one bar per 0.12 s
            local SPARK = 24
            local spark, sparkVals, sparkAt = {}, {}, 0
            local sparkBox = make("Frame", {
                AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 56), Size = UDim2.fromOffset(72, 20),
                BackgroundTransparency = 1,
            }, hud)
            for i = 1, SPARK do
                spark[i] = make("Frame", {
                    AnchorPoint = Vector2.new(0, 1), Position = UDim2.new((i - 1) / SPARK, 0, 1, 0),
                    Size = UDim2.new(1 / SPARK, -1, 0, 1), BackgroundColor3 = Purple, BorderSizePixel = 0,
                    BackgroundTransparency = 0.25,
                }, sparkBox)
                sparkVals[i] = 0
            end
            -- countdown: fills as the ball closes in; the white tick is where it parries
            local bar = make("Frame", {
                Position = UDim2.fromOffset(12, 84), Size = UDim2.new(1, -24, 0, 7),
                BackgroundColor3 = Color3.fromRGB(44, 30, 70), BorderSizePixel = 0,
            }, hud)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
            local barFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Purple, BorderSizePixel = 0 }, bar)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, barFill)
            make("UIGradient", {
                Color = ColorSequence.new(Color3.fromRGB(200, 190, 220), Color3.new(1, 1, 1)),
            }, barFill)
            local barTick = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.75, 0.5), Size = UDim2.fromOffset(3, 15),
                BackgroundColor3 = White, BorderSizePixel = 0,
            }, bar)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, barTick)

            -- result toast under the HUD: PARRIED x12 / TOO EARLY / TOO LATE / NO PRESS
            local toast = make("TextLabel", {
                AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 108), Size = UDim2.fromOffset(0, 26),
                AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Green, BackgroundTransparency = 1,
                Text = "", TextColor3 = INK, TextTransparency = 1, TextSize = 13, Font = Enum.Font.GothamBlack,
            }, hud)
            make("UICorner", { CornerRadius = UDim.new(1, 0) }, toast)
            make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, toast)
            local toastScale = make("UIScale", {}, toast)

            function fx.fit()
                local cam = workspace.CurrentCamera
                local w = cam and cam.ViewportSize.X or 1280
                hudScale.Scale = w < 1000 and 0.78 or 1
            end
            fx.fit()

            local function setFace(plr)
                if not plr then
                    face.Image = ""
                    face:SetAttribute("uid", nil)
                    return
                end
                if face:GetAttribute("uid") == plr.UserId then return end
                face:SetAttribute("uid", plr.UserId)
                face.Image = ""
                if app.loadThumb then app.loadThumb(plr.UserId, face) end
            end

            local lastBall = nil
            function fx.idle(s)
                hideRing(windowRing)
                hideRing(approachRing)
                floorDisc.Transparency = 1
                trail.Enabled, ballLight.Enabled, ballTag.Enabled, ballGlow.Enabled = false, false, false, false
                tracer.Enabled, pathBeam.Enabled, targetGlow.Enabled, marker.Enabled = false, false, false, false
                setVignette(0, Red)
                lastBall = nil
                hud.Visible = s.hud
                kicker.Text, who.Text, who.TextColor3 = "WAITING", "No ball yet", White
                etaBig.Text, etaBig.TextColor3 = "--", Muted
                pill.Text, pill.BackgroundColor3 = "IDLE", Purple
                numbers.Text = ""
                barFill.Size = UDim2.fromScale(0, 1)
                hudEdge.Color, accent.BackgroundColor3, faceRing.Color = Purple, Purple, Purple
                setFace(nil)
            end

            function fx.update(s)
                local now = os.clock()
                local color = stateColor(s)
                local ball, myRoot = s.ball, s.myRoot

                -- floor rings
                if s.ring and myRoot and s.playing then
                    local hum = myRoot.Parent and myRoot.Parent:FindFirstChildOfClass("Humanoid")
                    local drop = hum and (hum.HipHeight + myRoot.Size.Y / 2) or 3
                    local center = myRoot.Position - Vector3.new(0, drop - 0.06, 0)
                    local spin = now * (s.mine and 1.6 or 0.5)
                    placeRing(windowRing, center, s.parryDist, spin, s.mine and color or Purple, s.mine and 0.05 or 0.45)
                    if s.mine and s.dist < s.parryDist * 3 then
                        -- closes in on the window ring; when they meet, that's the parry
                        local r = math.max(s.dist, s.parryDist * 0.98)
                        local closeness = math.clamp(1 - (s.dist - s.parryDist) / (s.parryDist * 2), 0, 1)
                        placeRing(approachRing, center, r, -spin * 1.5, s.inWindow and HOT or White, 0.75 - closeness * 0.6, 0.4)
                    else
                        hideRing(approachRing)
                    end
                    floorDisc.Size = Vector3.new(0.05, s.parryDist * 2, s.parryDist * 2)
                    floorDisc.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))
                    floorDisc.Color = s.mine and color or Purple
                    floorDisc.Transparency = s.mine and 0.55 or 0.8
                else
                    hideRing(windowRing)
                    hideRing(approachRing)
                    floorDisc.Transparency = 1
                end

                -- ball: follower, trail, light, ring + speed tag, highlight
                if s.esp then
                    if ball ~= lastBall then
                        trail:Clear()
                        lastBall = ball
                    end
                    ballAnchor.CFrame = CFrame.new(ball.Position)
                    trail.Enabled, trail.Color = s.trail, ColorSequence.new(color, Color3.new(1, 1, 1))
                    ballLight.Enabled, ballLight.Color = true, color
                    ballLight.Brightness = s.mine and 3 + math.sin(now * 18) * 1.2 or 2
                    ballTag.Enabled = true
                    ballRingStroke.Color = color
                    ballRingUi.Size = UDim2.fromScale(0.62 + (s.inWindow and math.sin(now * 25) * 0.08 or 0), 0.62 + (s.inWindow and math.sin(now * 25) * 0.08 or 0))
                    ballSpeed.Text = math.floor(s.speed) .. ""
                    ballSpeed.TextColor3 = color
                    ballGlow.Adornee, ballGlow.Enabled = ball, true
                    ballGlow.OutlineColor, ballGlow.FillColor = color, color

                    local targetRoot = rootOf(s.target)
                    if targetRoot then
                        targetAnchor.CFrame = targetRoot.CFrame
                        tracer.Enabled = true
                        tracer.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
                        targetGlow.Adornee, targetGlow.Enabled, targetGlow.OutlineColor = s.target.Character, true, color
                        marker.Enabled = true
                        markText.Text = s.mine and "YOU" or ("@" .. s.target.Name)
                        markEdge.Color, markDot.BackgroundColor3, markArrow.BackgroundColor3 = color, color, color
                        marker.StudsOffset = Vector3.new(0, 4.4 + (s.mine and math.abs(math.sin(now * 6)) * 0.35 or 0), 0)
                    else
                        tracer.Enabled, targetGlow.Enabled, marker.Enabled = false, false, false
                    end
                else
                    trail.Enabled, ballLight.Enabled, ballTag.Enabled, ballGlow.Enabled = false, false, false, false
                    tracer.Enabled, targetGlow.Enabled, marker.Enabled = false, false, false
                end
                if s.path and s.speed > 2 then
                    futureAnchor.CFrame = CFrame.new(ball.Position + s.vel * 0.35)
                    pathBeam.Enabled = true
                    pathBeam.Color = ColorSequence.new(color)
                else
                    pathBeam.Enabled = false
                end

                -- danger vignette
                if s.flash and s.playing and (s.mine or s.clash) then
                    local urgency = s.clash and 0.55 or math.clamp(1 - (s.eta - 0.15) / 1.1, 0, 1)
                    if urgency > 0.7 then urgency = urgency - (math.sin(now * 20) + 1) * 0.08 end
                    setVignette(urgency, s.clash and GOLD or Red)
                else
                    setVignette(0, Red)
                end

                -- HUD
                hud.Visible = s.hud
                if now - sparkAt > 0.12 then
                    sparkAt = now
                    table.remove(sparkVals, 1)
                    table.insert(sparkVals, s.speed)
                    local top = 60
                    for _, v in ipairs(sparkVals) do top = math.max(top, v) end
                    for i = 1, SPARK do
                        spark[i].Size = UDim2.new(1 / SPARK, -1, 0, math.max(1, math.floor(sparkVals[i] / top * 20)))
                        spark[i].BackgroundColor3 = i == SPARK and color or Purple
                    end
                end
                if not s.hud then return end
                hudEdge.Color, accent.BackgroundColor3, faceRing.Color = color, color, color
                if s.target then
                    setFace(s.target)
                    kicker.Text = s.mine and "COMING FOR YOU" or (s.guessed and "TARGET (GUESSED)" or "TARGET")
                    who.Text = s.mine and "You" or ("@" .. s.target.Name)
                else
                    setFace(nil)
                    kicker.Text, who.Text = "BALL", "No target"
                end
                kicker.TextColor3 = s.mine and color or Muted
                who.TextColor3 = s.mine and color or White
                if s.mine and s.eta < 10 then
                    etaBig.Text = string.format("%.2fs", s.eta)
                    etaBig.TextColor3 = color
                else
                    etaBig.Text, etaBig.TextColor3 = "--", Muted
                end
                pill.Text = (s.clash and "CLASH") or (s.manual and "SPAM") or (s.lag and "LAG BALL") or (s.inWindow and "PARRY")
                    or (s.mine and "INCOMING") or (s.target and "WATCHING") or "IDLE"
                pill.BackgroundColor3 = color
                numbers.Text = ("%d st/s  %s  %s"):format(math.floor(s.speed),
                    myRoot and (math.floor(s.dist) .. " st") or "-", s.success or "-")
                local scale = math.max(s.parryDist * 4, 40)
                barFill.Size = UDim2.fromScale(s.mine and math.clamp(1 - s.dist / scale, 0, 1) or 0, 1)
                barFill.BackgroundColor3 = color
                barTick.Position = UDim2.fromScale(math.clamp(1 - s.parryDist / scale, 0, 1), 0.5)
            end

            -- after each judged press: a toast, a HUD flash, and on a parry a shockwave on the floor
            local TOASTS = {
                good = { "PARRIED", Green }, early = { "TOO EARLY", Amber },
                late = { "TOO LATE", Red }, nopress = { "NO PRESS", Color3.fromRGB(255, 120, 200) },
            }
            local toastToken = 0
            function fx.feedback(kind, streak, effects, myRoot)
                if not effects then return end
                local t = TOASTS[kind]
                if not t then return end
                toastToken += 1
                local token = toastToken
                toast.Text = t[1] .. ((kind == "good" and streak > 1) and ("  x" .. streak) or "")
                toast.BackgroundColor3 = t[2]
                toast.BackgroundTransparency, toast.TextTransparency = 0.05, 0
                toastScale.Scale = 0.7
                tween(toastScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
                hudEdge.Color = t[2]
                task.delay(0.9, function()
                    if token ~= toastToken then return end
                    tween(toast, 0.3, { BackgroundTransparency = 1, TextTransparency = 1 })
                end)
                if kind == "good" and myRoot and myRoot.Parent then
                    local hum = myRoot.Parent:FindFirstChildOfClass("Humanoid")
                    local drop = hum and (hum.HipHeight + myRoot.Size.Y / 2) or 3
                    local wave = visPart({
                        Shape = Enum.PartType.Cylinder, Color = Green, Transparency = 0.15,
                        Size = Vector3.new(0.08, 3, 3),
                        CFrame = CFrame.new(myRoot.Position - Vector3.new(0, drop - 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
                    })
                    tween(wave, 0.38, { Size = Vector3.new(0.08, 26, 26), Transparency = 1 }, Enum.EasingStyle.Quart)
                    task.delay(0.4, function() wave:Destroy() end)
                end
            end
        end

        ------------------------------------------------------------ UI
        local parryBox = section(leftCol, "Auto Parry", 1, 560)
        toggleRow(parryBox, "Auto parry", false, 1, function(on) cfg.auto = on end)
        toggleRow(parryBox, "Spam on clash", true, 2, function(on) cfg.clash = on end)
        toggleRow(parryBox, "Auto-tune timing", true, 3, function(on) cfg.tune = on end)
        toggleRow(parryBox, "Wait out curves", true, 4, function(on) cfg.curve = on end)
        cycleRow(parryBox, "Parry input", { "Auto", "Game button", "F key", "Mouse click" }, "Auto", 6,
            function(v) cfg.input = v end)
        local methodCard = card(parryBox, 9)
        methodCard.Size = UDim2.new(1, 0, 0, 58)
        local methodText = label(methodCard, {
            Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
            Text = "", TextSize = 12, TextWrapped = true, Font = Enum.Font.GothamSemibold,
        })
        bodyText(parryBox, "Predicts when the ball reaches you from its speed, how fast it's speeding up, and your "
            .. "ping, then presses once. Wait out curves holds the press while the ball is still swinging around "
            .. "instead of heading at you. Auto-tune learns the timing by itself, separately for slow, mid and fast "
            .. "balls and for each kind of server, so there's nothing to set. "
            .. "Parry input Auto starts with the F key (on phones it keeps your joystick working) and "
            .. "switches by itself if a method never lands. The method card shows what it sees: if the ball or target "
            .. "is missing there, send it to me. A missed press puts block on cooldown, so it presses once "
            .. "per approach and saves spamming for clashes, where every press lands.", 10)

        local spamBox = section(rightCol, "Spam", 1)
        toggleRow(spamBox, "Manual spam", false, 1, function(on) cfg.manual = on end)
        sliderRow(spamBox, "Spam rate", 5, 40, cfg.spamRate, "/s", 2, function(v) cfg.spamRate = v end)
        bodyText(spamBox, "Bind a key to Manual spam for your own clashes. Clash spam uses the same rate.", 3)

        local visBox = section(rightCol, "Visuals", 2, 400)
        toggleRow(visBox, "Ball HUD", true, 1, function(on) cfg.hud = on end)
        toggleRow(visBox, "Ball ESP + target", true, 2, function(on) cfg.esp = on end)
        toggleRow(visBox, "Ball trail", true, 3, function(on) cfg.trail = on end)
        toggleRow(visBox, "Parry range ring", true, 4, function(on) cfg.ring = on end)
        toggleRow(visBox, "Ball path", true, 5, function(on) cfg.path = on end)
        toggleRow(visBox, "Danger edge", true, 6, function(on) cfg.flash = on end)
        toggleRow(visBox, "Parry effects", true, 7, function(on) cfg.effects = on end)
        bodyText(visBox, "Floor rings: the bright one is your parry range, the inner one is the ball closing in. "
            .. "When they meet, it parries. Parry effects shows PARRIED / TOO EARLY / TOO LATE under the HUD "
            .. "and a green shockwave on a good parry.", 8)

        local statBox = section(rightCol, "This Session", 3)
        local statCard = card(statBox, 1)
        statCard.Size = UDim2.new(1, 0, 0, 188)
        local statTiles = {}
        for i, name in ipairs({ "Success", "Streak", "Early", "Late" }) do
            local x = (i - 1) / 4
            statTiles[i] = label(statCard, {
                Position = UDim2.new(x, i == 1 and 12 or 4, 0, 8), Size = UDim2.new(0.25, -8, 0, 22),
                Text = "-", TextSize = 18, Font = Enum.Font.GothamBlack, TextWrapped = false,
            })
            label(statCard, {
                Position = UDim2.new(x, i == 1 and 12 or 4, 0, 30), Size = UDim2.new(0.25, -8, 0, 13),
                Text = name, TextSize = 10, TextColor3 = Muted, TextWrapped = false,
            })
        end
        -- last 24 parries, newest on the right: green good, amber early, red late press, pink never pressed
        local dots = {}
        for i = 1, 24 do
            local d = make("Frame", {
                Position = UDim2.new((i - 1) / 24, 12 - (i - 1) / 24 * 24, 0, 54), Size = UDim2.new(1 / 24, -4, 0, 8),
                BackgroundColor3 = Color3.fromRGB(60, 40, 90), BorderSizePixel = 0,
            }, statCard)
            corner(d, 2)
            dots[i] = d
        end
        local statLine = label(statCard, {
            Position = UDim2.fromOffset(12, 68), Size = UDim2.new(1, -24, 0, 112),
            Text = "", TextSize = 11, TextColor3 = Muted, TextWrapped = true,
            TextYAlignment = Enum.TextYAlignment.Top,
        })
        buttonRow(statBox, "Reset counters", "Reset", 2, function()
            stats.presses, stats.good, stats.early, stats.late, stats.streak, stats.best = 0, 0, 0, 0, 0, 0
            stats.nopress = 0
            for i = 1, 3 do
                bandOffset[i], bandRatio[i], bandGain[i], bandLast[i], goodArrival[i] = 0, 1, 1, 0, nil
            end
            saveLearned()
            stats.lastMiss = nil
            stats.history, stats.lastDist = {}, nil
        end)

        ------------------------------------------------------------ outcomes + auto-tune
        local ping, lastPing, pings = 0, 0, {}   -- worst recent ping in ms, read in the main loop
        -- slow and fast balls need different timing, so auto-tune learns an offset per speed band
        -- on top of the fixed base timing (cfg.timing). bands are untuned guesses (studs/s)
        local BANDS = { { name = "slow", max = 90 }, { name = "mid", max = 200 }, { name = "fast", max = math.huge } }
        local function bandOf(speed)
            for i, b in ipairs(BANDS) do
                if speed < b.max then return i end
            end
            return #BANDS
        end
        local judgedBand = 2
        local CENTERS = { 60, 145, 260 }   -- st/s, the middle of each band
        local function blend(t, speed)
            if speed <= CENTERS[1] then return t[1] end
            if speed >= CENTERS[3] then return t[3] end
            local i = speed < CENTERS[2] and 1 or 2
            local a = (speed - CENTERS[i]) / (CENTERS[i + 1] - CENTERS[i])
            return t[i] + (t[i + 1] - t[i]) * a
        end
        local function nudge(delta)
            if not cfg.tune then return end
            local b = judgedBand
            local dir = delta > 0 and 1 or -1
            -- same way twice: it's still off, step bigger. flipped: it overshot, step smaller
            if bandLast[b] == dir then
                bandGain[b] = math.min(bandGain[b] * 1.5, 2.5)
            elseif bandLast[b] == -dir then
                bandGain[b] = math.max(bandGain[b] * 0.5, 0.35)
            end
            bandLast[b] = dir
            bandOffset[b] = math.clamp(bandOffset[b] + delta * bandGain[b], -160, 150)
            saveLearned()
        end
        local function result(kind, pressed, band, rescued, gap)
            if pressed ~= false then methodResult(kind == "good") end
            judgedBand = band or judgedBand
            -- the first press missed but the quick second one saved it: still a bit early
            if kind == "good" and rescued then nudge(-4) end
            if kind == "good" then
                -- landing: it's close to right, so the next correction for this speed should be gentler
                bandGain[judgedBand] = math.max(bandGain[judgedBand] * 0.85, 0.35)
                stats.good += 1
                stats.streak += 1
                stats.best = math.max(stats.best, stats.streak)
            else
                stats.streak = 0
                if kind == "early" then
                    stats.early += 1
                    -- a press 0.33 s before the hit is far more early than one at 0.2 s: step by the overshoot
                    -- (half of it, so one odd ball doesn't swing it), between 8 and 40 ms
                    local over = gap and (gap - (0.12 + ping / 1000)) * 1000 or 0
                    nudge(-math.clamp(over * 0.5, 6, 50))   -- way early (0.35 s): one big step, a bit early: small one
                elseif kind == "nopress" then
                    -- it got there before our maths said it would: same fix as a late press
                    stats.nopress += 1
                    nudge(12)
                else
                    stats.late += 1
                    nudge(12)
                end
            end
            table.insert(stats.history, kind)
            if #stats.history > 24 then table.remove(stats.history, 1) end
            fx.feedback(kind, stats.streak, cfg.effects, rootOf(player))
        end

        ------------------------------------------------------------ main loop
        local pending = nil         -- press waiting to see if it landed: { at, dist }
        local lastTarget = nil
        local cameToMe = {}
        local otherInClash = nil
        local clashUntil = 0
        local nextSpam = 0
        local ballOnMeAt = 0
        local lastSpamAt = -10
        local spamCredit = 0
        local snap = nil            -- last frame the ball was on me: what the maths saw
        local diag = { ball = "-", target = "-", you = "-" }
        local S = {}                -- what the visuals need this frame, reused
        local successText = nil

        own(RunService.Heartbeat:Connect(function(dt)
            local ok, err = pcall(function()
                local now = os.clock()
                if now - lastPing > 0.5 then
                    lastPing = now
                    table.insert(pings, readPing())
                    if #pings > 8 then table.remove(pings, 1) end
                    ping = math.max(table.unpack(pings))
                end
                local myRoot = rootOf(player)
                local ball = findBall()
                local playing = myRoot ~= nil and inRound(player)
                hud.Visible = cfg.hud
                local folder = workspace:FindFirstChild(BB.BALL_FOLDER)
                if ball then
                    diag.ball = ball.Name .. (ball:GetAttribute(BB.REAL_ATTR) == true and " (real)" or (" (no " .. BB.REAL_ATTR .. ")"))
                        .. (ballInfo.count > 1 and (", 1 of " .. ballInfo.count) or "")
                        .. (ballInfo.source == "scan" and ", found by scan" or "")
                else
                    diag.ball = folder and (BB.BALL_FOLDER .. " is empty") or ("no workspace." .. BB.BALL_FOLDER .. ", scan found none")
                end
                local rawTarget = ball and ball:GetAttribute(BB.TARGET_ATTR)
                diag.target = ball and (rawTarget ~= nil and tostring(rawTarget) or ("no " .. BB.TARGET_ATTR .. ", guessing")) or "-"
                diag.you = not myRoot and "no character"
                    or (playing and "in round")
                    or (workspace:FindFirstChild(BB.ALIVE_FOLDER) and ("not in workspace." .. BB.ALIVE_FOLDER) or "in round")

                if not ball then
                    track.ball, pending = nil, nil
                    fx.idle(cfg)
                    return
                end

                updateTrack(ball, dt)
                local target, guessed = targetOf(ball)
                local mine = target == player
                if mine and myRoot then playing = true end
                if target ~= lastTarget then
                    if mine then
                        table.insert(cameToMe, now)
                        otherInClash = lastTarget
                    end
                    -- it left me for someone else after a press: that press landed
                    if pending and not mine and not pending.leftAt then
                        pending.leftAt = now
                    elseif pending and mine and pending.leftAt then
                        -- it left and came straight back: the first press landed, be ready for this one
                        learnArrival(pending, pending.leftAt - pending.at)
                        learnGood(pending, pending.leftAt - pending.at)
                        result("good", true, pending.band, pending.repressed)
                        pending = nil
                    end
                    lastTarget = target
                end
                while cameToMe[1] and now - cameToMe[1] > 1.5 do table.remove(cameToMe, 1) end
                if mine then ballOnMeAt = now end
                if pending and pending.leftAt and now - pending.leftAt > 0.25 then
                    learnArrival(pending, pending.leftAt - pending.at)
                    learnGood(pending, pending.leftAt - pending.at)
                    result("good", true, pending.band, pending.repressed)
                    pending = nil
                end

                -- prediction
                local dist, eta, parryDist, heading = math.huge, math.huge, cfg.minRange, 0
                local nextStep = 0      -- how far the ball moves before we look again
                local lagging, frozenFor = false, 0
                local band, timingNow, rawEta = 2, cfg.timing, math.huge
                if myRoot then
                    local toMe = myRoot.Position - ball.Position
                    dist = toMe.Magnitude
                    local dir = dist > 0.01 and toMe / dist or Vector3.zero
                    local rv = track.rawVel
                    heading = (rv and rv.Magnitude > 1) and rv.Unit:Dot(dir) or (track.speed > 1 and track.vel.Unit:Dot(dir) or 0)
                    local speedNow = math.max(track.speed, track.win)
                    -- once it's on you it homes in. pointed at you: most of its speed is coming your way.
                    -- still swinging around: much less, so a curve doesn't trigger an early press
                    local share = (heading >= 0.3 and 0.9) or (heading >= -0.3 and 0.75) or 0.5
                    local homing = mine and speedNow * share or 0
                    -- how fast the gap is shrinking, from frame-to-frame distance. a position snap (server update
                    -- after a hiccup, or you dashing/getting moved) can read as 1000+ st/s for a frame and blow the
                    -- range up to 150+ studs. it can't really close faster than the ball's speed plus your own movement
                    local closing = math.min(track.closing[player] or 0, speedNow + 60)
                    local approach = math.max(closing, track.vel:Dot(dir), homing, 0)
                    band = bandOf(speedNow)
                    timingNow = math.max(0, cfg.timing + blend(bandOffset, speedNow))
                    -- press lands after your ping + reaction; plus one frame, since we only look once a frame
                    local lead = (ping + timingNow) / 1000
                    -- distance it will cover before your press lands, speeding up as it goes
                    local ratio = blend(bandRatio, speedNow)
                    -- last real position update from the server for this ball
                    local last = track.hist[#track.hist]
                    frozenFor = last and (now - last.t) or 0
                    -- normal gaps between updates are a few hundredths of a second; past 0.08 s with a
                    -- ball that was moving, it's lagging. after 0.6 s assume the game really stopped it
                    if frozenFor > 0.08 and frozenFor < 0.6 and (track.preLag or 0) > 30 then
                        lagging = true
                        -- it's been travelling at its last speed the whole time we couldn't see it
                        local lagApproach = track.preLag * (mine and 0.9 or share)
                        approach = math.max(approach, lagApproach)
                        dist = math.max(0, dist - lagApproach * frozenFor / ratio)
                    elseif frozenFor <= 0.08 then
                        track.preLag = speedNow
                    end
                    -- the ball covers ground 1/ratio times faster than measured: reach that much further
                    -- speeding up adds at most 25% to the range: the speed reading jitters on slow balls, and the
                    -- spikes were pushing slow-ball ranges to 30+ studs (pressed far too early)
                    parryDist = math.max(cfg.minRange,
                        (approach * lead + math.min(0.5 * math.max(track.accel, 0) * lead * lead, approach * lead * 0.25)) / ratio
                            + math.min(cfg.bonus, approach * 0.06))
                    local stepTime = math.max(track.frame, dt)
                    if speedNow > 250 then stepTime = math.max(stepTime, math.min(track.gap or 0, 0.12)) end
                    nextStep = approach * stepTime / ratio
                    rawEta = approach > 1 and dist / approach or math.huge
                    eta = rawEta * ratio
                end

                if mine and myRoot then
                    snap = { dist = dist, window = parryDist, speed = math.max(track.speed, track.win),
                        heading = heading, playing = playing, auto = cfg.auto }
                end

                -- clash: back to me twice in 1.5 s with whoever sent it right next to me
                local otherRoot = otherInClash and rootOf(otherInClash)
                local senderGap = (otherRoot and myRoot) and (otherRoot.Position - myRoot.Position).Magnitude or math.huge
                if dist < 35 and ((#cameToMe >= 2 and senderGap < 28)
                    or (mine and senderGap < 14 and math.max(track.speed, track.win) > 120)) then
                    clashUntil = now + 0.5
                end
                local clash = now < clashUntil

                if playing then
                    if pending and mine and not pending.leftAt and now - pending.at > 0.7 then
                        -- still on me well after the press and I'm alive: pressed too early
                        result("early", true, pending.band)
                        pending = nil
                    end
                    local spamming = cfg.manual or (cfg.auto and cfg.clash and clash)
                    if spamming then
                        local rate = cfg.manual and cfg.spamRate or math.min(cfg.spamRate * 1.5, 60)
                        -- each frame earns rate x frame time presses; fire the whole ones (at most 3 per frame)
                        -- and carry the rest, so the real rate matches even when FPS is lower than the rate
                        if now - lastSpamAt > 0.3 then spamCredit = 1 end   -- fresh clash: press right away
                        spamCredit = math.min(spamCredit + rate * dt, 3)
                        local due = math.floor(spamCredit)
                        if due > 0 then
                            for _ = 1, due do press() end
                            spamCredit -= due
                            lastSpamAt = now
                        end
                    elseif cfg.auto and mine and (not pending
                        or (not pending.repressed and now - pending.at > 0.35 and dist <= cfg.minRange)) then
                        -- inside 12 studs it always presses, unless the ball is just circling you (not heading
                        -- in yet): then it waits until it turns in, or gets within 6 studs
                        local close = dist <= cfg.minRange and (heading > 0.4 or dist <= 6)
                        local due = dist - nextStep <= parryDist
                        -- a curving ball isn't coming straight yet: hold unless it's already close
                        local straight = (not cfg.curve) or heading > 0 or dist <= parryDist * 0.9
                            or eta <= ((ping + timingNow) / 1000 + math.max(track.frame, dt)) * 1.5
                        if close or (due and straight) then
                            press()
                            stats.presses += 1
                            stats.lastDist = dist
                            if pending then
                                pending.repressed = true
                            else
                                local speedAt = math.max(track.speed, track.win)
                                pending = {
                                    at = now, dist = dist, band = band, speed = speedAt,
                                    heading = heading, window = parryDist, eta = rawEta, lag = lagging,
                                }
                            end
                        end
                    end
                end

                -- visuals
                S.ball, S.myRoot, S.target, S.mine, S.guessed = ball, myRoot, target, mine, guessed
                S.playing, S.dist, S.parryDist, S.eta = playing, dist, parryDist, eta
                S.speed, S.vel, S.clash, S.manual = math.max(track.speed, track.win), track.vel, clash, cfg.manual
                S.inWindow = mine and dist <= parryDist
                S.lag = lagging
                S.ring, S.esp, S.hud, S.path, S.flash, S.trail = cfg.ring, cfg.esp, cfg.hud, cfg.path, cfg.flash, cfg.trail
                S.success = successText
                fx.update(S)
            end)
            if not ok and not app.bbWarned then
                app.bbWarned = true
                warn(LOG .. "blade ball loop: " .. tostring(err))
            end
        end))

        -- dying while the ball was on me: late (or never pressed)
        local function watchDeath(char)
            local hum = char:WaitForChild("Humanoid", 10)
            if not hum then return end
            own(hum.Died:Connect(function()
                if os.clock() - ballOnMeAt < 1 then
                    local t = os.clock()
                    local spam = (t - lastSpamAt < 1) and string.format(", spam %.1fs before", t - lastSpamAt) or ""
                    local gap = pending and (t - pending.at) or 0
                    local wasEarly = pending ~= nil and gap > earlyCut(pending.band, ping)
                    if pending then learnArrival(pending, gap) end
                    if pending then
                        stats.lastMiss = string.format((wasEarly and "early" or "late") .. ": %d st/s ball, pressed at %d st (window %d), %.2fs before the hit, heading %.1f%s",
                            math.floor(pending.speed), math.floor(pending.dist), math.floor(pending.window),
                            t - pending.at, pending.heading, spam .. (pending.lag and ", during a lag freeze" or ""))
                    elseif snap then
                        stats.lastMiss = string.format("never pressed: %d st/s ball, last seen %d st away (window %d), heading %.1f%s%s",
                            math.floor(snap.speed), math.floor(snap.dist), math.floor(snap.window), snap.heading, spam,
                            (not snap.playing and ", you weren't counted in the round") or (not snap.auto and ", auto parry was off") or "")
                    end
                    result((pending and (wasEarly and "early" or "late")) or "nopress", pending ~= nil,
                        pending and pending.band or bandOf(math.max(track.speed, track.win)), nil, gap)
                    pending = nil
                end
            end))
        end
        if player.Character then task.spawn(watchDeath, player.Character) end
        own(player.CharacterAdded:Connect(watchDeath))

        task.spawn(function()
            while gui.Parent do
                local key = currentProfile()
                if key ~= profileKey then
                    loadProfile(key)
                    saveLearned()
                end
                local judged = stats.good + stats.early + stats.late + stats.nopress
                local rate = judged > 0 and math.floor(stats.good / judged * 100 + 0.5) or nil
                statTiles[1].Text = rate and (rate .. "%") or "-"
                statTiles[1].TextColor3 = not rate and White or (rate >= 80 and GOOD) or (rate >= 50 and Amber) or Red
                statTiles[2].Text = tostring(stats.streak)
                statTiles[3].Text = tostring(stats.early)
                statTiles[3].TextColor3 = EARLY
                statTiles[4].Text = tostring(stats.late + stats.nopress)
                statTiles[4].TextColor3 = LATE
                for i = 1, 24 do
                    local kind = stats.history[#stats.history - 24 + i]
                    dots[i].BackgroundColor3 = (kind == "good" and GOOD) or (kind == "early" and EARLY)
                        or (kind == "late" and LATE) or (kind == "nopress" and NOPRESS) or Color3.fromRGB(60, 40, 90)
                end
                local function signed(v)
                    v = math.floor(v + 0.5)
                    return (v >= 0 and "+" or "") .. v
                end
                statLine.Text = ("Best %d  |  %d presses  |  last at %s\nLate %d  |  never pressed %d  |  ping %d ms\n"
                    .. "Learning for: %s\nTuned: slow %s  mid %s  fast %s\nLast miss: %s"):format(
                    stats.best, stats.presses, stats.lastDist and (math.floor(stats.lastDist) .. " st") or "-",
                    stats.late, stats.nopress, math.floor(ping), profileName(),
                    signed(bandOffset[1]) .. " ms x" .. string.format("%.2f", bandRatio[1]),
                    signed(bandOffset[2]) .. " ms x" .. string.format("%.2f", bandRatio[2]),
                    signed(bandOffset[3]) .. " ms x" .. string.format("%.2f", bandRatio[3]),
                    stats.lastMiss or "none yet")
                successText = rate and (rate .. "%") or nil

                local planned = cfg.input == "Auto" and ("Auto: " .. LADDER[ladder.idx]) or cfg.input
                local weak = lastMethod == "game button not found" or lastMethod == "F key, joystick may drop"
                methodText.Text = "Parry method: " .. planned .. "  |  last: " .. lastMethod
                    .. "\nBall: " .. diag.ball .. "  |  target: " .. diag.target .. "  |  you: " .. diag.you
                methodText.TextColor3 = weak and Amber or White
                fx.fit()
                task.wait(0.5)
            end
        end)

        gui.Destroying:Connect(function()
            cfg.auto, cfg.manual = false, false
            for _, c in ipairs(conns) do c:Disconnect() end
            visFolder:Destroy()
            hudGui:Destroy()
        end)
    end
    buildBladeBallPage()
end

-- tabs
local tabOrder = ({
    mm2 = { "Home", "MM2", "Players", "Settings" },
    bb  = { "Home", "Blade Ball", "Players", "Settings" },
})[GAME] or { "Home", "Combat", "Players", "Bots", "Settings" }
local tabButtons = {}
local tabIcons = {}
app.tabIndicators = {}
local currentTab

local tabIconBuilders = {
    Home      = buildHouseIcon,
    Combat    = buildSwordsIcon,
    Players   = buildCharacterIcon,
    Bots      = buildBotIcon,
    Settings  = buildSettingsIcon,
    MM2       = function(parent)   -- knife
        local icon = newIcon(parent)
        iconFill(icon, nil, 13, 1.5, 4, 15, 2, 45)     -- blade
        iconFill(icon, nil, 6.5, 11.75, 9, 2.5, 1, 45) -- guard
        iconFill(icon, nil, 5.5, 12.5, 4, 8, 2, 45)    -- handle
        return icon
    end,
    ["Blade Ball"] = function(parent)   -- ball with a blade
        local icon = newIcon(parent)
        iconFill(icon, nil, 6, 6, 12, 12, 6)           -- ball
        iconFill(icon, nil, 1, 11, 22, 2.5, 1, -45)    -- blade
        return icon
    end,
}

local ICON_IDLE   = Muted
local ICON_ACTIVE = Color3.new(1, 1, 1)

local function selectTab(name)
    currentTab = name
    app.currentTab = name
    for _, fn in pairs(app.tabListeners) do task.spawn(fn) end
    local shown = name or "Dashboard"
    for pageName, page in pairs(pages) do
        page.Visible = (pageName == shown)
    end
    for tabName, btn in pairs(tabButtons) do
        local active = (tabName == name)
        tween(btn, 0.2, {
            BackgroundTransparency = active and 0.15 or theme.idle,
            BackgroundColor3 = active and theme.active or theme.button,
        })
        if tabIcons[tabName] then
            tintIcon(tabIcons[tabName], active and ICON_ACTIVE or ICON_IDLE, true)
        end
        local ind = app.tabIndicators[tabName]
        if ind then
            tween(ind, 0.25, {
                Size = active and UDim2.fromOffset(22, 3) or UDim2.fromOffset(0, 3),
                BackgroundTransparency = active and 0 or 1,
            })
        end
    end
end

local tabSound = make("Sound", {
    Name = "TabClick",
    SoundId = "rbxassetid://6895079853",
    Volume = 0.6,
}, gui)

local function playTabSound()
    pcall(function()
        tabSound.TimePosition = 0
        tabSound:Play()
    end)
end

for i, name in ipairs(tabOrder) do
    local button = make("TextButton", {
        Name = name,
        Size = UDim2.new(1 / #tabOrder, -8, 1, 0),
        BackgroundColor3 = ButtonCol,
        BackgroundTransparency = 0.55,
        Text = "",
        TextColor3 = White,
        AutoButtonColor = false,
        LayoutOrder = i,
    }, tabBar)
    corner(button, 10)
    tabButtons[name] = button

    local ind = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 1),
        Position = UDim2.new(0.5, 0, 1, -4),
        Size = UDim2.fromOffset(0, 3),
        BackgroundColor3 = White,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, button)
    corner(ind, 2)
    make("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Pink),
            ColorSequenceKeypoint.new(1, White),
        }),
    }, ind)
    app.tabIndicators[name] = ind

    local builder = tabIconBuilders[name]
    if builder then
        local icon = builder(button)
        tintIcon(icon, ICON_IDLE, false)
        tabIcons[name] = icon
    end

    button.MouseEnter:Connect(function()
        if currentTab ~= name then
            tween(button, 0.2, { BackgroundTransparency = theme.hover })
            if tabIcons[name] then tintIcon(tabIcons[name], ICON_ACTIVE, true) end
        end
    end)
    button.MouseLeave:Connect(function()
        if currentTab ~= name then
            tween(button, 0.2, { BackgroundTransparency = theme.idle })
            if tabIcons[name] then tintIcon(tabIcons[name], ICON_IDLE, true) end
        end
    end)
    button.MouseButton1Click:Connect(function()
        playTabSound()
        if currentTab == name then
            selectTab(nil)
        else
            selectTab(name)
        end
    end)
end

selectTab(nil)

-- config + keybind listener. has to run after every page is built
do
    local CONFIG_FILE = app.CONFIG_FILE
    -- saved but never restored. noclip on spawn drops you through the map
    local NO_LOAD = {
        ["No clip"] = true, ["Accept commands"] = true,
        ["Collect coins"] = true, ["Auto grab gun"] = true, ["Manual spam"] = true,
    }
    local canFiles = type(writefile) == "function" and type(readfile) == "function"
        and type(isfile) == "function"

    function app.saveConfig()
        if not canFiles or not app.cfgReady then return end
        local data = { version = 1, toggles = {}, sliders = {}, cycles = {}, binds = {}, whitelist = {} }
        for name, ctl in pairs(app.controls.toggles) do data.toggles[name] = ctl.get() end
        for name, ctl in pairs(app.controls.sliders) do data.sliders[name] = ctl.get() end
        for name, ctl in pairs(app.controls.cycles) do data.cycles[name] = ctl.get() end
        for name, key in pairs(app.binds) do data.binds[name] = key.Name end
        for id in pairs(app.whitelist or {}) do table.insert(data.whitelist, id) end
        if app.controls.teamFilter then data.teamFilter = app.controls.teamFilter.get() end
        local ok, err = pcall(function()
            writefile(CONFIG_FILE, HttpService:JSONEncode(data))
        end)
        if not ok then warn(LOG .. "config save failed: " .. tostring(err)) end
    end

    local function applyEach(saved, controls, valid)
        if type(saved) ~= "table" then return end
        for name, value in pairs(saved) do
            local ctl = controls[name]
            if ctl and not NO_LOAD[name] and valid(value) then
                local ok, err = pcall(ctl.set, value)
                if not ok then warn(LOG .. "config: couldn't apply " .. name .. ": " .. tostring(err)) end
            end
        end
    end

    local function loadConfig()
        if not canFiles then
            warn(LOG .. "config: writefile/readfile/isfile not available, settings won't save")
            return
        end
        if not isfile(CONFIG_FILE) then return end
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CONFIG_FILE)) end)
        if not ok or type(data) ~= "table" then
            warn(LOG .. "config: couldn't read " .. CONFIG_FILE .. ", using defaults")
            return
        end

        -- saved binds replace the defaults so a cleared bind stays cleared
        if type(data.binds) == "table" then
            table.clear(app.binds)
            for name, keyName in pairs(data.binds) do
                if type(keyName) == "string" and app.bindActions[name] then
                    local okKey, key = pcall(function() return Enum.KeyCode[keyName] end)
                    if okKey and key then app.binds[name] = key end
                end
            end
        end

        if type(data.whitelist) == "table" and app.whitelist then
            for _, id in ipairs(data.whitelist) do
                if type(id) == "number" and id == id then app.whitelist[id] = true end
            end
            if app.whitelistLoaded then app.whitelistLoaded() end
        end

        if type(data.teamFilter) == "string" and app.controls.teamFilter then
            app.controls.teamFilter.set(data.teamFilter)
        end

        -- values first so toggles turn on with the right settings
        applyEach(data.sliders, app.controls.sliders,
            function(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end)
        applyEach(data.cycles, app.controls.cycles, function(v) return type(v) == "string" end)
        applyEach(data.toggles, app.controls.toggles, function(v) return type(v) == "boolean" end)
    end

    app.binds["Hide GUI"] = Enum.KeyCode.RightShift
    local ok, err = pcall(loadConfig)
    if not ok then warn(LOG .. "config load failed: " .. tostring(err)) end
    for name in pairs(app.bindChips) do app.renderChip(name) end
    app.cfgReady = true

    track(UIS.InputBegan:Connect(function(input, gameProcessed)
        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
        local key = input.KeyCode

        if app.capturing then
            local name = app.capturing
            app.capturing = nil
            if key == Enum.KeyCode.Escape or key == Enum.KeyCode.Backspace then key = nil end
            app.setBind(name, key)
            return
        end

        -- not while typing
        if gameProcessed or UIS:GetFocusedTextBox() then return end
        for name, bound in pairs(app.binds) do
            if bound == key then
                local action = app.bindActions[name]
                if action then task.spawn(action) end
            end
        end
    end))

    -- flush anything still sitting in the debounce
    gui.Destroying:Connect(function()
        if app.cfgReady then pcall(app.saveConfig) end
    end)
end

-- minimized star
local STAR_REST  = UDim2.new(0.5, 0, 0, 80)
local STAR_SMALL = 0.65
local STAR_HOVER = 0.8

local restore = make("TextButton", {
    Name = "RestoreStar",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Size = UDim2.fromOffset(90, 90),
    Position = STAR_REST,
    BackgroundTransparency = 1,
    Text = "",
    AutoButtonColor = false,
    Visible = false,
    ZIndex = 40,
}, gui)
local starScale = make("UIScale", { Scale = STAR_SMALL }, restore)

local function createStar(parent, z)
    local R_, INNER = 50, 21.5
    local LINE, PIECE = 230, 23

    local verts = {}
    for i = 0, 9 do
        local a = math.rad(-90 + i * 36)
        local r = (i % 2 == 0) and R_ or INNER
        verts[i] = Vector2.new(math.cos(a) * r, math.sin(a) * r)
    end

    local function at(x, y)
        return UDim2.new(0.5, x, 0.5, y)
    end

    local function between(a, b)
        local d = b - a
        local rot = math.deg(math.atan2(d.Y, d.X))
        if rot > 90 then rot -= 180 elseif rot <= -90 then rot += 180 end
        return (a + b) / 2, d.Magnitude, rot
    end

    local function bar(color, transparency, size, position, layer)
        return make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = position,
            Size = size,
            BackgroundColor3 = color,
            BackgroundTransparency = transparency,
            BorderSizePixel = 0,
            ZIndex = layer,
        }, parent)
    end

    local fill = {}
    local bottom = R_ * math.cos(math.rad(36))
    for y = -R_, bottom, 2 do
        local sample, hits = y + 1, {}
        for i = 0, 9 do
            local a, b = verts[i], verts[(i + 1) % 10]
            if (a.Y <= sample) ~= (b.Y <= sample) then
                table.insert(hits, a.X + (sample - a.Y) / (b.Y - a.Y) * (b.X - a.X))
            end
        end
        table.sort(hits)
        local color = White:Lerp(Purple, math.clamp((y + R_) / (R_ + bottom) * 1.15, 0, 1))
        for i = 1, #hits - 1, 2 do
            local x = (hits[i] + hits[i + 1]) / 2
            local strip = bar(color, 0, UDim2.fromOffset(0, 3), at(x, sample), z)
            table.insert(fill, { frame = strip, width = hits[i + 1] - hits[i] })
        end
    end

    local creases = {}
    for i = 0, 9 do
        local ridge = i % 2 == 0
        local mid, length, rot = between(Vector2.zero, verts[i])
        local f = bar(ridge and Color3.new(1, 1, 1) or Color3.fromRGB(100, 50, 150),
            ridge and 0.25 or 0.35, UDim2.fromOffset(0, 1), at(0, 0), z + 1)
        f.Rotation = rot
        table.insert(creases, { frame = f, mid = mid, length = length })
    end

    local outline = {}
    for k = 0, 9 do
        local i = (5 + k) % 10
        local mid, length, rot = between(verts[i], verts[(i + 1) % 10])
        local x = -LINE / 2 + PIECE * (k + 0.5)
        local f = bar(White, 0, UDim2.fromOffset(PIECE + 1, 3), at(x, 0), z + 2)
        corner(f, 2)
        outline[k + 1] = { frame = f, lineX = x, mid = mid, length = length, rot = rot }
    end

    local function go(obj, time, goal, style, delayTime)
        TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quart,
            Enum.EasingDirection.Out, 0, false, delayTime or 0), goal):Play()
    end

    local function draw(time)
        for k, e in ipairs(outline) do
            e.frame.Size = UDim2.fromOffset(0, 3)
            local fromMiddle = math.floor(math.abs(k - 5.5))
            go(e.frame, time / 3, { Size = UDim2.fromOffset(PIECE + 1, 3) },
                Enum.EasingStyle.Sine, fromMiddle * time / 6)
        end
    end

    local function morph(toStar, time)
        for _, e in ipairs(outline) do
            go(e.frame, time, {
                Position = toStar and at(e.mid.X, e.mid.Y) or at(e.lineX, 0),
                Rotation = toStar and e.rot or 0,
                Size = UDim2.fromOffset(toStar and e.length + 2 or PIECE + 1, 3),
            }, toStar and Enum.EasingStyle.Back or Enum.EasingStyle.Quart)
        end
        for _, s in ipairs(fill) do
            go(s.frame, time * (toStar and 0.6 or 0.4),
                { Size = UDim2.fromOffset(toStar and s.width or 0, 3) },
                nil, toStar and time * 0.55 or 0)
        end
        for _, c in ipairs(creases) do
            go(c.frame, time * (toStar and 0.5 or 0.3), {
                Position = toStar and at(c.mid.X, c.mid.Y) or at(0, 0),
                Size = UDim2.fromOffset(toStar and c.length or 0, 1),
            }, nil, toStar and time * 0.9 or 0)
        end
    end

    return { draw = draw, morph = morph }
end

local function createGlow(parent, z)
    local glow
    for _, scale in ipairs({ 1, 0.76, 0.52 }) do
        local disc = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = glow and UDim2.fromScale(scale, scale) or UDim2.fromOffset(0, 0),
            BackgroundColor3 = Purple,
            BackgroundTransparency = 0.9,
            BorderSizePixel = 0,
            ZIndex = z,
        }, glow or parent)
        corner(disc, 999)
        glow = glow or disc
    end
    return glow
end

local starGlow = createGlow(restore, 1)
local restoreStar = createStar(restore, 2)

local function morphStar(toStar, time)
    restoreStar.morph(toStar, time)
    tween(starGlow, time, { Size = toStar and UDim2.fromOffset(120, 120) or UDim2.fromOffset(0, 0) })
end

local pulseTween
local function setPulse(on)
    if pulseTween then
        pulseTween:Cancel()
        pulseTween = nil
    end
    starGlow.BackgroundTransparency = 0.9
    if on then
        starGlow.Size = UDim2.fromOffset(112, 112)
        pulseTween = TweenService:Create(starGlow,
            TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
            { Size = UDim2.fromOffset(142, 142), BackgroundTransparency = 0.94 })
        pulseTween:Play()
    end
end

-- minimize / restore
local FULL_SIZE = main.Size
local LINE_SIZE = UDim2.fromOffset(230, 4)
local FLAT_SIZE = UDim2.new(FULL_SIZE.X.Scale, FULL_SIZE.X.Offset, 0, 4)
local animating = true

local dragging = false

local function minimizeToStar()
    if animating then return end
    animating = true
    dragging = false

    bg.Visible = false
    tween(main, 0.3, { Size = FLAT_SIZE }, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
    task.wait(0.3)
    tween(main, 0.2, { Size = LINE_SIZE }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
    task.wait(0.2)

    main.Visible = false
    main.Size = FULL_SIZE
    morphStar(false, 0)
    restore.Rotation = 0
    restore.Position = main.Position
    starScale.Scale = uiScale.Scale
    restore.Visible = true

    morphStar(true, 0.5)
    task.wait(0.55)

    tween(restore, 0.6, { Position = STAR_REST, Rotation = 360 },
        Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
    tween(starScale, 0.6, { Scale = STAR_SMALL }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
    task.wait(0.6)

    setPulse(true)
    animating = false
end

local function restoreFromStar()
    if animating then return end
    animating = true
    setPulse(false)

    tween(restore, 0.5, { Position = main.Position, Rotation = 0 },
        Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
    tween(starScale, 0.5, { Scale = uiScale.Scale }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
    task.wait(0.5)

    morphStar(false, 0.35)
    task.wait(0.35)

    restore.Visible = false
    main.Size = LINE_SIZE
    main.Visible = true
    tween(main, 0.2, { Size = FLAT_SIZE }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
    task.wait(0.2)
    tween(main, 0.4, { Size = FULL_SIZE }, Enum.EasingStyle.Quart)
    task.wait(0.4)

    bg.Visible = true
    animating = false
end

minimizeBtn.MouseButton1Click:Connect(minimizeToStar)
restore.MouseButton1Click:Connect(restoreFromStar)

restore.MouseEnter:Connect(function()
    if not animating then tween(starScale, 0.2, { Scale = STAR_HOVER }) end
end)
restore.MouseLeave:Connect(function()
    if not animating then tween(starScale, 0.2, { Scale = STAR_SMALL }) end
end)

-- dragging
local dragInput, dragStart, startPosition = nil, nil, nil

header.InputBegan:Connect(function(input)
    if animating then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragInput = input
        dragStart = input.Position
        startPosition = main.Position

        local endConn
        endConn = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End
            or input.UserInputState == Enum.UserInputState.Cancel then
                if dragInput == input then dragging = false end
                endConn:Disconnect()
            end
        end)
    end
end)

-- don't let the window get dragged off screen
local DRAG_KEEP = 80
local function clampedPosition(scaleX, offsetX, scaleY, offsetY)
    local cam = workspace.CurrentCamera
    if not cam then return UDim2.new(scaleX, offsetX, scaleY, offsetY) end
    local vp = cam.ViewportSize
    local half = main.AbsoluteSize / 2
    local cx = math.clamp(vp.X * scaleX + offsetX, DRAG_KEEP - half.X, vp.X - DRAG_KEEP + half.X)
    local cy = math.clamp(vp.Y * scaleY + offsetY, half.Y, math.max(half.Y, vp.Y - 40 + half.Y))
    return UDim2.new(scaleX, cx - vp.X * scaleX, scaleY, cy - vp.Y * scaleY)
end

track(UIS.InputChanged:Connect(function(input)
    if not dragging then return end
    local isMouse = input.UserInputType == Enum.UserInputType.MouseMovement
    local isSameTouch = input.UserInputType == Enum.UserInputType.Touch and input == dragInput
    if isMouse or isSameTouch then
        local delta = input.Position - dragStart
        main.Position = clampedPosition(
            startPosition.X.Scale, startPosition.X.Offset + delta.X,
            startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
        )
    end
end))

-- intro
local function playIntro()
    main.Visible = false

    local intro = make("Frame", {
        Name = "Intro",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = main.Position,
        Size = UDim2.fromOffset(260, 260),
        BackgroundTransparency = 1,
        ZIndex = 50,
    }, gui)
    local introScale = make("UIScale", { Scale = uiScale.Scale }, intro)

    local glow = createGlow(intro, 50)
    local introStar = createStar(intro, 51)

    local function burst(count, reach)
        for i = 1, count do
            local a = (i / count) * math.pi * 2 + math.random() * 0.4
            local far = reach * (0.7 + math.random() * 0.5)
            local size = math.random(3, 6)
            local spark = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, math.cos(a) * 30, 0.5, math.sin(a) * 30),
                Size = UDim2.fromOffset(size, size),
                Rotation = 45,
                BackgroundColor3 = White,
                BorderSizePixel = 0,
                ZIndex = 54,
            }, intro)
            tween(spark, 0.7, {
                Position = UDim2.new(0.5, math.cos(a) * far, 0.5, math.sin(a) * far),
                Size = UDim2.fromOffset(0, 0),
                BackgroundColor3 = Purple,
            }, Enum.EasingStyle.Quart)
        end
    end

    introStar.draw(0.5)
    task.wait(0.6)

    introStar.morph(true, 0.75)
    tween(glow, 0.75, { Size = UDim2.fromOffset(120, 120) }, Enum.EasingStyle.Back)
    task.wait(0.8)
    burst(16, 125)

    tween(introScale, 0.2, { Scale = uiScale.Scale * 1.2 }, Enum.EasingStyle.Back)
    tween(intro, 0.9, { Rotation = 360 }, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
    tween(glow, 0.45, { Size = UDim2.fromOffset(170, 170) }, Enum.EasingStyle.Sine)
    task.wait(0.45)
    tween(introScale, 0.4, { Scale = uiScale.Scale }, Enum.EasingStyle.Sine)
    tween(glow, 0.45, { Size = UDim2.fromOffset(120, 120) }, Enum.EasingStyle.Sine)
    task.wait(0.65)

    tween(intro, 0.35, { Rotation = 540 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    tween(introScale, 0.35, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
    task.wait(0.3)
    main.Size = FLAT_SIZE
    main.Visible = true
    tween(main, 0.45, { Size = FULL_SIZE }, Enum.EasingStyle.Quart)
    task.wait(0.1)
    intro:Destroy()
    task.wait(0.35)
    animating = false
end

-- owner notice
local OWNER_USER_ID = 6652340

do
    local StarterGui = game:GetService("StarterGui")

    local function notify(title, text)
        task.spawn(function()
            pcall(function()
                StarterGui:SetCore("SendNotification", {
                    Title = title,
                    Text = text,
                    Duration = 6,
                })
            end)
        end)
    end

    if player.UserId == OWNER_USER_ID then
        notify(NAMES.title .. " " .. VERSION, "welcome back.")
    end
end

-- ascii banner (own function so its locals don't count toward the main chunk)
local function runAsciiBanner()
    local FONT = {
        A = { "01110", "10001", "10001", "11111", "10001", "10001", "10001" },
        B = { "11110", "10001", "10001", "11110", "10001", "10001", "11110" },
        C = { "01110", "10001", "10000", "10000", "10000", "10001", "01110" },
        D = { "11110", "10001", "10001", "10001", "10001", "10001", "11110" },
        E = { "11111", "10000", "10000", "11110", "10000", "10000", "11111" },
        F = { "11111", "10000", "10000", "11110", "10000", "10000", "10000" },
        G = { "01110", "10001", "10000", "10111", "10001", "10001", "01111" },
        H = { "10001", "10001", "10001", "11111", "10001", "10001", "10001" },
        I = { "11111", "00100", "00100", "00100", "00100", "00100", "11111" },
        J = { "00111", "00010", "00010", "00010", "00010", "10010", "01100" },
        K = { "10001", "10010", "10100", "11000", "10100", "10010", "10001" },
        L = { "10000", "10000", "10000", "10000", "10000", "10000", "11111" },
        M = { "10001", "11011", "10101", "10101", "10001", "10001", "10001" },
        N = { "10001", "11001", "11001", "10101", "10011", "10011", "10001" },
        O = { "01110", "10001", "10001", "10001", "10001", "10001", "01110" },
        P = { "11110", "10001", "10001", "11110", "10000", "10000", "10000" },
        Q = { "01110", "10001", "10001", "10001", "10101", "10010", "01101" },
        R = { "11110", "10001", "10001", "11110", "10100", "10010", "10001" },
        S = { "01111", "10000", "10000", "01110", "00001", "00001", "11110" },
        T = { "11111", "00100", "00100", "00100", "00100", "00100", "00100" },
        U = { "10001", "10001", "10001", "10001", "10001", "10001", "01110" },
        V = { "10001", "10001", "10001", "10001", "10001", "01010", "00100" },
        W = { "10001", "10001", "10001", "10101", "10101", "11011", "10001" },
        X = { "10001", "10001", "01010", "00100", "01010", "10001", "10001" },
        Y = { "10001", "10001", "01010", "00100", "00100", "00100", "00100" },
        Z = { "11111", "00001", "00010", "00100", "01000", "10000", "11111" },
        ["0"] = { "01110", "10001", "10011", "10101", "11001", "10001", "01110" },
        ["1"] = { "00100", "01100", "00100", "00100", "00100", "00100", "01110" },
        ["2"] = { "01110", "10001", "00001", "00010", "00100", "01000", "11111" },
        ["3"] = { "11110", "00001", "00001", "01110", "00001", "00001", "11110" },
        ["4"] = { "00010", "00110", "01010", "10010", "11111", "00010", "00010" },
        ["5"] = { "11111", "10000", "11110", "00001", "00001", "10001", "01110" },
        ["6"] = { "00110", "01000", "10000", "11110", "10001", "10001", "01110" },
        ["7"] = { "11111", "00001", "00010", "00100", "01000", "01000", "01000" },
        ["8"] = { "01110", "10001", "10001", "01110", "10001", "10001", "01110" },
        ["9"] = { "01110", "10001", "10001", "01111", "00001", "00010", "01100" },
        ["_"] = { "00000", "00000", "00000", "00000", "00000", "00000", "11111" },
    }
    local BLANK = { "00000", "00000", "00000", "00000", "00000", "00000", "00000" }
    local WORD = GUI_NAME:upper()
    local CW, CH = 11, 15
    local SPACING = 7
    local COLS, ROWS = #WORD * SPACING, 9
    local FACE = { "@", "@", "#", "#", "#", "%", "%" }
    local DUST = { ".", "*", "+", "'" }
    local DEPTH = {
        { char = "\\", color = Color3.fromRGB(125, 70, 190), fade = 0.1 },
        { char = ".",  color = Color3.fromRGB(100, 50, 150), fade = 0.3 },
    }
    local FLOW = {
        Color3.fromRGB(215, 185, 255),
        Color3.fromRGB(175, 100, 255),
        Pink,
        Color3.fromRGB(135, 165, 255),
    }
    local GlitchPink = Color3.fromRGB(255, 80, 200)
    local GlitchCyan = Color3.fromRGB(80, 225, 255)

    local function flowColor(a)
        local scaled = (a % 1) * #FLOW
        local i = math.floor(scaled)
        return FLOW[i % #FLOW + 1]:Lerp(FLOW[(i + 1) % #FLOW + 1], scaled - i)
    end

    local function playBanner(holder)
        local rng = Random.new()
        local width, height = COLS * CW, ROWS * CH

        local lit = {}
        for i = 1, #WORD do
            local shape = FONT[WORD:sub(i, i)] or BLANK
            for row = 1, 7 do
                for col = 1, 5 do
                    if shape[row]:sub(col, col) == "1" then
                        local x = (i - 1) * SPACING + col
                        lit[row * 100 + x] = { row = row, col = x }
                    end
                end
            end
        end

        local function newCell(text, color, z)
            return make("TextLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Size = UDim2.fromOffset(CW, CH),
                BackgroundTransparency = 1,
                Font = Enum.Font.Code,
                Text = text,
                TextSize = 18,
                TextColor3 = color,
                TextTransparency = 1,
                TextStrokeColor3 = Color3.fromRGB(25, 12, 42),
                TextStrokeTransparency = 1,
                ZIndex = z,
            }, holder)
        end

        local function newLine(y, color, size)
            return label(holder, {
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.new(0.5, 0, 0, y),
                Size = UDim2.fromOffset(width + 60, 18),
                Text = "",
                Font = Enum.Font.Code,
                TextSize = size,
                TextColor3 = color,
                TextStrokeColor3 = Dark,
                TextStrokeTransparency = 0.35,
                TextXAlignment = Enum.TextXAlignment.Center,
                TextWrapped = false,
                ZIndex = 55,
            })
        end

        local function spot(row, col)
            return UDim2.fromOffset((col - 0.5) * CW, (row - 0.5) * CH)
        end

        local cells = {}
        local faces = {}

        local used = {}
        for step, layer in ipairs(DEPTH) do
            for _, p in pairs(lit) do
                local row, col = p.row + step, p.col + step
                local key = row * 100 + col
                if not lit[key] and not used[key] then
                    used[key] = true
                    local sideCell = newCell(layer.char, layer.color, 54 - step)
                    sideCell.Position = spot(row, col)
                    table.insert(cells, { label = sideCell, row = row, col = col,
                        depth = step, fade = layer.fade })
                end
            end
        end

        for _, p in pairs(lit) do
            local dust = newCell(DUST[rng:NextInteger(1, #DUST)], White, 54)
            local angle = rng:NextNumber(0, math.pi * 2)
            local dist = rng:NextNumber(140, 340)
            local goal = spot(p.row, p.col)
            dust.Position = goal + UDim2.fromOffset(math.cos(angle) * dist, math.sin(angle) * dist)
            dust.Rotation = rng:NextNumber(-180, 180)

            local cell = { label = dust, row = p.row, col = p.col, char = FACE[p.row] }
            table.insert(cells, cell)
            table.insert(faces, cell)

            task.delay(p.col * 0.016 + rng:NextNumber(0, 0.15), function()
                if not dust.Parent then return end
                tween(dust, 0.65, {
                    Position = goal,
                    Rotation = 0,
                    TextTransparency = 0,
                    TextStrokeTransparency = 0.35,
                }, Enum.EasingStyle.Quint)
                task.wait(0.55)
                if not dust.Parent then return end
                dust.Text = cell.char
                dust.TextColor3 = White
                tween(dust, 0.3, { TextColor3 = flowColor(p.col * 0.022 + p.row * 0.015) })
                task.wait(0.35)
                cell.ready = true
            end)
        end

        task.wait(0.55)
        for _, c in ipairs(cells) do
            if c.depth then
                task.delay(c.col * 0.016 + 0.25 + c.depth * 0.1, function()
                    if c.label.Parent then
                        tween(c.label, 0.4, { TextTransparency = c.fade, TextStrokeTransparency = 0.6 })
                    end
                end)
            end
        end
        task.wait(1.35)

        for _, c in ipairs(faces) do
            for _, split in ipairs({ { GlitchPink, -9 }, { GlitchCyan, 9 } }) do
                local ghost = newCell(c.char, split[1], 53)
                local home = spot(c.row, c.col)
                ghost.Position = home + UDim2.fromOffset(split[2], 0)
                ghost.TextTransparency = 0.25
                tween(ghost, 0.45, { Position = home, TextTransparency = 1 })
                task.delay(0.5, function() ghost:Destroy() end)
            end
        end

        local ring = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(40, 10),
            BackgroundTransparency = 1,
            ZIndex = 52,
        }, holder)
        corner(ring, 999)
        local ringLine = stroke(ring, 0.1, 3)
        tween(ring, 0.7, { Size = UDim2.fromOffset(width + 260, 280) }, Enum.EasingStyle.Quart)
        tween(ringLine, 0.7, { Transparency = 1, Thickness = 1 }, Enum.EasingStyle.Sine)
        task.delay(0.75, function() ring:Destroy() end)

        local trim = "  .   +   .  *  . :-=~=-=~====="
        local topText = trim .. "[ * ]" .. trim:reverse()
        local lowText = trim .. "=[ + ]=" .. trim:reverse()
        local topLine = newLine(-28, FLOW[1], 14)
        local lowLine = newLine(height + 6, FLOW[1], 14)
        local sub = newLine(height + 28, Muted, 14)
        local message = "> welcome, " .. player.Name .. "  //  " .. VERSION .. "  //  loaded"

        local function opened(text, amount)
            local half = math.floor(#text / 2 * amount)
            local middle = math.ceil(#text / 2)
            return text:sub(middle - half, middle + half)
        end

        local function twinkle()
            local star_ = newCell(rng:NextNumber() < 0.5 and "*" or "+",
                flowColor(rng:NextNumber()), 55)
            star_.Position = UDim2.fromOffset(
                rng:NextNumber(-50, width + 50), rng:NextNumber(-55, height + 65))
            star_.TextSize = rng:NextInteger(12, 24)
            tween(star_, 0.25, { TextTransparency = 0, Rotation = 45 })
            task.delay(0.25, function()
                if not star_.Parent then return end
                tween(star_, 0.3, { TextTransparency = 1, Rotation = 90 })
                task.wait(0.3)
                star_:Destroy()
            end)
        end

        local DURATION, SWEEP = 2.4, 1.2
        local start, nextGlitch, nextTwinkle = os.clock(), 0, 0
        local glitched
        while true do
            local t = os.clock() - start
            if t >= DURATION then break end

            local head = ((t % SWEEP) / SWEEP) * (COLS + ROWS + 12) - 6
            for _, c in ipairs(faces) do
                if c.ready then
                    local glow = math.clamp(1 - math.abs(c.col + c.row - head) / 4, 0, 1)
                    local color = flowColor(c.col * 0.022 + c.row * 0.015 - t * 0.45)
                    color = color:Lerp(White, (7 - c.row) / 6 * 0.35)
                    c.label.TextColor3 = color:Lerp(Color3.new(1, 1, 1), glow)
                    c.label.Position = spot(c.row, c.col) + UDim2.fromOffset(0, -4 * glow)
                end
            end

            if t >= nextGlitch then
                if glitched then glitched.label.Text = glitched.char end
                glitched = faces[rng:NextInteger(1, #faces)]
                if glitched.ready then
                    glitched.label.Text = DUST[rng:NextInteger(1, #DUST)]
                else
                    glitched = nil
                end
                nextGlitch = t + 0.08
            end

            if t >= nextTwinkle then
                twinkle()
                nextTwinkle = t + 0.11
            end

            local open = math.clamp(t / 0.6, 0, 1)
            topLine.Text = opened(topText, open)
            lowLine.Text = opened(lowText, open)
            local shimmer = flowColor(t * 0.5)
            topLine.TextColor3 = shimmer
            lowLine.TextColor3 = shimmer

            local typed = math.floor(math.clamp((t - 0.3) / 1.3, 0, 1) * #message)
            local cursor = (math.floor(t * 4) % 2 == 0) and "_" or " "
            sub.Text = message:sub(1, typed) .. cursor

            task.wait()
        end
        if glitched then glitched.label.Text = glitched.char end

        for _, line in ipairs({ topLine, lowLine, sub }) do
            tween(line, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 })
        end
        for _, c in ipairs(cells) do
            local x = width / 2 + ((c.col - 0.5) * CW - width / 2) * (230 / width)
            if not c.depth then c.label.Text = "-" end
            tween(c.label, 0.45, {
                Position = UDim2.fromOffset(x, height / 2),
                TextColor3 = Purple,
                TextTransparency = c.depth and 1 or 0.2,
                TextStrokeTransparency = 1,
            }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
        end
        task.wait(0.45)
    end

    task.spawn(function()
        main.Visible = false

        local holder = make("Frame", {
            Name = "AsciiBanner",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = main.Position,
            Size = UDim2.fromOffset(COLS * CW, ROWS * CH),
            BackgroundTransparency = 1,
            ZIndex = 53,
        }, gui)
        make("UIScale", { Scale = uiScale.Scale }, holder)

        local ok, err = pcall(playBanner, holder)
        if not ok then
            warn(LOG .. "banner failed: " .. tostring(err))
        end
        holder:Destroy()

        local introOk, introErr = pcall(playIntro)
        if not introOk then
            warn(LOG .. "intro failed: " .. tostring(introErr))
            main.Size = FULL_SIZE
            main.Visible = true
            animating = false
        end
    end)
end
runAsciiBanner()
