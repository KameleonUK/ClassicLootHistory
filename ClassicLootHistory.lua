-- Only fill these in when nothing else has: FrameXML or ClassicAPI's companion addon may already
-- define them (possibly localised), and overwriting would change them for every addon.
LOOT_ROLL_TYPE_PASS = LOOT_ROLL_TYPE_PASS or 0;
LOOT_ROLL_TYPE_NEED = LOOT_ROLL_TYPE_NEED or 1;
LOOT_ROLL_TYPE_GREED = LOOT_ROLL_TYPE_GREED or 2;

LOOT_ROLLS = LOOT_ROLLS or "Loot Rolls";
LOOT_HISTORY_ALL_PASSED = LOOT_HISTORY_ALL_PASSED or "All Passed";
RETRIEVING_ITEM_INFO = RETRIEVING_ITEM_INFO or "Retrieving item information";
LOOT_HISTORY_CLEAR_TOOLTIP = LOOT_HISTORY_CLEAR_TOOLTIP or "Clear Loot History";
LOOT_HISTORY_CLEAR_CONFIRM = LOOT_HISTORY_CLEAR_CONFIRM or "Are you sure you want to clear the loot history?";

StaticPopupDialogs["CONFIRM_CLEAR_LOOT_HISTORY"] = {
	text = LOOT_HISTORY_CLEAR_CONFIRM,
	button1 = YES,
	button2 = CANCEL,
	OnAccept = function()
		-- Expanded/highlight state is only reset here, not on every FULL_UPDATE (see OnEvent).
		LootHistoryFrame.expandedItems = {};
		LootHistoryFrame.highlightedItems = {};
		C_LootHistory.Clear();	--Fires LOOT_HISTORY_FULL_UPDATE, which redraws the empty list
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
};

function LootHistoryFrame_ClearButton_OnClick(self)
	StaticPopup_Show("CONFIRM_CLEAR_LOOT_HISTORY");
end

function ToggleLootHistoryFrame()
	if ( LootHistoryFrame:IsShown() ) then
		LootHistoryFrame:Hide();
	else
		LootHistoryFrame_ResetHighlights(LootHistoryFrame);
		LootHistoryFrame:Show();	--OnShow does the FullUpdate, once the frame is laid out
	end
end

SLASH_LOOTHISTORY1 = "/loot";
SlashCmdList["LOOTHISTORY"] = function(msg)
	if ( CLASSICLOOTHISTORY_CLASSICAPI_MISSING ) then
		DEFAULT_CHAT_FRAME:AddMessage("|cffff4040Classic Loot History: your ClassicAPI is too old. Missing: "
			..table.concat(CLASSICLOOTHISTORY_CLASSICAPI_MISSING, ", ")..". The addon is disabled.|r");
		return;
	end
	local cmd = string.lower(msg or "");
	cmd = string.gsub(cmd, "^%s*(.-)%s*$", "%1");
	if ( cmd == "" ) then
		ToggleLootHistoryFrame();
	elseif ( cmd == "options" or cmd == "config" ) then
		LootHistory_OpenOptions();
	elseif ( cmd == "clear" ) then
		LootHistory_ClearHistory();
	else
		DEFAULT_CHAT_FRAME:AddMessage("Classic Loot History: /loot opens the window, /loot options opens its settings (Game Menu > AddOn Options), /loot clear clears the history.");
	end
end

function LootHistoryFrame_OnLoad(this)
	-- classicapi_check.lua found the DLL too old: stay inert rather than error mid-use.
	if ( CLASSICLOOTHISTORY_CLASSICAPI_MISSING ) then
		return;
	end

	this.itemFrames = {};
	this.expandedItems = {};
	this.usedPlayerFrames = {};
	this.unusedPlayerFrames = {};
	this.highlightedItems = {};

	this.ScrollFrame = LootHistoryFrameScrollFrame;

	this:RegisterEvent("LOOT_HISTORY_ROLL_COMPLETE");
	this:RegisterEvent("LOOT_HISTORY_ROLL_CHANGED");
	this:RegisterEvent("LOOT_HISTORY_FULL_UPDATE");
	this:RegisterEvent("GET_ITEM_INFO_RECEIVED");
	this:RegisterEvent("LOOT_HISTORY_AUTO_SHOW");
	this:RegisterEvent("ADDON_LOADED");
	this:RegisterEvent("MODIFIER_STATE_CHANGED");

	LootHistoryFrame_FullUpdate(this);
end

local itemFrameCounter = 0;
function LootHistoryFrame_CreateItemFrame(parent)
	itemFrameCounter = itemFrameCounter + 1;
	local frame = CreateFrame("BUTTON", "LootHistoryItemFrame"..itemFrameCounter, parent, "LootHistoryItemTemplate");
	local name = frame:GetName();
	frame.ToggleButton = _G[name.."ToggleButton"];
	frame.Icon = _G[name.."Icon"];
	frame.IconBorder = _G[name.."IconBorder"];
	frame.NameBorderLeft = _G[name.."NameBorderLeft"];
	frame.NameBorderRight = _G[name.."NameBorderRight"];
	frame.NameBorderMid = _G[name.."NameBorderMid"];
	frame.ItemName = _G[name.."ItemName"];
	frame.WinnerRoll = _G[name.."WinnerRoll"];
	frame.WinnerRollType = _G[name.."WinnerRollType"];
	frame.WinnerName = _G[name.."WinnerName"];
	frame.ActiveHighlight = _G[name.."ActiveHighlight"];
	return frame;
end

local playerFrameCounter = 0;
function LootHistoryFrame_CreatePlayerFrame(parent)
	playerFrameCounter = playerFrameCounter + 1;
	local frame = CreateFrame("BUTTON", "LootHistoryPlayerFrame"..playerFrameCounter, parent, "LootHistoryPlayerTemplate");
	local name = frame:GetName();
	frame.AlternatingBG = _G[name.."AlternatingBG"];
	frame.RollText = _G[name.."RollText"];
	frame.PlayerName = _G[name.."PlayerName"];
	frame.WinMark = _G[name.."WinMark"];
	frame.RollIcon = _G[name.."RollIcon"];
	frame.RollIcon.Texture = _G[name.."RollIconTexture"];
	return frame;
end

function LootHistoryFrame_OnEvent(this, event)
	if ( event == "ADDON_LOADED" ) then
		if ( arg1 == "ClassicLootHistory" ) then
			this:UnregisterEvent("ADDON_LOADED");
			LootHistory_OnAddonLoaded();	--settings.lua
		end
	elseif ( event == "MODIFIER_STATE_CHANGED" ) then
		-- Shift pressed or released while hovering a row: show or hide the comparison.
		if ( this.hoveredItem and this:IsShown() ) then
			LootHistory_UpdateCompareTooltips(this.hoveredItem);
		end
	elseif ( event == "LOOT_HISTORY_AUTO_SHOW" ) then
		-- A roll started on a bind-on-pickup item (arg1 = rollID). Optional: AddOn Options checkbox.
		if ( ClassicLootHistoryDB and ClassicLootHistoryDB.autoShow and arg1 ) then
			LootHistoryFrame_OpenToRoll(this, arg1);
		end
	elseif ( event == "LOOT_HISTORY_ROLL_COMPLETE" ) then
		local itemIdx = arg1;
		local rollID = C_LootHistory.GetItem(itemIdx);
		if ( rollID ) then
			this.highlightedItems[rollID] = true;
		end
		LootHistoryFrame_FullUpdate(this);
	elseif ( event == "LOOT_HISTORY_ROLL_CHANGED" ) then
		local itemIdx, playerIdx = arg1, arg2;
		LootHistoryFrame_UpdatePlayerRoll(this, itemIdx, playerIdx);
	elseif ( event == "LOOT_HISTORY_FULL_UPDATE" ) then
		-- ClassicAPI fires this on every roll start, item removal and item-data arrival, so don't
		-- reset expanded/highlight state here: it is keyed by rollID, which doesn't move, and
		-- FullUpdate prunes keys for rolls that have left the history.
		LootHistoryFrame_FullUpdate(this);
	elseif ( event == "GET_ITEM_INFO_RECEIVED" ) then
		local receivedItemID, success = arg1, arg2;
		if ( success ) then
			for i=1, getn(this.itemFrames) do
				local frame = this.itemFrames[i];
				if ( frame.itemID and frame.itemID == receivedItemID and frame:IsShown() ) then
					LootHistoryFrame_UpdateItemFrame(this, frame);
				end
			end
		end
	end
end

function LootHistoryFrame_OnShow(this)
	LootHistoryFrame_FullUpdate(this);
end

function LootHistoryFrame_OnHide(this)
	this.openedTo = nil;
	if ( this.hoveredItem ) then	--Closed under the mouse: OnLeave may not fire
		this.hoveredItem = nil;
		LootHistory_HideCompareTooltips();
	end
end

-- Open the window at one roll, expanded so its votes and dice show as they come in (Blizzard's
-- OpenToRoll, driven by LOOT_HISTORY_AUTO_SHOW). openedTo stays set until the window is closed.
function LootHistoryFrame_OpenToRoll(this, rollID)
	this.openedTo = rollID;
	if ( not this:IsShown() ) then
		LootHistoryFrame_ResetHighlights(this);
		this:Show();
	end
	-- A new roll goes to the front of the history, so start at the top; SetItemExpanded then
	-- scrolls down if its player rows run past the bottom.
	this.ScrollFrame:SetVerticalScroll(0);
	LootHistoryFrame_SetItemExpanded(this, rollID, true);
end

-- Drop expanded/highlight entries for rolls no longer in the history. rollID is the server's
-- roll ID, so a later roll could reuse one and would otherwise open already expanded or glowing.
local function LootHistoryFrame_PruneState(this, present)
	local stale = {};
	for rollID in pairs(this.expandedItems) do
		-- openedTo is kept: AUTO_SHOW may arrive before the FULL_UPDATE that adds its item.
		if ( not present[rollID] and rollID ~= this.openedTo ) then tinsert(stale, rollID); end
	end
	for rollID in pairs(this.highlightedItems) do
		if ( not present[rollID] ) then tinsert(stale, rollID); end
	end
	for i=1, getn(stale) do
		this.expandedItems[stale[i]] = nil;
		this.highlightedItems[stale[i]] = nil;
	end
end

function LootHistoryFrame_FullUpdate(this)
	LootHistoryFrame_RecycleAllPlayers(this);
	local numItems = C_LootHistory.GetNumItems();
	local present = {};
	local previous = nil;
	for i=1, numItems do
		local frame = this.itemFrames[i];
		if ( not frame ) then
			frame = LootHistoryFrame_CreateItemFrame(this.ScrollFrame:GetScrollChild());
			this.itemFrames[i] = frame;
		end

		local rollID, itemLink = C_LootHistory.GetItem(i);
		if ( rollID ) then
			present[rollID] = true;
		end
		frame.itemIdx = i;
		frame.rollID = rollID;
		frame.itemLink = itemLink;
		-- GetItemInfoInstant always returns the item ID, even before the item is cached.
		frame.itemID = itemLink and (C_Item.GetItemInfoInstant(itemLink)) or nil;
		LootHistoryFrame_UpdateItemFrame(this, frame);
		frame:Show();

		if ( previous ) then
			frame:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -5);
		else
			frame:SetPoint("TOPLEFT", 0, -2);
		end

		if ( this.expandedItems[rollID] ) then
			local firstFrame, lastFrame = LootHistoryFrame_UpdatePlayerFrames(this, i);
			if ( firstFrame ) then
				firstFrame:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -2);
				previous = lastFrame;
			else
				previous = frame;
			end
		else
			previous = frame;
		end
	end
	for i=numItems + 1, getn(this.itemFrames) do
		this.itemFrames[i]:Hide();
	end
	LootHistoryFrame_PruneState(this, present);

	local scrollChild = this.ScrollFrame:GetScrollChild();
	local contentHeight = 2;
	if ( previous ) then
		local scrollChildTop, previousBottom = scrollChild:GetTop(), previous:GetBottom();
		if ( scrollChildTop and previousBottom ) then
			contentHeight = (scrollChildTop - previousBottom) + 2;
		end
	end
	scrollChild:SetHeight(contentHeight);
	this.ScrollFrame:UpdateScrollChildRect();
end

function LootHistoryFrame_RecycleAllPlayers(this)
	for i=1, getn(this.usedPlayerFrames) do
		local frame = this.usedPlayerFrames[i];
		frame.itemIdx = nil;
		frame.rollID = nil;
		frame.playerIdx = nil;
		frame:Hide();
		tinsert(this.unusedPlayerFrames, frame);
	end
	this.usedPlayerFrames = {};
end

function LootHistoryFrame_GetPlayerFrame(this)
	local frame = tremove(this.unusedPlayerFrames, getn(this.unusedPlayerFrames));
	if ( not frame ) then
		frame = LootHistoryFrame_CreatePlayerFrame(this.ScrollFrame:GetScrollChild());
	end
	tinsert(this.usedPlayerFrames, frame);
	return frame;
end

function LootHistoryFrame_UpdatePlayerFrames(this, itemIdx)
	local rollID, itemLink, numPlayers, isDone, winnerIdx = C_LootHistory.GetItem(itemIdx);
	if ( type(numPlayers) ~= "number" ) then
		return nil, nil;
	end

	local firstFrame, lastFrame = nil, nil;

	if ( not isDone or winnerIdx ) then
		for i=1, numPlayers do
			if ( LootHistoryFrameUtil_ShouldDisplayPlayer(itemIdx, i) ) then
				local frame = LootHistoryFrame_GetPlayerFrame(this);
				if ( lastFrame ) then
					frame:SetPoint("TOPLEFT", lastFrame, "BOTTOMLEFT", 0, -1);
				else
					frame:ClearAllPoints();
				end
				firstFrame = firstFrame or frame;
				lastFrame = frame;

				frame.itemIdx = itemIdx;
				frame.rollID = rollID;
				frame.playerIdx = i;
				LootHistoryFrame_UpdatePlayerFrame(this, frame);
				frame:Show();
			end
		end
	else
		--Everyone passed
		local frame = LootHistoryFrame_GetPlayerFrame(this);
		if ( lastFrame ) then
			frame:SetPoint("TOPLEFT", lastFrame, "BOTTOMLEFT", 0, -1);
		else
			frame:ClearAllPoints();
		end
		firstFrame = firstFrame or frame;
		lastFrame = frame;

		frame.itemIdx = itemIdx;
		frame.rollID = rollID;
		frame.playerIdx = nil;	--All passed
		LootHistoryFrame_UpdatePlayerFrame(this, frame);
		frame:Show();
	end
	return firstFrame, lastFrame;
end

function LootHistoryFrame_ToggleItemExpanded(this, rollID)
	LootHistoryFrame_SetItemExpanded(this, rollID, not this.expandedItems[rollID]);
end

function LootHistoryFrame_SetItemExpanded(this, rollID, isExpanded)
	this.expandedItems[rollID] = isExpanded;
	LootHistoryFrame_FullUpdate(this);

	if ( isExpanded ) then
		local lowestBottom = nil;
		for i=1, getn(this.usedPlayerFrames) do
			local frame = this.usedPlayerFrames[i];
			if ( frame.rollID == rollID ) then
				local frameBottom = frame:GetBottom();
				if ( frameBottom and (not lowestBottom or frameBottom < lowestBottom) ) then
					lowestBottom = frameBottom;
				end
			end
		end

		local visibleBottom = lowestBottom and this.ScrollFrame:GetBottom();
		if ( lowestBottom and visibleBottom ) then
			if ( lowestBottom < visibleBottom ) then
				local shortfall = visibleBottom - lowestBottom;
				local currentScroll = this.ScrollFrame:GetVerticalScroll();
				local maxScroll = this.ScrollFrame:GetVerticalScrollRange();
				local newScroll = min(currentScroll + shortfall, maxScroll);
				this.ScrollFrame:SetVerticalScroll(newScroll);
			end
		end
	end
end

function LootHistoryFrame_ResetHighlights(this)
	this.highlightedItems = {};
end

-- The display name of a history link, with its random suffix ("Bandit Cinch of the Monkey").
-- C_Item.GetItemInfo's name and link are the base item; GetItemNameByID keeps the suffix when
-- given a suffixed link. Falls back to the name in the link's brackets, then the base name.
function LootHistory_GetItemName(itemLink)
	if ( not itemLink ) then
		return nil;
	end
	local name = C_Item.GetItemNameByID(itemLink);
	if ( not name ) then
		local _, _, bracketName = string.find(itemLink, "|h%[(.-)%]|h");
		name = bracketName or C_Item.GetItemInfo(itemLink);
	end
	return name;
end

-- A chat link that keeps the roll's random suffix, so the linked tooltip shows its bonus stats.
-- The history's link is used as is when it is already a full |H link; otherwise its item string
-- is wrapped with the suffixed name and the quality colour.
function LootHistory_GetChatLink(itemLink)
	if ( not itemLink ) then
		return nil;
	end
	if ( string.find(itemLink, "|H") ) then
		return itemLink;
	end
	local _, _, itemString = string.find(itemLink, "(item:[%-%d:]+)");
	local name = LootHistory_GetItemName(itemLink);
	if ( not itemString or not name ) then
		return nil;	--Item not cached yet
	end
	local _, _, quality = C_Item.GetItemInfo(itemLink);
	local color = quality and ITEM_QUALITY_COLORS[quality];
	local hex = "|cffffffff";
	if ( color ) then
		hex = color.hex or string.format("|cff%02x%02x%02x",
			floor(color.r * 255 + 0.5), floor(color.g * 255 + 0.5), floor(color.b * 255 + 0.5));
	end
	return hex.."|H"..itemString.."|h["..name.."]|h|r";
end

LOOT_HISTORY_WON_BY_ROLL = LOOT_HISTORY_WON_BY_ROLL or "%s was won by %s with a %s roll of %d";
LOOT_HISTORY_WON_BY = LOOT_HISTORY_WON_BY or "%s was won by %s";

-- Called from the item row's OnClick. Uses the player's modified-click bindings: CHATLINK
-- (default shift-click) links the item and its result into chat, DRESSUP (default ctrl-click)
-- tries it on.
function LootHistoryItemFrame_OnModifiedClick(itemFrame)
	if ( not itemFrame.itemLink ) then
		return;
	end
	if ( IsModifiedClick("CHATLINK") ) then
		LootHistoryItemFrame_OnShiftClick(itemFrame);
	elseif ( IsModifiedClick("DRESSUP") ) then
		-- DressUpItemLink comes from FrameXML; guarded in case a UI replacement removes it.
		local link = LootHistory_GetChatLink(itemFrame.itemLink);
		if ( link and DressUpItemLink and IsDressableItem(itemFrame.itemLink) ) then
			DressUpItemLink(link);
		end
	end
end

-- Item row tooltip. Holding the COMPAREITEMS modifier (default shift) adds the equipped item(s)
-- for that slot beside it, with stat changes; MODIFIER_STATE_CHANGED refreshes it while hovering.
function LootHistoryItemFrame_OnEnter(itemFrame)
	LootHistoryFrame.hoveredItem = itemFrame;
	if ( not itemFrame.itemLink ) then
		return;
	end
	GameTooltip:SetOwner(itemFrame, "ANCHOR_LEFT");
	GameTooltip:SetHyperlink(itemFrame.itemLink);
	GameTooltip:Show();
	LootHistory_UpdateCompareTooltips(itemFrame);
end

function LootHistoryItemFrame_OnLeave(itemFrame)
	LootHistoryFrame.hoveredItem = nil;
	GameTooltip:Hide();
	LootHistory_HideCompareTooltips();
end

function LootHistory_HideCompareTooltips()
	if ( ShoppingTooltip1 ) then ShoppingTooltip1:Hide(); end
	if ( ShoppingTooltip2 ) then ShoppingTooltip2:Hide(); end
end

function LootHistory_UpdateCompareTooltips(itemFrame)
	LootHistory_HideCompareTooltips();
	if ( not itemFrame.itemLink or not IsModifiedClick("COMPAREITEMS") or not GameTooltip:IsShown() ) then
		return;
	end
	-- The chat link carries the random suffix, so the stat changes include it.
	local link = LootHistory_GetChatLink(itemFrame.itemLink) or itemFrame.itemLink;

	-- Put the comparisons on whichever side of the item tooltip has more room.
	local left = GameTooltip:GetLeft();
	local onRight = left and left < (UIParent:GetWidth() / 2);

	local anchor = GameTooltip;
	for n=1, 2 do
		local tip = getglobal("ShoppingTooltip"..n);
		if ( tip and tip.SetHyperlinkCompareItem ) then	--ClassicAPI tooltip method; not checkable in REQUIRED
			tip:SetOwner(GameTooltip, "ANCHOR_NONE");
			if ( tip:SetHyperlinkCompareItem(link, n, nil, GameTooltip) ) then
				tip:ClearAllPoints();
				if ( onRight ) then
					tip:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 0, (anchor == GameTooltip) and -10 or 0);
				else
					tip:SetPoint("TOPRIGHT", anchor, "TOPLEFT", 0, (anchor == GameTooltip) and -10 or 0);
				end
				tip:Show();
				anchor = tip;
			end
		end
	end
end

function LootHistoryItemFrame_OnShiftClick(itemFrame)
	if ( not ChatFrameEditBox or not ChatFrameEditBox:IsShown() ) then
		return;
	end

	local itemLink = LootHistory_GetChatLink(itemFrame.itemLink);
	if ( not itemLink ) then
		return;	--Item data not loaded yet; the row still says "Retrieving item information"
	end

	local _, _, _, isDone, winnerIdx = C_LootHistory.GetItem(itemFrame.itemIdx);

	local message = itemLink;
	if ( isDone and winnerIdx ) then
		local winnerName, _, rollType, roll = C_LootHistory.GetPlayerInfo(itemFrame.itemIdx, winnerIdx);
		if ( winnerName ) then
			local rollTypeName;
			if ( rollType == LOOT_ROLL_TYPE_NEED ) then
				rollTypeName = NEED;
			elseif ( rollType == LOOT_ROLL_TYPE_GREED ) then
				rollTypeName = GREED;
			end

			if ( rollTypeName and roll and roll > 0 ) then
				message = string.format(LOOT_HISTORY_WON_BY_ROLL, itemLink, winnerName, rollTypeName, roll);
			else
				message = string.format(LOOT_HISTORY_WON_BY, itemLink, winnerName);
			end
		end
	elseif ( isDone ) then
		message = message.." "..LOOT_HISTORY_ALL_PASSED;
	end

	ChatFrameEditBox:Insert(message);
end

function LootHistoryFrame_UpdateItemFrame(this, itemFrame)
	local rollID, itemLink, numPlayers, isDone, winnerIdx = C_LootHistory.GetItem(itemFrame.itemIdx);
	if ( type(numPlayers) ~= "number" ) then
		return; --Item has aged out of the history ring buffer since this frame was created
	end
	itemFrame.rollID = rollID;
	local expanded = this.expandedItems[rollID];

	if ( expanded ) then
		itemFrame.ToggleButton:SetNormalTexture("Interface\\Buttons\\UI-MinusButton-UP");
		itemFrame.ToggleButton:SetPushedTexture("Interface\\Buttons\\UI-MinusButton-Down");
		itemFrame.ToggleButton:SetDisabledTexture("Interface\\Buttons\\UI-MinusButton-Disabled");
	else
		itemFrame.ToggleButton:SetNormalTexture("Interface\\Buttons\\UI-PlusButton-UP");
		itemFrame.ToggleButton:SetPushedTexture("Interface\\Buttons\\UI-PlusButton-Down");
		itemFrame.ToggleButton:SetDisabledTexture("Interface\\Buttons\\UI-PlusButton-Disabled");
	end

	if ( not itemLink ) then	--We have to get this from the server, we'll get a FULL_UPDATE when it arrives
		itemFrame.Icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark");
		itemFrame.IconBorder:SetVertexColor(RED_FONT_COLOR.r, RED_FONT_COLOR.g, RED_FONT_COLOR.b);
		itemFrame.ItemName:SetText(RETRIEVING_ITEM_INFO);
		itemFrame.ItemName:SetVertexColor(RED_FONT_COLOR.r, RED_FONT_COLOR.g, RED_FONT_COLOR.b);
	else
		local _, _, itemQuality, _, _, _, _, _, _, itemTexture = C_Item.GetItemInfo(itemLink);
		local itemName = LootHistory_GetItemName(itemLink);	--Keeps the random suffix
		itemFrame.Icon:SetTexture(itemTexture or "Interface\\Icons\\INV_Misc_QuestionMark");
		local colorInfo = itemQuality and ITEM_QUALITY_COLORS[itemQuality];
		if ( not colorInfo ) then
			colorInfo = RED_FONT_COLOR;
		end
		itemFrame.IconBorder:SetVertexColor(colorInfo.r, colorInfo.g, colorInfo.b);
		itemFrame.ItemName:SetText(itemName or RETRIEVING_ITEM_INFO);
		itemFrame.ItemName:SetVertexColor(colorInfo.r, colorInfo.g, colorInfo.b);
	end

	if ( this.highlightedItems[rollID] ) then
		itemFrame.ActiveHighlight:Show();
	else
		itemFrame.ActiveHighlight:Hide();
	end

	if ( isDone and not expanded ) then
		itemFrame.ItemName:SetPoint("BOTTOMRIGHT", itemFrame.NameBorderRight, "RIGHT", -2, 0);
		if ( winnerIdx ) then
			local winnerName, winnerClass, rollType, roll = C_LootHistory.GetPlayerInfo(itemFrame.itemIdx, winnerIdx);

			if ( rollType == LOOT_ROLL_TYPE_NEED ) then
				itemFrame.WinnerRollType:SetTexture("Interface\\Buttons\\UI-GroupLoot-Dice-Up");
			elseif ( rollType == LOOT_ROLL_TYPE_GREED ) then
				itemFrame.WinnerRollType:SetTexture("Interface\\Buttons\\UI-GroupLoot-Coin-Up");
			else
				itemFrame.WinnerRollType:SetTexture(nil); --Should never happen for a winner
			end

			itemFrame.WinnerRollType:ClearAllPoints();
			if ( roll and roll > 0 ) then
				itemFrame.WinnerRollType:SetPoint("RIGHT", itemFrame.WinnerRoll, "LEFT", 2, -1);
			else
				itemFrame.WinnerRollType:SetPoint("BOTTOMRIGHT", itemFrame.NameBorderRight, "BOTTOMRIGHT", -2, 1);
			end
			itemFrame.WinnerRoll:SetText((roll and roll > 0) and roll or "");

			itemFrame.WinnerName:SetText(winnerName);
			local classColor = winnerClass and RAID_CLASS_COLORS[winnerClass];
			if ( classColor ) then
				itemFrame.WinnerName:SetVertexColor(classColor.r, classColor.g, classColor.b);
			else
				itemFrame.WinnerName:SetVertexColor(1, 1, 1);
			end

			itemFrame.WinnerRoll:Show();
			itemFrame.WinnerRollType:Show();
			itemFrame.WinnerName:Show();
		else
			--Everyone passed
			itemFrame.WinnerRoll:Hide();
			itemFrame.WinnerRollType:Show();
			itemFrame.WinnerRollType:ClearAllPoints();
			itemFrame.WinnerRollType:SetPoint("BOTTOMRIGHT", itemFrame.NameBorderRight, "BOTTOMRIGHT", -2, 1);
			itemFrame.WinnerRollType:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up");
			itemFrame.WinnerName:SetText(LOOT_HISTORY_ALL_PASSED);
			itemFrame.WinnerName:SetVertexColor(RED_FONT_COLOR.r, RED_FONT_COLOR.g, RED_FONT_COLOR.b);
			itemFrame.WinnerName:Show();
		end
	else
		itemFrame.ItemName:SetPoint("BOTTOMRIGHT", itemFrame.NameBorderRight, "BOTTOMRIGHT", -2, 2);
		itemFrame.WinnerRoll:Hide();
		itemFrame.WinnerRollType:Hide();
		itemFrame.WinnerName:Hide();
	end
end

function LootHistoryFrame_UpdatePlayerFrame(this, playerFrame)
	if ( playerFrame.playerIdx ) then
		local name, class, rollType, roll, isWinner = C_LootHistory.GetPlayerInfo(playerFrame.itemIdx, playerFrame.playerIdx);
		if ( mod(playerFrame.playerIdx, 2) == 1 ) then
			playerFrame.AlternatingBG:Show();
		else
			playerFrame.AlternatingBG:Hide();
		end

		if ( name ) then
			playerFrame.PlayerName:SetText(name);
			local classColor = class and RAID_CLASS_COLORS[class];
			if ( classColor ) then
				playerFrame.PlayerName:SetVertexColor(classColor.r, classColor.g, classColor.b);
			else
				playerFrame.PlayerName:SetVertexColor(1, 1, 1);
			end
		else
			playerFrame.PlayerName:SetText(UNKNOWNOBJECT);
			playerFrame.PlayerName:SetVertexColor(RED_FONT_COLOR.r, RED_FONT_COLOR.g, RED_FONT_COLOR.b);
		end

		if ( rollType == LOOT_ROLL_TYPE_NEED ) then
			playerFrame.RollIcon.Texture:SetTexture("Interface\\Buttons\\UI-GroupLoot-Dice-Up");
			playerFrame.RollIcon.tooltip = NEED;
		elseif ( rollType == LOOT_ROLL_TYPE_GREED ) then
			playerFrame.RollIcon.Texture:SetTexture("Interface\\Buttons\\UI-GroupLoot-Coin-Up");
			playerFrame.RollIcon.tooltip = GREED;
		elseif ( rollType == LOOT_ROLL_TYPE_PASS ) then
			playerFrame.RollIcon.Texture:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up");
			playerFrame.RollIcon.tooltip = PASS;
		else
			playerFrame.RollIcon.Texture:SetTexture(nil);
			playerFrame.RollIcon.tooltip = nil;
		end

		if ( not rollType ) then
			playerFrame.RollText:SetText("... ");
		elseif ( rollType == LOOT_ROLL_TYPE_PASS or not roll or roll == 0 ) then
			playerFrame.RollText:SetText("");
			playerFrame.RollIcon:SetPoint("RIGHT", playerFrame, "RIGHT", -2, -1);
		else
			playerFrame.RollText:SetText(roll);
			playerFrame.RollIcon:SetPoint("RIGHT", playerFrame.RollText, "LEFT", 2, -1);
		end

		if ( isWinner ) then
			playerFrame.WinMark:Show();
		else
			playerFrame.WinMark:Hide();
		end
	else
		playerFrame.AlternatingBG:Show();
		playerFrame.PlayerName:SetText(LOOT_HISTORY_ALL_PASSED);
		playerFrame.PlayerName:SetVertexColor(RED_FONT_COLOR.r, RED_FONT_COLOR.g, RED_FONT_COLOR.b);
		playerFrame.RollIcon.Texture:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up");
		playerFrame.RollIcon.tooltip = PASS;
		playerFrame.RollText:SetText("");
		playerFrame.RollIcon:SetPoint("RIGHT", playerFrame, "RIGHT", -2, -1);
		playerFrame.WinMark:Hide();
	end
end

function LootHistoryFrame_UpdatePlayerRoll(this, itemIdx, playerIdx)
	for i=1, getn(this.usedPlayerFrames) do
		local frame = this.usedPlayerFrames[i];
		if ( frame.itemIdx == itemIdx and frame.playerIdx == playerIdx ) then
			LootHistoryFrame_UpdatePlayerFrame(this, frame);
			break; --Should be only 1 frame per (itemIdx, playerIdx) tuple
		end
	end
end

function LootHistoryFrameUtil_ShouldDisplayPlayer(itemIdx, playerIdx)
	local _, _, _, isDone = C_LootHistory.GetItem(itemIdx);
	local _, _, _, roll, _, isMe = C_LootHistory.GetPlayerInfo(itemIdx, playerIdx);

	return isMe or (roll and roll > 0) or (not isDone);
end
