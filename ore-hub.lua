local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local NetworkRequest = ReplicatedStorage:WaitForChild("Network"):WaitForChild("Request")

local MINES = {"Advanced", "Basic"}
local ORE_LIST = {
	"Ultimus", "Unobtanium", "Divumite", "Optimum", "Demonic",
	"Uranium", "Diamond", "Vermite", "Viridis", "Aurenite",
	"Amberstone", "Cobalt", "Crystal", "Gold", "Iron"
}
local RARE_ORES = {"ultimus", "unobtanium", "divumite", "optimum", "demonic", "uranium"}
local TP_METHODS = {"Above", "Behind", "Below"}
local CYCLE_MODES = {"Lock", "Smart", "Off"}

local SelectedOres = {} -- empty = ALL ores enabled; otherwise map of [lowerName] = true

local Cfg = {
	Farm = false,
	Safety = true,
	Noclip = false,
	MineIdx = 1, -- 1: Advanced, 2: Basic
	MethodIdx = 1,
	CycleIdx = 1, -- Defaults to "Lock"
	TPDist = 6,
	HopCD = 6,
	RareHold = 25,
	MineCD = 0.25,
	ScanCD = 0.5
}

local function countSelectedOres()
	local n = 0
	for _, v in pairs(SelectedOres) do
		if v then n += 1 end
	end
	return n
end

local function isOreSelected(lowerName)
	local count = countSelectedOres()
	if count == 0 then return true end
	for ore, enabled in pairs(SelectedOres) do
		if enabled and lowerName:find(ore, 1, true) then
			return true
		end
	end
	return false
end

local function getOreFolder()
	local map = workspace:FindFirstChild("Map")
	if not map then return nil end

	if MINES[Cfg.MineIdx] == "Basic" then
		local mines = map:FindFirstChild("The Mines")
		local nodes = mines and mines:FindFirstChild("OreNodes")
		return nodes or (mines and mines:FindFirstChildWhichIsA("Folder", true))
	end

	local folder = map:FindFirstChild("Folder")
	local mines = folder and folder:FindFirstChild("Advanced Mines")
	local nodes = mines and mines:FindFirstChild("OreNodes")
	return nodes or (mines and mines:FindFirstChildWhichIsA("Folder", true))
end

local function isRareName(lowerName)
	for _, tag in ipairs(RARE_ORES) do
		if lowerName:find(tag, 1, true) then return true end
	end
	return false
end

local function isNodeAlive(inst)
	if not inst or not inst.Parent then return false end
	if Cfg.Safety and (inst:GetAttribute("Depleted") == true or inst:GetAttribute("Broken") == true or inst:GetAttribute("Mined") == true) then
		return false
	end
	return true
end

local function getPivot(inst)
	if not inst then return nil end
	if inst:IsA("BasePart") or inst:IsA("Model") then return inst:GetPivot() end
	local part = inst:FindFirstChildWhichIsA("BasePart", true)
	if part then return part:GetPivot() end
	local cfVal = inst:FindFirstChildWhichIsA("CFrameValue", true)
	return cfVal and cfVal.Value or nil
end

local function getGoalCFrame(pivot)
	local d = Cfg.TPDist
	local m = TP_METHODS[Cfg.MethodIdx]
	if m == "Above" then return pivot * CFrame.new(0, d, 0)
	elseif m == "Behind" then return pivot * CFrame.new(0, 0, d)
	elseif m == "Below" then return pivot * CFrame.new(0, -d, 0) end
	return pivot
end

local function findPickaxe()
	for _, bag in ipairs({LocalPlayer.Character, LocalPlayer:FindFirstChild("Backpack")}) do
		if bag then
			for _, item in ipairs(bag:GetChildren()) do
				if item:IsA("Tool") and item.Name:lower():find("pickaxe", 1, true) then
					return item
				end
			end
		end
	end
end

local lastEquip = 0
local function equipPickaxe(now)
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then return nil end

	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped and equipped.Name:lower():find("pickaxe", 1, true) then return equipped end

	local tool = findPickaxe()
	if tool and (now - lastEquip) >= 0.35 then
		lastEquip = now
		pcall(function() hum:UnequipTools(); hum:EquipTool(tool) end)
	end
	return tool or equipped
end

local function unequipAll()
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then pcall(function() hum:UnequipTools() end) end
end

local function setNoclip()
	local char = LocalPlayer.Character
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then part.CanCollide = false end
	end
end

local function round(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = r
	c.Parent = inst
end

-- // UI // --
local Gui = Instance.new("ScreenGui")
Gui.Name = "OreHubGUI"
Gui.ResetOnSpawn = false
pcall(function() Gui.Parent = CoreGui end)
if not Gui.Parent then Gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local ToggleBtn = Instance.new("TextButton", Gui)
ToggleBtn.Size = UDim2.fromOffset(48, 48)
ToggleBtn.Position = UDim2.new(0, 12, 0.3, 0)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(24, 25, 32)
ToggleBtn.Text = "M"
ToggleBtn.TextColor3 = Color3.fromRGB(255, 195, 70)
ToggleBtn.Font = Enum.Font.GothamBlack
ToggleBtn.TextSize = 18
ToggleBtn.Active = true
ToggleBtn.Draggable = true
round(ToggleBtn, UDim.new(1, 0))
local tStroke = Instance.new("UIStroke", ToggleBtn)
tStroke.Color = Color3.fromRGB(255, 195, 70)
tStroke.Thickness = 2

local Panel = Instance.new("Frame", Gui)
Panel.Size = UDim2.fromOffset(248, 368)
Panel.Position = UDim2.new(0.5, -124, 0.5, -184)
Panel.BackgroundColor3 = Color3.fromRGB(20, 21, 27)
Panel.Active = true
Panel.Draggable = true
round(Panel, UDim.new(0, 12))
local pStroke = Instance.new("UIStroke", Panel)
pStroke.Color = Color3.fromRGB(58, 62, 78)
pStroke.Thickness = 1

-- Separate Ore Picker Bar
local OreBar = Instance.new("Frame", Gui)
OreBar.Size = UDim2.fromOffset(212, 330)
OreBar.Position = UDim2.new(0.5, 134, 0.5, -165)
OreBar.BackgroundColor3 = Color3.fromRGB(20, 21, 27)
OreBar.Visible = false
OreBar.Active = true
OreBar.Draggable = true
round(OreBar, UDim.new(0, 12))
local oStroke = Instance.new("UIStroke", OreBar)
oStroke.Color = Color3.fromRGB(78, 108, 168)
oStroke.Thickness = 1

local function applyScale(target)
	local scale = Instance.new("UIScale", target)
	local function sync()
		local vp = Camera and Camera.ViewportSize or Vector2.new(1280, 720)
		scale.Scale = math.clamp(math.min(vp.X / 480, vp.Y / 540), 0.72, 1)
	end
	sync()
	if Camera then Camera:GetPropertyChangedSignal("ViewportSize"):Connect(sync) end
end
applyScale(Panel)
applyScale(OreBar)

local Header = Instance.new("Frame", Panel)
Header.Size = UDim2.new(1, 0, 0, 48)
Header.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
round(Header, UDim.new(0, 12))

local Title = Instance.new("TextLabel", Header)
Title.Size = UDim2.new(1, -16, 0, 22)
Title.Position = UDim2.fromOffset(8, 4)
Title.BackgroundTransparency = 1
Title.Text = "ORE HUB"
Title.TextColor3 = Color3.fromRGB(255, 210, 110)
Title.Font = Enum.Font.GothamBlack
Title.TextSize = 13

local StatusLabel = Instance.new("TextLabel", Header)
StatusLabel.Size = UDim2.new(1, -16, 0, 16)
StatusLabel.Position = UDim2.fromOffset(8, 26)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "Nodes: 0 | All"
StatusLabel.TextColor3 = Color3.fromRGB(165, 178, 200)
StatusLabel.Font = Enum.Font.GothamSemibold
StatusLabel.TextSize = 10

local List = Instance.new("ScrollingFrame", Panel)
List.Size = UDim2.new(1, -14, 1, -56)
List.Position = UDim2.fromOffset(7, 52)
List.BackgroundTransparency = 1
List.ScrollBarThickness = 3
List.ScrollBarImageColor3 = Color3.fromRGB(95, 110, 145)
List.AutomaticCanvasSize = Enum.AutomaticSize.Y
List.CanvasSize = UDim2.fromOffset(0, 0)

local Layout = Instance.new("UIListLayout", List)
Layout.Padding = UDim.new(0, 6)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Instance.new("UIPadding", List).PaddingBottom = UDim.new(0, 8)

local order = 0
local function nextOrder() order += 1; return order end

local function makeBtn(text, color, h)
	local b = Instance.new("TextButton", List)
	b.LayoutOrder = nextOrder()
	b.Size = UDim2.new(1, -4, 0, h or 34)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	round(b, UDim.new(0, 7))
	return b
end

local function addSlider(label, minV, maxV, key)
	local wrap = Instance.new("Frame", List)
	wrap.LayoutOrder = nextOrder()
	wrap.Size = UDim2.new(1, -4, 0, 42)
	wrap.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
	round(wrap, UDim.new(0, 7))
	local p = Instance.new("UIPadding", wrap)
	p.PaddingLeft = UDim.new(0, 8); p.PaddingRight = UDim.new(0, 8); p.PaddingTop = UDim.new(0, 5)

	local lbl = Instance.new("TextLabel", wrap)
	lbl.Size = UDim2.new(1, 0, 0, 14)
	lbl.BackgroundTransparency = 1
	lbl.Text = label .. ": " .. Cfg[key]
	lbl.TextColor3 = Color3.fromRGB(225, 232, 245)
	lbl.Font = Enum.Font.GothamSemibold
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left

	local bg = Instance.new("TextButton", wrap)
	bg.Size = UDim2.new(1, 0, 0, 14)
	bg.Position = UDim2.fromOffset(0, 18)
	bg.BackgroundColor3 = Color3.fromRGB(52, 56, 70)
	bg.Text = ""; bg.AutoButtonColor = false
	round(bg, UDim.new(1, 0))

	local fill = Instance.new("Frame", bg)
	fill.Size = UDim2.new((Cfg[key] - minV) / (maxV - minV), 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(85, 165, 255)
	round(fill, UDim.new(1, 0))

	local dragging = false
	local function apply(pos)
		local pct = math.clamp((pos.X - bg.AbsolutePosition.X) / math.max(bg.AbsoluteSize.X, 1), 0, 1)
		fill.Size = UDim2.new(pct, 0, 1, 0)
		Cfg[key] = math.floor(minV + (maxV - minV) * pct)
		lbl.Text = label .. ": " .. Cfg[key]
	end

	bg.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true; Panel.Draggable = false; apply(inp.Position)
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			apply(inp.Position)
		end
	end)
	UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = false; Panel.Draggable = true
		end
	end)
end

-- // ORE BAR SETUP // --
local oreTitle = Instance.new("TextLabel", OreBar)
oreTitle.Size = UDim2.new(1, -16, 0, 28)
oreTitle.Position = UDim2.fromOffset(8, 4)
oreTitle.BackgroundTransparency = 1
oreTitle.Text = "SELECT ORES"
oreTitle.TextColor3 = Color3.fromRGB(255, 210, 110)
oreTitle.Font = Enum.Font.GothamBlack
oreTitle.TextSize = 12

local oreActions = Instance.new("Frame", OreBar)
oreActions.Size = UDim2.new(1, -14, 0, 26)
oreActions.Position = UDim2.fromOffset(7, 34)
oreActions.BackgroundTransparency = 1

local allOreBtn = Instance.new("TextButton", oreActions)
allOreBtn.Size = UDim2.new(0.5, -2, 1, 0)
allOreBtn.BackgroundColor3 = Color3.fromRGB(58, 92, 138)
allOreBtn.Text = "All"
allOreBtn.TextColor3 = Color3.new(1, 1, 1)
allOreBtn.Font = Enum.Font.GothamBold
allOreBtn.TextSize = 11
round(allOreBtn, UDim.new(0, 6))

local clearOreBtn = Instance.new("TextButton", oreActions)
clearOreBtn.Size = UDim2.new(0.5, -2, 1, 0)
clearOreBtn.Position = UDim2.new(0.5, 2, 0, 0)
clearOreBtn.BackgroundColor3 = Color3.fromRGB(80, 56, 62)
clearOreBtn.Text = "Clear"
clearOreBtn.TextColor3 = Color3.new(1, 1, 1)
clearOreBtn.Font = Enum.Font.GothamBold
clearOreBtn.TextSize = 11
round(clearOreBtn, UDim.new(0, 6))

local oreScroll = Instance.new("ScrollingFrame", OreBar)
oreScroll.Size = UDim2.new(1, -14, 1, -70)
oreScroll.Position = UDim2.fromOffset(7, 65)
oreScroll.BackgroundTransparency = 1
oreScroll.ScrollBarThickness = 3
oreScroll.ScrollBarImageColor3 = Color3.fromRGB(95, 110, 145)
oreScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
oreScroll.CanvasSize = UDim2.fromOffset(0, 0)

local oreLayout = Instance.new("UIListLayout", oreScroll)
oreLayout.Padding = UDim.new(0, 4)
oreLayout.SortOrder = Enum.SortOrder.LayoutOrder
Instance.new("UIPadding", oreScroll).PaddingBottom = UDim.new(0, 6)

local oreButtons = {}
local lastScan = 0
local lockedNode, lockedAt, nodeIdx = nil, 0, 1

local orePickerBtn -- forward ref for label updates

local function refreshOreButtonVisuals()
	local count = countSelectedOres()
	for ore, btn in pairs(oreButtons) do
		local active = (count == 0) or (SelectedOres[ore] == true)
		btn.BackgroundColor3 = active and Color3.fromRGB(46, 155, 86) or Color3.fromRGB(42, 45, 56)
		btn.Text = ore .. (count == 0 and " (ALL)" or (SelectedOres[ore] and ": ON" or ": OFF"))
	end
	if orePickerBtn then
		orePickerBtn.Text = count == 0 and "Ores: All (Tap to Filter)" or string.format("Ores: %d Selected", count)
	end
	lastScan = 0
	lockedNode = nil
end

for i, ore in ipairs(ORE_LIST) do
	local key = ore:lower()
	local b = Instance.new("TextButton", oreScroll)
	b.LayoutOrder = i
	b.Size = UDim2.new(1, -4, 0, 28)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	round(b, UDim.new(0, 6))
	oreButtons[key] = b

	b.MouseButton1Click:Connect(function()
		if countSelectedOres() == 0 then
			-- Switching from All to a single-ore filter
			SelectedOres[key] = true
		else
			SelectedOres[key] = not SelectedOres[key]
		end
		refreshOreButtonVisuals()
	end)
end

allOreBtn.MouseButton1Click:Connect(function()
	table.clear(SelectedOres)
	refreshOreButtonVisuals()
end)

clearOreBtn.MouseButton1Click:Connect(function()
	table.clear(SelectedOres)
	SelectedOres["ultimus"] = true
	refreshOreButtonVisuals()
end)

-- // SCANNER // --
local cached, activeTag = {}, "All"
local function scanOres(now, force)
	if not force and (now - lastScan) < Cfg.ScanCD then return cached end
	lastScan = now

	local folder = getOreFolder()
	if not folder then cached = {}; activeTag = "No Folder"; return cached end

	local ultimus, matches = {}, {}
	for _, child in ipairs(folder:GetChildren()) do
		if isNodeAlive(child) and getPivot(child) then
			local lower = child.Name:lower()
			if lower:find("ultimus", 1, true) then
				table.insert(ultimus, child)
			elseif isOreSelected(lower) then
				table.insert(matches, child)
			end
		end
	end

	cached = (#ultimus > 0) and ultimus or matches
	local count = countSelectedOres()
	activeTag = (#ultimus > 0) and "Ultimus!" or (count == 0 and "All" or (count .. " Ores"))
	return cached
end

-- // CONTROLS // --
local mineBtn = makeBtn("Mine: " .. MINES[Cfg.MineIdx], Color3.fromRGB(82, 68, 128))
mineBtn.MouseButton1Click:Connect(function()
	Cfg.MineIdx = (Cfg.MineIdx % #MINES) + 1
	mineBtn.Text = "Mine: " .. MINES[Cfg.MineIdx]
	lastScan = 0
	lockedNode = nil
	nodeIdx = 1
end)

orePickerBtn = makeBtn("Ores: All (Tap to Filter)", Color3.fromRGB(48, 76, 128))
orePickerBtn.MouseButton1Click:Connect(function()
	OreBar.Visible = not OreBar.Visible
end)

local farmBtn = makeBtn("Farm (TP + Mine): OFF", Color3.fromRGB(165, 52, 58))
farmBtn.MouseButton1Click:Connect(function()
	Cfg.Farm = not Cfg.Farm
	farmBtn.Text = "Farm (TP + Mine): " .. (Cfg.Farm and "ON" or "OFF")
	farmBtn.BackgroundColor3 = Cfg.Farm and Color3.fromRGB(46, 155, 86) or Color3.fromRGB(165, 52, 58)
	if not Cfg.Farm then unequipAll() end
end)

local safetyBtn = makeBtn("Safety (Rare+Skip+AFK): ON", Color3.fromRGB(46, 155, 86))
safetyBtn.MouseButton1Click:Connect(function()
	Cfg.Safety = not Cfg.Safety
	safetyBtn.Text = "Safety (Rare+Skip+AFK): " .. (Cfg.Safety and "ON" or "OFF")
	safetyBtn.BackgroundColor3 = Cfg.Safety and Color3.fromRGB(46, 155, 86) or Color3.fromRGB(165, 52, 58)
	lastScan = 0
end)

local cycleBtn = makeBtn("Cycle: " .. CYCLE_MODES[Cfg.CycleIdx], Color3.fromRGB(48, 52, 66))
cycleBtn.MouseButton1Click:Connect(function()
	Cfg.CycleIdx = (Cfg.CycleIdx % #CYCLE_MODES) + 1
	cycleBtn.Text = "Cycle: " .. CYCLE_MODES[Cfg.CycleIdx]
end)

local methodBtn = makeBtn("Pos: " .. TP_METHODS[Cfg.MethodIdx], Color3.fromRGB(48, 52, 66))
methodBtn.MouseButton1Click:Connect(function()
	Cfg.MethodIdx = (Cfg.MethodIdx % #TP_METHODS) + 1
	methodBtn.Text = "Pos: " .. TP_METHODS[Cfg.MethodIdx]
end)

local utilRow = Instance.new("Frame", List)
utilRow.LayoutOrder = nextOrder()
utilRow.Size = UDim2.new(1, -4, 0, 32)
utilRow.BackgroundTransparency = 1

local function makeSmallBtn(text, xScale, wScale, xOff, wOff, color)
	local b = Instance.new("TextButton", utilRow)
	b.Size = UDim2.new(wScale, wOff, 1, 0)
	b.Position = UDim2.new(xScale, xOff, 0, 0)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	round(b, UDim.new(0, 7))
	return b
end

local noclipBtn = makeSmallBtn("Noclip: OFF", 0, 0.38, 0, -2, Color3.fromRGB(165, 52, 58))
noclipBtn.MouseButton1Click:Connect(function()
	Cfg.Noclip = not Cfg.Noclip
	noclipBtn.Text = "Noclip: " .. (Cfg.Noclip and "ON" or "OFF")
	noclipBtn.BackgroundColor3 = Cfg.Noclip and Color3.fromRGB(46, 155, 86) or Color3.fromRGB(165, 52, 58)
end)

local nextBtn = makeSmallBtn("Next", 0.38, 0.31, 2, -4, Color3.fromRGB(58, 92, 138))
nextBtn.MouseButton1Click:Connect(function()
	local list = scanOres(os.clock(), false)
	if #list > 0 then
		nodeIdx = (nodeIdx % #list) + 1
		lockedNode = list[nodeIdx]
		lockedAt = os.clock()
	end
end)

local rescanBtn = makeSmallBtn("Rescan", 0.69, 0.31, 2, -2, Color3.fromRGB(62, 68, 86))
rescanBtn.MouseButton1Click:Connect(function()
	local found = scanOres(os.clock(), true)
	lockedNode = nil
	StatusLabel.Text = string.format("Nodes: %d | %s", #found, activeTag)
end)

addSlider("TP Distance", 1, 100, "TPDist")

refreshOreButtonVisuals()

ToggleBtn.MouseButton1Click:Connect(function()
	Panel.Visible = not Panel.Visible
	if not Panel.Visible then OreBar.Visible = false end
end)

LocalPlayer.Idled:Connect(function()
	if not Cfg.Safety then return end
	pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.zero) end)
end)

-- // MAIN LOOP // --
local lastMine = 0

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local targets = scanOres(now, false)
	local currentNode = nil

	if Cfg.Farm and #targets > 0 then
		if Cfg.Noclip then setNoclip() end

		local mode = CYCLE_MODES[Cfg.CycleIdx]
		local lockValid = lockedNode and table.find(targets, lockedNode) and isNodeAlive(lockedNode)
		local isRare = lockedNode and isRareName(lockedNode.Name:lower())
		local maxHold = isRare and Cfg.RareHold or Cfg.HopCD

		if not lockValid or (mode == "Smart" and (now - lockedAt) >= maxHold) then
			if lockValid and mode == "Smart" and #targets > 1 then
				nodeIdx = (nodeIdx % #targets) + 1
			elseif nodeIdx > #targets then
				nodeIdx = 1
			end
			lockedNode = targets[nodeIdx]
			lockedAt = now
		end

		currentNode = lockedNode
		local pivot = currentNode and getPivot(currentNode)
		local char = LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")

		if pivot and root then
			if hum and hum.Sit then hum.Sit = false end
			local goal = getGoalCFrame(pivot)
			local lookCF = CFrame.lookAt(goal.Position, pivot.Position)
			pcall(function() char:PivotTo(lookCF) end)
			root.CFrame = lookCF
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end

		if (now - lastMine) >= Cfg.MineCD then
			lastMine = now
			local tool = equipPickaxe(now)
			if tool and tool:IsA("Tool") then pcall(function() tool:Activate() end) end
			pcall(function() NetworkRequest:FireServer(5) end)
		end
	else
		lockedNode = nil
	end

	StatusLabel.Text = string.format("Nodes: %d | %s (%s)%s",
		#targets, activeTag, MINES[Cfg.MineIdx],
		currentNode and (" " .. currentNode.Name:sub(1, 12)) or ""
	)
end)
