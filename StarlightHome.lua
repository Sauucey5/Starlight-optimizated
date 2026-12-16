--[[
	StarlightHome: shared default Home tab for Starlight scripts.
	Built only from the documented Starlight API (Tab, Groupbox, Label, Paragraph, Button, Input).

	Paste this block right after you create your Window, or host it and loadstring it.
	Call it BEFORE you create your other tabs so Home appears first.

	    local Home = BuildHome(Starlight, Window, {
	        SectionName   = "MAIN",
	        DiscordInvite = "https://discord.gg/yourinvite",
	        Tip           = "Your pinned controls live in Settings.",
	        GetFeatureCount = function() return 0 end,   -- your own function
	        OnDashboard   = function() end,              -- your own function
	        OnPauseAll    = function() end,              -- your own function
	    })
]]

local function BuildHome(Starlight, Window, opts)
	opts = opts or {}

	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local StatsService = game:GetService("Stats")
	local TeleportService = game:GetService("TeleportService")
	local LocalPlayer = Players.LocalPlayer

	local startTime = os.clock()
	local connections, alive = {}, true

	-- Helpers
	local function notify(title, content)
		Starlight:Notification({ Title = title, Content = content, Duration = 4 })
	end

	local function copy(text, what)
		if setclipboard then
			pcall(setclipboard, text)
			notify("Copied", what .. " copied to clipboard.")
		else
			notify("Unavailable", "Your executor has no clipboard function.")
		end
	end

	local function mask(name)
		if #name <= 2 then return name end
		return name:sub(1, 2) .. string.rep("*", #name - 2)
	end

	local function formatTime(seconds)
		seconds = math.floor(seconds)
		return string.format("%dm %02ds", seconds // 60, seconds % 60)
	end

	local function extractJobId(text)
		return text:match("%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x")
	end

	-- Layout
	local Section = Window:CreateTabSection(opts.SectionName or "MAIN")
	local Tab = Section:CreateTab({ Name = "Home", Columns = 2, Icon = opts.Icon or 0 }, "home")

	-- Column 1: Welcome
	local Welcome = Tab:CreateGroupbox({ Name = "Welcome", Column = 1, Style = 1 }, "welcome")
	Welcome:CreateParagraph({
		Name = "Welcome back",
		Content = mask(LocalPlayer.Name),
	}, "welcometext")

	-- Column 1: Quick actions
	local Quick = Tab:CreateGroupbox({ Name = "Quick actions", Column = 1, Style = 1 }, "quick")
	Quick:CreateButton({
		Name = "Dashboard",
		Callback = function()
			if opts.OnDashboard then
				pcall(opts.OnDashboard)
			else
				notify("Dashboard", "No dashboard is set for this script.")
			end
		end,
	}, "quickdash")
	Quick:CreateButton({
		Name = "Pause all",
		Callback = function()
			if opts.OnPauseAll then
				pcall(opts.OnPauseAll)
			else
				notify("Pause all", "No pause action is set for this script.")
			end
		end,
	}, "quickpause")

	-- Column 1: Server
	local Server = Tab:CreateGroupbox({ Name = "Server", Column = 1, Style = 1 }, "server")
	Server:CreateLabel({ Name = "This server" }, "srvtitle")
	Server:CreateLabel({ Name = "Place " .. game.PlaceId }, "srvplace")
	Server:CreateParagraph({ Name = "Job ID", Content = game.JobId ~= "" and game.JobId or "Studio / no job id" }, "srvjob")
	Server:CreateButton({
		Name = "Copy Job ID",
		Callback = function() copy(game.JobId, "Job ID") end,
	}, "srvcopyjob")
	Server:CreateButton({
		Name = "Copy join script",
		Callback = function()
			copy(
				string.format(
					'game:GetService("TeleportService"):TeleportToPlaceInstance(%d, "%s", game.Players.LocalPlayer)',
					game.PlaceId,
					game.JobId
				),
				"Join script"
			)
		end,
	}, "srvcopyscript")
	Server:CreateDivider()

	local pendingJoin = ""
	local JoinInput = Server:CreateInput({
		Name = "Join by Job ID",
		CurrentValue = "",
		PlaceholderText = "paste a Job ID or a join script",
		MaxCharacters = -1,
		IgnoreConfig = true,
		Callback = function(text) pendingJoin = text end,
	}, "srvjoininput")
	Server:CreateButton({
		Name = "Join server",
		Callback = function()
			local jobId = extractJobId(pendingJoin)
			if not jobId then
				notify("Join failed", "No valid Job ID found in the text.")
				return
			end
			local ok, err = pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, jobId, LocalPlayer)
			if not ok then notify("Join failed", tostring(err)) end
		end,
	}, "srvjoin")
	Server:CreateButton({
		Name = "Clear",
		Callback = function()
			pendingJoin = ""
			JoinInput:Set({ CurrentValue = "" })
		end,
	}, "srvclear")

	-- Column 2: Status
	local Status = Tab:CreateGroupbox({ Name = "Status", Column = 2, Style = 1 }, "status")
	local lblSession = Status:CreateLabel({ Name = "Session: 0m 00s" }, "stsession")
	local lblFeatures = Status:CreateLabel({ Name = "Features on: 0" }, "stfeatures")
	local lblFps = Status:CreateLabel({ Name = "FPS: --" }, "stfps")
	local lblPing = Status:CreateLabel({ Name = "Ping: -- ms" }, "stping")
	local lblPlayers = Status:CreateLabel({ Name = "Players: --" }, "stplayers")

	-- Column 2: Community
	local Community = Tab:CreateGroupbox({ Name = "Community", Column = 2, Style = 1 }, "community")
	Community:CreateParagraph({
		Name = "Discord",
		Content = "Updates, support and new panels are announced on Discord.",
	}, "communitytext")
	Community:CreateButton({
		Name = "Copy Discord invite",
		Callback = function()
			if opts.DiscordInvite and opts.DiscordInvite ~= "" then
				copy(opts.DiscordInvite, "Discord invite")
			else
				notify("Discord", "No invite is set for this script.")
			end
		end,
	}, "communitycopy")

	-- Column 2: Tip
	local TipBox = Tab:CreateGroupbox({ Name = "Tip", Column = 2, Style = 1 }, "tip")
	TipBox:CreateParagraph({
		Name = "Tip",
		Content = opts.Tip or "Pinned and favorite controls are in Settings.",
	}, "tiptext")

	-- Live status loop (stopped on destroy)
	local frames, fps = 0, 0
	connections.fps = RunService.Heartbeat:Connect(function() frames += 1 end)

	task.spawn(function()
		while alive do
			task.wait(1)
			if not alive then break end
			fps, frames = frames, 0

			local ping = 0
			pcall(function()
				ping = math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue())
			end)

			local features = 0
			if opts.GetFeatureCount then
				local ok, n = pcall(opts.GetFeatureCount)
				if ok and type(n) == "number" then features = n end
			end

			pcall(function()
				lblSession:Set({ Name = "Session: " .. formatTime(os.clock() - startTime) })
				lblFeatures:Set({ Name = "Features on: " .. features })
				lblFps:Set({ Name = "FPS: " .. fps })
				lblPing:Set({ Name = "Ping: " .. ping .. " ms" })
				lblPlayers:Set({ Name = ("Players: %d / %d"):format(#Players:GetPlayers(), Players.MaxPlayers) })
			end)
		end
	end)

	Starlight:OnDestroy(function()
		alive = false
		for _, c in pairs(connections) do c:Disconnect() end
	end)

	return { Tab = Tab }
end

return BuildHome
