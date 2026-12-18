local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local RAW_GIST_URL = "https://gist.githubusercontent.com/Mart1sddd/216f474e4a1fa9d7516e237a88c286cf/raw"
local currentPlaceId = game.PlaceId

-- Junkie public SDK config (no protected script loader)
local JUNKY_SERVICE = "122279"      -- Service name or numeric ID
local JUNKY_IDENTIFIER = "1246161" -- Your Junkie account ID
local JUNKY_PROVIDER = "34576"    -- Provider name or numeric ID

local KEY_FILE_PATH = "JunkieSavedKey_" .. tostring(Players.LocalPlayer.UserId) .. ".txt"

local function compileLuau(src: string): ((...any) -> (...any)?, string?)
	if type(loadstring) ~= "function" then
		return nil, "loadstring is unavailable in this environment"
	end
	local fn, err = (loadstring :: (string) -> (((...any) -> (...any))?, string?))(src)
	return fn, err
end

local function withCacheBuster(url: string): string
	local sep = "?"
	if url:find("?", 1, true) then
		sep = "&"
	end
	return url .. sep .. "t=" .. tostring(os.time())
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
			local trimmed = content:match("^%s*(.-)%s*$")
			if trimmed and trimmed ~= "" then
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

-- Load Junkie SDK
local sdkOk, Junkie = pcall(function()
	return loadstring(game:HttpGet("https://jnkie.com/sdk/library.lua"))()
end)

if not sdkOk or type(Junkie) ~= "table" then
	warn("Failed to load Junkie SDK:", Junkie)
	return
end

Junkie.service = JUNKY_SERVICE
Junkie.identifier = JUNKY_IDENTIFIER
Junkie.provider = JUNKY_PROVIDER

local function validateKey(key: string): (boolean, string)
	local cleanKey = key:match("^%s*(.-)%s*$") or ""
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
		return true, "Key valid!"
	end

	local errMsg = (type(res) == "table" and type(res.error) == "string" and res.error) or "Invalid or expired key."
	return false, errMsg
end

local function promptKeyViaGui(): string?
	local parentGui: Instance = CoreGui
	pcall(function()
		if gethui then
			parentGui = gethui()
		end
	end)

	-- Remove old GUI if re-executed
	local existing = parentGui:FindFirstChild("JunkieKeyGui")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "JunkieKeyGui"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = parentGui

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(360, 195)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
	frame.BorderSizePixel = 0
	frame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -24, 0, 32)
	title.Position = UDim2.fromOffset(12, 10)
	title.BackgroundTransparency = 1
	title.Text = "Key System"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextSize = 18
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = frame

	local keyBox = Instance.new("TextBox")
	keyBox.Size = UDim2.new(1, -24, 0, 38)
	keyBox.Position = UDim2.fromOffset(12, 48)
	keyBox.BackgroundColor3 = Color3.fromRGB(36, 36, 42)
	keyBox.BorderSizePixel = 0
	keyBox.PlaceholderText = "Enter your key..."
	keyBox.Text = ""
	keyBox.ClearTextOnFocus = false
	keyBox.TextColor3 = Color3.fromRGB(255, 255, 255)
	keyBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 160)
	keyBox.TextSize = 14
	keyBox.Font = Enum.Font.Gotham
	keyBox.Parent = frame

	local boxCorner = Instance.new("UICorner")
	boxCorner.CornerRadius = UDim.new(0, 6)
	boxCorner.Parent = keyBox

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -24, 0, 22)
	statusLabel.Position = UDim2.fromOffset(12, 92)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Text = "No saved valid key found."
	statusLabel.TextColor3 = Color3.fromRGB(190, 190, 200)
	statusLabel.TextSize = 12
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Parent = frame

	local submitBtn = Instance.new("TextButton")
	submitBtn.Size = UDim2.new(0.5, -18, 0, 38)
	submitBtn.Position = UDim2.fromOffset(12, 124)
	submitBtn.BackgroundColor3 = Color3.fromRGB(55, 125, 255)
	submitBtn.BorderSizePixel = 0
	submitBtn.Text = "Submit Key"
	submitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	submitBtn.TextSize = 14
	submitBtn.Font = Enum.Font.GothamBold
	submitBtn.Parent = frame

	local submitCorner = Instance.new("UICorner")
	submitCorner.CornerRadius = UDim.new(0, 6)
	submitCorner.Parent = submitBtn

	local getKeyBtn = Instance.new("TextButton")
	getKeyBtn.Size = UDim2.new(0.5, -18, 0, 38)
	getKeyBtn.Position = UDim2.new(0.5, 6, 0, 124)
	getKeyBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 58)
	getKeyBtn.BorderSizePixel = 0
	getKeyBtn.Text = "Get Key"
	getKeyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	getKeyBtn.TextSize = 14
	getKeyBtn.Font = Enum.Font.GothamBold
	getKeyBtn.Parent = frame

	local getKeyCorner = Instance.new("UICorner")
	getKeyCorner.CornerRadius = UDim.new(0, 6)
	getKeyCorner.Parent = getKeyBtn

	local authenticatedKey: string? = nil
	local busy = false

	getKeyBtn.MouseButton1Click:Connect(function()
		if busy then
			return
		end
		busy = true
		statusLabel.Text = "Requesting key link..."

		local ok, link, err = pcall(function()
			return Junkie.get_key_link()
		end)

		busy = false

		if not ok then
			statusLabel.Text = "Failed to request key link."
			return
		end

		if link and tostring(link) ~= "" then
			if type(setclipboard) == "function" then
				pcall(setclipboard, tostring(link))
				statusLabel.Text = "Key link copied to clipboard!"
			else
				keyBox.Text = tostring(link)
				statusLabel.Text = "Link placed in box (clipboard unavailable)."
			end
		elseif tostring(err) == "RATE_LIMITTED" then
			statusLabel.Text = "Rate limited. Wait a moment and retry."
		else
			statusLabel.Text = "Could not get link: " .. tostring(err)
		end
	end)

	submitBtn.MouseButton1Click:Connect(function()
		if busy then
			return
		end
		busy = true
		statusLabel.Text = "Checking key..."

		local candidate = keyBox.Text:match("^%s*(.-)%s*$") or ""
		local isValid, msg = validateKey(candidate)

		if isValid then
			saveKey(candidate)
			authenticatedKey = candidate
			screenGui:Destroy()
			busy = false
		else
			statusLabel.Text = msg
			busy = false
		end
	end)

	repeat
		task.wait(0.1)
	until authenticatedKey ~= nil or not screenGui.Parent

	return authenticatedKey
end

-- 1. Check saved key silently before showing GUI
local activeKey: string? = nil
local savedKey = loadSavedKey()
if savedKey then
	local ok = validateKey(savedKey)
	if ok then
		activeKey = savedKey
	end
end

-- 2. Show GUI if no valid saved key exists
if not activeKey then
	activeKey = promptKeyViaGui()
end

if not activeKey then
	return
end

getgenv().SCRIPT_KEY = activeKey

-- =========================================================
-- 3. YOUR ORIGINAL UN-OBFUSCATED GIST GAME LOADER BELOW
-- =========================================================
local ok, response = pcall(function()
	return game:HttpGet(withCacheBuster(RAW_GIST_URL))
end)

if not ok or type(response) ~= "string" then
	warn("Failed to fetch game list:", response)
	return
end

local gamesTable: { [any]: any }? = nil

-- Option A: Parse JSON first (matches standard Gist table format)
local jsonOk, decoded = pcall(function()
	return HttpService:JSONDecode(response)
end)
if jsonOk and type(decoded) == "table" then
	gamesTable = decoded
end

-- Option B: Fallback to Lua table via loadstring
if not gamesTable then
	local loadListSuccess, chunkOrErr = pcall(function()
		return compileLuau(response)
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
	return
end

local targetScript = gamesTable[currentPlaceId] or gamesTable[tostring(currentPlaceId)]
if not targetScript then
	warn("No script found for PlaceId:", currentPlaceId)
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
		return
	end
	scriptCode = fetched
end

if type(scriptCode) ~= "string" then
	warn("Invalid script code for PlaceId:", currentPlaceId)
	return
end

local compileOk, executableOrErr = pcall(function()
	return compileLuau(scriptCode)
end)

if not compileOk or type(executableOrErr) ~= "function" then
	warn("Failed to compile script:", executableOrErr)
	return
end

task.spawn(function()
	local runOk, runErr = pcall(executableOrErr)
	if not runOk then
		warn("Runtime error in game script:", runErr)
	end
end)
