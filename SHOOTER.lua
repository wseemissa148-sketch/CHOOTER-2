-- Waseem AEGIS Universal Shooter Script (Smooth Aimbot + Strong Magic Bullet + Multi-Style ESP + FOV Slider)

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
	AimSmoothness = 0.65,
	MaxRayDistance = 3000,
}

local ESP_STYLES = { "HIGHLIGHT", "BOX", "FULL" }

local State = {
	MenuVisible = true,
	ShowESP = true,
	EspStyleIndex = 3, -- 1: HIGHLIGHT | 2: BOX | 3: FULL (إطار + علامة رأس)
	ShowHeads = true,
	ShowFOV = true,
	EnemiesOnly = false,
	AimbotEnabled = true,
	MagicBulletEnabled = true,
	AimHeadOnly = true,
	FovRadius = 170,
}

-- ==========================================
-- 2. التعرف على الكيانات وصاحب/عدو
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
	local hum = model:FindFirstChildOfClass("Humanoid")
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

-- ==========================================
-- 3. واجهة المستخدم + زر إخفاء/إظهار + FOV Slider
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
FovStroke.Thickness = 2
FovStroke.Color = Color3.fromRGB(0, 255, 185)
FovStroke.Transparency = 0.15

-- زر صغير لإعادة إظهار المنيو عند إخفائه
local ReopenBtn = Instance.new("TextButton")
ReopenBtn.Name = "ReopenBtn"
ReopenBtn.Size = UDim2.fromOffset(92, 34)
ReopenBtn.Position = UDim2.fromOffset(40, 100)
ReopenBtn.BackgroundColor3 = Color3.fromRGB(16, 22, 33)
ReopenBtn.TextColor3 = Color3.fromRGB(0, 235, 175)
ReopenBtn.Text = "فتح AEGIS"
ReopenBtn.Font = Enum.Font.GothamBold
ReopenBtn.TextSize = 13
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
MenuFrame.Size = UDim2.fromOffset(340, 495)
MenuFrame.Position = UDim2.fromOffset(40, 100)
MenuFrame.BackgroundColor3 = Color3.fromRGB(15, 19, 28)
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

-- شريط العنوان مع زر إخفاء المنيو
local HeaderBar = Instance.new("Frame")
HeaderBar.Size = UDim2.new(1, 0, 0, 28)
HeaderBar.BackgroundTransparency = 1
HeaderBar.LayoutOrder = 1
HeaderBar.Parent = MenuFrame

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(1, -42, 1, 0)
TitleLbl.Position = UDim2.new(0, 0, 0, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "AEGIS UNIVERSAL SHOOTER"
TitleLbl.TextColor3 = Color3.fromRGB(0, 235, 175)
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 14
TitleLbl.TextXAlignment = Enum.TextXAlignment.Right
TitleLbl.Parent = HeaderBar

local HideBtn = Instance.new("TextButton")
HideBtn.Size = UDim2.fromOffset(34, 26)
HideBtn.Position = UDim2.new(1, -34, 0, 1)
HideBtn.BackgroundColor3 = Color3.fromRGB(38, 46, 66)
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
		b.BackgroundColor3 = val and Color3.fromRGB(0, 178, 128) or Color3.fromRGB(33, 41, 58)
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

-- سلايدر حجم دائرة FOV
local function addFovSlider(order)
	local minFov, maxFov = 45, 420
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(1, 0, 0, 44)
	holder.BackgroundColor3 = Color3.fromRGB(24, 30, 43)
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
	track.BackgroundColor3 = Color3.fromRGB(50, 60, 82)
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
local TargetStatusLbl = addLabel("الهدف: لا يوجد", 3, Color3.fromRGB(140, 215, 255))

addToggle("Aimbot سلس وقوي", State.AimbotEnabled, 4, function(v)
	State.AimbotEnabled = v
end)

addToggle("Magic Bullet قوي", State.MagicBulletEnabled, 5, function(v)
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

local StyleBtn = Instance.new("TextButton")
StyleBtn.Size = UDim2.new(1, 0, 0, 31)
StyleBtn.BackgroundColor3 = Color3.fromRGB(36, 48, 74)
StyleBtn.TextColor3 = Color3.fromRGB(170, 235, 255)
StyleBtn.Font = Enum.Font.GothamBold
StyleBtn.TextSize = 12.5
StyleBtn.LayoutOrder = 9
StyleBtn.Parent = MenuFrame
Instance.new("UICorner", StyleBtn).CornerRadius = UDim.new(0, 6)

local function refreshStyleButton()
	local currentStyle = ESP_STYLES[State.EspStyleIndex]
	local arabicNames = {
		HIGHLIGHT = "تظليل كامل (Highlight)",
		BOX = "إطار ثلاثي الأبعاد (Box)",
		FULL = "إطار + رأس واسم (Full)",
	}
	StyleBtn.Text = "شكل الكشف: " .. (arabicNames[currentStyle] or currentStyle)
end
refreshStyleButton()

StyleBtn.MouseButton1Click:Connect(function()
	State.EspStyleIndex += 1
	if State.EspStyleIndex > #ESP_STYLES then
		State.EspStyleIndex = 1
	end
	refreshStyleButton()
end)

addToggle("إظهار الرؤوس والأسماء", State.ShowHeads, 10, function(v)
	State.ShowHeads = v
end)

addToggle("إظهار دائرة FOV", State.ShowFOV, 11, function(v)
	State.ShowFOV = v
	FovCircle.Visible = v
end)

addFovSlider(12)

-- ==========================================
-- 4. نظام الكشف (بدون Hitbox مزعج وبأشكال متعددة)
-- ==========================================
local VisualContainer = Instance.new("Folder")
VisualContainer.Name = "AegisVisualContainer"
VisualContainer.Parent = ScreenGui

local Entities = {}
local LockedPart = nil
local LockedModel = nil

local function removeEntity(model)
	local rec = Entities[model]
	if not rec then
		return
	end
	if rec.highlight then rec.highlight:Destroy() end
	if rec.box then rec.box:Destroy() end
	if rec.tag then rec.tag:Destroy() end
	Entities[model] = nil
end

local function clearVisualChildren(rec)
	if rec.highlight then rec.highlight:Destroy(); rec.highlight = nil end
	if rec.box then rec.box:Destroy(); rec.box = nil end
	if rec.tag then rec.tag:Destroy(); rec.tag = nil end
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

local function updateRecordVisuals(rec, isLocked)
	local model = rec.model
	local root = getRootPart(model)
	local head = getHeadPart(model)

	if not root or not isValidTargetModel(model) then
		removeEntity(model)
		return
	end

	local shouldShow = State.ShowESP and ((not State.EnemiesOnly) or (not rec.friend))
	if not shouldShow then
		clearVisualChildren(rec)
		return
	end

	local style = ESP_STYLES[State.EspStyleIndex]
	local useHighlight = (style == "HIGHLIGHT" or style == "FULL")
	local useBox = (style == "BOX" or style == "FULL")
	local useTag = State.ShowHeads and (style == "FULL" or style == "HIGHLIGHT" or style == "BOX")

	local color = isLocked and Color3.fromRGB(0, 255, 255)
		or (rec.friend and Color3.fromRGB(45, 225, 115) or Color3.fromRGB(255, 55, 90))

	if useHighlight then
		if not rec.highlight then
			local okHl, hl = pcall(function()
				local h = Instance.new("Highlight")
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.FillTransparency = 0.72
				h.OutlineTransparency = 0.05
				h.Adornee = model
				h.Parent = VisualContainer
				return h
			end)
			if okHl and hl then
				rec.highlight = hl
			end
		end
		if rec.highlight then
			rec.highlight.FillColor = color
			rec.highlight.OutlineColor = color
		end
	elseif rec.highlight then
		rec.highlight:Destroy()
		rec.highlight = nil
	end

	if useBox then
		if not rec.box then
			local okBx, bx = pcall(function()
				local b = Instance.new("SelectionBox")
				b.LineThickness = 0.035
				b.SurfaceTransparency = 0.92
				b.Adornee = root
				b.Parent = VisualContainer
				return b
			end)
			if okBx and bx then
				rec.box = bx
			end
		end
		if rec.box then
			rec.box.Color3 = color
			rec.box.SurfaceColor3 = color
		end
	elseif rec.box then
		rec.box:Destroy()
		rec.box = nil
	end

	if useTag and head then
		if not rec.tag then
			local bg = Instance.new("BillboardGui")
			bg.AlwaysOnTop = true
			bg.Size = UDim2.fromOffset(175, 30)
			bg.StudsOffset = Vector3.new(0, 2.4, 0)
			bg.Adornee = head
			bg.Parent = VisualContainer

			local lbl = Instance.new("TextLabel")
			lbl.Name = "Tag"
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextStrokeTransparency = 0.2
			lbl.Parent = bg

			rec.tag = bg
		end
		local lbl = rec.tag:FindFirstChild("Tag")
		if lbl then
			local sideLabel = rec.friend and "[صاحب]" or "[عدو]"
			lbl.Text = string.format("%s %s%s", sideLabel, model.Name, isLocked and " [LOCK]" or "")
			lbl.TextColor3 = color
		end
	elseif rec.tag then
		rec.tag:Destroy()
		rec.tag = nil
	end
end

-- ==========================================
-- 5. Magic Bullet قوي وشامل لأغلب ألعاب الشوتر
-- ==========================================
local MagicBullet = {}

function MagicBullet.GetTargetPart()
	if not State.MagicBulletEnabled then
		return nil
	end
	if LockedPart and LockedPart.Parent and LockedModel and isValidTargetModel(LockedModel) then
		if not (State.EnemiesOnly and isTeammate(LockedModel)) then
			return LockedPart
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

function MagicBullet.ResolveHitPosition(defaultPos)
	local part = MagicBullet.GetTargetPart()
	if part then
		return part.Position
	end
	return defaultPos
end

pcall(function()
	local g = (typeof(getgenv) == "function" and getgenv()) or _G
	g.WaseemMagicBullet = MagicBullet
end)

local function bendVectorTowardsTarget(val, part)
	if typeof(val) == "Vector3" and part then
		-- إذا كان المتجه يمثل اتجاهاً (طوله صغير نسبياً) أو نقطة قريبة من الهدف
		if val.Magnitude <= 5 then
			local cam = workspace.CurrentCamera
			local origin = cam and cam.CFrame.Position or val
			local dir = (part.Position - origin).Unit
			return dir * math.max(val.Magnitude, 1)
		end
	end
	return val
end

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
									elseif (arg - part.Position).Magnitude > 1.5 and (arg - part.Position).Magnitude < 180 then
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
-- 6. تحديث الكيانات والـ Aimbot السلس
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
					highlight = nil,
					box = nil,
					tag = nil,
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

RunService:BindToRenderStep("WaseemAegisUniversalLoop", Enum.RenderPriority.Camera.Value + 1, function()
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
		if canLock and part then
			local screenPt, onScreen = cam:WorldToViewportPoint(part.Position)
			if onScreen then
				local d = (Vector2.new(screenPt.X, screenPt.Y) - center).Magnitude
				if d <= bestDist then
					bestDist = d
					bestPart = part
					bestModel = model
				end
			end
		end
		updateRecordVisuals(rec, false)
	end

	LockedPart = bestPart
	LockedModel = bestModel

	if bestModel and Entities[bestModel] then
		updateRecordVisuals(Entities[bestModel], true)
		local tagSide = Entities[bestModel].friend and "صاحب" or "عدو"
		TargetStatusLbl.Text = string.format("الهدف [%s]: %s", tagSide, bestModel.Name)
	else
		TargetStatusLbl.Text = "الهدف: لا يوجد داخل FOV"
	end

	local aimActive = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)

	if State.AimbotEnabled and bestPart and aimActive then
		local currentPos = cam.CFrame.Position
		local targetCFrame = CFrame.lookAt(currentPos, bestPart.Position)
		cam.CFrame = cam.CFrame:Lerp(targetCFrame, math.clamp(CONFIG.AimSmoothness, 0.05, 1))
	end
end)
