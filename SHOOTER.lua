-- Waseem AEGIS Leaderboard/Tab Team Reader + Smooth Head Aimbot + Magic Bullet + ESP

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")
local TeamsService = game:GetService("Teams")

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
local function detectGameAndMapProfile()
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
		MapType = isStrafeFps and "STRAFE FPS" or "Universal FPS",
		IsStrafeFps = isStrafeFps,
		Folders = #activeFolders > 0 and activeFolders or candidateFolders,
		Smoothness = isStrafeFps and 0.16 or 0.14,
	}
end

local Profile = detectGameAndMapProfile()

-- ==========================================
-- 2. الإعدادات والحالة
-- ==========================================
local CONFIG = {
	EntityFolders = Profile.Folders,
	ScanInterval = 0.35,
	LeaderboardScanInterval = 0.80,
	AimSmoothness = Profile.Smoothness,
	AimMode = "CAMERA", -- "CAMERA" أو "MOUSE_DELTA"
	MaxRayDistance = 4000,
	IsStrafeFps = Profile.IsStrafeFps,
}

local ESP_MODES = { "TACTICAL", "CLEAN", "HEAD_ONLY" }
local AIM_MODES = { "CAMERA", "MOUSE_DELTA" }
local aimModeIndex = 1

local State = {
	MenuVisible = true,
	ShowESP = true,
	EspModeIndex = 1,
	ShowFOV = true,
	EnemiesOnly = true,
	UseTabBoardReader = true,
	AimbotEnabled = true,
	MagicBulletEnabled = true,
	StrictWallCheck = true,
	FovRadius = 185,
}

-- ==========================================
-- 3. قراءة قائمة Leaderboard / Tab وتحديد الفرق
-- ==========================================
local TabBoardTeams = {} -- [Player] = teamSignature

local function colorBucket(col3)
	if typeof(col3) ~= "Color3" then
		return nil
	end
	local r = math.floor(col3.R * 6 + 0.5)
	local g = math.floor(col3.G * 6 + 0.5)
	local b = math.floor(col3.B * 6 + 0.5)
	if r <= 1 and g <= 1 and b <= 1 then
		return nil
	end
	return string.format("COL_%d_%d_%d", r, g, b)
end

local function isBoardKeyword(str)
	local s = string.lower(tostring(str or ""))
	return string.find(s, "leader", 1, true) ~= nil
		or string.find(s, "score", 1, true) ~= nil
		or string.find(s, "board", 1, true) ~= nil
		or string.find(s, "tab", 1, true) ~= nil
		or string.find(s, "team", 1, true) ~= nil
		or string.find(s, "player", 1, true) ~= nil
		or string.find(s, "roster", 1, true) ~= nil
		or string.find(s, "match", 1, true) ~= nil
end

local function refreshLeaderboardTeams()
	local map = {}
	local allPlayers = Players:GetPlayers()

	-- أ) ربط مباشر من Teams / leaderstats / Attributes
	for _, plr in ipairs(allPlayers) do
		if plr.Team then
			map[plr] = "TEAM:" .. tostring(plr.Team.Name)
		elseif plr.TeamColor and plr.TeamColor ~= BrickColor.new("Medium stone grey") then
			map[plr] = "TCOLOR:" .. tostring(plr.TeamColor.Name)
		end

		local ls = plr:FindFirstChild("leaderstats")
		if ls then
			for _, stat in ipairs(ls:GetChildren()) do
				local n = string.lower(stat.Name)
				if string.find(n, "team", 1, true) or string.find(n, "side", 1, true) or string.find(n, "squad", 1, true) then
					local v = tostring(stat.Value or "")
					if v ~= "" then
						map[plr] = "STAT:" .. string.lower(v)
					end
				end
			end
		end
	end

	-- ب) قراءة قوائم الـ Leaderboard / Tab داخل PlayerGui و CoreGui بدون إجهاد
	if State.UseTabBoardReader then
		local rootsToScan = {}
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		if pg then
			table.insert(rootsToScan, pg)
		end
		pcall(function()
			local cg = game:GetService("CoreGui")
			if cg then
				table.insert(rootsToScan, cg)
			end
		end)

		for _, root in ipairs(rootsToScan) do
			for _, guiObj in ipairs(root:GetChildren()) do
				if guiObj ~= UiParent and (guiObj:IsA("ScreenGui") or guiObj:IsA("Frame")) then
					local nameMatches = isBoardKeyword(guiObj.Name)
					local scannedNodes = 0
					for _, desc in ipairs(guiObj:GetDescendants()) do
						scannedNodes += 1
						if scannedNodes > 450 then
							break
						end

						if desc:IsA("TextLabel") or desc:IsA("TextButton") then
							local txt = tostring(desc.Text or "")
							if #txt >= 2 and #txt <= 45 then
								for _, plr in ipairs(allPlayers) do
									if not map[plr] then
										local pName = plr.Name
										local dName = plr.DisplayName
										local matched = (txt == pName)
											or (dName and dName ~= "" and txt == dName)
											or (string.find(txt, pName, 1, true) ~= nil)
											or (dName and dName ~= "" and string.find(txt, dName, 1, true) ~= nil)

										if matched then
											local sig = nil
											local ancestor = desc.Parent
											for _ = 1, 4 do
												if not ancestor or ancestor == guiObj then
													break
												end
												local aName = string.lower(ancestor.Name)
												if string.find(aName, "red", 1, true) or string.find(aName, "alpha", 1, true) or string.find(aName, "team1", 1, true) or string.find(aName, "team_1", 1, true) then
													sig = "BOARD:SIDE1"
													break
												elseif string.find(aName, "blue", 1, true) or string.find(aName, "beta", 1, true) or string.find(aName, "team2", 1, true) or string.find(aName, "team_2", 1, true) then
													sig = "BOARD:SIDE2"
													break
												end

												if ancestor:IsA("GuiObject") and ancestor.BackgroundTransparency < 0.85 then
													local cb = colorBucket(ancestor.BackgroundColor3)
													if cb then
														sig = "BOARD:" .. cb
														break
													end
												end
												ancestor = ancestor.Parent
											end

											if not sig and nameMatches then
												local tb = colorBucket(desc.TextColor3)
												if tb then
													sig = "BOARD_TXT:" .. tb
												end
											end

											if sig then
												map[plr] = sig
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end

	TabBoardTeams = map
end

-- ==========================================
-- 4. أدوات الكيانات، تحديد الأصحاب/الأعداء، وفحص الرؤية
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

local function normalizeTeamValue(val)
	if val == nil then return nil end
	if typeof(val) == "BrickColor" then
		return val.Name
	end
	if typeof(val) == "Color3" then
		return string.format("%.2f,%.2f,%.2f", val.R, val.G, val.B)
	end
	return string.lower(string.gsub(tostring(val), "%s+", ""))
end

local TEAM_ATTR_KEYS = { "Team", "Squad", "Faction", "Side", "Alliance", "TeamName", "TeamColor" }

local function getEntityTeamKey(model)
	local plr = Players:GetPlayerFromCharacter(model)

	if plr then
		if State.UseTabBoardReader and TabBoardTeams[plr] then
			return TabBoardTeams[plr]
		end
		if plr.Team then
			return "TEAM:" .. tostring(plr.Team.Name)
		end
		if plr.TeamColor and plr.TeamColor ~= BrickColor.new("Medium stone grey") then
			return "TCOLOR:" .. tostring(plr.TeamColor.Name)
		end
		for _, key in ipairs(TEAM_ATTR_KEYS) do
			local v = plr:GetAttribute(key)
			if v ~= nil and normalizeTeamValue(v) ~= "" then
				return "PATTR:" .. key .. ":" .. normalizeTeamValue(v)
			end
		end
	end

	if model then
		for _, key in ipairs(TEAM_ATTR_KEYS) do
			local v = model:GetAttribute(key)
			if v ~= nil and normalizeTeamValue(v) ~= "" then
				return "MATTR:" .. key .. ":" .. normalizeTeamValue(v)
			end
		end

		local parent = model.Parent
		if parent and parent ~= workspace then
			local pName = string.lower(parent.Name)
			if string.find(pName, "ally", 1, true) or string.find(pName, "friend", 1, true) or string.find(pName, "mate", 1, true) then
				return "GROUP:ALLY"
			elseif string.find(pName, "enemy", 1, true) or string.find(pName, "hostile", 1, true) or string.find(pName, "bot", 1, true) then
				return "GROUP:ENEMY_" .. tostring(model:GetDebugId())
			elseif parent:IsA("Folder") or parent:IsA("Model") then
				return "PARENT:" .. tostring(parent.Name)
			end
		end
	end

	return nil
end

local function getLocalTeamKey()
	if State.UseTabBoardReader and TabBoardTeams[LocalPlayer] then
		return TabBoardTeams[LocalPlayer]
	end
	if LocalPlayer.Team then
		return "TEAM:" .. tostring(LocalPlayer.Team.Name)
	end
	if LocalPlayer.TeamColor and LocalPlayer.TeamColor ~= BrickColor.new("Medium stone grey") then
		return "TCOLOR:" .. tostring(LocalPlayer.TeamColor.Name)
	end
	for _, key in ipairs(TEAM_ATTR_KEYS) do
		local v = LocalPlayer:GetAttribute(key)
		if v ~= nil and normalizeTeamValue(v) ~= "" then
			return "PATTR:" .. key .. ":" .. normalizeTeamValue(v)
		end
	end
	if LocalPlayer.Character then
		for _, key in ipairs(TEAM_ATTR_KEYS) do
			local v = LocalPlayer.Character:GetAttribute(key)
			if v ~= nil and normalizeTeamValue(v) ~= "" then
				return "MATTR:" .. key .. ":" .. normalizeTeamValue(v)
			end
		end
	end
	return nil
end

local function isTeammate(model)
	local plr = Players:GetPlayerFromCharacter(model)
	if plr == LocalPlayer or model == LocalPlayer.Character then
		return true
	end

	local targetKey = getEntityTeamKey(model)
	if targetKey == "GROUP:ALLY" then
		return true
	end

	local myKey = getLocalTeamKey()
	if myKey and targetKey then
		local myClean = string.gsub(myKey, "^[A-Z_]+:", "")
		local targetClean = string.gsub(targetKey, "^[A-Z_]+:", "")
		if myClean ~= "" and myClean == targetClean then
			return true
		end
		return myKey == targetKey
	end

	if plr and LocalPlayer.TeamColor and plr.TeamColor == LocalPlayer.TeamColor then
		if LocalPlayer.TeamColor ~= BrickColor.new("Medium stone grey") then
			return true
		end
	end

	return false
end

local function isValidEntityModel(model)
	if not model or not model:IsA("Model") or model == LocalPlayer.Character then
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

	return (head ~= nil) and (root ~= nil)
end

-- فحص الرؤية مع تجاهل الأجزاء غير الصلبة أو شبه الشفافة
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
-- 5. واجهة المستخدم + إخفاء/إظهار + سلايدرات
-- ==========================================
pcall(function()
	local oldGui = UiParent:FindFirstChild("WaseemAegisTabBoardGui")
	if oldGui then
		oldGui:Destroy()
	end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "WaseemAegisTabBoardGui"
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
MenuFrame.Size = UDim2.fromOffset(345, 565)
MenuFrame.Position = UDim2.fromOffset(36, 72)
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
TitleLbl.Position = UDim2.new(0, 0, 0, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "AEGIS TAB/BOARD + HEAD + MAGIC"
TitleLbl.TextColor3 = Color3.fromRGB(0, 235, 175)
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 12.5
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
	holder.Size = UDim2.new(1, 0, 0, 40)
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
	lbl.Size = UDim2.new(1, -14, 0, 18)
	lbl.Position = UDim2.fromOffset(7, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = fmt(initialVal)
	lbl.TextColor3 = Color3.fromRGB(220, 240, 255)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11.5
	lbl.TextXAlignment = Enum.TextXAlignment.Right
	lbl.Parent = holder

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -20, 0, 7)
	track.Position = UDim2.fromOffset(10, 25)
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
local ScanCountLbl = addLabel("أعداء: 0 | أصحاب: 0", 3, Color3.fromRGB(255, 215, 90))
local TargetStatusLbl = addLabel("الهدف المقفل: لا يوجد", 4, Color3.fromRGB(140, 215, 255))

addToggle("Aimbot سلس على الرأس", State.AimbotEnabled, 5, function(v)
	State.AimbotEnabled = v
end)

addToggle("Magic Bullet على الرأس", State.MagicBulletEnabled, 6, function(v)
	State.MagicBulletEnabled = v
end)

addToggle("تفعيل الكشف (ESP)", State.ShowESP, 7, function(v)
	State.ShowESP = v
end)

addToggle("قراءة فرق TAB / Leaderboard", State.UseTabBoardReader, 8, function(v)
	State.UseTabBoardReader = v
	refreshLeaderboardTeams()
end)

addToggle("فحص الجدران (Wall Check)", State.StrictWallCheck, 9, function(v)
	State.StrictWallCheck = v
end)

addToggle("تجاهل الأصحاب (أعداء فقط)", State.EnemiesOnly, 10, function(v)
	State.EnemiesOnly = v
end)

local AimModeBtn = Instance.new("TextButton")
AimModeBtn.Size = UDim2.new(1, 0, 0, 28)
AimModeBtn.BackgroundColor3 = Color3.fromRGB(34, 48, 76)
AimModeBtn.TextColor3 = Color3.fromRGB(170, 238, 255)
AimModeBtn.Font = Enum.Font.GothamBold
AimModeBtn.TextSize = 11.5
AimModeBtn.LayoutOrder = 11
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
ModeBtn.Size = UDim2.new(1, 0, 0, 28)
ModeBtn.BackgroundColor3 = Color3.fromRGB(34, 46, 72)
ModeBtn.TextColor3 = Color3.fromRGB(165, 235, 255)
ModeBtn.Font = Enum.Font.GothamBold
ModeBtn.TextSize = 11.5
ModeBtn.LayoutOrder = 12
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

addSlider("سلاسة Aimbot", 0.04, 0.50, CONFIG.AimSmoothness, true, 13, function(v)
	CONFIG.AimSmoothness = v
end)

addSlider("حجم دائرة FOV", 50, 450, State.FovRadius, false, 14, function(v)
	State.FovRadius = v
	FovCircle.Size = UDim2.fromOffset(v * 2, v * 2)
end)

-- ==========================================
-- 6. نظام الكشف (ESP) الموحّد والسلس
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
				else
					for _, sub in ipairs(child:GetChildren()) do
						if sub:IsA("Model") then
							pushModel(sub)
						end
					end
				end
			end
		end
	end

	for _, child in ipairs(workspace:GetChildren()) do
		if child:IsA("Model") then
			pushModel(child)
		end
	end

	return listModels
end

local function getAimPart(model)
	return getHeadPart(model)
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

	local isFriend = rec.friend
	local show = State.ShowESP and visibleOnScreen and ((not State.EnemiesOnly) or (not isFriend))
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
		or (isFriend and Color3.fromRGB(55, 235, 120) or Color3.fromRGB(255, 65, 100))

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
		local roleTag = isFriend and "[ALLY] " or ""
		local lockTag = isLocked and " [LOCK]" or ""
		local labelText = string.format("%s%s • %dm%s", roleTag, model.Name, distStuds, lockTag)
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
-- 7. Magic Bullet على الرأس (للأعداء المكشوفين فقط)
-- ==========================================
local MagicBullet = {}

function MagicBullet.GetTargetPart()
	if not State.MagicBulletEnabled then
		return nil
	end
	if LockedPart and LockedPart.Parent and LockedModel and isValidEntityModel(LockedModel) then
		if not (State.EnemiesOnly and isTeammate(LockedModel)) then
			if isPartVisible(LockedPart, LockedModel) then
				return LockedPart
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
									elseif (arg - part.Position).Magnitude > 1.5 and (arg - part.Position).Magnitude < 300 then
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
-- 8. تحديث دوري لقائمة TAB/Leaderboard والكيانات + Aimbot سلس
-- ==========================================
task.spawn(function()
	refreshLeaderboardTeams()
	while true do
		task.wait(CONFIG.LeaderboardScanInterval)
		refreshLeaderboardTeams()
	end
end)

task.spawn(function()
	while true do
		task.wait(CONFIG.ScanInterval)
		local found = collectAllEntities()
		local activeSet = {}
		local enemyCount = 0
		local allyCount = 0

		for _, model in ipairs(found) do
			activeSet[model] = true
			local friend = isTeammate(model)
			if friend then
				allyCount += 1
			else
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

		ScanCountLbl.Text = string.format("أعداء: %d | أصحاب: %d", enemyCount, allyCount)
	end
end)

RunService:BindToRenderStep("WaseemAegisTabBoardLoop", Enum.RenderPriority.Camera.Value + 1, function(dt)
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
		local canLock = (not State.EnemiesOnly) or (not rec.friend)
		local part = getAimPart(model)
		local onScreen = false

		if part then
			local screenPt, vis = cam:WorldToViewportPoint(part.Position)
			onScreen = vis and (screenPt.Z > 0)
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

	LockedPart = bestPart
	LockedModel = bestModel

	if bestModel and Entities[bestModel] then
		renderEntityEsp(Entities[bestModel], true, true)
		TargetStatusLbl.Text = "الهدف المقفل: " .. bestModel.Name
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
