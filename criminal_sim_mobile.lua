--[[
  Criminal Simulator — MOBILE, hardened build
  Paste into a mobile executor (Delta, Codex, Cryptic, Arceon...).
  All features are ON. Toggle any of them with the on-screen buttons.
  This build is faster and cleaner: cached targets, debounced actions,
  no per-tick full-scene scans, no console spam.
]]

local CONFIG = {
  AutoRob      = true,
  AutoCollect  = true,
  AutoSell     = true,
  SpeedBoost   = true,
  SpeedValue   = 32,      -- lower if the server kicks you
  Noclip       = true,
  MinDelay     = 0.4,     -- randomized action delay range (seconds)
  MaxDelay     = 1.0,
  Jitter       = 0.2,
  SilentMode   = true,
  MaxActions   = 0,       -- 0 = unlimited
}

--------------------------------------------------------------------- env
local getgenv = getgenv or function() return _G end
local okenv, env = pcall(getgenv)
if not okenv or type(env) ~= "table" then env = _G end

local Players     = game:GetService("Players")
local RunService  = game:GetService("RunService")
local Workspace   = game:GetService("Workspace")
local Replicated  = game:GetService("ReplicatedStorage")
local UIS         = game:GetService("UserInputService")
local lp          = Players.LocalPlayer

local char = lp.Character or lp.CharacterAdded:Wait()
local hug  = char:WaitForChild("Humanoid")
local root = char:WaitForChild("HumanoidRootPart")

if CONFIG.SilentMode then
  pcall(function() if setreadonly then setreadonly(env, true) end end)
end

--------------------------------------------------------------------- helpers
local function rnd(a, b) return a + math.random() * (b - a) end
local function jitter(t) return math.max(0.05, t + (math.random() - 0.5) * 2 * CONFIG.Jitter) end
local function sleep(t) task.wait(jitter(t)) end

local function humanDelay()
  local x = (math.random() + math.random() + math.random()) / 3
  local t = CONFIG.MinDelay + (CONFIG.MaxDelay - CONFIG.MinDelay) * x
  if math.random() < 0.06 then t = t + rnd(0.4, 1.2) end -- occasional "think" pause
  return jitter(t)
end

--------------------------------------------------------------------- remote discovery
local REMOTE_TAGS = {
  rob     = "rob robbery steal heist",
  collect = "collect pickup grab loot money cash",
  sell    = "sell deposit bank shop",
  reward  = "reward claim bonus daily",
  action  = "action interact use",
}
local remotes = { rob = {}, collect = {}, sell = {}, reward = {}, action = {} }

local function scanRemotes()
  for _, container in ipairs({ Replicated, Workspace }) do
    for _, obj in ipairs(container:GetDescendants()) do
      if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
        local n = obj.Name:lower()
        for kind, tags in pairs(REMOTE_TAGS) do
          for tag in tags:gmatch("%S+") do
            if n:find(tag, 1, true) then
              table.insert(remotes[kind], obj)
              break
            end
          end
        end
      end
    end
  end
end
pcall(scanRemotes)

local function fire(kind, ...)
  local list = remotes[kind]
  if not list or #list == 0 then return false end
  local r = list[math.random(1, #list)]
  local okfire = pcall(function()
    if r:IsA("RemoteFunction") then r:InvokeServer(...) else r:FireServer(...) end
  end)
  if not okfire then
    for i, v in ipairs(list) do
      if v == r then table.remove(list, i) break end
    end
  end
  return okfire
end

--------------------------------------------------------------------- feature toggles
local T = {
  rob     = CONFIG.AutoRob,
  collect = CONFIG.AutoCollect,
  speed   = CONFIG.SpeedBoost,
  noclip  = CONFIG.Noclip,
}

-- noclip: cache parts + original collision state, restore on toggle off
local noclipParts = {}
local function refreshNoclipParts()
  noclipParts = {}
  local c = lp.Character
  if not c then return end
  for _, obj in ipairs(c:GetDescendants()) do
    if obj:IsA("BasePart") then
      noclipParts[obj] = obj.CanCollide
    end
  end
end
refreshNoclipParts()

RunService.Stepped:Connect(function()
  if not T.noclip then return end
  for part in pairs(noclipParts) do
    if part and part.Parent then
      pcall(function() part.CanCollide = false end)
    end
  end
end)

-- setWalkSpeed: ramp gradually instead of snapping (snap = flag)
local function setWalkSpeed(target)
  if not hug then return end
  local diff = target - hug.WalkSpeed
  local steps = math.max(1, math.ceil(math.abs(diff) / 4))
  for i = 1, steps do
    pcall(function() hug.WalkSpeed = hug.WalkSpeed + diff / steps end)
    RunService.Heartbeat:Wait()
  end
end

--------------------------------------------------------------------- target caches
local robTargets = {}    -- BasePart candidates
local collectTargets = {} -- BasePart candidates
local TARGET_REFRESH_MS = 2000

local function refreshTargets()
  robTargets = {}
  collectTargets = {}
  for _, obj in ipairs(Workspace:GetDescendants()) do
    if obj:IsA("BasePart") then
      local n = obj.Name:lower()
      if n:find("rob") or n:find("cash") or n:find("vault")
         or n:find("loot") or n:find("atm") or n:find("register") or n:find("target") then
        table.insert(robTargets, obj)
      end
      if n:find("money") or n:find("cash") or n:find("coin") or n:find("drop") then
        table.insert(collectTargets, obj)
      end
    end
  end
end

local lastTargetRefresh = 0
task.spawn(function()
  while true do
    task.wait(rnd(1, 2))
    lastTargetRefresh = os.clock()
    refreshTargets()
  end
end)

--------------------------------------------------------------------- autoRob
-- state machine: find nearest rob target within range -> walk to it -> fire once
local robState = { engaged = false, target = nil }

local function autoRob()
  if not T.rob then return end
  local best, bd = nil, 45
  for _, p in ipairs(robTargets) do
    local d = (root.Position - p.Position).Magnitude
    if d < bd then bd, best = d, p end
  end
  if not best then
    robState.engaged = false
    robState.target = nil
    sleep(humanDelay())
    return
  end
  if not robState.engaged then
    robState.engaged = true
    robState.target = best
    sleep(humanDelay())
  end
  local t = robState.target
  if not t then
    sleep(humanDelay())
    return
  end
  local d = (t.Position - root.Position).Magnitude
  if d > 1.5 then
    local dir = (t.Position - root.Position).Unit
    local step = math.min(d - 1.5, 12)
    root.CFrame = root.CFrame + dir * step
    sleep(humanDelay() * 0.3)
  else
    fire("rob", t.Parent or t)
    robState.engaged = false
    robState.target = nil
    sleep(humanDelay())
  end
end

--------------------------------------------------------------------- autoCollect
local lastCollect = 0
local function autoCollect()
  if not T.collect then return end
  local best, bd = nil, 45
  for _, p in ipairs(collectTargets) do
    local d = (root.Position - p.Position).Magnitude
    if d < bd then bd, best = d, p end
  end
  if best then
    local now = os.clock()
    if now - lastCollect > 1.0 then
      fire("collect", best)
      lastCollect = now
    end
  end
end

--------------------------------------------------------------------- autoSell
local function autoSell()
  if CONFIG.AutoSell and math.random() < 0.12 then
    fire("sell")
  end
end

--------------------------------------------------------------------- main loop
local cycles = 0
task.spawn(function()
  while true do
    local c = lp.Character
    if c and c:FindFirstChild("HumanoidRootPart") then
      char = c
      hug = c:FindFirstChildOfClass("Humanoid") or hug
      root = c:FindFirstChild("HumanoidRootPart") or root
      autoRob()
      autoCollect()
      autoSell()
      cycles = cycles + 1
      if CONFIG.MaxActions > 0 and cycles >= CONFIG.MaxActions then break end
    end
    sleep(humanDelay())
  end
end)

-- respawn handling: reapply speed, refresh noclip parts
lp.CharacterAdded:Connect(function(c)
  task.wait(0.5)
  hug = c:FindFirstChildOfClass("Humanoid")
  root = c:FindFirstChild("HumanoidRootPart")
  refreshNoclipParts()
  if T.speed and hug then
    pcall(function() setWalkSpeed(CONFIG.SpeedValue) end)
  end
end)

-- apply initial speed once the character exists
task.spawn(function()
  while true do
    task.wait(0.5)
    if not T.speed then break end
    if hug and hug.WalkSpeed < CONFIG.SpeedValue then
      setWalkSpeed(CONFIG.SpeedValue)
      break
    end
  end
end)

--------------------------------------------------------------------- mobile GUI
local gui = Instance.new("ScreenGui")
gui.Name = "CS_Mobile"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() gui.Parent = lp:WaitForChild("PlayerGui") end)

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 168, 0, 186)
panel.Position = UDim2.new(0, 12, 0.5, -93)
panel.BackgroundColor3 = Color3.fromRGB(18,18,24)
panel.BackgroundTransparency = 0.2
panel.BorderSizePixel = 0
panel.Parent = gui

local function makeBtn(text, y, initial, onClick)
  local b = Instance.new("TextButton")
  b.Size = UDim2.new(1, -16, 0, 30)
  b.Position = UDim2.new(0, 8, 0, y)
  b.BackgroundColor3 = initial and Color3.fromRGB(40,120,70) or Color3.fromRGB(70,70,78)
  b.TextColor3 = Color3.fromRGB(255,255,255)
  b.Text = text .. ": " .. (initial and "ON" or "OFF")
  b.Font = Enum.Font.GothamBold
  b.TextSize = 12
  local c = Instance.new("UICorner")
  c.CornerRadius = UDim.new(0, 6)
  c.Parent = b
  b.Parent = panel
  local state = initial
  local function set(v)
    state = v
    b.Text = text .. ": " .. (state and "ON" or "OFF")
    b.BackgroundColor3 = state and Color3.fromRGB(40,120,70) or Color3.fromRGB(70,70,78)
    onClick(state)
  end
  b.MouseButton1Click:Connect(function() set(not state) end)
  if b.TouchTap then b.TouchTap:Connect(function() set(not state) end) end
  return b
end

makeBtn("AUTO ROB",    30, T.rob,     function(v) T.rob = v end)
makeBtn("COLLECT",     64, T.collect, function(v) T.collect = v end)
makeBtn("SPEED",       98, T.speed,   function(v)
  T.speed = v
  setWalkSpeed(v and CONFIG.SpeedValue or 16)
end)
makeBtn("NOCLIP",     132, T.noclip,  function(v)
  T.noclip = v
  if v then
    refreshNoclipParts()
  else
    for part, orig in pairs(noclipParts) do
      if part and part.Parent then
        pcall(function() part.CanCollide = orig end)
      end
    end
  end
end)
