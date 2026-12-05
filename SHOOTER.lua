-- Waseem AEGIS Strong Head Aimbot + Magic Bullet (No ESP, FOV + Wall Check, Teammates Excluded, Multi-Name Enemies)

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
-- 1. قراءة بروفايل اللعبة
-- ==========================================
local function detectGameProfile()
	local gameTitle = "Roblox Game"
	pcall(function()
		local info = MarketplaceService:GetProductInfoAsync(game.PlaceId)
		if info and info.Name then
			gameTitle = tostring(info.Name)
		end
	end)

	local upperTitle = string.upper(gameTitle)
	local isStrafeFps = string.find(upperTitle, "STRAFE", 1, true) ~= nil

	local candidateFolders = {
		"Bots", "Enemies", "AI", "Dummies", "NPCs", "Monsters",
		"Targets", "Characters", "Mob", "Units", "Zombies", "Bandits", "Spawned", "Bot"
	}

	local activeFolders = {}
	for _, name in ipairs(candidateFolders) do
		if workspace:FindFirstChild(name) then
			table.insert(activeFolders, name)
		end
	end

	return {
		Title = gameTitle,
		IsStrafeFps = isStrafeFps,
		Folders = #activeFolders > 0 and activeFolders or candidateFolders,
		Smoothness = isStrafeFps and 0.28 or 0.24,
	}
end

local Profile = detectGameProfile()

-- ==========================================
-- 2. الإعدادات والحالة
-- ==========================================
local AIM_MODES = { "CAMERA", "MOUSE_DELTA" }
local aimModeIndex = 1

local CONFIG = {
	EntityFolders = Profile.Folders,
	ScanInterval = 0.20,
	AimSmoothness = Profile.Smoothness,
	AimMode = "CAMERA",
	MaxRayDistance = 5000,
	IsStrafeFps = Profile.IsStrafeFps,
}

local State = {
	MenuVisible = true,
	ShowFOV = true,
	AimbotEnabled = true,
	MagicBulletEnabled = true,
	WallCheckEnabled = true, -- مفعل دائماً لمنع الضرب من وراء الجدران
	FovRadius = 185,
}

-- أسماء أعداء متعددة ثابتة تبقى حتى بعد الموت والريسباون
local SelectedEnemyNames = {}
local DiscoveredNames = {}

-- ==========================================
-- 3. فحص الفرق، الأعداء والبوتات، والرؤية داخل الـ FOV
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

local function hasAnySelectedNames()
	for _, flag in pairs(SelectedEnemyNames) do
		if flag then
			return true
		end
	end
	return false
end

local function getEntityIdentifierName(model)
	if not model then return "" end
	local plr = Players:GetPlayerFromCharacter(model)
	if plr then
		return plr.Name
	end
	return model.Name
end

local function isEnemyByNameFilter(model)
	if not hasAnySelectedNames() then
		return true
	end
	local idName = getEntityIdentifierName(model)
	return SelectedEnemyNames[idName] == true or SelectedEnemyNames[model.Name] == true
end

local function isValidEnemyTarget(model)
	if not model or not model:IsA("Model") then
		return false
	end
	if isTeammateOrSelf(model) then
		return false
	end
	if not isEnemyByNameFilter(model) then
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

-- فحص صارم للرؤية: يمنع الضرب أو القفل من خلف الجدران أو العوائق الصلبة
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
-- 4. واجهة المستخدم (بدون ESP - إيمبوت + ماجيك + أسماء)
-- ==========================================
pcall(function()
	local oldGui = UiParent:FindFirstChild("WaseemAegisAimMagicGui")
	if oldGui then
		oldGui:Destroy()
	end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "WaseemAegisAimMagicGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = UiParent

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
MenuFrame.Size = UDim2.fromOffset(355, 535)
MenuFrame.Position = UDim2.fromOffset(36, 70)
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
pad.PaddingTop = UDim.new(0, 9)
pad.PaddingBottom = UDim.new(0, 9)
pad.PaddingLeft = UDim.new(0, 9)
pad.PaddingRight = UDim.new(0, 9)

local list = Instance.new("UIListLayout", MenuFrame)
list.Padding = UDim.new(0, 5)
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
TitleLbl.Text = "AEGIS STRONG AIM + MAGIC"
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
	l.Size = UDim2.new(1, 0, 0, 17)
	l.BackgroundTransparency = 1
	l.Text = txt
	l.TextColor3 = col or Color3.fromRGB(235, 242, 250)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 11.2
	l.TextXAlignment = Enum.TextXAlignment.Right
	l.LayoutOrder = order
	l.Parent = MenuFrame
	return l
end

local function addToggle(name, initial, order, cb)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 28)
	b.Font = Enum.Font.GothamSemibold
	b.TextSize = 11.5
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
	holder.Size = UDim2.new(1, 0, 0, 38)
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
	lbl.Size = UDim2.new(1, -14, 0, 16)
	lbl.Position = UDim2.fromOffset(7, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = fmt(initialVal)
	lbl.TextColor3 = Color3.fromRGB(220, 240, 255)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11.2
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
local TargetStatusLbl = addLabel("الهدف المقفل (FOV + مكشوف): لا يوجد", 3, Color3.fromRGB(140, 215, 255))

local ActionsRow = Instance.new("Frame")
ActionsRow.Size = UDim2.new(1, 0, 0, 26)
ActionsRow.BackgroundTransparency = 1
ActionsRow.LayoutOrder = 4
ActionsRow.Parent = MenuFrame

local RefreshNamesBtn = Instance.new("TextButton")
RefreshNamesBtn.Size = UDim2.new(0.58, -3, 1, 0)
RefreshNamesBtn.Position = UDim2.new(0, 0, 0, 0)
RefreshNamesBtn.BackgroundColor3 = Color3.fromRGB(34, 96, 148)
RefreshNamesBtn.TextColor3 = Color3.fromRGB(235, 248, 255)
RefreshNamesBtn.Text = "ريفريش الأسامي"
RefreshNamesBtn.Font = Enum.Font.GothamBold
RefreshNamesBtn.TextSize = 11.2
RefreshNamesBtn.Parent = ActionsRow
Instance.new("UICorner", RefreshNamesBtn).CornerRadius = UDim.new(0, 6)

local ClearPickedBtn = Instance.new("TextButton")
ClearPickedBtn.Size = UDim2.new(0.42, -3, 1, 0)
ClearPickedBtn.Position = UDim2.new(0.58, 3, 0, 0)
ClearPickedBtn.BackgroundColor3 = Color3.fromRGB(92, 42, 54)
ClearPickedBtn.TextColor3 = Color3.fromRGB(255, 225, 232)
ClearPickedBtn.Text = "الكل (إلغاء تحديد)"
ClearPickedBtn.Font = Enum.Font.GothamBold
ClearPickedBtn.TextSize = 10.8
ClearPickedBtn.Parent = ActionsRow
Instance.new("UICorner", ClearPickedBtn).CornerRadius = UDim.new(0, 6)

local NamePickerScroll = Instance.new("ScrollingFrame")
NamePickerScroll.Name = "NamePickerScroll"
NamePickerScroll.Size = UDim2.new(1, 0, 0, 102)
NamePickerScroll.BackgroundColor3 = Color3.fromRGB(20, 25, 37)
NamePickerScroll.BorderSizePixel = 0
NamePickerScroll.ScrollBarThickness = 4
NamePickerScroll.CanvasSize = UDim2.fromOffset(0, 0)
NamePickerScroll.LayoutOrder = 5
NamePickerScroll.Parent = MenuFrame
Instance.new("UICorner", NamePickerScroll).CornerRadius = UDim.new(0, 7)

local namePad = Instance.new("UIPadding", NamePickerScroll)
namePad.PaddingTop = UDim.new(0, 5)
namePad.PaddingBottom = UDim.new(0, 5)
namePad.PaddingLeft = UDim.new(0, 6)
namePad.PaddingRight = UDim.new(0, 6)

local nameLayout = Instance.new("UIListLayout", NamePickerScroll)
nameLayout.Padding = UDim.new(0, 4)
nameLayout.SortOrder = Enum.SortOrder.LayoutOrder

local function rebuildNameButtons()
	for _, child in ipairs(NamePickerScroll:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local combined = {}
	local seen = {}

	for name, isPicked in pairs(SelectedEnemyNames) do
		if isPicked and not seen[name] then
			seen[name] = true
			table.insert(combined, name)
		end
	end

	for _, name in ipairs(DiscoveredNames) do
		if not seen[name] then
			seen[name] = true
			table.insert(combined, name)
		end
	end

	table.sort(combined)

	for idx, name in ipairs(combined) do
		local isPicked = SelectedEnemyNames[name] == true
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 24)
		btn.LayoutOrder = idx
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.Text = (isPicked and "[عدو محدد] " or "[إضافة عدو] ") .. name
		btn.BackgroundColor3 = isPicked and Color3.fromRGB(168, 42, 68) or Color3.fromRGB(32, 40, 56)
		btn.TextColor3 = isPicked and Color3.fromRGB(255, 232, 236) or Color3.fromRGB(220, 230, 245)
		btn.Parent = NamePickerScroll
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)

		btn.MouseButton1Click:Connect(function()
			if SelectedEnemyNames[name] then
				SelectedEnemyNames[name] = nil
			else
				SelectedEnemyNames[name] = true
			end
			rebuildNameButtons()
		end)
	end

	NamePickerScroll.CanvasSize = UDim2.fromOffset(0, math.max(#combined * 28 + 10, 20))
end

ClearPickedBtn.MouseButton1Click:Connect(function()
	table.clear(SelectedEnemyNames)
	rebuildNameButtons()
end)

addToggle("Aimbot قوي على الرأس (داخل FOV)", State.AimbotEnabled, 6, function(v)
	State.AimbotEnabled = v
end)

addToggle("Magic Bullet قوي على الرأس (مكشوف فقط)", State.MagicBulletEnabled, 7, function(v)
	State.MagicBulletEnabled = v
end)

addToggle("إظهار دائرة FOV", State.ShowFOV, 8, function(v)
	State.ShowFOV = v
end)

local AimModeBtn = Instance.new("TextButton")
AimModeBtn.Size = UDim2.new(1, 0, 0, 27)
AimModeBtn.BackgroundColor3 = Color3.fromRGB(34, 48, 76)
AimModeBtn.TextColor3 = Color3.fromRGB(170, 238, 255)
AimModeBtn.Font = Enum.Font.GothamBold
AimModeBtn.TextSize = 11.2
AimModeBtn.LayoutOrder = 9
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

addSlider("قوة وسرعة Aimbot", 0.08, 0.80, CONFIG.AimSmoothness, true, 10, function(v)
	CONFIG.AimSmoothness = v
end)

addSlider("حجم دائرة FOV", 40, 420, State.FovRadius, false, 11, function(v)
	State.FovRadius = v
	FovCircle.Size = UDim2.fromOffset(v * 2, v * 2)
end)

-- ==========================================
-- 5. فحص الأعداء والبوتات (بدون أصحاب)
-- ==========================================
local ActiveEnemyModels = {}
local LockedPart = nil
local LockedModel = nil

local function scanNamesAndEnemies()
	local names = {}
	local seenNames = {}
	local enemies = {}
	local seenModels = {}

	local function registerName(n)
		if n and n ~= "" and n ~= LocalPlayer.Name and not seenNames[n] then
			seenNames[n] = true
			table.insert(names, n)
		end
	end

	local function considerModel(m)
		if not m or not m:IsA("Model") or m == LocalPlayer.Character then
			return
		end
		local plr = Players:GetPlayerFromCharacter(m)
		if plr == LocalPlayer then
			return
		end

		if not isTeammateOrSelf(m) then
			registerName(getEntityIdentifierName(m))
			registerName(m.Name)
		end

		if not seenModels[m] and isValidEnemyTarget(m) then
			seenModels[m] = true
			table.insert(enemies, m)
		end
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			considerModel(plr.Character)
		end
	end

	for _, folderName in ipairs(CONFIG.EntityFolders) do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			for _, child in ipairs(folder:GetChildren()) do
				if child:IsA("Model") then
					considerModel(child)
				else
					for _, sub in ipairs(child:GetChildren()) do
						if sub:IsA("Model") then
							considerModel(sub)
						end
					end
				end
			end
		end
	end

	for _, child in ipairs(workspace:GetChildren()) do
		if child:IsA("Model") then
			considerModel(child)
		end
	end

	DiscoveredNames = names
	ActiveEnemyModels = enemies
	return enemies
end

local function getAimHeadPart(model)
	return getHeadPart(model)
end

-- ==========================================
-- 6. Magic Bullet قوي (للأعداء المكشوفين داخل الـ FOV فقط، بدون ضرب وراء الحيطان أو على الأصحاب)
-- ==========================================
local MagicBullet = {}

function MagicBullet.GetTargetPart()
	if not State.MagicBulletEnabled then
		return nil
	end
	if LockedPart and LockedPart.Parent and LockedModel and isValidEnemyTarget(LockedModel) then
		local cam = workspace.CurrentCamera
		if cam then
			local screenPt, vis = cam:WorldToViewportPoint(LockedPart.Position)
			if vis and screenPt.Z > 0 then
				local center = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
				local distFromCenter = (Vector2.new(screenPt.X, screenPt.Y) - center).Magnitude
				if distFromCenter <= State.FovRadius and isVisibleToPlayer(LockedPart, LockedModel) then
					return LockedPart
				end
			end
		end
	end
	return nil
end

pcall(function()
	local g = (typeof(getgenv) == "function" and getgenv()) or _G
	g.WaseemMagicBullet = MagicBullet
end)

pcall(function()
	if type(getrawmetatable) == "function" and type(setreadonly) == "function" and type(getnamecallmethod) == "function" then
		local mt = getrawmetatable(game)
		if mt then
			setreadonly(mt, false)
			local oldNamecall = mt.__namecall
			local newcc = (type(newcclosure) == "function" and newcclosure) or function(f) return f end

			mt.__namecall = newcc(function(self, ...)
				local method = getnamecallmethod()
				if State.MagicBulletEnabled then
					local part = MagicBullet.GetTargetPart()
					if part then
						if self == workspace then
							if method == "Raycast" then
								local args = { ... }
								local origin = args[1]
								local direction = args[2]
								local params = args[3]
								if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
									local mag = math.max(direction.Magnitude, CONFIG.MaxRayDistance)
									local newDir = (part.Position - origin).Unit * mag
									return oldNamecall(self, origin, newDir, params)
								end
							elseif method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist" then
								local args = { ... }
								local ray = args[1]
								if typeof(ray) == "Ray" then
									local mag = math.max(ray.Direction.Magnitude, CONFIG.MaxRayDistance)
									local newDir = (part.Position - ray.Origin).Unit * mag
									args[1] = Ray.new(ray.Origin, newDir)
									return oldNamecall(self, unpack(args))
								end
							end
						elseif typeof(self) == "Instance" and (self:IsA("RemoteEvent") or self:IsA("UnreliableRemoteEvent")) and method == "FireServer" then
							local args = { ... }
							local changed = false
							for i = 1, #args do
								local arg = args[i]
								if typeof(arg) == "Vector3" then
									if arg.Magnitude <= 3.5 then
										local cam = workspace.CurrentCamera
										local origin = cam and cam.CFrame.Position or arg
										args[i] = (part.Position - origin).Unit
										changed = true
									elseif (arg - part.Position).Magnitude > 1.0 and (arg - part.Position).Magnitude < 600 then
										args[i] = part.Position
										changed = true
									end
								end
							end
							if changed then
								return oldNamecall(self, unpack(args))
							end
						end
					end
				end
				return oldNamecall(self, ...)
			end)

			setreadonly(mt, true)
		end
	end
end)

-- ==========================================
-- 7. حلقة الفحص + Head Aimbot قوي داخل الـ FOV ومكشوف فقط
-- ==========================================
local function runScanStep()
	local enemies = scanNamesAndEnemies()
	ScanCountLbl.Text = string.format("أعداء وبوتات متاحون: %d", #enemies)
	rebuildNameButtons()
end

RefreshNamesBtn.MouseButton1Click:Connect(function()
	runScanStep()
end)

task.spawn(function()
	runScanStep()
	while true do
		task.wait(CONFIG.ScanInterval)
		local enemies = scanNamesAndEnemies()
		ScanCountLbl.Text = string.format("أعداء وبوتات متاحون: %d", #enemies)
	end
end)

RunService:BindToRenderStep("WaseemAegisStrongAimLoop", Enum.RenderPriority.Camera.Value + 1, function(dt)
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

	for _, model in ipairs(ActiveEnemyModels) do
		if isValidEnemyTarget(model) then
			local head = getAimHeadPart(model)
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
		end
	end

	LockedPart = bestPart
	LockedModel = bestModel

	if bestModel then
		TargetStatusLbl.Text = "الهدف المقفل (FOV + مكشوف): " .. getEntityIdentifierName(bestModel)
	else
		TargetStatusLbl.Text = "الهدف المقفل (FOV + مكشوف): لا يوجد"
	end

	local aimActive = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)

	if State.AimbotEnabled and bestPart and aimActive then
		local smoothAlpha = 1 - math.exp(-22 * CONFIG.AimSmoothness * clampedDt * 60)
		smoothAlpha = math.clamp(smoothAlpha, 0.08, 0.90)

		if CONFIG.AimMode == "CAMERA" then
			local currentPos = cam.CFrame.Position
			local desired = CFrame.lookAt(currentPos, bestPart.Position)
			cam.CFrame = cam.CFrame:Lerp(desired, smoothAlpha)
		else
			local screenPt, vis = cam:WorldToViewportPoint(bestPart.Position)
			if vis then
				local offset = Vector2.new(screenPt.X - center.X, screenPt.Y - center.Y)
				local currentPos = cam.CFrame.Position
				local desired = CFrame.lookAt(currentPos, bestPart.Position)
				cam.CFrame = cam.CFrame:Lerp(desired, smoothAlpha * 0.9)
				pcall(function()
					if type(mousemoverel) == "function" then
						mousemoverel(offset.X * smoothAlpha * 0.65, offset.Y * smoothAlpha * 0.65)
					end
				end)
			end
		end
	end
end)
