-- Waseem AEGIS Tactical Shooter Script (Visibility Check + Smooth Aimbot + Strong Magic Bullet + Clean 2D ESP)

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
-- 1. الإعدادات والحالة
-- ==========================================
local CONFIG = {
	BotFolders = { "Bots", "Enemies", "AI", "Dummies", "NPCs", "Monsters", "Targets", "Characters", "Mob" },
	ScanInterval = 0.25,
	AimSmoothness = 0.22, -- حركة ناعمة وسلسة جداً
	MaxRayDistance = 3500,
}

local ESP_MODES = { "TACTICAL", "CLEAN", "HEAD_ONLY" }

local State = {
	MenuVisible = true,
	ShowESP = true,
	EspModeIndex = 1, -- 1: TACTICAL | 2: CLEAN | 3: HEAD_ONLY
	ShowFOV = true,
	EnemiesOnly = true,
	AimbotEnabled = true,
	MagicBulletEnabled = true,
	AimHeadOnly = true,
	FovRadius = 175,
}

-- ==========================================
-- 2. أدوات الكيانات وفحص الرؤية (Visibility Check)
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

	local myGroup = LocalPlayer:GetAttribute("Group") or LocalPlayer:GetAttribute("Faction")
	local targetGroup = model:GetAttribute("Group") or model:GetAttribute("Faction")
	if myGroup ~= nil and targetGroup ~= nil then
		return tostring(myGroup) == tostring(targetGroup)
	end

	return false
end

local function isValidTargetModel(model)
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

-- فحص هل الهدف ظاهر فعلاً وليس خلف جدار أو كفر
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

	-- إذا اصطدم بأي جزء آخر (جدار / كفر / غطاء) فهو غير مكشوف
	return false
end

-- ==========================================
-- 3. واجهة المستخدم + إخفاء/إظهار + FOV Slider
-- ==========================================
pcall(function()
	local oldGui = UiParent:FindFirstChild("WaseemAegisTacticalGui")
	if oldGui then
		oldGui:Destroy()
	end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "WaseemAegisTacticalGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = UiParent

-- حاوية ESP ثنائية الأبعاد أنيقة
local EspLayer = Instance.new("Frame")
EspLayer.Name = "EspLayer"
EspLayer.Size = UDim2.fromScale(1, 1)
EspLayer.BackgroundTransparency = 1
EspLayer.Parent = ScreenGui

-- دائرة FOV الدائرية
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
FovStroke.Thickness = 1.6
FovStroke.Color = Color3.fromRGB(0, 255, 185)
FovStroke.Transparency = 0.2

-- زر إعادة إظهار المنيو عند الإخفاء
local ReopenBtn = Instance.new("TextButton")
ReopenBtn.Name = "ReopenBtn"
ReopenBtn.Size = UDim2.fromOffset(96, 34)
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

-- نافذة المنيو الرئيسية
local MenuFrame = Instance.new("Frame")
MenuFrame.Name = "MenuFrame"
MenuFrame.Size = UDim2.fromOffset(335, 455)
MenuFrame.Position = UDim2.fromOffset(36, 95)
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
list.Padding = UDim.new(0, 7)
list.SortOrder = Enum.SortOrder.LayoutOrder

local HeaderBar = Instance.new("Frame")
HeaderBar.Size = UDim2.new(1, 0, 0, 28)
HeaderBar.BackgroundTransparency = 1
HeaderBar.LayoutOrder = 1
HeaderBar.Parent = MenuFrame

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(1, -42, 1, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "AEGIS TACTICAL MENU"
TitleLbl.TextColor3 = Color3.fromRGB(0, 235, 175)
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 14
TitleLbl.TextXAlignment = Enum.TextXAlignment.Right
TitleLbl.Parent = HeaderBar

local HideBtn = Instance.new("TextButton")
HideBtn.Size = UDim2.fromOffset(34, 26)
HideBtn.Position = UDim2.new(1, -34, 0, 1)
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
	l.Size = UDim2.new(1, 0, 0, 20)
	l.BackgroundTransparency = 1
	l.Text = txt
	l.TextColor3 = col or Color3.fromRGB(235, 242, 250)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 12.5
	l.TextXAlignment = Enum.TextXAlignment.Right
	l.LayoutOrder = order
	l.Parent = MenuFrame
	return l
end

local function addToggle(name, initial, order, cb)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 31)
	b.Font = Enum.Font.GothamSemibold
	b.TextSize = 13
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

local function addFovSlider(order)
	local minFov, maxFov = 50, 420
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(1, 0, 0, 44)
	holder.BackgroundColor3 = Color3.fromRGB(23, 29, 42)
	holder.LayoutOrder = order
	holder.Parent = MenuFrame
	Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 7)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -14, 0, 20)
	lbl.Position = UDim2.fromOffset(7, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = "حجم دائرة FOV: " .. tostring(State.FovRadius)
	lbl.TextColor3 = Color3.fromRGB(220, 240, 255)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Right
	lbl.Parent = holder

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -20, 0, 8)
	track.Position = UDim2.fromOffset(10, 27)
	track.BackgroundColor3 = Color3.fromRGB(48, 58, 80)
	track.Parent = holder
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local fill = Instance.new("Frame")
	local initRatio = math.clamp((State.FovRadius - minFov) / (maxFov - minFov), 0, 1)
	fill.Size = UDim2.new(initRatio, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(0, 229, 168)
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(14, 14)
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
		local value = math.floor(minFov + (maxFov - minFov) * alpha + 0.5)
		State.FovRadius = value
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		lbl.Text = "حجم دائرة FOV: " .. tostring(value)
		FovCircle.Size = UDim2.fromOffset(value * 2, value * 2)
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

local ScanCountLbl = addLabel("المكتشف في الماب: 0", 2, Color3.fromRGB(255, 215, 90))
local TargetStatusLbl = addLabel("الهدف المكشوف: لا يوجد", 3, Color3.fromRGB(140, 215, 255))

addToggle("Aimbot سلس (مكشوف فقط)", State.AimbotEnabled, 4, function(v)
	State.AimbotEnabled = v
end)

addToggle("Magic Bullet قوي (داخل FOV)", State.MagicBulletEnabled, 5, function(v)
	State.MagicBulletEnabled = v
end)

addToggle("استهداف الرأس (Head)", State.AimHeadOnly, 6, function(v)
	State.AimHeadOnly = v
end)

addToggle("تجاهل الأصحاب (أعداء فقط)", State.EnemiesOnly, 7, function(v)
	State.EnemiesOnly = v
end)

addToggle("تفعيل الكشف (ESP)", State.ShowESP, 8, function(v)
	State.ShowESP = v
end)

local ModeBtn = Instance.new("TextButton")
ModeBtn.Size = UDim2.new(1, 0, 0, 31)
ModeBtn.BackgroundColor3 = Color3.fromRGB(34, 46, 72)
ModeBtn.TextColor3 = Color3.fromRGB(165, 235, 255)
ModeBtn.Font = Enum.Font.GothamBold
ModeBtn.TextSize = 12.5
ModeBtn.LayoutOrder = 9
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

addToggle("إظهار دائرة FOV", State.ShowFOV, 10, function(v)
	State.ShowFOV = v
	FovCircle.Visible = v
end)

addFovSlider(11)

-- ==========================================
-- 4. كشف 2D أنيق وعصري بدون إزعاج بصري
-- ==========================================
local Entities = {}
local LockedPart = nil
local LockedModel = nil

local function createEspWidget(model)
	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "EspItem"
	rootFrame.BackgroundTransparency = 1
	rootFrame.Visible = false
	rootFrame.Parent = EspLayer

	-- إطار 2D أنيق
	local box = Instance.new("Frame")
	box.Name = "Box"
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundColor3 = Color3.fromRGB(255, 60, 95)
	box.BackgroundTransparency = 0.92
	box.Parent = rootFrame
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)

	local boxStroke = Instance.new("UIStroke", box)
	boxStroke.Name = "Stroke"
	boxStroke.Thickness = 1.4
	boxStroke.Transparency = 0.15

	-- شريط صحة جانبي صغير
	local hpBack = Instance.new("Frame")
	hpBack.Name = "HpBack"
	hpBack.Size = UDim2.new(0, 3, 1, 0)
	hpBack.Position = UDim2.new(0, -6, 0, 0)
	hpBack.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	hpBack.BorderSizePixel = 0
	hpBack.Parent = rootFrame

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HpFill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.Position = UDim2.fromScale(0, 0)
	hpFill.BackgroundColor3 = Color3.fromRGB(50, 235, 120)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBack

	-- علامة الاسم والمسافة أعلى الإطار
	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLbl"
	nameLbl.Size = UDim2.new(1.8, 0, 0, 16)
	nameLbl.AnchorPoint = Vector2.new(0.5, 1)
	nameLbl.Position = UDim2.new(0.5, 0, 0, -3)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 11
	nameLbl.TextStrokeTransparency = 0.25
	nameLbl.Text = model.Name
	nameLbl.Parent = rootFrame

	-- نقطة صغيرة على الرأس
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

local function collectAllInMap()
	local listModels = {}
	local seen = {}

	local function pushModel(m)
		if m and not seen[m] and isValidTargetModel(m) then
			seen[m] = true
			table.insert(listModels, m)
		end
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		pushModel(plr.Character)
	end

	for _, folderName in ipairs(CONFIG.BotFolders) do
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

	if not root or not cam or not isValidTargetModel(model) then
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
	local width = math.clamp(height * 0.56, 12, 220)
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
		ui.box.BackgroundColor3 = col
		ui.box.BackgroundTransparency = isLocked and 0.85 or 0.94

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
		ui.nameLbl.Text = string.format("%s (%dm)%s", model.Name, distStuds, tag)
		ui.nameLbl.TextColor3 = col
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
-- 5. Magic Bullet قوي (فقط للأهداف المكشوفة داخل FOV)
-- ==========================================
local MagicBullet = {}

function MagicBullet.GetTargetPart()
	if not State.MagicBulletEnabled then
		return nil
	end
	if LockedPart and LockedPart.Parent and LockedModel and isValidTargetModel(LockedModel) then
		if not (State.EnemiesOnly and isTeammate(LockedModel)) then
			if isPartVisible(LockedPart, LockedModel) then
				return LockedPart
			end
		end
	end
	return nil
end

function MagicBullet.ResolveDirection(origin, defaultDir)
	local part = MagicBullet.GetTargetPart()
	if part then
		local vec = part.Position - origin
		if vec.Magnitude > 0.01 then
			return vec.Unit
		end
	end
	return defaultDir.Unit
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
						elseif typeof(self) == "Instance" and self:IsA("RemoteEvent") and method == "FireServer" then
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
									elseif (arg - part.Position).Magnitude > 1.5 and (arg - part.Position).Magnitude < 220 then
										args[i] = part.Position
										changed = true
									end
								elseif typeof(arg) == "table" then
									for k, v in pairs(arg) do
										if typeof(v) == "Vector3" and v.Magnitude <= 3.5 then
											local cam = workspace.CurrentCamera
											local origin = cam and cam.CFrame.Position or v
											arg[k] = (part.Position - origin).Unit
											changed = true
										end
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
-- 6. تحديث القائمة والهدف والـ Aimbot السلس
-- ==========================================
task.spawn(function()
	while true do
		task.wait(CONFIG.ScanInterval)
		local found = collectAllInMap()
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

RunService:BindToRenderStep("WaseemAegisTacticalLoop", Enum.RenderPriority.Camera.Value + 1, function()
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
		local visibleReal = false

		if part then
			local screenPt, vis = cam:WorldToViewportPoint(part.Position)
			onScreen = vis
			if canLock and onScreen then
				local d = (Vector2.new(screenPt.X, screenPt.Y) - center).Magnitude
				if d <= bestDist and isPartVisible(part, model) then
					bestDist = d
					bestPart = part
					bestModel = model
					visibleReal = true
				end
			end
		end

		renderEntityEsp(rec, false, onScreen)
	end

	LockedPart = bestPart
	LockedModel = bestModel

	if bestModel and Entities[bestModel] then
		renderEntityEsp(Entities[bestModel], true, true)
		TargetStatusLbl.Text = "هدف مكشوف داخل FOV: " .. bestModel.Name
	else
		TargetStatusLbl.Text = "الهدف المكشوف: لا يوجد"
	end

	local aimActive = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)

	if State.AimbotEnabled and bestPart and aimActive then
		local currentPos = cam.CFrame.Position
		local desired = CFrame.lookAt(currentPos, bestPart.Position)
		cam.CFrame = cam.CFrame:Lerp(desired, math.clamp(CONFIG.AimSmoothness, 0.05, 1))
	end
end)
