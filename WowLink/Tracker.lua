-- WowLink tracker panel: one goal, styled like a quest in the objective tracker.

local WL = WowLink
local WIDTH = 250
local TEXT_W = WIDTH - 20

local f = CreateFrame("Frame", "WowLinkTracker", UIParent)
f:SetSize(WIDTH, 40)
f:SetClampedToScreen(true)
f:SetMovable(true)
f:SetFrameStrata("LOW")
f:Hide()

local bg = f:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(0, 0, 0, 0.30)

-- Header: goal title, click to collapse, drag to move
local header = CreateFrame("Button", nil, f)
header:SetPoint("TOPLEFT", 0, 0)
header:SetPoint("TOPRIGHT", 0, 0)
header:SetHeight(22)
header:RegisterForDrag("LeftButton")
header:RegisterForClicks("LeftButtonUp")

local tag = header:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
tag:SetPoint("TOPRIGHT", -6, -5)

local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", 6, -5)
title:SetPoint("RIGHT", tag, "LEFT", -4, 0)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)

local line = header:CreateTexture(nil, "ARTWORK")
line:SetColorTexture(1, 0.82, 0, 0.4)
line:SetHeight(1)
line:SetPoint("BOTTOMLEFT", 4, 0)
line:SetPoint("BOTTOMRIGHT", -4, 0)

-- LOCAL PATCH (bottom anchor, owner 12-17): the tracker is pinned by its bottom-left corner, so it
-- grows and shrinks upward and the nav bar / footer stay put under the mouse.
function WL:SavePos()
	local l, b = f:GetLeft(), f:GetBottom()
	if type(l) == "number" and type(b) == "number" then
		WowLinkDB.ui.pos = { "BOTTOMLEFT", "BOTTOMLEFT", l, b }
		f:ClearAllPoints()
		f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
	else
		local p, _, rp, x, y = f:GetPoint()
		WowLinkDB.ui.pos = { p, rp, x, y }
	end
	if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end -- we keep the position, not the layout cache
end

function WL:PlaceFrame()
	f:ClearAllPoints()
	local pos = WowLinkDB.ui.pos
	if pos then
		f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
		-- a position saved before the bottom anchor: convert it once the frame is laid out
		if pos[1] ~= "BOTTOMLEFT" and C_Timer then C_Timer.After(0.5, function() WL:SavePos() end) end
	else
		f:SetPoint("BOTTOMRIGHT", UIParent, "RIGHT", -60, -80)
	end
end

header:SetScript("OnDragStart", function()
	if not WowLinkDB.ui.locked then
		if WL.HideTargetButtons then WL:HideTargetButtons() end -- LOCAL PATCH (target buttons)
		f:StartMoving()
	end
end)
header:SetScript("OnDragStop", function()
	f:StopMovingOrSizing(); WL:SavePos()
	if WL.LayoutTargetButtons then WL:LayoutTargetButtons() end -- LOCAL PATCH (target buttons)
end)
header:SetScript("OnClick", function()
	WowLinkDB.ui.collapsed = not WowLinkDB.ui.collapsed
	WL:Render()
end)
header:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("WowLink", 0.31, 0.76, 0.97)
	GameTooltip:AddLine("Click to collapse or expand. Drag to move.", 0.8, 0.8, 0.8, true)
	GameTooltip:AddLine("/wl help for commands", 0.5, 0.5, 0.5)
	GameTooltip:Show()
end)
header:SetScript("OnLeave", GameTooltip_Hide)

-- Free text blocks
local function Block(font)
	local fs = f:CreateFontString(nil, "OVERLAY", font)
	fs:SetWidth(TEXT_W + 8)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(true)
	return fs
end
local summary = Block("GameFontHighlightSmall")
summary:SetTextColor(0.85, 0.85, 0.85)
local tips = Block("GameFontHighlightSmall")
tips:SetTextColor(0.55, 0.8, 1)

-- Footer: goal number and age, then links: copy / paste (any AI chat) and sync (AI agents)
local footer = CreateFrame("Frame", nil, f)
footer:SetHeight(14)
local footText = footer:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
footText:SetPoint("LEFT", 0, 0)
footText:SetJustifyH("LEFT")

local function FootLink(label, tipTitle, tipText, onClick, parent)
	local b = CreateFrame("Button", nil, parent or footer)
	local fs = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	fs:SetPoint("CENTER")
	fs:SetText("|cff4fc3f7[" .. label .. "]|r")
	b:SetSize(fs:GetStringWidth() + 4, 14)
	b.fs = fs
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine(tipTitle, 0.31, 0.76, 0.97)
		GameTooltip:AddLine(tipText, 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

local syncLink = FootLink("sync", "Sync (AI agents)",
	"Reloads the UI: saves your progress for an AI agent using tools/wl.py, and loads any goal it wrote.",
	function() WL:Sync() end)
syncLink:SetPoint("RIGHT", footer, "RIGHT", 0, 0)
local pasteLink = FootLink("paste", "Paste the AI's reply",
	"Paste your AI's reply here to load the goal it wrote.", function() WL:OpenImport() end)
pasteLink:SetPoint("RIGHT", syncLink, "LEFT", -2, 0)
local copyLink = FootLink("copy", "Copy for your AI",
	"Copies a report of your progress to paste into ChatGPT, Claude or any AI chat.", function() WL:OpenExport() end)
copyLink:SetPoint("RIGHT", pasteLink, "LEFT", -2, 0)
-- LOCAL PATCH (nav bar, owner 12-17): two-line nav bar, shown when there's more than one goal or sheet.
-- Line 1: the sheet name, hub and position (the old [mode] link: click cycles, right-click lists).
-- Line 2: [< Back]   [hearthstone Home]   [Next >], spellbook page-turn arrows and the hearthstone.
local NAV_H = 40
local nav = CreateFrame("Frame", nil, f)
nav:SetHeight(NAV_H)
local navBg = nav:CreateTexture(nil, "BACKGROUND")
navBg:SetAllPoints()
navBg:SetColorTexture(1, 0.82, 0, 0.07)
local navLine = nav:CreateTexture(nil, "ARTWORK")
navLine:SetColorTexture(1, 0.82, 0, 0.25)
navLine:SetHeight(1)
navLine:SetPoint("TOPLEFT", 0, 0)
navLine:SetPoint("TOPRIGHT", 0, 0)

local function SheetLine(n, slots)
	local g = slots[n]
	if not g then return n end
	local prog
	if WL:SheetDone(n, slots) then prog = "|cff40ff40done|r"
	else
		local st = WL.char and WL.char.goalStates and WL.char.goalStates[n]
		local nd = 0
		if st and st.id == g.id then for i = 1, #g.steps do if st.done[i] then nd = nd + 1 end end end
		prog = nd .. "/" .. #g.steps
	end
	return "|cffffd100" .. n .. "|r  " .. tostring(g.title or "") .. "  |cff808080(" .. prog .. ")|r"
end

local function NavPlaySound()
	if PlaySound and SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN then pcall(PlaySound, SOUNDKIT.IG_ABILITY_PAGE_TURN) end
end

-- kind: "Prev", "Next" (page arrows) or "home" (hearthstone). The icon is its own texture so the
-- button can also carry a text label; it swaps to the Down / Disabled art itself.
local function NavButton(kind, text, label, slash, which, onClick)
	local b = CreateFrame("Button", nil, nav)
	b.kind = kind
	local icon = b:CreateTexture(nil, "ARTWORK")
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	fs:SetText(text)
	if kind == "home" then
		icon:SetSize(16, 16)
		icon:SetTexture("Interface\\Icons\\INV_Misc_Rune_01")
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
		hl:SetBlendMode("ADD")
		hl:SetAllPoints(icon)
	else
		icon:SetSize(24, 24)
		b.art = "Interface\\Buttons\\UI-SpellbookIcon-" .. kind .. "Page-"
		icon:SetTexture(b.art .. "Up")
		hl:SetTexture("Interface\\Buttons\\UI-Common-MouseHilight")
		hl:SetBlendMode("ADD")
		hl:SetAllPoints(icon)
	end
	if kind == "Next" then
		icon:SetPoint("RIGHT", b, "RIGHT", 0, 0)
		fs:SetPoint("RIGHT", icon, "LEFT", 0, 0)
	else
		icon:SetPoint("LEFT", b, "LEFT", 0, 0)
		fs:SetPoint("LEFT", icon, "RIGHT", kind == "home" and 3 or 0, 0)
	end
	b:SetSize((kind == "home" and 19 or 24) + fs:GetStringWidth() + 4, 22)
	b.icon, b.fs, b.enabled = icon, fs, true
	b:SetScript("OnMouseDown", function(self) if self.enabled and self.kind ~= "home" then self.icon:SetTexture(self.art .. "Down") end end)
	b:SetScript("OnMouseUp", function(self) if self.enabled and self.kind ~= "home" then self.icon:SetTexture(self.art .. "Up") end end)
	b:SetScript("OnClick", function(self)
		if not self.enabled then return end
		NavPlaySound()
		onClick()
	end)
	-- disabled buttons still get OnEnter, so the tooltip can say why
	b:SetScript("OnEnter", function(self)
		local targets = { WL:NavTargets() }
		local to, slots = targets[which], targets[4]
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine(label, 0.31, 0.76, 0.97)
		if to then
			GameTooltip:AddLine(SheetLine(to, slots), 1, 1, 1, true)
		else
			GameTooltip:AddLine(self.why or "Nowhere to go.", 0.6, 0.6, 0.6, true)
		end
		GameTooltip:AddLine(slash, 0.5, 0.5, 0.5)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

local function SetNavEnabled(b, on)
	b.enabled = on and true or false
	if b.kind ~= "home" then
		b.icon:SetTexture(b.art .. (on and "Up" or "Disabled"))
	else
		b.icon:SetDesaturated(not on)
		b.icon:SetAlpha(on and 1 or 0.45)
	end
	if on then b.fs:SetTextColor(1, 0.82, 0) else b.fs:SetTextColor(0.5, 0.5, 0.5) end
end

local backBtn = NavButton("Prev", "Back", "Back", "/wl back", 1, function() WL:NavBack() end)
backBtn.why = "Nothing to go back to yet."
backBtn:SetPoint("BOTTOMLEFT", nav, "BOTTOMLEFT", -2, 0)
local homeBtn = NavButton("home", "Home", "Home: route sheet", "/wl home", 2, function() WL:NavHome() end)
homeBtn.why = "You're on your home sheet."
homeBtn:SetPoint("BOTTOM", nav, "BOTTOM", 0, 1)
local nextBtn = NavButton("Next", "Next", "Next", "/wl next", 3, function() WL:NavNext() end)
nextBtn.why = "This is the last sheet."
nextBtn:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", 2, 0)

-- Line 1: sheet name (the old mode link)
local modeLink = FootLink("quest", "Switch goal / sheet",
	"Click: cycle goals and sheets. Right-click: list your sheets. Auto mode (/wl automode) switches for you: arriving at a hub opens its sheet; combat shows the quest sheet; resting (inn or city) or opening a crafting profession shows the craft goal.",
	function(_, button) if button == "RightButton" then WL:ListSheets() else WL:CycleSlot() end end, nav)
modeLink:RegisterForClicks("LeftButtonUp", "RightButtonUp")
modeLink:SetPoint("TOPLEFT", nav, "TOPLEFT", 2, -3)
modeLink:SetPoint("TOPRIGHT", nav, "TOPRIGHT", -2, -3)
modeLink:SetHeight(14)
local modeText = modeLink.fs
modeText:ClearAllPoints()
modeText:SetPoint("LEFT", 0, 0)
modeText:SetPoint("RIGHT", 0, 0)
modeText:SetJustifyH("CENTER")
modeText:SetWordWrap(false)
WL.navButtons = { back = backBtn, home = homeBtn, next = nextBtn, mode = modeLink, bar = nav }

-- Step rows
local rows = {}

local function DescribeCheck(c)
	local parts = {}
	if c.level then parts[#parts + 1] = "reach level " .. c.level end
	if c.quest then parts[#parts + 1] = "turn in quest #" .. c.quest end
	if c.questInLog then parts[#parts + 1] = "pick up quest #" .. c.questInLog end
	if c.item then parts[#parts + 1] = ("have %d of item #%d"):format(c.count or 1, c.item) end
	if c.money then parts[#parts + 1] = "have " .. GetCoinText(c.money) end
	if c.skill then parts[#parts + 1] = ("%s %d"):format(c.skill, c.rank or 1) end
	if c.zone then parts[#parts + 1] = "be in " .. tostring(c.zone) end
	if c.flight then parts[#parts + 1] = "learn the " .. c.flight .. " flight path" end
	if c.sheet then parts[#parts + 1] = "finish sheet " .. (type(c.sheet) == "table" and table.concat(c.sheet, " + ") or tostring(c.sheet)) end
	return table.concat(parts, ", ")
end

local function RowEnter(self)
	local s = WL.goal and WL.goal.steps[self.index]
	if not s then return end
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine(s.text, 1, 1, 1, true)
	if s.detail then GameTooltip:AddLine(s.detail, 0.8, 0.8, 0.8, true) end
	local wp = WL:StepWaypoint(s)
	if wp then
		GameTooltip:AddLine(("Waypoint: %.1f, %.1f%s"):format(wp.x, wp.y,
			wp.label and (" - " .. wp.label) or ""), 0.4, 0.8, 1, true)
	end
	if s.check then GameTooltip:AddLine("Ticks itself when you " .. DescribeCheck(s.check) .. ".", 0.5, 0.9, 0.5, true) end
	-- LOCAL PATCH (target buttons): steps with a target are clicked through a secure overlay button
	local tname = WL.TargetName and WL.TargetName(s)
	if tname then
		if self.target and self.target ~= tname then
			GameTooltip:AddLine("Clicks still target " .. self.target .. " (old goal) until combat ends.", 1, 0.5, 0.3, true)
		elseif not self.target then
			GameTooltip:AddLine("Target: " .. tname .. " (click-to-target turns on after combat)", 1, 0.82, 0, true)
		else
			GameTooltip:AddLine("Target: " .. tname, 1, 0.82, 0, true)
		end
	end
	if type(s.sheet) == "string" then GameTooltip:AddLine("Click: open sheet " .. s.sheet .. "    Shift-click: tick", 1, 0.82, 0, true) end
	GameTooltip:AddLine(" ")
	if self.target then
		GameTooltip:AddLine("Click: tick / untick" .. (wp and "    Right-click: waypoint" or ""), 0.5, 0.5, 0.5)
		GameTooltip:AddLine("Middle-click: target " .. self.target, 0.5, 0.5, 0.5, true)
	else
		GameTooltip:AddLine("Click: tick / untick" .. (wp and "    Right-click: waypoint" or ""), 0.5, 0.5, 0.5)
	end
	GameTooltip:Show()
end

local function RowClick(self, button)
	local s = WL.goal and WL.goal.steps[self.index]
	if not s then return end
	if button == "RightButton" then WL:SetWaypoint(s) else WL:StepClick(self.index) end
end

local function GetRow(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, f)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.mark = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	r.mark:SetPoint("TOPLEFT", 0, 0)
	r.mark:SetWidth(14)
	r.mark:SetJustifyH("LEFT")
	r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	r.text:SetPoint("TOPLEFT", 14, 0)
	r.text:SetWidth(TEXT_W - 8)
	r.text:SetJustifyH("LEFT")
	r.text:SetWordWrap(true)
	r:SetScript("OnEnter", RowEnter)
	r:SetScript("OnLeave", GameTooltip_Hide)
	r:SetScript("OnClick", RowClick)
	rows[i] = r
	return r
end

-- LOCAL PATCH (target buttons, 2026-12-14; not upstream, re-apply after a WowLink update).
-- A step may carry "target": "NPC or mob name". Its row gets a secure overlay button (the same kind
-- of button as an action-bar macro, so it's allowed): middle-click runs "/targetexact <name>";
-- left-click still ticks (owner, 12-14: left-click targeting stole the tick), right-click sets the waypoint. Secure buttons can't be moved, shown, hidden or
-- changed in combat, so they're laid out only out of combat and catch up on PLAYER_REGEN_ENABLED.
-- They're parented to UIParent (not to the tracker) so the tracker itself stays free to redraw in combat.
local tbuttons = {}
local tPending = false

function WL.TargetName(s)
	if type(s) ~= "table" or type(s.target) ~= "string" then return nil end
	local t = s.target:gsub("[%c|]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
	if t == "" then return nil end
	return t:sub(1, 60)
end

local function TargetPostClick(self, button, down)
	if down then return end -- buttons are registered for up and down; act once
	local s = WL.goal and WL.goal.steps[self.index]
	if not s then return end
	if button == "RightButton" then
		WL:SetWaypoint(s)
	elseif button == "LeftButton" then
		WL:StepClick(self.index)
	end
end

local function GetTargetButton(i)
	local b = tbuttons[i]
	if b then return b end
	b = CreateFrame("Button", "WowLinkTargetButton" .. i, UIParent, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetFrameStrata(f:GetFrameStrata() or "LOW")
	-- only middle-click (any modifier) runs the macro; left and right clicks have no secure action
	b:SetAttribute("*type3", "macro")
	b:SetScript("OnEnter", RowEnter)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("PostClick", TargetPostClick)
	b:Hide()
	tbuttons[i] = b
	return b
end

function WL:HideTargetButtons()
	if InCombatLockdown() then tPending = true; return end
	for _, b in pairs(tbuttons) do b:Hide() end
end

function WL:LayoutTargetButtons()
	if InCombatLockdown() then tPending = true; return end
	tPending = false
	local g = self.goal
	local n = math.max(#rows, g and g.steps and #g.steps or 0)
	local ps = UIParent:GetEffectiveScale() or 1
	for i = 1, n do
		local s, r = g and g.steps and g.steps[i], rows[i]
		local name = s and WL.TargetName(s)
		local left, top = r and r:GetLeft(), r and r:GetTop()
		if name and r and f:IsShown() and r:IsShown() and left and top then
			local b = GetTargetButton(i)
			local k = (r:GetEffectiveScale() or ps) / ps
			b.index, b.target = i, name
			b:SetAttribute("macrotext", "/targetexact " .. name)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * k, top * k)
			b:SetSize((r:GetWidth() or TEXT_W) * k, (r:GetHeight() or 12) * k)
			b:SetFrameLevel((f:GetFrameLevel() or 1) + 10)
			b:Show()
		elseif tbuttons[i] then
			tbuttons[i]:Hide()
		end
	end
	for i, b in pairs(tbuttons) do if i > n then b:Hide() end end
end

local tev = CreateFrame("Frame")
tev:RegisterEvent("PLAYER_REGEN_ENABLED")
tev:SetScript("OnEvent", function() if tPending then WL:LayoutTargetButtons() end end)

local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"

local function Ago(t)
	if not t then return "" end
	local d = time() - t
	if d < 90 then return "just now" end
	if d < 5400 then return math.floor(d / 60 + 0.5) .. "m ago" end
	if d < 172800 then return math.floor(d / 3600 + 0.5) .. "h ago" end
	return math.floor(d / 86400 + 0.5) .. "d ago"
end

function WL:InitUI()
	self:PlaceFrame()
	-- footer age text goes stale; refresh it now and then
	C_Timer.NewTicker(60, function() if f:IsShown() then WL:Render() end end)
end

function WL:Render()
	local ui = WowLinkDB.ui
	if ui.hidden or not self.char then f:Hide(); self:LayoutTargetButtons(); return end
	f:Show()
	for _, r in ipairs(rows) do r:Hide() end
	summary:Hide(); tips:Hide(); footer:Hide(); nav:Hide()

	local g = self.goal
	local st = self.char.goalState
	local y = -26
	local function place(region, h, x)
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", f, "TOPLEFT", x or 6, y)
		region:Show()
		y = y - h
	end

	if not g then
		title:SetText("WowLink")
		tag:SetText("")
		summary:SetText("No goal yet. Click [copy] and paste it into ChatGPT, Claude or any AI chat. Talk it over, then click [paste] to load the goal it gives you.")
		place(summary, summary:GetStringHeight() + 6)
	else
		title:SetText(g.title or "Goal")
		local total, done = #g.steps, 0
		for i = 1, total do if st.done[i] then done = done + 1 end end
		tag:SetText(done .. "/" .. total .. (ui.collapsed and " +" or ""))

		local collapsed = ui.collapsed
		if g.summary and g.summary ~= "" and not collapsed then
			summary:SetText(g.summary)
			place(summary, summary:GetStringHeight() + 6)
		end
		for i, s in ipairs(g.steps) do
			local isDone, isCur = st.done[i] and true or false, (i == self.current)
			if not collapsed or isCur then
				local r = GetRow(i)
				r.index = i
				r.text:SetText(s.text or "")
				if isDone then
					r.mark:SetText(CHECK)
					r.text:SetTextColor(0.5, 0.5, 0.5)
				elseif isCur then
					r.mark:SetText("|cffffd100>|r")
					r.text:SetTextColor(1, 1, 1)
				else
					r.mark:SetText("|cff808080-|r")
					r.text:SetTextColor(0.72, 0.72, 0.72)
				end
				local h = r.text:GetStringHeight() + 3
				r:SetSize(TEXT_W, h)
				place(r, h, 10)
			end
		end
		if not self.current then
			summary:SetText("|cff40ff40Goal complete!|r Tell your AI how it went ([copy]) and get the next one.")
			place(summary, summary:GetStringHeight() + 6)
		end
		if g.tips and #g.tips > 0 and not collapsed then
			y = y - 3
			tips:SetText("Tip: " .. table.concat(g.tips, "\nTip: "))
			place(tips, tips:GetStringHeight() + 4)
		end
	end

	if not ui.collapsed then
		y = y - 2
		local names = self:SlotNames()
		footText:ClearAllPoints()
		footText:SetPoint("LEFT", 0, 0)
		footText:SetText(g and ("Goal #" .. tostring(g.id) .. ", " .. Ago(g.updated)) or "")
		if #names > 1 then -- LOCAL PATCH (nav bar, owner 12-17)
			local pos = 1
			for i, n in ipairs(names) do if n == self.slot then pos = i end end
			local hub = g and type(g.hub) == "string" and g.hub ~= "" and ("  |cffd0d0d0" .. g.hub .. "|r") or ""
			modeText:SetText("|cffffd100" .. tostring(self.slot) .. "|r" .. hub .. "  |cff808080" .. pos .. "/" .. #names .. "|r")
			local back, home, nx = self:NavTargets()
			SetNavEnabled(backBtn, back ~= nil)
			SetNavEnabled(homeBtn, home ~= nil)
			SetNavEnabled(nextBtn, nx ~= nil)
			nav:SetWidth(TEXT_W + 8)
			y = y - 2
			place(nav, NAV_H + 2, 2)
		end
		footer:SetWidth(TEXT_W)
		place(footer, 16)
	end
	f:SetHeight(-y + 4)
	self:LayoutTargetButtons() -- LOCAL PATCH (target buttons)
end
