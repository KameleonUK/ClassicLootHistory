LOOT_ROLL_TYPE_PASS = 0;
LOOT_ROLL_TYPE_NEED = 1;
LOOT_ROLL_TYPE_GREED = 2;

LOOT_ROLLS = "Loot Rolls";
LOOT_HISTORY_ALL_PASSED = "All Passed";
RETRIEVING_ITEM_INFO = "Retrieving item information";
LOOT_HISTORY_CLEAR_TOOLTIP = "Clear Loot History";
LOOT_HISTORY_CLEAR_CONFIRM = "Are you sure you want to clear the loot history?";

StaticPopupDialogs["CONFIRM_CLEAR_LOOT_HISTORY"] = {
	text = LOOT_HISTORY_CLEAR_CONFIRM,
	button1 = YES,
	button2 = CANCEL,
	OnAccept = function()
		C_LootHistory.Clear();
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
		LootHistoryFrame_FullUpdate(LootHistoryFrame);
		LootHistoryFrame:Show();
	end
end

SLASH_LOOTHISTORY1 = "/loot";
SlashCmdList["LOOTHISTORY"] = function(msg)
	ToggleLootHistoryFrame();
end

function LootHistoryFrame_OnLoad(this)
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
	if ( event == "LOOT_HISTORY_ROLL_COMPLETE" ) then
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
		this.expandedItems = {};
		this.highlightedItems = {};
		LootHistoryFrame_FullUpdate(this);
	elseif ( event == "GET_ITEM_INFO_RECEIVED" ) then
		local receivedItemID, success = arg1, arg2;
		if ( success ) then
			for i=1, getn(this.itemFrames) do
				local frame = this.itemFrames[i];
				if ( frame.itemLink ) then
					local _, _, itemID = string.find(frame.itemLink, "item:(%d+)");
					if ( itemID and tonumber(itemID) == receivedItemID ) then
						LootHistoryFrame_UpdateItemFrame(this, frame);
					end
				end
			end
		end
	end
end

function LootHistoryFrame_OnHide(this)
	this.openedTo = nil;
end

function LootHistoryFrame_FullUpdate(this)
	LootHistoryFrame_RecycleAllPlayers(this);
	local numItems = C_LootHistory.GetNumItems();
	local previous = nil;
	for i=1, numItems do
		local frame = this.itemFrames[i];
		if ( not frame ) then
			frame = LootHistoryFrame_CreateItemFrame(this.ScrollFrame:GetScrollChild());
			this.itemFrames[i] = frame;
		end

		local rollID, itemLink, numPlayers, isDone, winnerIdx, timestamp = C_LootHistory.GetItem(i);
		frame.itemIdx = i;
		frame.rollID = rollID;
		frame.itemLink = itemLink;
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
	local rollID, itemLink, numPlayers, isDone, winnerIdx, timestamp = C_LootHistory.GetItem(itemIdx);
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

function LootHistoryFrame_CollapseAll(this)
	this.expandedItems = {};
	LootHistoryFrame_FullUpdate(this);
end

function LootHistoryFrame_ResetHighlights(this)
	this.highlightedItems = {};
end

function LootHistoryItemFrame_OnShiftClick(itemFrame)
	if ( not ChatFrameEditBox or not ChatFrameEditBox:IsShown() ) then
		return;
	end

	local _, itemLink, _, _, _, _, _, _, _, _ = C_Item.GetItemInfo(itemFrame.itemLink);
	itemLink = itemLink or itemFrame.itemLink;

	local rollID, _, numPlayers, isDone, winnerIdx = C_LootHistory.GetItem(itemFrame.itemIdx);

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
				message = message.." Was won by "..winnerName.." with a "..rollTypeName.." roll of "..roll;
			else
				message = message.." Was won by "..winnerName;
			end
		end
	elseif ( isDone ) then
		message = message.." "..LOOT_HISTORY_ALL_PASSED;
	end

	ChatFrameEditBox:Insert(message);
end

function LootHistoryFrame_UpdateItemFrame(this, itemFrame)
	local rollID, itemLink, numPlayers, isDone, winnerIdx, timestamp = C_LootHistory.GetItem(itemFrame.itemIdx);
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
		local itemName, _itemLink, itemQuality, itemLevel, itemMinLevel, itemType, itemSubType, itemStackCount, itemEquipLoc, itemTexture = C_Item.GetItemInfo(itemLink);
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
	local rollID, itemLink, numPlayers, isDone, winnerIdx, timestamp = C_LootHistory.GetItem(itemIdx);
	local name, class, rollType, roll, isWinner, isMe = C_LootHistory.GetPlayerInfo(itemIdx, playerIdx);

	return isMe or (roll and roll > 0) or (not isDone);
end
