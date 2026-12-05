-- Waseem AEGIS Multi-Name Enemy List + Refresh Names + Classic Smooth ESP + Head Aimbot + Magic Bullet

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
-- 1. قراءة اللعبة والماب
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
		Smoothness = isStrafeFps and 0.16 or 0.14,
	}
end

local Profile = detectGameProfile()

-- ==========================================
-- 2. الإعدادات والحالة (قائمة متعددة الأسماء ثابتة)
-- ==========================================
local ESP_MODES = { "TACTICAL", "CLEAN", "HEAD_ONLY" }
local AIM_MODES = { "CAMERA", "MOUSE_DELTA" }
local aimModeIndex = 1

local CONFIG = {
	EntityFolders = Profile.Folders,
	ScanInterval = 0.25,
	AimSmoothness = Profile.Smoothness,
	AimMode = "CAMERA",
	MaxRayDistance = 5000,
	IsStrafeFps = Profile.IsStrafeFps,
}

local State = {
	MenuVisible = true,
	ShowESP = true,
	EspModeIndex = 1,
	ShowFOV = true,
	AimbotEnabled = true,
	MagicBulletEnabled = true,
	StrictWallCheck = false,
	FovRadius = 195,
}

-- قائمة الأسماء المختارة تبقى ثابتة حتى لو مات الهدف أو اختفى مؤقتاً
local SelectedEnemyNames = {} -- [name] = true
local DiscoveredNames = {} -- أسماء اللاعبين والكيانات الموجودة حالياً

-- ==========================================
-- 3. أدوات الكيانات، فحص الأعداء بالأسماء، وفحص الرؤية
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

local function isEnemyBySelection(model)
	if not model or not model:IsA("Model") or model == LocalPlayer.Character then
		return false
	end

	local plr = Players:GetPlayerFromCharacter(model)
	if plr == LocalPlayer then
		return false
	end

	local idName = getEntityIdentifierName(model)
	if hasAnySelectedNames() then
		return SelectedEnemyNames[idName] == true or SelectedEnemyNames[model.Name] == true
	end

	return true
end

local function isValidEnemyModel(model)
	if not isEnemyBySelection(model) then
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

local function isPartVisible(targetPart, targetModel)
	local cam = workspace.CurrentCamera
	if not cam or not targetPart then
		return false
	end

	if not State.StrictWallCheck then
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

	for _ = 1, 5 do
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
-- 4. واجهة المستخدم + اختيار متعدد للأسماء + ريفريش + سلايدرات
-- ==========================================
pcall(function()
	local oldGui = UiParent:FindFirstChild("WaseemAegisMultiNameGui")
	if oldGui then
		oldGui:Destroy()
	end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "WaseemAegisMultiNameGui"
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
ReopenBtn.ZIndex = 10
ReopenBtn.Parent = ScreenGui
Instance.new("UICorner", ReopenBtn).CornerRadius = UDim.new(0, 8)
local rStroke = Instance.new("UIStroke", ReopenBtn)
rStroke.Color = Color3.fromRGB(0, 229, 168)
rStroke.Thickness = 1.2

local MenuFrame = Instance.new("Frame")
MenuFrame.Name = "MenuFrame"
MenuFrame.Size = UDim2.fromOffset(360, 610)
MenuFrame.Position = UDim2.fromOffset(36, 56)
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
TitleLbl.Text = "AEGIS MULTI-ENEMY + SMOOTH ESP"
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
	b.Size = UDim2.new(1, 0, 0, 27)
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

local ScanCountLbl = addLabel("أعداء نشطون: 0", 2, Color3.fromRGB(255, 215, 90))
local TargetStatusLbl = addLabel("الهدف المقفل: لا يوجد", 3, Color3.fromRGB(140, 215, 255))

-- شريط أزرار: ريفريش الأسامي + مسح التحديد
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

-- قائمة اختيار أكثر من اسم بنفس الوقت (تبقى ثابتة حتى لو مات الهدف)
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

	-- جمع كل الأسماء المعروفة (الموجودة حالياً + أي اسم محدد مسبقاً حتى لو مات)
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

	local totalHeight = math.max(#combined * 28 + 10, 20)
	NamePickerScroll.CanvasSize = UDim2.fromOffset(0, totalHeight)
end

ClearPickedBtn.MouseButton1Click:Connect(function()
	table.clear(SelectedEnemyNames)
	rebuildNameButtons()
end)

addToggle("Aimbot سلس على الرأس", State.AimbotEnabled, 6, function(v)
	State.AimbotEnabled = v
end)

addToggle("Magic Bullet على الرأس", State.MagicBulletEnabled, 7, function(v)
	State.MagicBulletEnabled = v
end)

addToggle("تفعيل الكشف (ESP)", State.ShowESP, 8, function(v)
	State.ShowESP = v
end)

addToggle("فحص الجدران الصارم", State.StrictWallCheck, 9, function(v)
	State.StrictWallCheck = v
end)

local AimModeBtn = Instance.new("TextButton")
AimModeBtn.Size = UDim2.new(1, 0, 0, 27)
AimModeBtn.BackgroundColor3 = Color3.fromRGB(34, 48, 76)
AimModeBtn.TextColor3 = Color3.fromRGB(170, 238, 255)
AimModeBtn.Font = Enum.Font.GothamBold
AimModeBtn.TextSize = 11.2
AimModeBtn.LayoutOrder = 10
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

local ModeBtn = Instance.new("TextButton")
ModeBtn.Size = UDim2.new(1, 0, 0, 27)
ModeBtn.BackgroundColor3 = Color3.fromRGB(34, 46, 72)
ModeBtn.TextColor3 = Color3.fromRGB(165, 235, 255)
ModeBtn.Font = Enum.Font.GothamBold
ModeBtn.TextSize = 11.2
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

addSlider("سلاسة Aimbot", 0.04, 0.50, CONFIG.AimSmoothness, true, 12, function(v)
	CONFIG.AimSmoothness = v
end)

addSlider("حجم دائرة FOV", 50, 450, State.FovRadius, false, 13, function(v)
	State.FovRadius = v
	FovCircle.Size = UDim2.fromOffset(v * 2, v * 2)
end)

-- ==========================================
-- 5. نظام الكشف (ESP) الكلاسيكي السلس
-- ==========================================
local Entities = {}
local LockedPart = nil
local LockedModel = nil

local function createEspWidget(model)
	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "EspItem"
	rootFrame.BackgroundTransparency = 1
	rootFrame.Visible = false
	rootFrame.ZIndex = 2
	rootFrame.Parent = EspLayer

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundColor3 = Color3.fromRGB(255, 60, 95)
	box.BackgroundTransparency = 0.94
	box.ZIndex = 2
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
	hpBack.ZIndex = 2
	hpBack.Parent = rootFrame
	Instance.new("UICorner", hpBack).CornerRadius = UDim.new(1, 0)

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HpFill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.Position = UDim2.fromScale(0, 0)
	hpFill.BackgroundColor3 = Color3.fromRGB(50, 235, 120)
	hpFill.BorderSizePixel = 0
	hpFill.ZIndex = 3
	hpFill.Parent = hpBack
	Instance.new("UICorner", hpFill).CornerRadius = UDim.new(1, 0)

	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 1)
	badge.Position = UDim2.new(0.5, 0, 0, -4)
	badge.Size = UDim2.fromOffset(140, 18)
	badge.BackgroundColor3 = Color3.fromRGB(13, 17, 25)
	badge.BackgroundTransparency = 0.25
	badge.ZIndex = 3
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
	nameLbl.ZIndex = 4
	nameLbl.Parent = badge

	local headDot = Instance.new("Frame")
	headDot.Name = "HeadDot"
	headDot.Size = UDim2.fromOffset(7, 7)
	headDot.AnchorPoint = Vector2.new(0.5, 0.5)
	headDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	headDot.ZIndex = 4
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

		local idName = getEntityIdentifierName(m)
		registerName(idName)
		registerName(m.Name)

		if not seenModels[m] and isValidEnemyModel(m) then
			seenModels[m] = true
			table.insert(enemies, m)
		end
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			registerName(plr.Name)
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
	return enemies
end

local function getAimPart(model)
	return getHeadPart(model)
end

local function renderEnemyEsp(rec, isLocked)
	local ui = rec.ui
	local model = rec.model
	local root = getRootPart(model)
	local head = getHeadPart(model)
	local hum = getHumanoid(model)
	local cam = workspace.CurrentCamera

	if not root or not cam or not isValidEnemyModel(model) then
		removeEntity(model)
		return
	end

	if not State.ShowESP then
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

	local col = isLocked and Color3.fromRGB(0, 255, 255) or Color3.fromRGB(255, 65, 100)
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
		ui.box.BackgroundTransparency = isLocked and 0.87 or 0.94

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
		local displayLabel = getEntityIdentifierName(model)
		local lockTag = isLocked and " [LOCK]" or ""
		local labelText = string.format("%s • %dm%s", displayLabel, distStuds, lockTag)
		ui.nameLbl.Text = labelText
		ui.nameLbl.TextColor3 = col
		ui.badge.Size = UDim2.fromOffset(math.clamp(#labelText * 7.5 + 16, 75, 220), 18)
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
-- 6. Magic Bullet على الرأس
-- ==========================================
local MagicBullet = {}

function MagicBullet.GetTargetPart()
	if not State.MagicBulletEnabled then
		return nil
	end
	if LockedPart and LockedPart.Parent and LockedModel and isValidEnemyModel(LockedModel) then
		if isPartVisible(LockedPart, LockedModel) then
			return LockedPart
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
									elseif (arg - part.Position).Magnitude > 1.0 and (arg - part.Position).Magnitude < 500 then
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
-- 7. تحديث الأعداء والأسماء + Head Aimbot سلس
-- ==========================================
local function runScanStep()
	local enemies = scanNamesAndEnemies()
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

	ScanCountLbl.Text = string.format("أعداء نشطون: %d", #enemies)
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

		ScanCountLbl.Text = string.format("أعداء نشطون: %d", #enemies)
	end
end)

RunService:BindToRenderStep("WaseemAegisMultiNameLoop", Enum.RenderPriority.Camera.Value + 1, function(dt)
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
		local part = getAimPart(model)
		if part then
			local screenPt, vis = cam:WorldToViewportPoint(part.Position)
			if vis and screenPt.Z > 0 then
				local d = (Vector2.new(screenPt.X, screenPt.Y) - center).Magnitude
				if d <= bestDist and isPartVisible(part, model) then
					bestDist = d
					bestPart = part
					bestModel = model
				end
			end
		end

		renderEnemyEsp(rec, false)
	end

	LockedPart = bestPart
	LockedModel = bestModel

	if bestModel and Entities[bestModel] then
		renderEnemyEsp(Entities[bestModel], true)
		TargetStatusLbl.Text = "الهدف المقفل: " .. getEntityIdentifierName(bestModel)
	else
		TargetStatusLbl.Text = "الهدف المقفل: لا يوجد"
	end

	local aimActive = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)

	if State.AimbotEnabled and bestPart and aimActive then
		local smoothAlpha = 1 - math.exp(-15 * CONFIG.AimSmoothness * clampedDt * 60)
		smoothAlpha = math.clamp(smoothAlpha, 0.03, 0.65)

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
				cam.CFrame = cam.CFrame:Lerp(desired, smoothAlpha * 0.85)
				pcall(function()
					if type(mousemoverel) == "function" then
						mousemoverel(offset.X * smoothAlpha * 0.55, offset.Y * smoothAlpha * 0.55)
					end
				end)
			end
		end
	end
end)
