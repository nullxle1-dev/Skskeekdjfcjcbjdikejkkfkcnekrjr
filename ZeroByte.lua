local _version = "1.6.64-fix"
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/download/" .. _version .. "/main.lua"))()

WindUI:SetFont("rbxassetid://12187375422")
WindUI:SetTheme("Dark")

local Window = WindUI:CreateWindow({
    Title = "ZeroByte",
    Icon = "rbxassetid://118984094934710",
    Author = "by Null",
})

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Connection Manager
local conns = {}
local function addConn(name, conn)
    if conns[name] then conns[name]:Disconnect() end
    conns[name] = conn
end
local function remConn(name)
    if conns[name] then conns[name]:Disconnect() conns[name] = nil end
end
local function cleanConns()
    for n, _ in pairs(conns) do remConn(n) end
end

-- Player Utils
local function getChar() return player.Character or player.CharacterAdded:Wait() end
local function getHum() local c = player.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c = player.Character return c and (c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("Torso") or c.PrimaryPart) end
local function isAlive() local h = getHum() return h and h.Health > 0 end
local function getTeam() local c = player.Character return c and (c:GetAttribute("Role") or c:GetAttribute("Team")) end
local function hasItem(n) local b = player:FindFirstChild("Backpack") return b and b:FindFirstChild(n) ~= nil end

local tpLock = false

local function safeTp(cf, opts)
    opts = opts or {}
    if tpLock or typeof(cf) ~= "CFrame" then return false end
    local root = getRoot()
    if not root then return false end
    
    local hum = getHum()
    if hum then hum.PlatformStand = true end
    
    tpLock = true
    local wasAnchored = root.Anchored
    root.Anchored = true
    
    local dist = (root.CFrame.Position - cf.Position).Magnitude
    local dur = math.clamp(dist / (opts.Speed or 500), 0.15, 3)
    
    local tw = TweenService:Create(root, TweenInfo.new(dur, opts.Easing or Enum.EasingStyle.Quad), {CFrame = cf})
    tw:Play()
    tw.Completed:Wait()
    
    root.CFrame = cf
    root.Anchored = wasAnchored
    if hum then hum.PlatformStand = false hum:ChangeState(Enum.HumanoidStateType.GettingUp) end
    tpLock = false
    return true
end

local function getTasks()
    local m = Workspace:FindFirstChild("Map")
    return m and m:FindFirstChild("Tasks")
end

local function getGens()
    local t = getTasks()
    if not t then return {} end
    local f = t:FindFirstChild("Generators")
    return f and f:GetChildren() or {}
end

local function getGenPrompts(g)
    local p = {}
    local r = g:FindFirstChild("RootPart")
    if not r then return p end
    for i = 1, 3 do
        local pt = r:FindFirstChild("Point" .. i)
        if pt then
            local pr = pt:FindFirstChild("ProximityPrompt")
            if pr then table.insert(p, pr) end
        end
    end
    return p
end

local function getAlive() local f = Workspace:FindFirstChild("PLAYERS") return f and f:FindFirstChild("ALIVE") and f.ALIVE:GetChildren() or {} end
local function getKillers() local f = Workspace:FindFirstChild("PLAYERS") return f and f:FindFirstChild("KILLER") and f.KILLER:GetChildren() or {} end
local function getKillerRoot() local k = getKillers() return #k > 0 and (k[1]:FindFirstChild("HumanoidRootPart") or k[1]:FindFirstChildWhichIsA("BasePart")) or nil end

local function getBatteries()
    local ig = Workspace:FindFirstChild("IGNORE")
    if not ig then return {} end
    local b = {} for _, v in ipairs(ig:GetChildren()) do if v.Name == "Battery" then table.insert(b, v) end end return b
end

local function getTraps()
    local ig = Workspace:FindFirstChild("IGNORE")
    if not ig then return {} end
    local t = {} for _, v in ipairs(ig:GetChildren()) do if v.Name == "Trap" then table.insert(t, v) end end return t
end

local function getFuseBoxes()
    local t = getTasks()
    if not t then return {} end
    local f = t:FindFirstChild("FuseBoxes") return f and f:GetChildren() or {}
end

local function getBarriers()
    local ig = Workspace:FindFirstChild("IGNORE")
    if not ig then return {} end
    local b = {} for _, v in ipairs(ig:GetChildren()) do if v.Name == "BARRIER" or v.Name == "BOUNDARY" then table.insert(b, v) end end return b
end

local function hasLOS(origin, target, ignore)
    ignore = ignore or {}
    local o = typeof(origin) == "Vector3" and origin or origin.Position
    local t = typeof(target) == "Vector3" and target or target.Position
    local rp = RaycastParams.new()
    rp.FilterDescendantsInstances = ignore
    rp.FilterType = Enum.RaycastFilterType.Blacklist
    local r = Workspace:Raycast(o, (t - o).Unit * (t - o).Magnitude, rp)
    return not r
end

local ESP = {}
ESP.__index = ESP

function ESP.new(name, color)
    return setmetatable({name = name, color = color or Color3.new(1,1,1), frames = {}}, ESP)
end

function ESP:add(target, text)
    if not target or not target.Parent or self.frames[target] then return end
    local e = {
        target = target,
        box = Drawing.new("Square"),
        name = Drawing.new("Text"),
        dist = Drawing.new("Text"),
    }
    e.box.Thickness = 1.5 e.box.Filled = false e.box.Color = self.color
    e.name.Size = 13 e.name.Center = true e.name.Outline = true e.name.Color = self.color e.name.Text = text or self.name
    e.dist.Size = 11 e.dist.Center = true e.dist.Outline = true e.dist.Color = Color3.new(1,1,1)
    self.frames[target] = e
end

function ESP:update()
    local cam = Workspace.CurrentCamera
    local root = getRoot()
    if not cam or not root then return end
    
    for target, e in pairs(self.frames) do
        if not target or not target.Parent then
            e.box:Remove() e.name:Remove() e.dist:Remove()
            self.frames[target] = nil
            continue
        end
        
        local part = target:IsA("Model") and (target:FindFirstChild("PrimaryPart") or target:FindFirstChild("HumanoidRootPart") or target:FindFirstChildWhichIsA("BasePart")) or target
        if not part then continue end
        
        local pos, onScreen = cam:WorldToViewportPoint(part.Position)
        if not onScreen then
            e.box.Visible = false e.name.Visible = false e.dist.Visible = false
            continue
        end
        
        local dist = (root.Position - part.Position).Magnitude
        local s = math.clamp(3000 / dist, 20, 100)
        
        e.box.Size = Vector2.new(s, s * 1.5)
        e.box.Position = Vector2.new(pos.X - s/2, pos.Y - s * 0.75)
        e.box.Visible = true
        
        e.name.Position = Vector2.new(pos.X, pos.Y - s * 0.75 - 15)
        e.name.Visible = true
        
        e.dist.Text = string.format("[%.0fm]", dist)
        e.dist.Position = Vector2.new(pos.X, pos.Y + s * 0.75 + 5)
        e.dist.Visible = true
    end
end

function ESP:clear()
    for _, e in pairs(self.frames) do
        e.box:Remove() e.name:Remove() e.dist:Remove()
    end
    self.frames = {}
end

local espSurv = ESP.new("Survivor", Color3.new(0,1,0))
local espKill = ESP.new("Killer", Color3.new(1,0,0))
local espGen = ESP.new("Generator", Color3.new(0,0.5,1))
local espBat = ESP.new("Battery", Color3.new(1,1,0))
local espFuse = ESP.new("Fusebox", Color3.new(1,0.8,0))
local espTrap = ESP.new("TRAP", Color3.new(1,0.2,0.2))

-- Infinite Stamina
local function startStam()
    local function setup(c) c:SetAttribute("Running", true) c:SetAttribute("Stamina", math.huge) end
    if player.Character then setup(player.Character) end
    player.CharacterAdded:Connect(setup)
    addConn("Stam", RunService.Heartbeat:Connect(function()
        local c = player.Character
        if c then c:SetAttribute("Stamina", math.huge) c:SetAttribute("Running", true) end
    end))
end

-- Always Run
local prevWS = 12
local function startRun()
    local c = getChar()
    prevWS = c:GetAttribute("WalkSpeed") or 12
    addConn("Run", RunService.Heartbeat:Connect(function()
        local c = player.Character
        if not c then return end
        local rs = c:GetAttribute("RunSpeed")
        c:SetAttribute("WalkSpeed", (rs and rs ~= 0) and rs or prevWS)
    end))
end
local function stopRun()
    remConn("Run")
    local c = player.Character
    if c then c:SetAttribute("WalkSpeed", prevWS) end
end

-- Jump
local prevJH = 7.2
local function startJump()
    local h = getHum()
    if h then prevJH = h.JumpHeight end
    addConn("Jump", RunService.Heartbeat:Connect(function()
        local h = getHum()
        if h then h.JumpHeight = 5 end
    end))
end
local function stopJump()
    remConn("Jump")
    local h = getHum()
    if h then h.JumpHeight = prevJH end
end

-- Instant Prompts
local function startPrompt()
    addConn("Prompt", RunService.Heartbeat:Connect(function()
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("ProximityPrompt") then
                if not v:GetAttribute("Orig") then v:SetAttribute("Orig", v.HoldDuration) end
                v.HoldDuration = 0
            end
        end
    end))
end
local function stopPrompt()
    remConn("Prompt")
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("ProximityPrompt") then v.HoldDuration = v:GetAttribute("Orig") or 1 end
    end
end

-- Survivor ESP
local function startSurvESP()
    addConn("SurvESP", RunService.RenderStepped:Connect(function()
        local my = getChar()
        for _, c in ipairs(getAlive()) do
            if c ~= my and not espSurv.frames[c] then espSurv:add(c, c.Name or "Survivor") end
        end
        espSurv:update()
    end))
end
local function stopSurvESP() remConn("SurvESP") espSurv:clear() end

-- Killer ESP
local function startKillESP()
    addConn("KillESP", RunService.RenderStepped:Connect(function()
        local my = getChar()
        for _, c in ipairs(getKillers()) do
            if c ~= my and not espKill.frames[c] then espKill:add(c, c.Name or "Killer") end
        end
        espKill:update()
    end))
end
local function stopKillESP() remConn("KillESP") espKill:clear() end

-- Generator ESP
local function startGenESP()
    addConn("GenESP", RunService.Heartbeat:Connect(function()
        for _, g in ipairs(getGens()) do
            local prog = g:GetAttribute("Progress") or 0
            if prog < 100 and not espGen.frames[g] then
                local p = g:FindFirstChild("PrimaryPart") or g:FindFirstChild("RootPart")
                if p then espGen:add(g, string.format("Gen [%.0f%%]", prog)) end
            end
        end
        for g, e in pairs(espGen.frames) do
            if not g.Parent or (g:GetAttribute("Progress") or 0) >= 100 then
                e.box:Remove() e.name:Remove() e.dist:Remove()
                espGen.frames[g] = nil
            else
                e.name.Text = string.format("Gen [%.0f%%]", g:GetAttribute("Progress") or 0)
            end
        end
        espGen:update()
    end))
end
local function stopGenESP() remConn("GenESP") espGen:clear() end

-- Battery ESP
local function startBatESP()
    addConn("BatESP", RunService.Heartbeat:Connect(function()
        for _, b in ipairs(getBatteries()) do
            if not espBat.frames[b] then espBat:add(b, "Battery") end
        end
        espBat:update()
    end))
end
local function stopBatESP() remConn("BatESP") espBat:clear() end

-- Fusebox ESP
local function startFuseESP()
    addConn("FuseESP", RunService.Heartbeat:Connect(function()
        for _, f in ipairs(getFuseBoxes()) do
            if not f:GetAttribute("Inserted") and not espFuse.frames[f] then
                local p = f:FindFirstChild("PrimaryPart") or f:FindFirstChildWhichIsA("BasePart")
                if p then espFuse:add(f, "Fusebox") end
            end
        end
        for f, e in pairs(espFuse.frames) do
            if not f.Parent or f:GetAttribute("Inserted") then
                e.box:Remove() e.name:Remove() e.dist:Remove()
                espFuse.frames[f] = nil
            end
        end
        espFuse:update()
    end))
end
local function stopFuseESP() remConn("FuseESP") espFuse:clear() end

-- Trap ESP
local function startTrapESP()
    addConn("TrapESP", RunService.Heartbeat:Connect(function()
        for _, t in ipairs(getTraps()) do
            if not espTrap.frames[t] then
                local p = t:FindFirstChild("PrimaryPart") or t:FindFirstChildWhichIsA("BasePart")
                if p then espTrap:add(t, "TRAP") end
            end
        end
        espTrap:update()
    end))
end
local function stopTrapESP() remConn("TrapESP") espTrap:clear() end

-- Auto Gen
local function startAutoGen()
    addConn("AutoGen", RunService.Heartbeat:Connect(function()
        local gui = playerGui:FindFirstChild("Gen")
        if not gui or not gui.Enabled then return end
        local main = gui:FindFirstChild("GeneratorMain")
        local ev = main and main:FindFirstChild("Event")
        if ev then ev:FireServer({Wires = true, Switches = true, Lever = true}) end
    end))
end
local function stopAutoGen() remConn("AutoGen") end

-- Fullbright
local origLight = {}
local function startFB()
    origLight = {
        b = Lighting.Brightness, g = Lighting.GlobalShadows,
        a = Lighting.Ambient, oa = Lighting.OutdoorAmbient,
        ct = Lighting.ClockTime, fe = Lighting.FogEnd, fs = Lighting.FogStart
    }
    Lighting.Brightness = 3 Lighting.GlobalShadows = false
    Lighting.Ambient = Color3.fromRGB(120,120,120)
    Lighting.OutdoorAmbient = Color3.fromRGB(140,140,140)
    Lighting.ClockTime = 14 Lighting.FogEnd = 100000 Lighting.FogStart = 0
    addConn("FB", RunService.Heartbeat:Connect(function()
        if Lighting.Brightness < 2 then Lighting.Brightness = 3 end
        if Lighting.GlobalShadows then Lighting.GlobalShadows = false end
    end))
end
local function stopFB()
    remConn("FB")
    if origLight.b then
        Lighting.Brightness = origLight.b Lighting.GlobalShadows = origLight.g
        Lighting.Ambient = origLight.a Lighting.OutdoorAmbient = origLight.oa
        Lighting.ClockTime = origLight.ct Lighting.FogEnd = origLight.fe Lighting.FogStart = origLight.fs
    end
end

-- No Barriers
local function startNoBar()
    addConn("NoBar", RunService.Heartbeat:Connect(function()
        for _, b in ipairs(getBarriers()) do
            if b:IsA("BasePart") and b.CanCollide then b.CanCollide = false b.Transparency = 0.7 end
        end
    end))
end
local function stopNoBar()
    remConn("NoBar")
    for _, b in ipairs(getBarriers()) do
        if b:IsA("BasePart") then b.CanCollide = true b.Transparency = 0 end
    end
end

-- Auto Taser
local taserFunc = nil
local origTaser = nil
local taserHooked = false

local function startTaser()
    if not taserFunc then
        for _, v in ipairs(getgc(true)) do
            if typeof(v) == "function" and getinfo(v).name == "clientMousePosRequest" then taserFunc = v break end
        end
    end
    if not taserFunc or not hasItem("Taser") then
        WindUI:Notify({Title = "Auto Taser", Content = "Need Security Guard + Taser!", Duration = 3})
        return
    end
    
    addConn("Taser", RunService.Heartbeat:Connect(function()
        if not isAlive() then return end
        local kr = getKillerRoot()
        local mr = getRoot()
        if not kr or not mr then return end
        local dist = (mr.Position - kr.Position).Magnitude
        if dist > 50 then return end
        if not hasLOS(mr.Position, kr.Position, {getChar(), kr.Parent}) then return end
        
        if not taserHooked then
            origTaser = hookfunction(taserFunc, function(...)
                local a = {...}
                if a[1] == "Mouse" then return kr.Position end
                return origTaser and origTaser(unpack(a)) or unpack(a)
            end)
            taserHooked = true
        end
    end))
end
local function stopTaser()
    remConn("Taser")
    if taserHooked and taserFunc and origTaser then
        restorefunction(taserFunc)
        taserHooked = false
        origTaser = nil
    end
end

-- Complete All Generators
local doingGens = false

local function doAllGens()
    if doingGens then
        WindUI:Notify({Title = "Complete All", Content = "Already running!", Duration = 2})
        return
    end
    local gens = getGens()
    if #gens == 0 then
        WindUI:Notify({Title = "Complete All", Content = "No generators!", Duration = 2})
        return
    end
    
    doingGens = true
    task.spawn(function()
        local done, fail = 0, 0
        for _, g in ipairs(gens) do
            if not isAlive() then break end
            local prog = g:GetAttribute("Progress") or 0
            if prog < 100 then
                local pp = g:FindFirstChild("PrimaryPart") or g:FindFirstChild("RootPart")
                if pp then safeTp(CFrame.new(pp.Position + Vector3.new(0,2,0)), {Speed = 600}) task.wait(0.3) end
                
                local prompts = getGenPrompts(g)
                if #prompts == 0 then fail += 1 continue end
                
                local st = tick()
                local ok = false
                repeat
                    if tick() - st > 30 then fail += 1 break end
                    if not isAlive() then break end
                    
                    local fp = nil
                    for _, p in ipairs(prompts) do if p and p.Enabled and p.ActionText ~= "" then fp = p break end end
                    if fp then fireproximityprompt(fp) task.wait(0.8) else task.wait(0.2) end
                    
                    if (g:GetAttribute("Progress") or 0) >= 100 then ok = true done += 1 end
                until ok or tick() - st > 30
                
                if not ok and tick() - st >= 30 then fail += 1 end
                task.wait(0.2)
            else
                done += 1
            end
        end
        doingGens = false
        WindUI:Notify({Title = "Complete All", Content = string.format("Done! %d OK, %d Fail", done, fail), Duration = 3})
    end)
end

-- Auto Farm
local farming = false
local prevRole = nil

local function toggleKill(enabled)
    local r = playerGui:FindFirstChild("UI") and playerGui.UI:FindFirstChild("Main") and playerGui.UI.Main:FindFirstChild("RemoteEvent")
    if r then r:FireServer("SettingChange", "DisableKiller", not enabled) end
end

local function startFarm()
    if farming then return end
    farming = true
    toggleKill(false)
    addConn("Farm", RunService.Heartbeat:Connect(function()
        local role = getTeam()
        if role ~= prevRole then
            prevRole = role
            if role == "Survivor" then task.spawn(function() task.wait(2) doAllGens() end) end
        end
        if #Players:GetPlayers() <= 3 then
            -- serverHop()
        end
    end))
end
local function stopFarm()
    farming = false
    prevRole = nil
    toggleKill(true)
    remConn("Farm")
end

local function notify(t, c) WindUI:Notify({Title = t, Content = c, Duration = 2}) end

local function makeToggle(tab, cfg)
    return tab:Toggle({
        Title = cfg.title,
        Desc = cfg.desc,
        Value = cfg.val or false,
        Callback = function(s)
            if s then cfg.on() notify(cfg.title, "Enabled.") else cfg.off() notify(cfg.title, "Disabled.") end
        end,
    })
end

-- Discord Tab
local DiscordTab = Window:Tab({Title = "Discord", Icon = "badge-check"})

DiscordTab:Paragraph({
    Title = "ZeroByte Discord Server",
    Desc = "Join our server to be informed when an update is released",
    Thumbnail = "rbxassetid://118984094934710",
    ThumbnailSize = 100,
})

DiscordTab:Button({
    Title = "Click to Copy",
    Callback = function()
        setclipboard("https://discord.gg/eGXukxuF84")
        WindUI:Notify({Title = "Copied!", Content = "Discord link copied to clipboard.", Duration = 3})
    end,
})

-- Player Tab
local PlayerTab = Window:Tab({Title = "Player", Icon = "user-round"})

makeToggle(PlayerTab, {
    title = "Infinite Stamina",
    on = startStam, off = function() remConn("Stam") end,
})

makeToggle(PlayerTab, {
    title = "Always Run",
    on = startRun, off = stopRun,
})

makeToggle(PlayerTab, {
    title = "Enable Jumping",
    on = startJump, off = stopJump,
})

makeToggle(PlayerTab, {
    title = "Instant Prompts",
    desc = "Allows instant ProximityPrompt triggers. Does not work when disarming traps.",
    on = startPrompt, off = stopPrompt,
})

-- ESP Tab
local ESPTab = Window:Tab({Title = "ESP", Icon = "glasses"})

makeToggle(ESPTab, {title = "Survivor ESP", on = startSurvESP, off = stopSurvESP})
makeToggle(ESPTab, {title = "Killer ESP", on = startKillESP, off = stopKillESP})
makeToggle(ESPTab, {title = "Generator ESP", on = startGenESP, off = stopGenESP})
makeToggle(ESPTab, {title = "Battery ESP", on = startBatESP, off = stopBatESP})
makeToggle(ESPTab, {title = "Fusebox ESP", on = startFuseESP, off = stopFuseESP})
makeToggle(ESPTab, {title = "Trap ESP", on = startTrapESP, off = stopTrapESP})

-- Survivor Tab
local SurvivorTab = Window:Tab({Title = "Survivor", Icon = "zap"})

makeToggle(SurvivorTab, {
    title = "Auto Generator",
    desc = "Instantly complete generator upon opening puzzle.",
    on = startAutoGen, off = stopAutoGen,
})

makeToggle(SurvivorTab, {
    title = "Fullbright",
    desc = "Mildly lightens dark spots for better visibility.",
    on = startFB, off = stopFB,
})

makeToggle(SurvivorTab, {
    title = "No Barriers",
    desc = "Walk through any designated barrier.",
    on = startNoBar, off = stopNoBar,
})

makeToggle(SurvivorTab, {
    title = "Auto Taser",
    desc = "Auto taser. Must be Security Guard, close to killer, and in line of sight.",
    on = startTaser, off = stopTaser,
})

makeToggle(SurvivorTab, {
    title = "Auto Farm",
    desc = "AFK-able, does all generators when survivor.",
    on = startFarm, off = stopFarm,
})

SurvivorTab:Button({
    Title = "Complete All Generators",
    Desc = "Auto-teleports to and completes all generators.",
    Icon = "zap",
    Color = Color3.fromHex("#10C550"),
    Callback = doAllGens,
})

-- Cleanup
CoreGui.ChildRemoved:Connect(function(c)
    if c.Name == "WindUI" then
        cleanConns()
        espSurv:clear() espKill:clear() espGen:clear()
        espBat:clear() espFuse:clear() espTrap:clear()
    end
end)