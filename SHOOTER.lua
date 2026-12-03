-- Waseem AEGIS Combat Script (Enhanced Detection + Aimbot + Magic Bullet)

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

local CONFIG = {
	BotFolders = { "Bots", "Enemies", "AI", "Dummies", "NPCs", "Monsters", "Targets" },
	ScanInterval = 0.25,
	AimSmoothness = 0.55,
	MaxRayDistance = 2000,
}

local State = {
	ShowESP = true,
	ShowHeads = true,
	ShowHitboxes = true,
	ShowFOV = true,
	EnemiesOnly = false, -- خليتها false افتراضياً عشان تشوف الكل أول ما تفتح وتتأكد من الألوان
	AimbotEnabled = true,
	MagicBulletEnabled = true,
	AimHeadOnly = true,
	FovRadius = 175,
}

local function getRootPart(model)
	if not model then return nil end
	return model:FindFirstChild("HumanoidRootPart")
		or model:FindFirstChild("Torso")
		or model:FindFirstChild("UpperTorso")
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

-- تنظيف أي واجهة سابقة
pcall(function()
	local oldGui = UiParent:FindFirstChild("WaseemAegisShooterGui")
	if oldGui then
		oldGui:Destroy()
	end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "WaseemAegisShooterGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = UiParent

-- دائرة FOV دائرية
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
FovStroke.Color = Color3.fromRGB(0, 255, 180)
FovStroke.Transparency = 0.15

-- نافذة المنيو
local MenuFrame = Instance.new("Frame")
MenuFrame.Name = "MenuFrame"
MenuFrame.Size = UDim2.fromOffset(335, 455)
MenuFrame.Position = UDim2.fromOffset(40, 100)
MenuFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
MenuFrame.BorderSizePixel = 0
MenuFrame.Active = true
MenuFrame.Draggable = true
MenuFrame.Visible = true
MenuFrame.Parent = ScreenGui

Instance.new("UICorner", MenuFrame).CornerRadius = UDim.new(0, 10)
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

local function addLabel(txt, order, col)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, 22)
	l.BackgroundTransparency = 1
	l.Text = txt
	l.TextColor3 = col or Color3.fromRGB(235, 242, 250)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 13
	l.TextXAlignment = Enum.TextXAlignment.Right
	l.LayoutOrder = order
	l.Parent = MenuFrame
	return l
end

local function addToggle(name, initial, order, cb)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 32)
	b.Font = Enum.Font.GothamSemibold
	b.TextSize = 13
	b.LayoutOrder = order
	b.Parent = MenuFrame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)

	local val = initial
	local function paint()
		b.Text = (val and "[مفعل] " or "[معطل] ") .. name
		b.BackgroundColor3 = val and Color3.fromRGB(0, 175, 125) or Color3.fromRGB(35, 43, 60)
		b.TextColor3 = val and Color3.fromRGB(8, 14, 20) or Color3.fromRGB(220, 228, 240)
	end
	paint()

	b.MouseButton1Click:Connect(function()
		val = not val
		paint()
		cb(val)
	end)
	return b
end

addLabel("AEGIS SHOOTER MENU", 1, Color3.fromRGB(0, 229, 168))
local ScanCountLbl = addLabel("المكتشف في الماب: 0", 2, Color3.fromRGB(255, 215, 90))
local TargetStatusLbl = addLabel("الهدف: لا يوجد", 3, Color3.fromRGB(140, 215, 255))

addToggle("Aimbot سلس وقوي", State.AimbotEnabled, 4, function(v)
	State.AimbotEnabled = v
end)

addToggle("Magic Bullet (توجيه الطلقة)", State.MagicBulletEnabled, 5, function(v)
	State.MagicBulletEnabled = v
end)

addToggle("استهداف الرأس (Head)", State.AimHeadOnly, 6, function(v)
	State.AimHeadOnly = v
end)

addToggle("تجاهل الأصحاب (أعداء فقط)", State.EnemiesOnly, 7, function(v)
	State.EnemiesOnly = v
end)

addToggle("كشف الأماكن وراء الجدران (ESP)", State.ShowESP, 8, function(v)
	State.ShowESP = v
end)

addToggle("إظهار الرؤوس والأسماء (Head)", State.ShowHeads, 9, function(v)
	State.ShowHeads = v
end)

addToggle("إظهار Hitbox", State.ShowHitboxes, 10, function(v)
	State.ShowHitboxes = v
end)

addToggle("دائرة FOV الدائرية", State.ShowFOV, 11, function(v)
	State.ShowFOV = v
	FovCircle.Visible = v
end)

-- تتبع الكيانات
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

	local shouldShow = (not State.EnemiesOnly) or (not rec.friend)
	if not shouldShow then
		if rec.highlight then rec.highlight:Destroy(); rec.highlight = nil end
		if rec.box then rec.box:Destroy(); rec.box = nil end
		if rec.tag then rec.tag:Destroy(); rec.tag = nil end
		return
	end

	local color = isLocked and Color3.fromRGB(0, 255, 255)
		or (rec.friend and Color3.fromRGB(45, 220, 110) or Color3.fromRGB(255, 50, 85))

	if State.ShowESP then
		if not rec.highlight then
			local okHl, hl = pcall(function()
				local h = Instance.new("Highlight")
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.FillTransparency = 0.62
				h.OutlineTransparency = 0.08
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

	if State.ShowHitboxes then
		if not rec.box then
			local okBx, bx = pcall(function()
				local b = Instance.new("BoxHandleAdornment")
				b.AlwaysOnTop = true
				b.ZIndex = 5
				b.Transparency = 0.58
				b.Size = Vector3.new(4.2, 5.8, 3.0)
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
		end
	elseif rec.box then
		rec.box:Destroy()
		rec.box = nil
	end

	if State.ShowHeads and head then
		if not rec.tag then
			local bg = Instance.new("BillboardGui")
			bg.AlwaysOnTop = true
			bg.Size = UDim2.fromOffset(170, 32)
			bg.StudsOffset = Vector3.new(0, 2.3, 0)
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

-- Magic Bullet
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
				if State.MagicBulletEnabled and self == workspace then
					local part = MagicBullet.GetTargetPart()
					if part then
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
						elseif method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" then
							local args = { ... }
							local ray = args[1]
							if typeof(ray) == "Ray" then
								local mag = math.max(ray.Direction.Magnitude, CONFIG.MaxRayDistance)
								local newDir = (part.Position - ray.Origin).Unit * mag
								args[1] = Ray.new(ray.Origin, newDir)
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

-- فحص دوري للكيانات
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

-- حلقة الكاميرا والـ Aimbot
RunService:BindToRenderStep("WaseemAegisShooterLoop", Enum.RenderPriority.Camera.Value + 1, function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	FovCircle.Size = UDim2.fromOffset(State.FovRadius * 2, State.FovRadius * 2)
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
