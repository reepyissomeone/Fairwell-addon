-- Fairwell native MSDoors addon (Obsidian-backed loader bridge)
-- Place this file in msdoors/addons/Fairwell.lua.
-- The fork's loader injects mspaint, Library, Toggles and Options into this environment.

mspaint.AddonInfo = {
    Name = "Fairwell",
    Title = "Fairwell",
    Description = "Fairwell's rebuilt client-side tools for MSDoors.",
    Author = "Fairwell",
    Version = "2.0.0",
    Side = "Left",
}

local env = (getgenv and getgenv()) or _G
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

-- Stop a previous copy before creating another tab or worker.
local previous = env._FairwellRuntime
if previous and type(previous.Stop) == "function" then
    pcall(previous.Stop, previous)
end

local rootGroup = mspaint.Groupbox
if not rootGroup then
    error("Fairwell: MSDoors did not provide the addon groupbox.")
end

local tabHost = rootGroup.Tab
local window = tabHost and tabHost.Window
if not window or type(window.AddTab) ~= "function" then
    error("Fairwell: the addon loader did not expose the existing Obsidian window.")
end

local ok, fairwellTab = pcall(function()
    return window:AddTab({ Name = "Fairwell", Icon = "sparkles" })
end)
if not ok or not fairwellTab then
    error("Fairwell: unable to create the Fairwell tab: " .. tostring(fairwellTab))
end

local runtime = {
    Running = true,
    Tab = fairwellTab,
    Connections = {},
    Instances = {},
    Workers = {},
    Features = {},
}
env._FairwellRuntime = runtime

function runtime:TrackConnection(connection)
    if connection then table.insert(self.Connections, connection) end
    return connection
end

function runtime:TrackInstance(instance)
    if instance then table.insert(self.Instances, instance) end
    return instance
end

function runtime:Stop()
    if not self.Running then return end
    self.Running = false
    for _, worker in pairs(self.Workers) do
        worker.Enabled = false
        worker.Running = false
    end
    for _, connection in ipairs(self.Connections) do
        pcall(function() connection:Disconnect() end)
    end
    for _, instance in ipairs(self.Instances) do
        pcall(function() instance:Destroy() end)
    end
    if self.Tab then
        pcall(function() self.Tab:Destroy() end)
    end
end

local function group(side, name, icon)
    local method = side == "Right" and "AddRightGroupbox" or "AddLeftGroupbox"
    local success, result = pcall(function()
        return fairwellTab[method](fairwellTab, name, icon)
    end)
    if not success or not result then
        error("Fairwell: could not create groupbox '" .. name .. "': " .. tostring(result))
    end
    return result
end

local function label(box, text)
    return box:AddLabel({ Text = text, DoesWrap = true })
end

local overview = group("Left", "Overview", "info")
label(overview, "Fairwell 2.0 — rebuilt around the Obsidian UI already used by MSDoors.")
label(overview, "This is the native addon entry point. Features are being migrated into managed modules; unavailable features will not be shown as working.")
local overviewStatus = label(overview, "Runtime: initializing")
label(overview, "A new load shuts down the previous Fairwell runtime before starting its workers.")

local companion = group("Left", "Companion", "paw-print")
label(companion, "Fairwell Pet, Stem interactions and ESP are queued for migration.")

local survival = group("Right", "Survival", "shield")
label(survival, "Anti-Creak, Anti-Groundskeeper and Auto Closet are queued for migration.")

local hotel = group("Left", "Hotel", "building-2")
label(hotel, "Hotel automation features.")

local mines = group("Right", "The Mines", "flashlight")
label(mines, "Auto Giggle Glowstick is queued for migration.")

local items = group("Left", "Items & Notifications", "bell")
label(items, "Item detection, floor detection and notification preferences are queued for migration.")

local movement = group("Right", "Movement & Utilities", "move")
label(movement, "Teleport utility and Roblox music player are queued for migration.")

local experiments = group("Left", "Experiments", "flask-conical")
label(experiments, "Friendly Entities and Stairwell farming will remain clearly marked experimental.")

local diagnostics = group("Right", "Diagnostics", "activity")
local diagnosticsStatus = label(diagnostics, "Status: starting")
label(diagnostics, "Client-side actions are best-effort. A local action is not proof that the server accepted it.")

-- Delete Gate: preserve the old room-scoped behavior, but own its worker lifecycle.
local gateStatus = label(hotel, "Delete Gate: off")
local gateWorker = { Running = true, Enabled = false }
runtime.Workers.DeleteGate = gateWorker

local function setGateStatus(message)
    pcall(function() gateStatus:SetText("Delete Gate: " .. message) end)
end

local function getRoomBounds(room)
    if not room or not room:IsA("Model") then return nil end
    local success, cf, size = pcall(function() return room:GetBoundingBox() end)
    if success then return cf, size end
    return nil
end

local function playerInsideRoom(root, room)
    local cf, size = getRoomBounds(room)
    if not cf or not size then return false end
    local point = cf:PointToObjectSpace(root.Position)
    return math.abs(point.X) <= size.X / 2 + 2
        and math.abs(point.Y) <= size.Y / 2 + 4
        and math.abs(point.Z) <= size.Z / 2 + 2
end

local function findGate(room)
    for _, object in ipairs(room:GetDescendants()) do
        if string.lower(object.Name) == "gate" then
            return object
        end
    end
    return nil
end

hotel:AddToggle("Fairwell_DeleteGate", {
    Text = "Delete Gate",
    Tooltip = "The same effect as just noclipping",
    Default = false,
    Risky = true,
    Callback = function(enabled)
        gateWorker.Enabled = enabled == true
        setGateStatus(gateWorker.Enabled and "armed; waiting for a Gate room" or "off")
    end,
})

task.spawn(function()
    local handledRooms = setmetatable({}, { __mode = "k" })
    while runtime.Running and gateWorker.Running do
        task.wait(0.2)
        if not gateWorker.Enabled then
            handledRooms = setmetatable({}, { __mode = "k" })
        else
            local character = LocalPlayer.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local rooms = workspace:FindFirstChild("CurrentRooms")
            if not root or not rooms then
                setGateStatus("waiting for character or CurrentRooms")
            else
                local matchingRoom, matchingGate
                for _, room in ipairs(rooms:GetChildren()) do
                    if room:IsA("Model") and not handledRooms[room] and playerInsideRoom(root, room) then
                        local gate = findGate(room)
                        if gate then
                            matchingRoom, matchingGate = room, gate
                            break
                        end
                    end
                end
                if matchingRoom and matchingGate then
                    handledRooms[matchingRoom] = true
                    local success = pcall(function() matchingGate:Destroy() end)
                    setGateStatus(success and ("deleted in room " .. matchingRoom.Name) or ("failed in room " .. matchingRoom.Name))
                end
            end
        end
    end
end)



-- Stem ESP: client-side highlights for models/parts with a Stem ancestor or name.
local stemEsp = { Enabled = false }
runtime.Workers.StemESP = stemEsp
local stemFolder = runtime:TrackInstance(Instance.new("Folder"))
stemFolder.Name = "FairwellStemESP"
stemFolder.Parent = workspace
local stemStatus = label(companion, "STEM ESP: off")

local function clearStemEsp()
    for _, child in ipairs(stemFolder:GetChildren()) do
        child:Destroy()
    end
end

local function isStemRelated(instance)
    local node = instance
    for _ = 1, 5 do
        if not node then break end
        if string.find(string.lower(node.Name), "stem", 1, true) then
            return true
        end
        node = node.Parent
    end
    return false
end

local function refreshStemEsp()
    clearStemEsp()
    local seen = {}
    for _, instance in ipairs(workspace:GetDescendants()) do
        if isStemRelated(instance) then
            local target = instance:IsA("Model") and instance
                or instance:FindFirstAncestorOfClass("Model")
                or (instance:IsA("BasePart") and instance or nil)
            if target and not seen[target] then
                seen[target] = true
                local highlight = Instance.new("Highlight")
                highlight.Name = "FairwellStemHighlight"
                highlight.Adornee = target
                highlight.FillColor = Color3.fromRGB(255, 70, 70)
                highlight.OutlineColor = Color3.fromRGB(255, 230, 70)
                highlight.FillTransparency = 0.55
                highlight.OutlineTransparency = 0
                highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                highlight.Parent = stemFolder
            end
        end
    end
end

companion:AddToggle("Fairwell_StemESP", {
    Text = "STEM ESP",
    Default = false,
    Tooltip = "Highlights nearby workspace objects identified by Stem names.",
    Callback = function(enabled)
        stemEsp.Enabled = enabled == true
        if stemEsp.Enabled then
            refreshStemEsp()
            pcall(function() stemStatus:SetText("STEM ESP: scanning") end)
        else
            clearStemEsp()
            pcall(function() stemStatus:SetText("STEM ESP: off") end)
        end
    end,
})

task.spawn(function()
    while runtime.Running and stemEsp.Running ~= false do
        task.wait(2)
        if stemEsp.Enabled then
            local ok = pcall(refreshStemEsp)
            pcall(function()
                stemStatus:SetText(ok and "STEM ESP: active" or "STEM ESP: scan failed")
            end)
        end
    end
end)

-- Anti Groundskeeper: hover only while grass is identified beneath the character.
local antiGroundskeeper = { Enabled = false }
runtime.Workers.AntiGroundskeeper = antiGroundskeeper
local groundskeeperStatus = label(survival, "Anti Groundskeeper: off")
local groundskeeperConnection

local function setGroundskeeperStatus(message)
    pcall(function() groundskeeperStatus:SetText("Anti Groundskeeper: " .. message) end)
end

local function stopGroundskeeper()
    antiGroundskeeper.Enabled = false
    if groundskeeperConnection then
        groundskeeperConnection:Disconnect()
        groundskeeperConnection = nil
    end
    setGroundskeeperStatus("off")
end

local function startGroundskeeper()
    if groundskeeperConnection then
        groundskeeperConnection:Disconnect()
        groundskeeperConnection = nil
    end

    local character = LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not root or not humanoid or humanoid.Health <= 0 then
        setGroundskeeperStatus("waiting for a living character")
        return
    end

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = { character }

    groundskeeperConnection = runtime:TrackConnection(game:GetService("RunService").Heartbeat:Connect(function(dt)
        if not runtime.Running or not antiGroundskeeper.Enabled then
            stopGroundskeeper()
            return
        end
        if not character.Parent or not root.Parent or not humanoid.Parent or humanoid.Health <= 0 then
            setGroundskeeperStatus("waiting for respawn")
            return
        end

        local hit = workspace:Raycast(root.Position, Vector3.new(0, -22, 0), rayParams)
        if not hit then
            setGroundskeeperStatus("no ground detected")
            return
        end

        local grass = hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.LeafyGrass
        local node = hit.Instance
        for _ = 1, 5 do
            if not node then break end
            if string.find(string.lower(node.Name), "grass", 1, true) then
                grass = true
                break
            end
            node = node.Parent
        end

        if not grass then
            setGroundskeeperStatus("ground detected; grass not identified")
            return
        end

        local targetY = hit.Position.Y + humanoid.HipHeight + (root.Size.Y * 0.5) + 3
        local current = root.Position
        local alpha = math.clamp(dt * 12, 0, 1)
        local newY = current.Y + (targetY - current.Y) * alpha
        character:PivotTo(CFrame.new(current.X, newY, current.Z) * (root.CFrame - root.Position))

        local velocity = root.AssemblyLinearVelocity
        root.AssemblyLinearVelocity = Vector3.new(velocity.X, 0, velocity.Z)
        setGroundskeeperStatus("hovering above grass")
    end))
end

survival:AddToggle("Fairwell_AntiGroundskeeper", {
    Text = "Anti Groundskeeper",
    Default = false,
    Tooltip = "Maintains a small CFrame hover while grass is detected below the character.",
    Callback = function(enabled)
        antiGroundskeeper.Enabled = enabled == true
        if antiGroundskeeper.Enabled then
            startGroundskeeper()
        else
            stopGroundskeeper()
        end
    end,
})

runtime:TrackConnection(LocalPlayer.CharacterAdded:Connect(function()
    if antiGroundskeeper.Enabled then
        task.delay(1, function()
            if runtime.Running and antiGroundskeeper.Enabled then
                startGroundskeeper()
            end
        end)
    end
end))




-- Anti-Creak: local detection and highlighting only; does not alter entity AI.
local antiCreak = { Enabled = false }
runtime.Workers.AntiCreak = antiCreak
local creakStatus = label(survival, "Anti-Creak: off")
local creakHighlight = runtime:TrackInstance(Instance.new("Highlight"))
creakHighlight.Name = "FairwellAntiCreakHighlight"
creakHighlight.FillColor = Color3.fromRGB(80, 210, 255)
creakHighlight.OutlineColor = Color3.fromRGB(230, 245, 255)
creakHighlight.FillTransparency = 0.78
creakHighlight.OutlineTransparency = 0
creakHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
creakHighlight.Enabled = false
creakHighlight.Parent = workspace

local function setCreakStatus(message)
    pcall(function() creakStatus:SetText("Anti-Creak: " .. message) end)
end

local function findCreakTarget(root)
    local bestModel, bestPart, bestDistance
    for _, object in ipairs(workspace:GetDescendants()) do
        if object:IsA("Model") and string.find(string.lower(object.Name), "creak", 1, true) then
            local part = object.PrimaryPart
                or object:FindFirstChild("HumanoidRootPart", true)
                or object:FindFirstChild("Root", true)
                or object:FindFirstChildWhichIsA("BasePart", true)
            if part and part:IsDescendantOf(workspace) then
                local distance = (part.Position - root.Position).Magnitude
                if distance <= 300 and (not bestDistance or distance < bestDistance) then
                    bestModel, bestPart, bestDistance = object, part, distance
                end
            end
        end
    end
    return bestModel, bestPart, bestDistance
end

survival:AddToggle("Fairwell_AntiCreak", {
    Text = "Anti-Creak Survival Assist",
    Default = false,
    Tooltip = "Highlights Creak and reports proximity. It does not freeze or modify server AI.",
    Callback = function(enabled)
        antiCreak.Enabled = enabled == true
        if not antiCreak.Enabled then
            creakHighlight.Adornee = nil
            creakHighlight.Enabled = false
            setCreakStatus("off")
        else
            setCreakStatus("scanning")
        end
    end,
})

task.spawn(function()
    while runtime.Running and antiCreak.Running ~= false do
        task.wait(0.8)
        if antiCreak.Enabled then
            local character = LocalPlayer.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local root = character and character:FindFirstChild("HumanoidRootPart")
            if not root or not humanoid or humanoid.Health <= 0 then
                creakHighlight.Adornee = nil
                creakHighlight.Enabled = false
                setCreakStatus("waiting for a living character")
            else
                local model, part, distance = findCreakTarget(root)
                if model and part then
                    creakHighlight.Adornee = model
                    creakHighlight.Enabled = true
                    local danger = distance <= 12
                    creakHighlight.FillColor = danger and Color3.fromRGB(255, 55, 55)
                        or Color3.fromRGB(80, 210, 255)
                    creakHighlight.OutlineColor = danger and Color3.fromRGB(255, 55, 55)
                        or Color3.fromRGB(230, 245, 255)
                    setCreakStatus(string.format("%s — %.0f studs", danger and "DANGER: very close" or "detected", distance))
                else
                    creakHighlight.Adornee = nil
                    creakHighlight.Enabled = false
                    setCreakStatus("enabled; Creak not detected within 300 studs")
                end
            end
        end
    end
end)

-- Auto Closet: approach and use a real hiding ProximityPrompt when a threat is nearby.
local autoCloset = { Enabled = false }
runtime.Workers.AutoCloset = autoCloset
local closetStatus = label(survival, "Auto Closet: off")
local function setClosetStatus(message)
    pcall(function() closetStatus:SetText("Auto Closet: " .. message) end)
end

local function classifyThreat(name)
    local lower = string.lower(name or "")
    for _, key in ipairs({ "ambush", "rush", "blitz", "a-120", "a120", "a-60", "a60", "surge", "scribble", "bash" }) do
        if string.find(lower, key, 1, true) then
            return key
        end
    end
    return nil
end

local function findThreat(root)
    local best, bestDistance, bestKind
    local seen = {}
    for _, object in ipairs(workspace:GetDescendants()) do
        if object:IsA("Model") or object:IsA("BasePart") then
            local model = object:IsA("Model") and object or object:FindFirstAncestorOfClass("Model")
            local target = model or object
            if not (model and seen[model]) then
                local kind = classifyThreat(target.Name) or classifyThreat(object.Name)
                if kind then
                    if model then seen[model] = true end
                    local part = target:IsA("BasePart") and target
                        or target.PrimaryPart
                        or target:FindFirstChildWhichIsA("BasePart", true)
                    if part then
                        local distance = (root.Position - part.Position).Magnitude
                        if distance <= 180 and (not bestDistance or distance < bestDistance) then
                            best, bestDistance, bestKind = target, distance, kind
                        end
                    end
                end
            end
        end
    end
    return best, bestDistance, bestKind
end

local function isHidingPrompt(prompt)
    local words = string.lower(tostring(prompt.Name) .. " " .. tostring(prompt.ActionText) .. " " .. tostring(prompt.ObjectText))
    if string.find(words, "hide", 1, true) or string.find(words, "closet", 1, true)
        or string.find(words, "wardrobe", 1, true) or string.find(words, "locker", 1, true) then
        return true
    end
    local node = prompt.Parent
    for _ = 1, 8 do
        if not node then break end
        local name = string.lower(node.Name)
        if string.find(name, "closet", 1, true) or string.find(name, "wardrobe", 1, true)
            or string.find(name, "locker", 1, true) or string.find(name, "hiding", 1, true) then
            return true
        end
        node = node.Parent
    end
    return false
end

local function findClosestHidingPrompt(root)
    local best, bestPosition, bestDistance
    for _, prompt in ipairs(workspace:GetDescendants()) do
        if prompt:IsA("ProximityPrompt") and prompt.Enabled and isHidingPrompt(prompt) then
            local node = prompt.Parent
            local part
            while node and node ~= workspace do
                if node:IsA("BasePart") then part = node break end
                if node:IsA("Model") then
                    part = node.PrimaryPart or node:FindFirstChildWhichIsA("BasePart", true)
                    if part then break end
                end
                node = node.Parent
            end
            if part then
                local distance = (root.Position - part.Position).Magnitude
                if distance <= 125 and (not bestDistance or distance < bestDistance) then
                    best, bestPosition, bestDistance = prompt, part.Position, distance
                end
            end
        end
    end
    return best, bestPosition, bestDistance
end

survival:AddToggle("Fairwell_AutoCloset", {
    Text = "Auto Closet",
    Default = false,
    Tooltip = "Uses a nearby hiding prompt when a Rush-style threat is detected.",
    Callback = function(enabled)
        autoCloset.Enabled = enabled == true
        setClosetStatus(autoCloset.Enabled and "searching for threats" or "off")
    end,
})

task.spawn(function()
    local lastThreat = nil
    local lastAttempt = 0
    while runtime.Running and autoCloset.Running ~= false do
        task.wait(0.35)
        if not autoCloset.Enabled then
            lastThreat = nil
        else
            local character = LocalPlayer.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            if not root or not humanoid or humanoid.Health <= 0 then
                setClosetStatus("waiting for a living character")
            else
                local threat, distance, kind = findThreat(root)
                if not threat then
                    lastThreat = nil
                    setClosetStatus("searching for threats")
                elseif threat ~= lastThreat and os.clock() - lastAttempt >= 1.5 then
                    lastThreat = threat
                    lastAttempt = os.clock()
                    local prompt, position, promptDistance = findClosestHidingPrompt(root)
                    if not prompt or not position then
                        setClosetStatus(kind .. " detected; no hiding prompt found")
                    else
                        setClosetStatus(kind .. " detected; moving to hiding prompt")
                        if promptDistance > math.max(prompt.MaxActivationDistance - 1, 4) then
                            humanoid:MoveTo(position)
                            local deadline = os.clock() + math.min(6, promptDistance / math.max(humanoid.WalkSpeed, 8) + 1.5)
                            repeat
                                task.wait(0.12)
                                character = LocalPlayer.Character
                                root = character and character:FindFirstChild("HumanoidRootPart")
                                humanoid = character and character:FindFirstChildOfClass("Humanoid")
                                if not autoCloset.Enabled or not root or not humanoid or humanoid.Health <= 0
                                    or not prompt.Parent or not prompt.Enabled then break end
                                local delta = (root.Position - position).Magnitude
                                if delta <= math.max(prompt.MaxActivationDistance - 1, 4) then break end
                            until os.clock() >= deadline
                        end
                        if autoCloset.Enabled and prompt.Parent and prompt.Enabled then
                            local ok = pcall(function()
                                prompt:InputHoldBegin()
                                task.wait(math.max(prompt.HoldDuration, 0.05) + 0.08)
                                prompt:InputHoldEnd()
                            end)
                            setClosetStatus(ok and (kind .. " detected; hiding prompt activated")
                                or "hiding prompt activation failed")
                        else
                            setClosetStatus("hiding prompt became unavailable")
                        end
                    end
                elseif threat then
                    setClosetStatus(kind .. " detected at " .. tostring(math.floor(distance)) .. " studs")
                end
            end
        end
    end
end)


overviewStatus:SetText("Runtime: active")
diagnosticsStatus:SetText("Status: initialized; Delete Gate migrated; other features pending");
