-- Waseem AEGIS Universal Head Aimbot + Enemy/Bot Location ESP (No Magic Bullet, All Maps)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

local function getUiParent()
	local okUi, ui = pcall(function()
		if type(gethui) == "function" then
			return gethui()
		end
		return nil
	end)
	if okUi and ui then
		return ui
	end

	local okCore, core = pcall(function()
		return game:GetService("CoreGui")
	end)
	if okCore and core then
		return core
	end

	return LocalPlayer:WaitForChild("PlayerGui")
end

local UiParent = getUiParent()

-- ==========================================
-- 1. الإعدادات والحالة (لكل المابات)
-- ==========================================
local AIM_MODES = { "CAMERA", "MOUSE_DELTA" }
local aimModeIndex = 1

local CONFIG = {
	EntityFolders = {
		"Bots", "Enemies", "AI", "Dummies", "NPCs", "Monsters",
		"Targets", "Characters", "Mob", "Units", "Zombies", "Bandits", "Spawned", "Bot"
	},
	ScanInterval = 0.22,
	AimSmoothness = 0.35,
	AimMode = "CAMERA",
}

local State = {
	MenuVisible = true,
	ShowESP = true,
	ShowFOV = true,
	AimbotEnabled = true,
	WallCheckEnabled = true,
	FovRadius = 190,
}

-- ==========================================
-- 2. فحص الفرق، الأعداء والبوتات، والرؤية
-- ==========================================
local TEAM_ATTR_KEYS = { "Team", "Squad", "Faction", "Side", "Alliance", "TeamName", "TeamColor" }

local function normalizeTeamValue(val)
	if val == nil then return nil end
	if typeof(val) == "BrickColor" then
		if val == BrickColor.new("Medium stone grey") then
			return nil
		end
		return string.lower(val.Name)
	end
	if typeof(val) == "Color3" then
		return string.format("%.2f,%.2f,%.2f", val.R, val.G, val.B)
	end
	local s = string.lower(string.gsub(tostring(val), "%s+", ""))
	if s == "" or s == "none" or s == "neutral" or s == "lobby" then
		return nil
	end
	return s
end

local function getMyTeamKey()
	if LocalPlayer.Team then
		return normalizeTeamValue(LocalPlayer.Team.Name)
	end
	if LocalPlayer.TeamColor then
		local tc = normalizeTeamValue(LocalPlayer.TeamColor)
		if tc then
			return tc
		end
	end
	for _, key in ipairs(TEAM_ATTR_KEYS) do
		local v = normalizeTeamValue(LocalPlayer:GetAttribute(key))
		if v then
			return v
		end
	end
	if LocalPlayer.Character then
		for _, key in ipairs(TEAM_ATTR_KEYS) do
			local v = normalizeTeamValue(LocalPlayer.Character:GetAttribute(key))
			if v then
				return v
			end
		end
	end
	return nil
end

local function getModelTeamKey(model)
	if not model then return nil end
	local plr = Players:GetPlayerFromCharacter(model)
	if plr then
		if plr.Team then
			return normalizeTeamValue(plr.Team.Name)
		end
		if plr.TeamColor then
			local tc = normalizeTeamValue(plr.TeamColor)
			if tc then
				return tc
			end
		end
		for _, key in ipairs(TEAM_ATTR_KEYS) do
			local v = normalizeTeamValue(plr:GetAttribute(key))
			if v then
				return v
			end
		end
	end

	for _, key in ipairs(TEAM_ATTR_KEYS) do
		local v = normalizeTeamValue(model:GetAttribute(key))
		if v then
			return v
		end
	end

	local parent = model.Parent
	if parent and parent ~= workspace then
		local pName = string.lower(parent.Name)
		if string.find(pName, "ally", 1, true)
			or string.find(pName, "friend", 1, true)
			or string.find(pName, "mate", 1, true)
			or string.find(pName, "team", 1, true) then
			local myTeam = getMyTeamKey()
			if myTeam and string.find(pName, myTeam, 1, true) then
				return myTeam
			end
			if string.find(pName, "ally", 1, true) or string.find(pName, "friend", 1, true) or string.find(pName, "mate", 1, true) then
				return "__ALLY__"
			end
		end
	end

	return nil
end

local function isTeammateOrSelf(model)
	if not model or model == LocalPlayer.Character then
		return true
	end
	local plr = Players:GetPlayerFromCharacter(model)
	if plr == LocalPlayer then
		return true
	end

	local targetTeam = getModelTeamKey(model)
	if targetTeam == "__ALLY__" then
		return true
	end

	local myTeam = getMyTeamKey()
	if myTeam and targetTeam and myTeam == targetTeam then
		return true
	end

	return false
end

local function getRootPart(model)
	if not model then return nil end
	return model:FindFirstChild("HumanoidRootPart")
		or model:FindFirstChild("UpperTorso")
		or model:FindFirstChild("Torso")
		or model.PrimaryPart
		or model:FindFirstChildWhichIsA("BasePart")
end

local function getHeadPart(model)
	if not model then return nil end
	return model:FindFirstChild("Head")
		or model:FindFirstChild("head")
		or model:FindFirstChild("FakeHead")
		or model:FindFirstChild("HeadHitbox")
		or getRootPart(model)
end

local function getHumanoid(model)
	if not model then return nil end
	return model:FindFirstChildOfClass("Humanoid")
end

local function isValidEnemyTarget(model)
	if not model or not model:IsA("Model") then
		return false
	end
	if isTeammateOrSelf(model) then
		return false
	end

	local hum = getHumanoid(model)
	local head = model:FindFirstChild("Head") or model:FindFirstChild("head") or model:FindFirstChild("FakeHead")
	local root = getRootPart(model)

	if hum then
		if hum.Health <= 0 then
			return false
		end
		return (head ~= nil) or (root ~= nil)
	end

	return (head ~= nil) or (root ~= nil)
end

local function isVisibleToPlayer(targetPart, targetModel)
	local cam = workspace.CurrentCamera
	if not cam or not targetPart or not targetModel then
		return false
	end

	if not State.WallCheckEnabled then
		return true
	end

	local origin = cam.CFrame.Position
	local delta = targetPart.Position - origin
	local dist = delta.Magnitude
	if dist <= 0.5 then
		return true
	end

	local ignoreList = {}
	if LocalPlayer.Character then
		table.insert(ignoreList, LocalPlayer.Character)
	end

	for _ = 1, 6 do
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignoreList
		params.IgnoreWater = true

		local ok, result = pcall(function()
			return workspace:Raycast(origin, delta.Unit * dist, params)
		end)

		if not ok or not result then
			return true
		end

		local hit = result.Instance
		if hit and hit:IsDescendantOf(targetModel) then
			return true
		end

		if hit and (not hit.CanCollide or hit.Transparency >= 0.85) then
			table.insert(ignoreList, hit)
		else
			return false
		end
	end

	return false
end

-- ==========================================
-- 3. واجهة المستخدم (Aimbot + كشف أماكن الأعداء/البوتات)
-- ==========================================
pcall(function()
	local oldGui = UiParent:FindFirstChild("WaseemAegisUniversalGui")
	if oldGui then
		oldGui:Destroy()
	end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "WaseemAegisUniversalGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = UiParent

local EspLayer = Instance.new("Frame")
EspLayer.Name = "EspLayer"
EspLayer.Size = UDim2.fromScale(1, 1)
EspLayer.BackgroundTransparency = 1
EspLayer.ZIndex = 2
EspLayer.Parent = ScreenGui

local FovCircle = Instance.new("Frame")
FovCircle.Name = "FovCircle"
FovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FovCircle.Position = UDim2.fromScale(0.5, 0.5)
FovCircle.Size = UDim2.fromOffset(State.FovRadius * 2, State.FovRadius * 2)
FovCircle.BackgroundTransparency = 1
FovCircle.Visible = State.ShowFOV
FovCircle.ZIndex = 3
FovCircle.Parent = ScreenGui

Instance.new("UICorner", FovCircle).CornerRadius = UDim.new(1, 0)
local FovStroke = Instance.new("UIStroke", FovCircle)
FovStroke.Thickness = 1.6
FovStroke.Color = Color3.fromRGB(0, 255, 185)
FovStroke.Transparency = 0.2

local ReopenBtn = Instance.new("TextButton")
ReopenBtn.Name = "ReopenBtn"
ReopenBtn.Size = UDim2.fromOffset(102, 34)
ReopenBtn.Position = UDim2.fromOffset(36, 95)
ReopenBtn.BackgroundColor3 = Color3.fromRGB(15, 20, 30)
ReopenBtn.TextColor3 = Color3.fromRGB(0, 235, 175)
ReopenBtn.Text = "إظهار AEGIS"
ReopenBtn.Font = Enum.Font.GothamBold
ReopenBtn.TextSize = 12.5
ReopenBtn.Active = true
ReopenBtn.Draggable = true
ReopenBtn.Visible = not State.MenuVisible
ReopenBtn.ZIndex = 10
ReopenBtn.Parent = ScreenGui
Instance.new("UICorner", ReopenBtn).CornerRadius = UDim.new(0, 8)
local rStroke = Instance.new("UIStroke", ReopenBtn)
rStroke.Color = Color3.fromRGB(0, 229, 168)
rStroke.Thickness = 1.2

local MenuFrame = Instance.new("Frame")
MenuFrame.Name = "MenuFrame"
MenuFrame.Size = UDim2.fromOffset(345, 415)
MenuFrame.Position = UDim2.fromOffset(36, 72)
MenuFrame.BackgroundColor3 = Color3.fromRGB(14, 18, 27)
MenuFrame.BorderSizePixel = 0
MenuFrame.Active = true
MenuFrame.Draggable = true
MenuFrame.Visible = State.MenuVisible
MenuFrame.ZIndex = 8
MenuFrame.Parent = ScreenGui

Instance.new("UICorner", MenuFrame).CornerRadius = UDim.new(0, 11)
local mStroke = Instance.new("UIStroke", MenuFrame)
mStroke.Color = Color3.fromRGB(0, 229, 168)
mStroke.Thickness = 1.3

local pad = Instance.new("UIPadding", MenuFrame)
pad.PaddingTop = UDim.new(0, 10)
pad.PaddingBottom = UDim.new(0, 10)
pad.PaddingLeft = UDim.new(0, 10)
pad.PaddingRight = UDim.new(0, 10)

local list = Instance.new("UIListLayout", MenuFrame)
list.Padding = UDim.new(0, 6)
list.SortOrder = Enum.SortOrder.LayoutOrder

local HeaderBar = Instance.new("Frame")
HeaderBar.Size = UDim2.new(1, 0, 0, 24)
HeaderBar.BackgroundTransparency = 1
HeaderBar.LayoutOrder = 1
HeaderBar.Parent = MenuFrame

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(1, -40, 1, 0)
TitleLbl.Position = UDim2.new(0, 0, 0, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "AEGIS UNIVERSAL AIM + ESP"
TitleLbl.TextColor3 = Color3.fromRGB(0, 235, 175)
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 12.5
TitleLbl.TextXAlignment = Enum.TextXAlignment.Right
TitleLbl.Parent = HeaderBar

local HideBtn = Instance.new("TextButton")
HideBtn.Size = UDim2.fromOffset(32, 22)
HideBtn.Position = UDim2.new(1, -32, 0, 1)
HideBtn.BackgroundColor3 = Color3.fromRGB(36, 44, 64)
HideBtn.TextColor3 = Color3.fromRGB(245, 250, 255)
HideBtn.Text = "—"
HideBtn.Font = Enum.Font.GothamBold
HideBtn.TextSize = 14
HideBtn.Parent = HeaderBar
Instance.new("UICorner", HideBtn).CornerRadius = UDim.new(0, 6)

local function setMenuVisible(vis)
	State.MenuVisible = vis
	MenuFrame.Visible = vis
	ReopenBtn.Visible = not vis
end

HideBtn.MouseButton1Click:Connect(function()
	setMenuVisible(false)
end)

ReopenBtn.MouseButton1Click:Connect(function()
	setMenuVisible(true)
end)

local function addLabel(txt, order, col)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, 18)
	l.BackgroundTransparency = 1
	l.Text = txt
	l.TextColor3 = col or Color3.fromRGB(235, 242, 250)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 11.5
	l.TextXAlignment = Enum.TextXAlignment.Right
	l.LayoutOrder = order
	l.Parent = MenuFrame
	return l
end

local function addToggle(name, initial, order, cb)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 28)
	b.Font = Enum.Font.GothamSemibold
	b.TextSize = 11.8
	b.LayoutOrder = order
	b.Parent = MenuFrame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)

	local val = initial
	local function paint()
		b.Text = (val and "[مفعل] " or "[معطل] ") .. name
		b.BackgroundColor3 = val and Color3.fromRGB(0, 178, 128) or Color3.fromRGB(32, 40, 56)
		b.TextColor3 = val and Color3.fromRGB(8, 14, 20) or Color3.fromRGB(225, 232, 244)
	end
	paint()

	b.MouseButton1Click:Connect(function()
		val = not val
		paint()
		cb(val)
	end)
	return b
end

local function addSlider(labelPrefix, minVal, maxVal, initialVal, isFloat, order, onChanged)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(1, 0, 0, 39)
	holder.BackgroundColor3 = Color3.fromRGB(23, 29, 42)
	holder.LayoutOrder = order
	holder.Parent = MenuFrame
	Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 7)

	local function fmt(v)
		if isFloat then
			return string.format("%s: %.2f", labelPrefix, v)
		end
		return string.format("%s: %d", labelPrefix, math.floor(v + 0.5))
	end

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -14, 0, 17)
	lbl.Position = UDim2.fromOffset(7, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = fmt(initialVal)
	lbl.TextColor3 = Color3.fromRGB(220, 240, 255)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11.5
	lbl.TextXAlignment = Enum.TextXAlignment.Right
	lbl.Parent = holder

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -20, 0, 6)
	track.Position = UDim2.fromOffset(10, 24)
	track.BackgroundColor3 = Color3.fromRGB(48, 58, 80)
	track.Parent = holder
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local fill = Instance.new("Frame")
	local initRatio = math.clamp((initialVal - minVal) / (maxVal - minVal), 0, 1)
	fill.Size = UDim2.new(initRatio, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(0, 229, 168)
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(12, 12)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.new(initRatio, 0, 0.5, 0)
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.Parent = track
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local dragging = false

	local function applyInputX(inputX)
		local absPos = track.AbsolutePosition.X
		local absSize = math.max(track.AbsoluteSize.X, 1)
		local alpha = math.clamp((inputX - absPos) / absSize, 0, 1)
		local raw = minVal + (maxVal - minVal) * alpha
		local finalVal = isFloat and (math.floor(raw * 100 + 0.5) / 100) or math.floor(raw + 0.5)
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		lbl.Text = fmt(finalVal)
		onChanged(finalVal)
	end

	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			applyInputX(input.Position.X)
		end
	end)

	knob.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			applyInputX(input.Position.X)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

local ScanCountLbl = addLabel("أعداء وبوتات متاحون: 0", 2, Color3.fromRGB(255, 215, 90))
local TargetStatusLbl = addLabel("الهدف المقفل: لا يوجد", 3, Color3.fromRGB(140, 215, 255))

addToggle("Aimbot على الرأس (داخل FOV)", State.AimbotEnabled, 4, function(v)
	State.AimbotEnabled = v
end)

addToggle("كشف أماكن الأعداء والبوتات (ESP)", State.ShowESP, 5, function(v)
	State.ShowESP = v
end)

addToggle("فحص الجدران (منع وراء الحيطان)", State.WallCheckEnabled, 6, function(v)
	State.WallCheckEnabled = v
end)

addToggle("إظهار دائرة FOV", State.ShowFOV, 7, function(v)
	State.ShowFOV = v
end)

local AimModeBtn = Instance.new("TextButton")
AimModeBtn.Size = UDim2.new(1, 0, 0, 28)
AimModeBtn.BackgroundColor3 = Color3.fromRGB(34, 48, 76)
AimModeBtn.TextColor3 = Color3.fromRGB(170, 238, 255)
AimModeBtn.Font = Enum.Font.GothamBold
AimModeBtn.TextSize = 11.5
AimModeBtn.LayoutOrder = 8
AimModeBtn.Parent = MenuFrame
Instance.new("UICorner", AimModeBtn).CornerRadius = UDim.new(0, 6)

local function refreshAimModeBtn()
	local mode = AIM_MODES[aimModeIndex]
	CONFIG.AimMode = mode
	AimModeBtn.Text = "أسلوب Aimbot: " .. (mode == "CAMERA" and "كاميرا (Camera)" or "ماوس (Mouse)")
end
refreshAimModeBtn()

AimModeBtn.MouseButton1Click:Connect(function()
	aimModeIndex += 1
	if aimModeIndex > #AIM_MODES then
		aimModeIndex = 1
	end
	refreshAimModeBtn()
end)

addSlider("قوة Aimbot", 0.10, 0.90, CONFIG.AimSmoothness, true, 9, function(v)
	CONFIG.AimSmoothness = v
end)

addSlider("حجم دائرة FOV", 40, 420, State.FovRadius, false, 10, function(v)
	State.FovRadius = v
	FovCircle.Size = UDim2.fromOffset(v * 2, v * 2)
end)

-- ==========================================
-- 4. كشف أماكن الأعداء والبوتات (ESP)
-- ==========================================
local Entities = {}

local function createEspWidget(model)
	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "LocationEspItem"
	rootFrame.BackgroundTransparency = 1
	rootFrame.Visible = false
	rootFrame.ZIndex = 2
	rootFrame.Parent = EspLayer

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundColor3 = Color3.fromRGB(255, 65, 100)
	box.BackgroundTransparency = 0.94
	box.ZIndex = 2
	box.Parent = rootFrame
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)

	local stroke = Instance.new("UIStroke", box)
	stroke.Thickness = 1.4
	stroke.Color = Color3.fromRGB(255, 65, 100)

	local infoLbl = Instance.new("TextLabel")
	infoLbl.Name = "InfoLbl"
	infoLbl.Size = UDim2.new(1.8, 0, 0, 17)
	infoLbl.AnchorPoint = Vector2.new(0.5, 1)
	infoLbl.Position = UDim2.new(0.5, 0, 0, -2)
	infoLbl.BackgroundTransparency = 1
	infoLbl.Font = Enum.Font.GothamBold
	infoLbl.TextSize = 11
	infoLbl.TextStrokeTransparency = 0.25
	infoLbl.TextColor3 = Color3.fromRGB(255, 240, 245)
	infoLbl.Text = model.Name
	infoLbl.ZIndex = 3
	infoLbl.Parent = rootFrame

	return {
		rootFrame = rootFrame,
		box = box,
		stroke = stroke,
		infoLbl = infoLbl,
	}
end

local function removeEntity(model)
	local rec = Entities[model]
	if not rec then
		return
	end
	if rec.ui and rec.ui.rootFrame then
		rec.ui.rootFrame:Destroy()
	end
	Entities[model] = nil
end

local function collectEnemies()
	local listModels = {}
	local seen = {}

	local function pushEnemy(m)
		if m and not seen[m] and isValidEnemyTarget(m) then
			seen[m] = true
			table.insert(listModels, m)
		end
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			pushEnemy(plr.Character)
		end
	end

	for _, folderName in ipairs(CONFIG.EntityFolders) do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			for _, child in ipairs(folder:GetChildren()) do
				if child:IsA("Model") then
					pushEnemy(child)
				else
					for _, sub in ipairs(child:GetChildren()) do
						if sub:IsA("Model") then
							pushEnemy(sub)
						end
					end
				end
			end
		end
	end

	for _, child in ipairs(workspace:GetChildren()) do
		if child:IsA("Model") then
			pushEnemy(child)
		end
	end

	return listModels
end

local function renderLocationEsp(rec, isLocked)
	local ui = rec.ui
	local model = rec.model
	local root = getRootPart(model)
	local head = getHeadPart(model)
	local cam = workspace.CurrentCamera

	if not root or not cam or not isValidEnemyTarget(model) then
		removeEntity(model)
		return
	end

	if not State.ShowESP then
		ui.rootFrame.Visible = false
		return
	end

	local topPos = (head and head.Position or root.Position) + Vector3.new(0, 0.9, 0)
	local bottomPos = root.Position - Vector3.new(0, 2.9, 0)

	local topScreen, topVis = cam:WorldToViewportPoint(topPos)
	local botScreen, botVis = cam:WorldToViewportPoint(bottomPos)

	if not topVis and not botVis then
		ui.rootFrame.Visible = false
		return
	end

	local height = math.max(math.abs(botScreen.Y - topScreen.Y), 16)
	local width = math.clamp(height * 0.56, 14, 220)
	local centerX = (topScreen.X + botScreen.X) * 0.5
	local topY = math.min(topScreen.Y, botScreen.Y)

	local col = isLocked and Color3.fromRGB(0, 255, 255) or Color3.fromRGB(255, 65, 100)
	local distStuds = math.floor((cam.CFrame.Position - root.Position).Magnitude)

	ui.rootFrame.Visible = true
	ui.rootFrame.Position = UDim2.fromOffset(centerX - width * 0.5, topY)
	ui.rootFrame.Size = UDim2.fromOffset(width, height)
	ui.stroke.Color = col
	ui.stroke.Thickness = isLocked and 1.8 or 1.35
	ui.box.BackgroundColor3 = col
	ui.infoLbl.Text = string.format("%s • %dm", model.Name, distStuds)
	ui.infoLbl.TextColor3 = col
end

-- ==========================================
-- 5. فحص دوري + Head Aimbot لكل المابات
-- ==========================================
task.spawn(function()
	while true do
		local enemies = collectEnemies()
		local activeSet = {}

		for _, model in ipairs(enemies) do
			activeSet[model] = true
			if not Entities[model] then
				Entities[model] = {
					model = model,
					ui = createEspWidget(model),
				}
			end
		end

		for m in pairs(Entities) do
			if not activeSet[m] then
				removeEntity(m)
			end
		end

		ScanCountLbl.Text = string.format("أعداء وبوتات متاحون: %d", #enemies)
		task.wait(CONFIG.ScanInterval)
	end
end)

RunService:BindToRenderStep("WaseemAegisUniversalLoop", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	local clampedDt = math.clamp(dt or (1 / 60), 0.001, 0.033)
	FovCircle.Size = UDim2.fromOffset(State.FovRadius * 2, State.FovRadius * 2)
	FovCircle.Visible = State.ShowFOV
	local center = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)

	local bestDist = State.FovRadius
	local bestPart = nil
	local bestModel = nil

	for model, rec in pairs(Entities) do
		local head = getHeadPart(model)
		if head then
			local screenPt, vis = cam:WorldToViewportPoint(head.Position)
			if vis and screenPt.Z > 0 then
				local screenDist = (Vector2.new(screenPt.X, screenPt.Y) - center).Magnitude
				if screenDist <= bestDist and isVisibleToPlayer(head, model) then
					bestDist = screenDist
					bestPart = head
					bestModel = model
				end
			end
		end
		renderLocationEsp(rec, false)
	end

	if bestModel and Entities[bestModel] then
		renderLocationEsp(Entities[bestModel], true)
		TargetStatusLbl.Text = "الهدف المقفل: " .. bestModel.Name
	else
		TargetStatusLbl.Text = "الهدف المقفل: لا يوجد"
	end

	local aimActive = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)

	if State.AimbotEnabled and bestPart and aimActive then
		local alpha = 1 - math.exp(-28 * CONFIG.AimSmoothness * clampedDt * 60)
		alpha = math.clamp(alpha, 0.12, 0.95)

		if CONFIG.AimMode == "CAMERA" then
			local currentPos = cam.CFrame.Position
			local targetLook = CFrame.lookAt(currentPos, bestPart.Position)
			cam.CFrame = cam.CFrame:Lerp(targetLook, alpha)
		else
			local screenPt, vis = cam:WorldToViewportPoint(bestPart.Position)
			if vis then
				local offset = Vector2.new(screenPt.X - center.X, screenPt.Y - center.Y)
				local movedByMouse = false
				pcall(function()
					if type(mousemoverel) == "function" then
						mousemoverel(offset.X * math.clamp(CONFIG.AimSmoothness * 1.1, 0.15, 0.85), offset.Y * math.clamp(CONFIG.AimSmoothness * 1.1, 0.15, 0.85))
						movedByMouse = true
					end
				end)
				if not movedByMouse then
					local currentPos = cam.CFrame.Position
					local targetLook = CFrame.lookAt(currentPos, bestPart.Position)
					cam.CFrame = cam.CFrame:Lerp(targetLook, alpha)
				end
			end
		end
	end
end)
