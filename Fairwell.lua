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
label(companion, "Stem ESP is migrated. Fairwell Pet and Stem interaction automation remain pending.")

local survival = group("Right", "Survival", "shield")
label(survival, "Anti-Creak and Anti-Groundskeeper are migrated. Auto Closet is prompt-based; advanced encounter monitoring remains pending.")

local hotel = group("Left", "Hotel", "building-2")
label(hotel, "Hotel automation features.")

local mines = group("Right", "The Mines", "flashlight")
label(mines, "Auto Giggle Glowstick is queued for migration.")

local items = group("Left", "Items & Notifications", "bell")
label(items, "Pickup detection, item selection, floor filtering and testable popups are active. Popup customization remains simplified.")

local movement = group("Right", "Movement & Utilities", "move")
label(movement, "Spam Teleport to Doors is migrated. Roblox Music Player remains pending.")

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







-- Auto Giggle Glowstick: use an actual carried Glowstick through the Tool activation path.
local autoGiggle = { Enabled = false }
runtime.Workers.AutoGiggleGlowstick = autoGiggle
local giggleStatus = label(mines, "Auto Giggle Glowstick: off")

local function setGiggleStatus(message)
    pcall(function() giggleStatus:SetText("Auto Giggle Glowstick: " .. message) end)
end

local function findNearestGiggle(root)
    local bestModel, bestPart, bestDistance
    for _, object in ipairs(workspace:GetDescendants()) do
        if object:IsA("Model") then
            local name = string.lower(object.Name)
            if string.find(name, "giggle", 1, true)
                and not string.find(name, "dead", 1, true)
                and not string.find(name, "corpse", 1, true) then
                local part = object.PrimaryPart
                    or object:FindFirstChild("Head", true)
                    or object:FindFirstChild("HumanoidRootPart", true)
                    or object:FindFirstChildWhichIsA("BasePart", true)
                if part then
                    local distance = (part.Position - root.Position).Magnitude
                    if distance <= 65 and (not bestDistance or distance < bestDistance) then
                        bestModel, bestPart, bestDistance = object, part, distance
                    end
                end
            end
        end
    end
    return bestModel, bestPart, bestDistance
end

local function findGlowstickTool(character)
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    for _, container in ipairs({ character, backpack }) do
        if container then
            for _, tool in ipairs(container:GetChildren()) do
                if tool:IsA("Tool") and string.find(string.lower(tool.Name), "glowstick", 1, true) then
                    return tool
                end
            end
        end
    end
    return nil
end

mines:AddToggle("Fairwell_AutoGiggleGlowstick", {
    Text = "Auto-throw Glowsticks at Giggles",
    Default = false,
    Tooltip = "Equips a carried Glowstick, faces a nearby Giggle and activates the tool normally.",
    Callback = function(enabled)
        autoGiggle.Enabled = enabled == true
        setGiggleStatus(autoGiggle.Enabled and "searching for Giggles" or "off")
    end,
})

task.spawn(function()
    local lastActivation = 0
    local busy = false
    while runtime.Running and autoGiggle.Running ~= false do
        task.wait(0.25)
        if autoGiggle.Enabled and not busy then
            local character = LocalPlayer.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local root = character and character:FindFirstChild("HumanoidRootPart")
            if not character or not humanoid or humanoid.Health <= 0 or not root then
                setGiggleStatus("waiting for a living character")
            elseif os.clock() - lastActivation >= 2.2 then
                local model, targetPart, distance = findNearestGiggle(root)
                if not model or not targetPart then
                    setGiggleStatus("no Giggle detected within 65 studs")
                else
                    local tool = findGlowstickTool(character)
                    if not tool then
                        setGiggleStatus(string.format("Giggle %.0f studs away; no Glowstick in inventory", distance))
                    else
                        busy = true
                        lastActivation = os.clock()
                        local previousAutoRotate = humanoid.AutoRotate
                        local ok, err = pcall(function()
                            if tool.Parent ~= character then
                                humanoid:EquipTool(tool)
                                task.wait(0.15)
                            end
                            if tool.Parent ~= character then error("Glowstick did not equip") end
                            if targetPart.Parent and root.Parent then
                                local position = root.Position
                                local target = targetPart.Position
                                local flatTarget = Vector3.new(target.X, position.Y, target.Z)
                                if (flatTarget - position).Magnitude > 0.05 then
                                    humanoid.AutoRotate = false
                                    character:PivotTo(CFrame.lookAt(position, flatTarget))
                                end
                            end
                            task.wait(0.12)
                            tool:Activate()
                        end)
                        task.wait(0.3)
                        if humanoid.Parent then humanoid.AutoRotate = previousAutoRotate end
                        setGiggleStatus(ok and ("Glowstick activation sent toward Giggle (" .. tostring(math.floor(distance)) .. " studs)")
                            or ("activation failed: " .. tostring(err)))
                        busy = false
                    end
                end
            end
        end
    end
end)

-- Auto Open Locked Doors: current-room prompt targeting using carried keys/lockpicks.
local autoUnlock = { Enabled = false }
runtime.Workers.AutoOpenLockedDoors = autoUnlock
local unlockStatus = label(hotel, "Auto Open Locked Doors: off")

local function setUnlockStatus(message)
    pcall(function() unlockStatus:SetText("Auto Open Locked Doors: " .. message) end)
end

local function normalizeUnlockName(value)
    return string.lower(tostring(value or "")):gsub("[%s%p_%-]", "")
end

local function hasUnlockTool()
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    local character = LocalPlayer.Character
    local hasKey, hasLockpick = false, false
    for _, container in ipairs({ character, backpack }) do
        if container then
            for _, tool in ipairs(container:GetChildren()) do
                if tool:IsA("Tool") then
                    local name = normalizeUnlockName(tool.Name)
                    if string.find(name, "key", 1, true) then hasKey = true end
                    if string.find(name, "lockpick", 1, true) then hasLockpick = true end
                end
            end
        end
    end
    return hasKey, hasLockpick
end

local function findCurrentRoom(root)
    local rooms = workspace:FindFirstChild("CurrentRooms")
    if not rooms then return nil end
    local roomNumber = tonumber(root:GetAttribute("CurrentRoom"))
    if roomNumber then
        local exact = rooms:FindFirstChild(tostring(roomNumber))
        if exact then return exact end
    end
    for _, room in ipairs(rooms:GetChildren()) do
        if room:IsA("Model") then
            local ok, cf, size = pcall(function() return room:GetBoundingBox() end)
            if ok and cf and size then
                local point = cf:PointToObjectSpace(root.Position)
                if math.abs(point.X) <= size.X / 2 + 8
                    and math.abs(point.Y) <= size.Y / 2 + 12
                    and math.abs(point.Z) <= size.Z / 2 + 8 then
                    return room
                end
            end
        end
    end
    return nil
end

local function isLockedDoorPrompt(prompt, hasKey, hasLockpick)
    if not prompt:IsA("ProximityPrompt") or not prompt.Enabled then return false end
    local action = normalizeUnlockName(prompt.ActionText)
    local objectText = normalizeUnlockName(prompt.ObjectText)
    local isUnlockAction = string.find(action, "unlock", 1, true)
        or string.find(action, "lockpick", 1, true)
        or string.find(action, "usekey", 1, true)
    local hasLockContext = string.find(objectText, "lock", 1, true) ~= nil
    local hasDoorContext = false
    local node = prompt.Parent
    for _ = 1, 8 do
        if not node then break end
        local name = normalizeUnlockName(node.Name)
        if string.find(name, "door", 1, true) or string.find(name, "gate", 1, true) then
            hasDoorContext = true
        end
        if string.find(name, "lock", 1, true) or string.find(name, "padlock", 1, true) then
            hasLockContext = true
        end
        node = node.Parent
    end
    if not ((isUnlockAction and (hasDoorContext or hasLockContext)) or (hasDoorContext and hasLockContext)) then
        return false
    end
    if string.find(action, "lockpick", 1, true) then return hasLockpick end
    return hasKey or hasLockpick
end

local function promptWorldPosition(prompt)
    local node = prompt.Parent
    while node and node ~= workspace do
        if node:IsA("BasePart") then return node.Position end
        if node:IsA("Model") then
            local part = node.PrimaryPart or node:FindFirstChildWhichIsA("BasePart", true)
            if part then return part.Position end
        end
        node = node.Parent
    end
    return nil
end

hotel:AddToggle("Fairwell_AutoOpenLockedDoors", {
    Text = "Auto Open Locked Doors",
    Default = false,
    Tooltip = "Finds a locked-door prompt in the current room and attempts it when you carry a key or lockpick.",
    Callback = function(enabled)
        autoUnlock.Enabled = enabled == true
        setUnlockStatus(autoUnlock.Enabled and "detecting your room" or "off")
    end,
})

task.spawn(function()
    local lastAttemptAt = 0
    local attemptedPrompt = nil
    while runtime.Running and autoUnlock.Running ~= false do
        task.wait(0.4)
        if autoUnlock.Enabled then
            local character = LocalPlayer.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            if not root or not humanoid or humanoid.Health <= 0 then
                setUnlockStatus("waiting for a living character")
            else
                local room = findCurrentRoom(root)
                if not room then
                    setUnlockStatus("could not confidently detect the current room")
                else
                    local hasKey, hasLockpick = hasUnlockTool()
                    if not hasKey and not hasLockpick then
                        setUnlockStatus("room " .. room.Name .. "; carry a key or lockpick")
                    else
                        local target, targetPosition, targetDistance
                        for _, object in ipairs(room:GetDescendants()) do
                            if object:IsA("ProximityPrompt") and isLockedDoorPrompt(object, hasKey, hasLockpick) then
                                local position = promptWorldPosition(object)
                                if position then
                                    local distance = (root.Position - position).Magnitude
                                    if not targetDistance or distance < targetDistance then
                                        target, targetPosition, targetDistance = object, position, distance
                                    end
                                end
                            end
                        end
                        if not target then
                            attemptedPrompt = nil
                            setUnlockStatus("room " .. room.Name .. "; no matching locked-door prompt")
                        elseif (target ~= attemptedPrompt or os.clock() - lastAttemptAt >= 5) and os.clock() - lastAttemptAt >= 2 then
                            lastAttemptAt = os.clock()
                            attemptedPrompt = target
                            if targetDistance > math.max(target.MaxActivationDistance - 1, 4) then
                                humanoid:MoveTo(targetPosition)
                                setUnlockStatus("approaching locked door in room " .. room.Name)
                                local deadline = os.clock() + 5
                                repeat
                                    task.wait(0.15)
                                    character = LocalPlayer.Character
                                    root = character and character:FindFirstChild("HumanoidRootPart")
                                    humanoid = character and character:FindFirstChildOfClass("Humanoid")
                                    if not autoUnlock.Enabled or not root or not humanoid or humanoid.Health <= 0
                                        or not target.Parent or not target.Enabled then break end
                                    targetPosition = promptWorldPosition(target)
                                    if not targetPosition then break end
                                    targetDistance = (root.Position - targetPosition).Magnitude
                                until targetDistance <= math.max(target.MaxActivationDistance - 1, 4)
                                    or os.clock() >= deadline
                            end
                            if autoUnlock.Enabled and target.Parent and target.Enabled then
                                local ok = pcall(function()
                                    target:InputHoldBegin()
                                    task.wait(math.clamp(target.HoldDuration, 0.1, 1.5))
                                    target:InputHoldEnd()
                                end)
                                setUnlockStatus(ok and "unlock interaction sent; checking next scan"
                                    or "unlock prompt interaction failed")
                            else
                                setUnlockStatus("locked-door prompt became unavailable")
                            end
                        else
                            setUnlockStatus("locked door identified in room " .. room.Name)
                        end
                    end
                end
            end
        end
    end
end)

-- Spam Teleport to Doors: cycles only through physical parts under exact-name Doors instances.
local doorsTeleport = { Enabled = false }
runtime.Workers.DoorsTeleport = doorsTeleport
local doorsStatus = label(movement, "Doors Teleport: off")

local function setDoorsStatus(message)
    pcall(function() doorsStatus:SetText("Doors Teleport: " .. message) end)
end

local function collectDoorTargets()
    local targets, seen = {}, {}
    for _, object in ipairs(workspace:GetDescendants()) do
        if object.Name == "Doors" then
            if object:IsA("BasePart") and not seen[object] then
                seen[object] = true
                table.insert(targets, object)
            else
                for _, child in ipairs(object:GetDescendants()) do
                    if child:IsA("BasePart") and not seen[child] then
                        seen[child] = true
                        table.insert(targets, child)
                    end
                end
            end
        end
    end
    return targets
end

movement:AddToggle("Fairwell_SpamTeleportDoors", {
    Text = "Spam Teleport to Doors",
    Default = false,
    Tooltip = 'Repeatedly teleports to parts under Workspace instances named exactly "Doors".',
    Callback = function(enabled)
        doorsTeleport.Enabled = enabled == true
        setDoorsStatus(doorsTeleport.Enabled and "scanning exact-name Doors targets" or "off")
    end,
})

task.spawn(function()
    local targets, lastScan, index = {}, 0, 0
    while runtime.Running and doorsTeleport.Running ~= false do
        task.wait(0.18)
        if doorsTeleport.Enabled then
            local character = LocalPlayer.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            if not character or not root or not humanoid or humanoid.Health <= 0 then
                setDoorsStatus("waiting for a living character")
            else
                if os.clock() - lastScan >= 0.65 then
                    targets = collectDoorTargets()
                    lastScan = os.clock()
                    index = 0
                end
                local target
                for _ = 1, #targets do
                    index = (index % #targets) + 1
                    if targets[index] and targets[index].Parent then
                        target = targets[index]
                        break
                    end
                end
                if target then
                    local moved = pcall(function()
                        character:PivotTo(target.CFrame + Vector3.new(0, 3, 0))
                    end)
                    setDoorsStatus(moved and ("teleporting (" .. tostring(index) .. "/" .. tostring(#targets) .. ")")
                        or "target found, but character movement failed")
                else
                    setDoorsStatus('no usable parts found under an exact-name "Doors" instance')
                    targets = {}
                    lastScan = 0
                end
            end
        end
    end
end)

-- Item Notifications: exact-name pickup detection with a lightweight native popup.
local itemNotify = { Enabled = false }
runtime.Workers.ItemNotifications = itemNotify
local itemStatus = label(items, "Item Notifications: off")
local itemChoices = {
    "Key", "Hotel Key", "Backdoor Key", "Iron Key", "Retro Key", "Keycard",
    "Lockpick", "Crucifix", "Bandage", "Bandage Pack", "Batteries", "Battery",
    "Battery Pack", "Flashlight", "Lighter", "Candle", "Glowstick", "Laser Pointer",
    "Fuse", "Fuse Box", "Breaker", "Breaker Pole", "Vitamins", "Compass",
    "Shears", "Bulklight", "Straplight", "Shakelight", "Lantern", "Starlight Vial",
    "Starlight Bottle", "Starlight Jug", "Rift", "Rift Jar", "Lotus", "Lotus Petal",
    "Bread", "Cheese", "Gween Soda", "Candy", "Candy Bag", "Smoothie", "Aloe"
}
local selectedItems = {
    ["Key"] = true, ["Hotel Key"] = true, ["Backdoor Key"] = true,
    ["Iron Key"] = true, ["Retro Key"] = true, ["Lockpick"] = true,
    ["Crucifix"] = true, ["Fuse"] = true, ["Fuse Box"] = true,
    ["Breaker"] = true, ["Breaker Pole"] = true, ["Rift"] = true,
    ["Rift Jar"] = true, ["Shears"] = true,
}
local itemAliases = {
    keypickup = "Key", keymodel = "Key", hotelkeypickup = "Hotel Key",
    backdoorkeypickup = "Backdoor Key", ironkeypickup = "Iron Key",
    retrokeypickup = "Retro Key", lockpickpickup = "Lockpick",
    crucifixpickup = "Crucifix", fusepickup = "Fuse", fuseboxpickup = "Fuse Box",
    breakerpickup = "Breaker", breakerpolepickup = "Breaker Pole",
    bandagepickup = "Bandage", batteryitem = "Battery", batterypickup = "Battery",
    batterypackpickup = "Battery Pack", flashlightpickup = "Flashlight",
    lighterpickup = "Lighter", candlepickup = "Candle", glowstickpickup = "Glowstick",
    laserpointerpickup = "Laser Pointer", vitaminspickup = "Vitamins",
}
local itemFloor = {
    ["Backdoor Key"] = "The Backdoor", ["Starlight Vial"] = "The Backdoor",
    ["Starlight Bottle"] = "The Backdoor", ["Starlight Jug"] = "The Rooms",
    ["Shakelight"] = "The Rooms", ["Glowstick"] = "The Mines",
    ["Straplight"] = "The Mines", ["Bulklight"] = "The Mines",
    ["Battery Pack"] = "The Mines", ["Shears"] = "The Mines",
    ["Lotus"] = "The Outdoors", ["Lotus Petal"] = "The Outdoors",
    ["Iron Key"] = "The Outdoors", ["Compass"] = "The Outdoors", ["Lantern"] = "The Outdoors",
}

local function normalizeItemName(value)
    return string.lower(tostring(value or "")):gsub("[%s%p_%-]", "")
end

local function currentFloorName()
    local names = {}
    -- Use top-level floor markers only; scanning every descendant would let a
    -- pickup such as BackdoorKey falsely classify the current floor.
    for _, object in ipairs(workspace:GetChildren()) do
        names[string.lower(object.Name)] = true
    end
    local function contains(fragment)
        for name in pairs(names) do
            if string.find(name, fragment, 1, true) then return true end
        end
        return false
    end
    if contains("stairwell") then return "The Stairwell" end
    if contains("archives") then return "The Archives" end
    if contains("backdoor") then return "The Backdoor" end
    if contains("outdoors") then return "The Outdoors" end
    if contains("mines") then return "The Mines" end
    if contains("hotel-") then return "Hotel-" end
    if contains("lobby") then return "Lobby" end
    if contains("hotel") or workspace:FindFirstChild("CurrentRooms") then return "The Hotel" end
    if contains("rooms") then return "The Rooms" end
    return "Unknown"
end

local popupGui = runtime:TrackInstance(Instance.new("ScreenGui"))
popupGui.Name = "FairwellItemNotifications"
popupGui.ResetOnSpawn = false
popupGui.IgnoreGuiInset = true
popupGui.DisplayOrder = 9998
popupGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local popupSerial = 0
local function showItemPopup(itemName)
    if not runtime.Running or not popupGui.Parent then return end
    popupSerial += 1
    local y = 64 + ((popupSerial - 1) % 4) * 74
    local card = Instance.new("Frame")
    card.Name = "ItemDetectedPopup"
    card.AnchorPoint = Vector2.new(1, 0)
    card.Position = UDim2.new(1, 330, 0, y)
    card.Size = UDim2.fromOffset(300, 64)
    card.BackgroundColor3 = Color3.fromRGB(16, 13, 45)
    card.BorderSizePixel = 0
    card.Parent = popupGui

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(27, 147, 227)
    stroke.Thickness = 2
    stroke.Parent = card

    local heading = Instance.new("TextLabel")
    heading.BackgroundTransparency = 1
    heading.Position = UDim2.fromOffset(12, 5)
    heading.Size = UDim2.new(1, -24, 0, 20)
    heading.Font = Enum.Font.GothamBold
    heading.Text = "ITEM DETECTED"
    heading.TextColor3 = Color3.fromRGB(90, 190, 255)
    heading.TextSize = 13
    heading.TextXAlignment = Enum.TextXAlignment.Left
    heading.Parent = card

    local detail = Instance.new("TextLabel")
    detail.BackgroundTransparency = 1
    detail.Position = UDim2.fromOffset(12, 27)
    detail.Size = UDim2.new(1, -24, 0, 28)
    detail.Font = Enum.Font.Gotham
    detail.Text = tostring(itemName)
    detail.TextColor3 = Color3.new(1, 1, 1)
    detail.TextSize = 16
    detail.TextXAlignment = Enum.TextXAlignment.Left
    detail.TextTruncate = Enum.TextTruncate.AtEnd
    detail.Parent = card

    game:GetService("TweenService"):Create(card, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Position = UDim2.new(1, -12, 0, y)
    }):Play()
    task.delay(3.5, function()
        if card and card.Parent then
            local tween = game:GetService("TweenService"):Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                Position = UDim2.new(1, 330, 0, y)
            })
            tween:Play()
            tween.Completed:Once(function()
                pcall(function() card:Destroy() end)
            end)
        end
    end)
end

local function setItemStatus(message)
    pcall(function() itemStatus:SetText("Item Notifications: " .. message) end)
end

items:AddDropdown("Fairwell_ItemNotificationChoices", {
    Text = "Notify for these items",
    Values = itemChoices,
    Default = (function()
        local defaults = {}
        for _, choice in ipairs(itemChoices) do
            if selectedItems[choice] then table.insert(defaults, choice) end
        end
        return defaults
    end)(),
    Multi = true,
    AllowNull = true,
    Callback = function(values)
        selectedItems = {}
        if type(values) == "table" then
            for key, value in pairs(values) do
                if type(key) == "number" and type(value) == "string" then
                    selectedItems[value] = true
                elseif type(key) == "string" and value == true then
                    selectedItems[key] = true
                end
            end
        end
        setItemStatus("selection updated")
    end,
})

items:AddButton({
    Text = "Test Item Notification",
    Tooltip = "Preview the current Fairwell item popup.",
    Func = function() showItemPopup("Test Item") end,
})

local seenItems = setmetatable({}, { __mode = "k" })
local function isItemCandidate(object)
    if not object or not object.Parent then return false end
    if not (object:IsA("Model") or object:IsA("Tool")) then return false end
    local node = object
    for _ = 1, 8 do
        if not node then break end
        local name = normalizeItemName(node.Name)
        if string.find(name, "timelever", 1, true)
            or string.find(name, "candlemedium", 1, true)
            or string.find(name, "rippedwall", 1, true) then
            return false
        end
        node = node.Parent
    end
    local normalized = normalizeItemName(object.Name)
    if itemAliases[normalized] then return true end
    for _, choice in ipairs(itemChoices) do
        if normalizeItemName(choice) == normalized then return true end
    end
    return false
end

items:AddToggle("Fairwell_ItemNotifications", {
    Text = "Item Notifications",
    Default = false,
    Callback = function(enabled)
        itemNotify.Enabled = enabled == true
        seenItems = setmetatable({}, { __mode = "k" })
        if itemNotify.Enabled then
            -- Establish a baseline so enabling the feature does not alert for every
            -- pickup that was already present in the current room.
            for _, object in ipairs(workspace:GetDescendants()) do
                if isItemCandidate(object) then seenItems[object] = true end
            end
            setItemStatus("scanning for newly appearing pickups")
        else
            setItemStatus("off")
        end
    end,
})

task.spawn(function()
    while runtime.Running and itemNotify.Running ~= false do
        task.wait(0.55)
        if itemNotify.Enabled then
            local count = 0
            for _, object in ipairs(workspace:GetDescendants()) do
                if isItemCandidate(object) then
                    count += 1
                    if not seenItems[object] then
                        seenItems[object] = true
                        local rawName = object.Name:gsub("_", " ")
                        local detectedName = itemAliases[normalizeItemName(rawName)] or rawName
                        local wanted = false
                        for choice in pairs(selectedItems) do
                            if normalizeItemName(choice) == normalizeItemName(detectedName) then
                                wanted = true
                                break
                            end
                        end
                        local requiredFloor = itemFloor[detectedName]
                        local floor = currentFloorName()
                        if wanted and (not requiredFloor or requiredFloor == floor) then
                            showItemPopup(detectedName)
                        end
                    end
                end
            end
            setItemStatus(currentFloorName() .. "; " .. tostring(count) .. " pickup candidates")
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






-- Stairwell farming remains developer-gated, matching the legacy addon's access rule.
local stairwellFarm = { Enabled = false }
runtime.Workers.StairwellFarm = stairwellFarm
local stairwellStatus = label(experiments, "Farm Stairwell: developer-only feature")

local function setStairwellStatus(message)
    pcall(function() stairwellStatus:SetText("Farm Stairwell: " .. message) end)
end

if LocalPlayer and LocalPlayer.UserId == 11412884109 then
    experiments:AddToggle("Fairwell_FarmStairwell", {
        Text = "Farm Stairwell",
        Default = false,
        Tooltip = "Scans loaded rooms for the lowest closed Door model and CFrame-moves toward it.",
        Callback = function(enabled)
            stairwellFarm.Enabled = enabled == true
            setStairwellStatus(stairwellFarm.Enabled and "scanning loaded rooms" or "off")
        end,
    })

    local function getClosedDoor(room)
        for _, object in ipairs(room:GetDescendants()) do
            if object:IsA("Model") and object.Name == "Door" then
                local foundClosed = false
                local function inspect(container)
                    for _, key in ipairs({ "Opened", "IsOpen", "Open", "IsOpened" }) do
                        local value = container:GetAttribute(key)
                        if value == true then return "open" end
                        if value == false then foundClosed = true end
                    end
                    if container:IsA("BoolValue") then
                        local key = string.lower(container.Name)
                        if key == "opened" or key == "isopen" or key == "open" or key == "isopened" then
                            if container.Value then return "open" end
                            foundClosed = true
                        end
                    end
                    return nil
                end
                if inspect(object) == "open" then
                    return nil
                end
                for _, child in ipairs(object:GetDescendants()) do
                    if inspect(child) == "open" then return nil end
                end
                if foundClosed then return object end
                for _, child in ipairs(object:GetDescendants()) do
                    if child:IsA("ProximityPrompt") and child.Enabled then
                        return object
                    end
                end
            end
        end
        return nil
    end

    task.spawn(function()
        while runtime.Running and stairwellFarm.Running ~= false do
            task.wait(0.3)
            if stairwellFarm.Enabled then
                local rooms = workspace:FindFirstChild("CurrentRooms")
                local character = LocalPlayer.Character
                local root = character and character:FindFirstChild("HumanoidRootPart")
                if not rooms or not root then
                    setStairwellStatus("waiting for CurrentRooms or character")
                else
                    local ordered = {}
                    for _, room in ipairs(rooms:GetChildren()) do
                        local number = tonumber(room.Name)
                        if number then table.insert(ordered, { Number = number, Room = room }) end
                    end
                    table.sort(ordered, function(a, b) return a.Number < b.Number end)
                    local targetDoor, targetRoom
                    for _, entry in ipairs(ordered) do
                        local door = getClosedDoor(entry.Room)
                        if door then
                            targetDoor, targetRoom = door, entry.Room
                            break
                        end
                    end
                    if not targetDoor then
                        setStairwellStatus("no loaded closed Door found")
                    else
                        local targetOk, targetCFrame = pcall(function() return targetDoor:GetPivot() end)
                        if not targetOk then
                            setStairwellStatus("could not read target Door pivot")
                        else
                            local destination = targetCFrame.Position + Vector3.new(0, 3, 0)
                            local deadline = os.clock() + 8
                            local reached = false
                            setStairwellStatus("moving toward closed Door in room " .. targetRoom.Name)
                            while stairwellFarm.Enabled and targetDoor.Parent and os.clock() < deadline do
                                character = LocalPlayer.Character
                                root = character and character:FindFirstChild("HumanoidRootPart")
                                if not root then break end
                                local currentDistance = (destination - root.Position).Magnitude
                                if currentDistance <= 5 then
                                    reached = true
                                    break
                                end
                                local delta = destination - root.Position
                                local step = math.min(7, delta.Magnitude)
                                if step > 0.1 then
                                    root.CFrame = CFrame.new(root.Position + delta.Unit * step) * root.CFrame.Rotation
                                end
                                root.AssemblyLinearVelocity = Vector3.zero
                                root.AssemblyAngularVelocity = Vector3.zero
                                task.wait(0.05)
                            end
                            setStairwellStatus(reached and ("reached Door in room " .. targetRoom.Name)
                                or "movement interrupted; rescanning")
                        end
                    end
                end
            end
        end
    end)
else
    setStairwellStatus("developer-only access not available")
end

-- Friendly Entities experiment: observe Creak/Noise movement without modifying their AI.
local friendlyMonitor = { Enabled = false }
runtime.Workers.FriendlyEntities = friendlyMonitor
local friendlyStatus = label(experiments, "Friendly Entities: off")

local function setFriendlyStatus(message)
    pcall(function() friendlyStatus:SetText("Friendly Entities: " .. message) end)
end

local function findNamedEntity(fragment)
    for _, object in ipairs(workspace:GetDescendants()) do
        if object:IsA("Model") and string.find(string.lower(object.Name), fragment, 1, true) then
            local part = object.PrimaryPart
                or object:FindFirstChild("HumanoidRootPart", true)
                or object:FindFirstChildWhichIsA("BasePart", true)
            if part then return object, part end
        end
    end
    return nil, nil
end

experiments:AddToggle("Fairwell_FriendlyEntities", {
    Text = "Monitor Friendly Entities",
    Default = false,
    Tooltip = "Client-side Creak/Noise diagnostics only. Does not modify entity AI.",
    Callback = function(enabled)
        friendlyMonitor.Enabled = enabled == true
        setFriendlyStatus(friendlyMonitor.Enabled and "scanning Creak and Noise" or "off")
    end,
})

task.spawn(function()
    local trackedCreak, lastPosition, stillSince
    while runtime.Running and friendlyMonitor.Running ~= false do
        task.wait(0.5)
        if friendlyMonitor.Enabled then
            local creakModel, creakPart = findNamedEntity("creak")
            local _, noisePart = findNamedEntity("noise")
            local noiseFound = noisePart ~= nil
            if creakModel and creakPart then
                local position = creakPart.Position
                if trackedCreak ~= creakModel or not lastPosition then
                    trackedCreak = creakModel
                    lastPosition = position
                    stillSince = os.clock()
                elseif (position - lastPosition).Magnitude > 0.75 then
                    lastPosition = position
                    stillSince = os.clock()
                end
                local stationaryFor = os.clock() - (stillSince or os.clock())
                setFriendlyStatus(string.format("Creak detected%s; %s",
                    noiseFound and " + Noise" or "",
                    stationaryFor >= 8 and "Creak stationary for 8s+" or "Creak movement being monitored"))
            else
                trackedCreak, lastPosition, stillSince = nil, nil, nil
                setFriendlyStatus(noiseFound and "Noise detected; Creak not found" or "no Creak/Noise detected")
            end
        end
    end
end)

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
diagnosticsStatus:SetText("Status: initialized; 10 features migrated; additional features pending; in-game test required");
