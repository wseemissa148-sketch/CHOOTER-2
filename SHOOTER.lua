-- Waseem AEGIS Universal Smart ESP & Adaptive Aimbot (Auto Game/Map Profile + All Games)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")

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
-- 1. قراءة اللعبة والماب وتحديد سلوك Aimbot
-- ==========================================
local function detectGameAndMapProfile()
	local gameTitle = "Roblox Game"
	pcall(function()
		local info = MarketplaceService:GetProductInfoAsync(game.PlaceId)
		if info and info.Name then
			gameTitle = tostring(info.Name)
		end
	end)

	local foundFolders = {}
	local candidateFolderNames = {
		"Bots", "Enemies", "AI", "Dummies", "NPCs", "Monsters",
		"Targets", "Characters", "Mob", "Units", "Zombies", "Bandits"
	}

	for _, name in ipairs(candidateFolderNames) do
		local obj = workspace:FindFirstChild(name)
		if obj then
			table.insert(foundFolders, name)
		end
	end

	local hasTeams = false
	pcall(function()
		local teamsService = game:GetService("Teams")
		if #teamsService:GetTeams() > 0 then
			hasTeams = true
		end
	end)

	local humanoidModelsCount = 0
	for _, child in ipairs(workspace:GetChildren()) do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			humanoidModelsCount += 1
		end
	end

	local mapType = "General / PvP"
	local suggestedSmoothness = 0.16
	local suggestedAimMode = "CAMERA" -- "CAMERA" | "MOUSE_DELTA"

	if #foundFolders > 0 or humanoidModelsCount >= 4 then
		mapType = "Arena / Bots & Entities"
		suggestedSmoothness = 0.18
	elseif hasTeams then
		mapType = "Team Shooter / Objective"
		suggestedSmoothness = 0.14
	end

	-- ضبط خاص في حال كان نوع الكاميرا Scriptable أو شوترات تعتمد على مؤشر/حركة الماوس
	local cam = workspace.CurrentCamera
	if cam and cam.CameraType == Enum.CameraType.Scriptable then
		suggestedAimMode = "MOUSE_DELTA"
		suggestedSmoothness = 0.22
	end

	return {
		Title = gameTitle,
		MapType = mapType,
		Folders = #foundFolders > 0 and foundFolders or candidateFolderNames,
		HasTeams = hasTeams,
		Smoothness = suggestedSmoothness,
		AimMode = suggestedAimMode,
	}
end

local Profile = detectGameAndMapProfile()

-- ==========================================
-- 2. الإعدادات والحالة
-- ==========================================
local CONFIG = {
	EntityFolders = Profile.Folders,
	ScanInterval = 0.25,
	AimSmoothness = Profile.Smoothness,
	AimMode = Profile.AimMode, -- "CAMERA" أو "MOUSE_DELTA"
}

local ESP_MODES = { "TACTICAL", "CLEAN", "HEAD_ONLY" }
local AIM_MODES = { "CAMERA", "MOUSE_DELTA" }
local aimModeIndex = (Profile.AimMode == "MOUSE_DELTA") and 2 or 1

local State = {
	MenuVisible = true,
	ShowESP = true,
	EspModeIndex = 1,
	ShowFOV = true,
	EnemiesOnly = true,
	AimbotEnabled = true,
	AimHeadOnly = true,
	FovRadius = 170,
}

-- ==========================================
-- 3. أدوات الكيانات وفحص الرؤية (Visibility Check)
-- ==========================================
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
	return model:FindFirstChild("Head") or getRootPart(model)
end

local function getHumanoid(model)
	if not model then return nil end
	return model:FindFirstChildOfClass("Humanoid")
end

local function isTeammate(model)
	local plr = Players:GetPlayerFromCharacter(model)
	if plr then
		if plr == LocalPlayer then
			return true
		end
		if LocalPlayer.Team and plr.Team then
			return LocalPlayer.Team == plr.Team
		end
		if LocalPlayer.TeamColor ~= BrickColor.new("Medium stone grey") and plr.TeamColor == LocalPlayer.TeamColor then
			return true
		end
	end

	local myTeamAttr = LocalPlayer:GetAttribute("Team")
	local targetTeamAttr = model:GetAttribute("Team")
	if myTeamAttr ~= nil and targetTeamAttr ~= nil then
		return tostring(myTeamAttr) == tostring(targetTeamAttr)
	end

	local myGroup = LocalPlayer:GetAttribute("Group") or LocalPlayer:GetAttribute("Faction") or LocalPlayer:GetAttribute("Side")
	local targetGroup = model:GetAttribute("Group") or model:GetAttribute("Faction") or model:GetAttribute("Side")
	if myGroup ~= nil and targetGroup ~= nil then
		return tostring(myGroup) == tostring(targetGroup)
	end

	return false
end

local function isValidEntityModel(model)
	if not model or not model:IsA("Model") or model == LocalPlayer.Character then
		return false
	end
	local hum = getHumanoid(model)
	local root = getRootPart(model)
	if hum then
		if hum.Health <= 0 then
			return false
		end
	elseif not root then
		return false
	end
	return root ~= nil
end

local function isPartVisible(targetPart, targetModel)
	local cam = workspace.CurrentCamera
	if not cam or not targetPart then
		return false
	end

	local origin = cam.CFrame.Position
	local delta = targetPart.Position - origin
	local dist = delta.Magnitude
	if dist <= 0.5 then
		return true
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignoreList = {}
	if LocalPlayer.Character then
		table.insert(ignoreList, LocalPlayer.Character)
	end
	params.FilterDescendantsInstances = ignoreList
	params.IgnoreWater = true

	local ok, result = pcall(function()
		return workspace:Raycast(origin, delta.Unit * dist, params)
	end)

	if not ok then
		return true
	end
	if not result then
		return true
	end
	if result.Instance and result.Instance:IsDescendantOf(targetModel) then
		return true
	end
	return false
end

-- ==========================================
-- 4. واجهة المستخدم + معلومات اللعبة والماب + سلايدرات
-- ==========================================
pcall(function()
	local oldGui = UiParent:FindFirstChild("WaseemAegisSmartGui")
	if oldGui then
		oldGui:Destroy()
	end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "WaseemAegisSmartGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = UiParent

local EspLayer = Instance.new("Frame")
EspLayer.Name = "EspLayer"
EspLayer.Size = UDim2.fromScale(1, 1)
EspLayer.BackgroundTransparency = 1
EspLayer.Parent = ScreenGui

local FovCircle = Instance.new("Frame")
FovCircle.Name = "FovCircle"
FovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FovCircle.Position = UDim2.fromScale(0.5, 0.5)
FovCircle.Size = UDim2.fromOffset(State.FovRadius * 2, State.FovRadius * 2)
FovCircle.BackgroundTransparency = 1
FovCircle.Visible = State.ShowFOV
FovCircle.Parent = ScreenGui

Instance.new("UICorner", FovCircle).CornerRadius = UDim.new(1, 0)
local FovStroke = Instance.new("UIStroke", FovCircle)
FovStroke.Thickness = 1.5
FovStroke.Color = Color3.fromRGB(0, 255, 185)
FovStroke.Transparency = 0.25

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
ReopenBtn.Parent = ScreenGui
Instance.new("UICorner", ReopenBtn).CornerRadius = UDim.new(0, 8)
local rStroke = Instance.new("UIStroke", ReopenBtn)
rStroke.Color = Color3.fromRGB(0, 229, 168)
rStroke.Thickness = 1.2

local MenuFrame = Instance.new("Frame")
MenuFrame.Name = "MenuFrame"
MenuFrame.Size = UDim2.fromOffset(345, 515)
MenuFrame.Position = UDim2.fromOffset(36, 85)
MenuFrame.BackgroundColor3 = Color3.fromRGB(14, 18, 27)
MenuFrame.BorderSizePixel = 0
MenuFrame.Active = true
MenuFrame.Draggable = true
MenuFrame.Visible = State.MenuVisible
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
HeaderBar.Size = UDim2.new(1, 0, 0, 26)
HeaderBar.BackgroundTransparency = 1
HeaderBar.LayoutOrder = 1
HeaderBar.Parent = MenuFrame

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(1, -40, 1, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "AEGIS SMART DETECTOR"
TitleLbl.TextColor3 = Color3.fromRGB(0, 235, 175)
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 13.5
TitleLbl.TextXAlignment = Enum.TextXAlignment.Right
TitleLbl.Parent = HeaderBar

local HideBtn = Instance.new("TextButton")
HideBtn.Size = UDim2.fromOffset(32, 24)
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
	l.Size = UDim2.new(1, 0, 0, 19)
	l.BackgroundTransparency = 1
	l.Text = txt
	l.TextColor3 = col or Color3.fromRGB(235, 242, 250)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 11.8
	l.TextXAlignment = Enum.TextXAlignment.Right
	l.LayoutOrder = order
	l.Parent = MenuFrame
	return l
end

local function addToggle(name, initial, order, cb)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 30)
	b.Font = Enum.Font.GothamSemibold
	b.TextSize = 12.5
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
	holder.Size = UDim2.new(1, 0, 0, 42)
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
	lbl.Size = UDim2.new(1, -14, 0, 19)
	lbl.Position = UDim2.fromOffset(7, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = fmt(initialVal)
	lbl.TextColor3 = Color3.fromRGB(220, 240, 255)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11.8
	lbl.TextXAlignment = Enum.TextXAlignment.Right
	lbl.Parent = holder

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -20, 0, 7)
	track.Position = UDim2.fromOffset(10, 26)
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
	knob.Size = UDim2.fromOffset(13, 13)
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

addLabel("اللعبة: " .. Profile.Title, 2, Color3.fromRGB(165, 240, 210))
addLabel("الماب: " .. Profile.MapType, 3, Color3.fromRGB(160, 210, 255))
local ScanCountLbl = addLabel("المكتشف: 0", 4, Color3.fromRGB(255, 215, 90))
local TargetStatusLbl = addLabel("الهدف المكشوف: لا يوجد", 5, Color3.fromRGB(140, 215, 255))

addToggle("Aimbot سلس (مكشوف فقط)", State.AimbotEnabled, 6, function(v)
	State.AimbotEnabled = v
end)

local AimModeBtn = Instance.new("TextButton")
AimModeBtn.Size = UDim2.new(1, 0, 0, 30)
AimModeBtn.BackgroundColor3 = Color3.fromRGB(34, 48, 76)
AimModeBtn.TextColor3 = Color3.fromRGB(170, 238, 255)
AimModeBtn.Font = Enum.Font.GothamBold
AimModeBtn.TextSize = 12
AimModeBtn.LayoutOrder = 7
AimModeBtn.Parent = MenuFrame
Instance.new("UICorner", AimModeBtn).CornerRadius = UDim.new(0, 6)

local function refreshAimModeBtn()
	local mode = AIM_MODES[aimModeIndex]
	CONFIG.AimMode = mode
	AimModeBtn.Text = "أسلوب Aimbot: " .. (mode == "CAMERA" and "كاميرا مباشرة (Camera)" or "حركة ماوس مرنة (Mouse)")
end
refreshAimModeBtn()

AimModeBtn.MouseButton1Click:Connect(function()
	aimModeIndex += 1
	if aimModeIndex > #AIM_MODES then
		aimModeIndex = 1
	end
	refreshAimModeBtn()
end)

addToggle("استهداف الرأس (Head)", State.AimHeadOnly, 8, function(v)
	State.AimHeadOnly = v
end)

addToggle("تجاهل الأصحاب (أعداء فقط)", State.EnemiesOnly, 9, function(v)
	State.EnemiesOnly = v
end)

addToggle("تفعيل الكشف (ESP)", State.ShowESP, 10, function(v)
	State.ShowESP = v
end)

local ModeBtn = Instance.new("TextButton")
ModeBtn.Size = UDim2.new(1, 0, 0, 30)
ModeBtn.BackgroundColor3 = Color3.fromRGB(34, 46, 72)
ModeBtn.TextColor3 = Color3.fromRGB(165, 235, 255)
ModeBtn.Font = Enum.Font.GothamBold
ModeBtn.TextSize = 12
ModeBtn.LayoutOrder = 11
ModeBtn.Parent = MenuFrame
Instance.new("UICorner", ModeBtn).CornerRadius = UDim.new(0, 6)

local function refreshModeBtn()
	local m = ESP_MODES[State.EspModeIndex]
	local names = {
		TACTICAL = "تكتيكي (إطار + صحة + رأس)",
		CLEAN = "نظيف (إطار رفيع واسم فقط)",
		HEAD_ONLY = "مؤشر الرأس فقط (Head Dot)",
	}
	ModeBtn.Text = "نمط الكشف: " .. (names[m] or m)
end
refreshModeBtn()

ModeBtn.MouseButton1Click:Connect(function()
	State.EspModeIndex += 1
	if State.EspModeIndex > #ESP_MODES then
		State.EspModeIndex = 1
	end
	refreshModeBtn()
end)

addSlider("نعومة Aimbot", 0.05, 0.50, CONFIG.AimSmoothness, true, 12, function(v)
	CONFIG.AimSmoothness = v
end)

addSlider("حجم دائرة FOV", 50, 420, State.FovRadius, false, 13, function(v)
	State.FovRadius = v
	FovCircle.Size = UDim2.fromOffset(v * 2, v * 2)
end)

-- ==========================================
-- 5. نظام الكشف (ESP) المحسّن
-- ==========================================
local Entities = {}

local function createEspWidget(model)
	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "EspItem"
	rootFrame.BackgroundTransparency = 1
	rootFrame.Visible = false
	rootFrame.Parent = EspLayer

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundColor3 = Color3.fromRGB(255, 60, 95)
	box.BackgroundTransparency = 0.94
	box.Parent = rootFrame
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 5)

	local boxStroke = Instance.new("UIStroke", box)
	boxStroke.Name = "Stroke"
	boxStroke.Thickness = 1.4
	boxStroke.Transparency = 0.12

	local hpBack = Instance.new("Frame")
	hpBack.Name = "HpBack"
	hpBack.Size = UDim2.new(0, 4, 1, 0)
	hpBack.Position = UDim2.new(0, -7, 0, 0)
	hpBack.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	hpBack.BorderSizePixel = 0
	hpBack.Parent = rootFrame
	Instance.new("UICorner", hpBack).CornerRadius = UDim.new(1, 0)

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HpFill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.Position = UDim2.fromScale(0, 0)
	hpFill.BackgroundColor3 = Color3.fromRGB(50, 235, 120)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBack
	Instance.new("UICorner", hpFill).CornerRadius = UDim.new(1, 0)

	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 1)
	badge.Position = UDim2.new(0.5, 0, 0, -4)
	badge.Size = UDim2.fromOffset(140, 18)
	badge.BackgroundColor3 = Color3.fromRGB(13, 17, 25)
	badge.BackgroundTransparency = 0.25
	badge.Parent = rootFrame
	Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 4)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLbl"
	nameLbl.Size = UDim2.fromScale(1, 1)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 10.5
	nameLbl.TextStrokeTransparency = 0.35
	nameLbl.Text = model.Name
	nameLbl.Parent = badge

	local headDot = Instance.new("Frame")
	headDot.Name = "HeadDot"
	headDot.Size = UDim2.fromOffset(7, 7)
	headDot.AnchorPoint = Vector2.new(0.5, 0.5)
	headDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	headDot.Parent = EspLayer
	headDot.Visible = false
	Instance.new("UICorner", headDot).CornerRadius = UDim.new(1, 0)

	return {
		rootFrame = rootFrame,
		box = box,
		stroke = boxStroke,
		hpBack = hpBack,
		hpFill = hpFill,
		badge = badge,
		nameLbl = nameLbl,
		headDot = headDot,
	}
end

local function removeEntity(model)
	local rec = Entities[model]
	if not rec then
		return
	end
	if rec.ui then
		if rec.ui.rootFrame then rec.ui.rootFrame:Destroy() end
		if rec.ui.headDot then rec.ui.headDot:Destroy() end
	end
	Entities[model] = nil
end

local function collectAllEntities()
	local listModels = {}
	local seen = {}

	local function pushModel(m)
		if m and not seen[m] and isValidEntityModel(m) then
			seen[m] = true
			table.insert(listModels, m)
		end
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		pushModel(plr.Character)
	end

	for _, folderName in ipairs(CONFIG.EntityFolders) do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			for _, child in ipairs(folder:GetChildren()) do
				if child:IsA("Model") then
					pushModel(child)
				end
			end
		end
	end

	for _, child in ipairs(workspace:GetChildren()) do
		if child:IsA("Model") and not seen[child] then
			if child:FindFirstChildOfClass("Humanoid") then
				pushModel(child)
			end
		end
	end

	return listModels
end

local function getAimPart(model)
	local head = getHeadPart(model)
	local root = getRootPart(model)
	if State.AimHeadOnly then
		return head or root
	end
	return root or head
end

local function renderEntityEsp(rec, isLocked, visibleOnScreen)
	local ui = rec.ui
	local model = rec.model
	local root = getRootPart(model)
	local head = getHeadPart(model)
	local hum = getHumanoid(model)
	local cam = workspace.CurrentCamera

	if not root or not cam or not isValidEntityModel(model) then
		removeEntity(model)
		return
	end

	local show = State.ShowESP and visibleOnScreen and ((not State.EnemiesOnly) or (not rec.friend))
	if not show then
		ui.rootFrame.Visible = false
		ui.headDot.Visible = false
		return
	end

	local topPos = (head and head.Position or root.Position) + Vector3.new(0, 0.9, 0)
	local bottomPos = root.Position - Vector3.new(0, 2.9, 0)

	local topScreen, topVis = cam:WorldToViewportPoint(topPos)
	local botScreen, botVis = cam:WorldToViewportPoint(bottomPos)

	if not topVis and not botVis then
		ui.rootFrame.Visible = false
		ui.headDot.Visible = false
		return
	end

	local height = math.max(math.abs(botScreen.Y - topScreen.Y), 16)
	local width = math.clamp(height * 0.56, 14, 220)
	local centerX = (topScreen.X + botScreen.X) * 0.5
	local topY = math.min(topScreen.Y, botScreen.Y)

	local col = isLocked and Color3.fromRGB(0, 255, 255)
		or (rec.friend and Color3.fromRGB(60, 230, 125) or Color3.fromRGB(255, 65, 100))

	local mode = ESP_MODES[State.EspModeIndex]

	if mode == "HEAD_ONLY" then
		ui.rootFrame.Visible = false
	else
		ui.rootFrame.Visible = true
		ui.rootFrame.Position = UDim2.fromOffset(centerX - width * 0.5, topY)
		ui.rootFrame.Size = UDim2.fromOffset(width, height)
		ui.stroke.Color = col
		ui.stroke.Thickness = isLocked and 1.8 or 1.35
		ui.box.BackgroundColor3 = col
		ui.box.BackgroundTransparency = isLocked and 0.87 or 0.95

		if mode == "TACTICAL" and hum and hum.MaxHealth > 0 then
			ui.hpBack.Visible = true
			local ratio = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
			ui.hpFill.Size = UDim2.new(1, 0, ratio, 0)
			ui.hpFill.Position = UDim2.new(0, 0, 1 - ratio, 0)
			ui.hpFill.BackgroundColor3 = Color3.fromRGB(255 * (1 - ratio), 220 * ratio + 35, 90)
		else
			ui.hpBack.Visible = false
		end

		local distStuds = math.floor((cam.CFrame.Position - root.Position).Magnitude)
		local tag = isLocked and " [LOCK]" or ""
		local labelText = string.format("%s • %dm%s", model.Name, distStuds, tag)
		ui.nameLbl.Text = labelText
		ui.nameLbl.TextColor3 = col
		ui.badge.Size = UDim2.fromOffset(math.clamp(#labelText * 7.5 + 16, 75, 210), 18)
	end

	if head then
		local hScreen, hVis = cam:WorldToViewportPoint(head.Position)
		if hVis and (mode == "HEAD_ONLY" or mode == "TACTICAL") then
			ui.headDot.Visible = true
			ui.headDot.Position = UDim2.fromOffset(hScreen.X, hScreen.Y)
			ui.headDot.BackgroundColor3 = isLocked and Color3.fromRGB(0, 255, 255) or col
		else
			ui.headDot.Visible = false
		end
	else
		ui.headDot.Visible = false
	end
end

-- ==========================================
-- 6. فحص دوري + Aimbot متكيف مع اللعبة والماب
-- ==========================================
task.spawn(function()
	while true do
		task.wait(CONFIG.ScanInterval)
		local found = collectAllEntities()
		local activeSet = {}
		local enemyCount = 0

		for _, model in ipairs(found) do
			activeSet[model] = true
			local friend = isTeammate(model)
			if not friend then
				enemyCount += 1
			end
			local existing = Entities[model]
			if not existing then
				Entities[model] = {
					model = model,
					friend = friend,
					ui = createEspWidget(model),
				}
			else
				existing.friend = friend
			end
		end

		for m in pairs(Entities) do
			if not activeSet[m] then
				removeEntity(m)
			end
		end

		ScanCountLbl.Text = string.format("المكتشف: %d | أعداء: %d", #found, enemyCount)
	end
end)

RunService:BindToRenderStep("WaseemAegisAdaptiveLoop", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	FovCircle.Size = UDim2.fromOffset(State.FovRadius * 2, State.FovRadius * 2)
	FovCircle.Visible = State.ShowFOV
	local center = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)

	local bestDist = State.FovRadius
	local bestPart = nil
	local bestModel = nil

	for model, rec in pairs(Entities) do
		local canLock = (not State.EnemiesOnly) or (not rec.friend)
		local part = getAimPart(model)
		local onScreen = false

		if part then
			local screenPt, vis = cam:WorldToViewportPoint(part.Position)
			onScreen = vis
			if canLock and onScreen then
				local d = (Vector2.new(screenPt.X, screenPt.Y) - center).Magnitude
				if d <= bestDist and isPartVisible(part, model) then
					bestDist = d
					bestPart = part
					bestModel = model
				end
			end
		end

		renderEntityEsp(rec, false, onScreen)
	end

	if bestModel and Entities[bestModel] then
		renderEntityEsp(Entities[bestModel], true, true)
		TargetStatusLbl.Text = "هدف مكشوف داخل FOV: " .. bestModel.Name
	else
		TargetStatusLbl.Text = "الهدف المكشوف: لا يوجد"
	end

	local aimActive = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)

	if State.AimbotEnabled and bestPart and aimActive then
		local step = 1 - math.exp(-14 * CONFIG.AimSmoothness * math.clamp(dt or (1 / 60), 0.001, 0.05))
		step = math.clamp(step, 0.02, 0.85)

		if CONFIG.AimMode == "CAMERA" then
			local currentPos = cam.CFrame.Position
			local desired = CFrame.lookAt(currentPos, bestPart.Position)
			cam.CFrame = cam.CFrame:Lerp(desired, step)
		else
			-- وضع مرن للألعاب ذات الكاميرا الخاصة أو التصويب المرن
			local screenPt, vis = cam:WorldToViewportPoint(bestPart.Position)
			if vis then
				local offset = Vector2.new(screenPt.X - center.X, screenPt.Y - center.Y)
				local currentPos = cam.CFrame.Position
				local desired = CFrame.lookAt(currentPos, bestPart.Position)
				cam.CFrame = cam.CFrame:Lerp(desired, step * 0.85)
				pcall(function()
					if type(mousemoverel) == "function" then
						mousemoverel(offset.X * step * 0.65, offset.Y * step * 0.65)
					end
				end)
			end
		end
	end
end)
