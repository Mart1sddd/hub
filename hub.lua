local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer or Players.PlayerAdded:Wait()

local RAW_GIST_URL = "https://gist.githubusercontent.com/Mart1sddd/216f474e4a1fa9d7516e237a88c286cf/raw"
local currentPlaceId = game.PlaceId

-- Junkie public SDK config (no protected script loader)
local JUNKY_SERVICE = "122279"
local JUNKY_IDENTIFIER = "1246161"
local JUNKY_PROVIDER = "34576"

local KEY_FILE_PATH = "JunkieSavedKey_" .. tostring(player.UserId) .. ".txt"

local function trim(s: string): string
	return s:match("^%s*(.-)%s*$") or ""
end

local function compileLuau(src: string): ((...any) -> (...any)?, string?)
	if type(loadstring) ~= "function" then
		return nil, "loadstring is unavailable in this environment."
	end
	local fn, err = (loadstring :: (string) -> (((...any) -> (...any))?, string?))(src)
	return fn, err
end

local function withCacheBuster(url: string): string
	local sep = if url:find("?", 1, true) then "&" else "?"
	return url .. sep .. "t=" .. tostring(os.time())
end

local function getParentGui(): Instance
	local parentGui: Instance = CoreGui
	pcall(function()
		if gethui then
			parentGui = gethui()
		end
	end)
	return parentGui
end

local function readClipboardSafe(): string?
	if type(getclipboard) == "function" then
		local ok, val = pcall(getclipboard)
		if ok and type(val) == "string" then
			local cleaned = trim(val)
			if cleaned ~= "" then
				return cleaned
			end
		end
	end
	return nil
end

-- Closable notification banner for errors / unsupported games
local function showBanner(message: string, tone: ("info" | "warn" | "error")?, duration: number?)
	local accentColor = if tone == "error"
		then Color3.fromRGB(239, 68, 68)
		elseif tone == "warn" then Color3.fromRGB(245, 158, 11)
		else Color3.fromRGB(34, 197, 94)

	local parentGui = getParentGui()
	local existing = parentGui:FindFirstChild("JunkieLoaderBanner")
	if existing then
		existing:Destroy()
	end

	local bannerGui = Instance.new("ScreenGui")
	bannerGui.Name = "JunkieLoaderBanner"
	bannerGui.ResetOnSpawn = false
	bannerGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bannerGui.Parent = parentGui

	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(410, 56)
	card.Position = UDim2.new(0.5, 0, 0, -70)
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.BackgroundColor3 = Color3.fromRGB(20, 22, 27)
	card.BorderSizePixel = 0
	card.Parent = bannerGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(42, 46, 56)
	stroke.Thickness = 1
	stroke.Parent = card

	local stripe = Instance.new("Frame")
	stripe.Size = UDim2.new(0, 4, 1, -14)
	stripe.Position = UDim2.fromOffset(8, 7)
	stripe.BackgroundColor3 = accentColor
	stripe.BorderSizePixel = 0
	stripe.Parent = card

	local stripeCorner = Instance.new("UICorner")
	stripeCorner.CornerRadius = UDim.new(1, 0)
	stripeCorner.Parent = stripe

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -56, 1, -8)
	label.Position = UDim2.fromOffset(20, 4)
	label.BackgroundTransparency = 1
	label.Text = message
	label.TextColor3 = Color3.fromRGB(241, 245, 249)
	label.TextSize = 13
	label.Font = Enum.Font.GothamMedium
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextWrapped = true
	label.Parent = card

	local dismissBtn = Instance.new("TextButton")
	dismissBtn.Size = UDim2.fromOffset(26, 26)
	dismissBtn.Position = UDim2.new(1, -34, 0.5, -13)
	dismissBtn.BackgroundColor3 = Color3.fromRGB(32, 35, 43)
	dismissBtn.BorderSizePixel = 0
	dismissBtn.Text = "×"
	dismissBtn.TextColor3 = Color3.fromRGB(148, 163, 184)
	dismissBtn.TextSize = 16
	dismissBtn.Font = Enum.Font.GothamBold
	dismissBtn.Parent = card

	local dismissCorner = Instance.new("UICorner")
	dismissCorner.CornerRadius = UDim.new(0, 6)
	dismissCorner.Parent = dismissBtn

	local closing = false
	local function closeBanner()
		if closing or not bannerGui.Parent then
			return
		end
		closing = true
		local slideOut = TweenService:Create(
			card,
			TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 0, -70) }
		)
		slideOut:Play()
		slideOut.Completed:Wait()
		if bannerGui.Parent then
			bannerGui:Destroy()
		end
	end

	dismissBtn.MouseButton1Click:Connect(closeBanner)

	local slideIn = TweenService:Create(
		card,
		TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 16) }
	)
	slideIn:Play()

	task.delay(duration or 4.5, closeBanner)
end

local function loadSavedKey(): string?
	if type(isfile) == "function" and type(readfile) == "function" then
		local ok, content = pcall(function()
			if isfile(KEY_FILE_PATH) then
				return readfile(KEY_FILE_PATH)
			end
			return nil
		end)
		if ok and type(content) == "string" then
			local trimmed = trim(content)
			if trimmed ~= "" then
				return trimmed
			end
		end
	end
	return nil
end

local function saveKey(key: string)
	if type(writefile) == "function" then
		pcall(function()
			writefile(KEY_FILE_PATH, key)
		end)
	end
end

local function clearSavedKey()
	if type(delfile) == "function" and type(isfile) == "function" then
		pcall(function()
			if isfile(KEY_FILE_PATH) then
				delfile(KEY_FILE_PATH)
			end
		end)
	elseif type(writefile) == "function" then
		pcall(function()
			writefile(KEY_FILE_PATH, "")
		end)
	end
end

-- Start fetching Gist in parallel with SDK load and key checks
local gistResponse: string? = nil
local gistError: any = nil
local gistDone = false

task.spawn(function()
	local ok, res = pcall(function()
		return game:HttpGet(withCacheBuster(RAW_GIST_URL))
	end)
	if ok and type(res) == "string" then
		gistResponse = res
	else
		gistError = res
	end
	gistDone = true
end)

-- Load Junkie SDK
local sdkOk, Junkie = pcall(function()
	return loadstring(game:HttpGet("https://jnkie.com/sdk/library.lua"))()
end)

if not sdkOk or type(Junkie) ~= "table" then
	warn("Failed to load Junkie SDK:", Junkie)
	showBanner("Failed to load key system SDK. Check console for details.", "error")
	return
end

Junkie.service = JUNKY_SERVICE
Junkie.identifier = JUNKY_IDENTIFIER
Junkie.provider = JUNKY_PROVIDER

local function validateKey(key: string): (boolean, string)
	local cleanKey = trim(key)
	if cleanKey == "" then
		return false, "Please enter a key first."
	end

	local ok, res = pcall(function()
		return Junkie.check_key(cleanKey)
	end)

	if not ok then
		return false, "Could not reach key server. Try again."
	end

	if type(res) == "table" and res.valid == true then
		return true, "Key verified! Launching script..."
	end

	local errMsg = (type(res) == "table" and type(res.error) == "string" and res.error) or "Invalid or expired key."
	return false, errMsg
end

local function makeDraggable(dragHandle: GuiObject, target: GuiObject)
	local dragging = false
	local dragInput: InputObject? = nil
	local dragStart = Vector2.zero
	local startPos = target.Position

	dragHandle.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = target.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	dragHandle.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)
end

local function promptKeyViaGui(initialStatus: string?): string?
	local parentGui = getParentGui()

	local existing = parentGui:FindFirstChild("JunkieKeyGui")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "JunkieKeyGui"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = parentGui

	local hasClipboardRead = type(getclipboard) == "function"
	local frameHeight = if hasClipboardRead then 236 else 214

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(390, frameHeight)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 27)
	frame.BorderSizePixel = 0
	frame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(42, 46, 56)
	stroke.Thickness = 1
	stroke.Parent = frame

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 44)
	header.BackgroundTransparency = 1
	header.Parent = frame
	makeDraggable(header, frame)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -96, 1, 0)
	title.Position = UDim2.fromOffset(16, 0)
	title.BackgroundTransparency = 1
	title.Text = "Script Key System"
	title.TextColor3 = Color3.fromRGB(248, 250, 252)
	title.TextSize = 16
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	local divider = Instance.new("Frame")
	divider.Size = UDim2.new(1, -32, 0, 1)
	divider.Position = UDim2.fromOffset(16, 44)
	divider.BackgroundColor3 = Color3.fromRGB(36, 40, 49)
	divider.BorderSizePixel = 0
	divider.Parent = frame

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(28, 28)
	closeBtn.Position = UDim2.new(1, -42, 0, 8)
	closeBtn.BackgroundColor3 = Color3.fromRGB(32, 35, 43)
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = "×"
	closeBtn.TextColor3 = Color3.fromRGB(148, 163, 184)
	closeBtn.TextSize = 16
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Parent = header

	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 7)
	closeCorner.Parent = closeBtn

	local keyBox = Instance.new("TextBox")
	keyBox.Size = UDim2.new(1, -32, 0, 40)
	keyBox.Position = UDim2.fromOffset(16, 56)
	keyBox.BackgroundColor3 = Color3.fromRGB(30, 33, 41)
	keyBox.BorderSizePixel = 0
	keyBox.PlaceholderText = "Paste or type your key..."
	keyBox.Text = ""
	keyBox.ClearTextOnFocus = false
	keyBox.TextColor3 = Color3.fromRGB(248, 250, 252)
	keyBox.PlaceholderColor3 = Color3.fromRGB(100, 116, 139)
	keyBox.TextSize = 14
	keyBox.Font = Enum.Font.Gotham
	keyBox.Parent = frame

	local boxCorner = Instance.new("UICorner")
	boxCorner.CornerRadius = UDim.new(0, 8)
	boxCorner.Parent = keyBox

	local boxStroke = Instance.new("UIStroke")
	boxStroke.Color = Color3.fromRGB(48, 53, 65)
	boxStroke.Thickness = 1
	boxStroke.Parent = keyBox

	local statusY = 104
	local nextRowY = 136

	if hasClipboardRead then
		local pasteBtn = Instance.new("TextButton")
		pasteBtn.Size = UDim2.new(1, -32, 0, 28)
		pasteBtn.Position = UDim2.fromOffset(16, 102)
		pasteBtn.BackgroundColor3 = Color3.fromRGB(30, 33, 41)
		pasteBtn.BorderSizePixel = 0
		pasteBtn.Text = "Paste From Clipboard"
		pasteBtn.TextColor3 = Color3.fromRGB(147, 197, 253)
		pasteBtn.TextSize = 12
		pasteBtn.Font = Enum.Font.GothamMedium
		pasteBtn.Parent = frame

		local pasteCorner = Instance.new("UICorner")
		pasteCorner.CornerRadius = UDim.new(0, 6)
		pasteCorner.Parent = pasteBtn

		pasteBtn.MouseButton1Click:Connect(function()
			local clipText = readClipboardSafe()
			if clipText then
				keyBox.Text = clipText
				statusLabel.Text = "Pasted key from clipboard."
				statusLabel.TextColor3 = Color3.fromRGB(147, 197, 253)
			else
				statusLabel.Text = "Clipboard is empty or unreadable."
				statusLabel.TextColor3 = Color3.fromRGB(245, 158, 11)
			end
		end)

		statusY = 136
		nextRowY = 166
	end

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -32, 0, 22)
	statusLabel.Position = UDim2.fromOffset(16, statusY)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Text = initialStatus or "Enter a key or click Get Key."
	statusLabel.TextColor3 = Color3.fromRGB(148, 163, 184)
	statusLabel.TextSize = 12
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.TextTruncate = Enum.TextTruncate.AtEnd
	statusLabel.Parent = frame

	local function setStatus(msg: string, color: Color3)
		statusLabel.Text = msg
		statusLabel.TextColor3 = color
	end

	local submitBtn = Instance.new("TextButton")
	submitBtn.Size = UDim2.new(0.5, -21, 0, 38)
	submitBtn.Position = UDim2.fromOffset(16, nextRowY)
	submitBtn.BackgroundColor3 = Color3.fromRGB(59, 130, 246)
	submitBtn.BorderSizePixel = 0
	submitBtn.Text = "Submit Key"
	submitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	submitBtn.TextSize = 13
	submitBtn.Font = Enum.Font.GothamBold
	submitBtn.Parent = frame

	local submitCorner = Instance.new("UICorner")
	submitCorner.CornerRadius = UDim.new(0, 8)
	submitCorner.Parent = submitBtn

	local getKeyBtn = Instance.new("TextButton")
	getKeyBtn.Size = UDim2.new(0.5, -21, 0, 38)
	getKeyBtn.Position = UDim2.new(0.5, 5, 0, nextRowY)
	getKeyBtn.BackgroundColor3 = Color3.fromRGB(34, 37, 46)
	getKeyBtn.BorderSizePixel = 0
	getKeyBtn.Text = "Get Key"
	getKeyBtn.TextColor3 = Color3.fromRGB(226, 232, 240)
	getKeyBtn.TextSize = 13
	getKeyBtn.Font = Enum.Font.GothamBold
	getKeyBtn.Parent = frame

	local getKeyCorner = Instance.new("UICorner")
	getKeyCorner.CornerRadius = UDim.new(0, 8)
	getKeyCorner.Parent = getKeyBtn

	local authenticatedKey: string? = nil
	local closedByUser = false
	local busy = false

	local function closePrompt()
		if closedByUser or not screenGui.Parent then
			return
		end
		closedByUser = true
		screenGui:Destroy()
	end

	closeBtn.MouseButton1Click:Connect(closePrompt)
	closeBtn.MouseEnter:Connect(function()
		closeBtn.BackgroundColor3 = Color3.fromRGB(185, 28, 28)
		closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	end)
	closeBtn.MouseLeave:Connect(function()
		closeBtn.BackgroundColor3 = Color3.fromRGB(32, 35, 43)
		closeBtn.TextColor3 = Color3.fromRGB(148, 163, 184)
	end)

	local escConn = UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not gameProcessed and input.KeyCode == Enum.KeyCode.Escape then
			closePrompt()
		end
	end)

	getKeyBtn.MouseButton1Click:Connect(function()
		if busy or closedByUser then
			return
		end
		busy = true
		setStatus("Requesting key link...", Color3.fromRGB(148, 163, 184))

		local ok, link, err = pcall(function()
			return Junkie.get_key_link()
		end)

		busy = false
		if closedByUser or not screenGui.Parent then
			return
		end

		if not ok then
			setStatus("Failed to request key link.", Color3.fromRGB(248, 113, 113))
			return
		end

		if link and tostring(link) ~= "" then
			if type(setclipboard) == "function" then
				pcall(setclipboard, tostring(link))
				setStatus("Key link copied to clipboard!", Color3.fromRGB(74, 222, 128))
			else
				keyBox.Text = tostring(link)
				setStatus("Link placed in box (clipboard unavailable).", Color3.fromRGB(251, 191, 36))
			end
		elseif tostring(err) == "RATE_LIMITTED" then
			setStatus("Rate limited. Wait a moment and retry.", Color3.fromRGB(251, 191, 36))
		else
			setStatus("Could not get link: " .. tostring(err), Color3.fromRGB(248, 113, 113))
		end
	end)

	local function handleSubmit()
		if busy or closedByUser then
			return
		end
		busy = true
		setStatus("Checking key...", Color3.fromRGB(148, 163, 184))

		local candidate = trim(keyBox.Text)
		local isValid, msg = validateKey(candidate)

		if closedByUser or not screenGui.Parent then
			busy = false
			return
		end

		if isValid then
			saveKey(candidate)
			setStatus(msg, Color3.fromRGB(74, 222, 128))
			authenticatedKey = candidate
			task.wait(0.25)
			if screenGui.Parent then
				screenGui:Destroy()
			end
			busy = false
		else
			setStatus(msg, Color3.fromRGB(248, 113, 113))
			busy = false
		end
	end

	submitBtn.MouseButton1Click:Connect(handleSubmit)
	keyBox.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			handleSubmit()
		end
	end)

	repeat
		task.wait(0.1)
	until authenticatedKey ~= nil or closedByUser or not screenGui.Parent

	escConn:Disconnect()
	return authenticatedKey
end

-- 1. Check saved key silently before showing GUI (with brief banner if slow)
local activeKey: string? = nil
local promptStatus: string? = nil
local savedKey = loadSavedKey()

if savedKey then
	local checkDone = false
	local checkValid = false

	task.spawn(function()
		checkValid = validateKey(savedKey)
		checkDone = true
	end)

	local waited = 0
	while not checkDone and waited < 0.5 do
		waited += task.wait(0.05)
	end

	if not checkDone then
		showBanner("Checking saved key...", "info", 2)
		while not checkDone do
			task.wait(0.05)
		end
	end

	if checkValid then
		activeKey = savedKey
	else
		clearSavedKey()
		promptStatus = "Saved key expired or invalid. Enter a new key."
	end
end

-- 2. Show GUI if no valid saved key exists
if not activeKey then
	activeKey = promptKeyViaGui(promptStatus)
end

if not activeKey then
	return
end

getgenv().SCRIPT_KEY = activeKey

-- 3. Resolve Gist game list and load script for current PlaceId
while not gistDone do
	task.wait(0.05)
end

if type(gistResponse) ~= "string" then
	warn("Failed to fetch game list:", gistError)
	showBanner("Failed to fetch game list. Check console for details.", "error")
	return
end

local gamesTable: { [any]: any }? = nil

local jsonOk, decoded = pcall(function()
	return HttpService:JSONDecode(gistResponse)
end)
if jsonOk and type(decoded) == "table" then
	gamesTable = decoded
end

if not gamesTable then
	local loadListSuccess, chunkOrErr = pcall(function()
		return compileLuau(gistResponse)
	end)
	if loadListSuccess and type(chunkOrErr) == "function" then
		local runOk, result = pcall(chunkOrErr)
		if runOk and type(result) == "table" then
			gamesTable = result
		end
	end
end

if type(gamesTable) ~= "table" then
	warn("Could not parse Gist list into a table.")
	showBanner("Game list format is invalid. Check console for details.", "error")
	return
end

local targetScript = gamesTable[currentPlaceId] or gamesTable[tostring(currentPlaceId)]
if not targetScript then
	warn("No script found for PlaceId:", currentPlaceId)
	showBanner("This game (PlaceId " .. tostring(currentPlaceId) .. ") is not supported yet.", "warn", 5)
	return
end

local scriptCode = targetScript
if type(targetScript) == "string" and targetScript:match("^https?://") then
	local fetchUrl = withCacheBuster(targetScript)
	local fetchOk, fetched = pcall(function()
		return game:HttpGet(fetchUrl)
	end)
	if not fetchOk or type(fetched) ~= "string" then
		warn("Failed to fetch game script:", fetched)
		showBanner("Failed to download game script. Check console for details.", "error")
		return
	end
	scriptCode = fetched
end

if type(scriptCode) ~= "string" then
	warn("Invalid script code for PlaceId:", currentPlaceId)
	showBanner("Game script entry is invalid. Check console for details.", "error")
	return
end

local compileOk, executableOrErr = pcall(function()
	return compileLuau(scriptCode)
end)

if not compileOk or type(executableOrErr) ~= "function" then
	warn("Failed to compile script:", executableOrErr)
	showBanner("Failed to compile game script. Check console for details.", "error")
	return
end

task.spawn(function()
	local runOk, runErr = pcall(executableOrErr)
	if not runOk then
		warn("Runtime error in game script:", runErr)
		showBanner("Game script encountered a runtime error. Check console.", "error")
	end
end)
