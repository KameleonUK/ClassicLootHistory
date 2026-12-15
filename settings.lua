-- Saved settings and the AddOn Options page (Game Menu > AddOn Options > Classic Loot History).
-- LootHistoryFrame_OnEvent calls LootHistory_OnAddonLoaded at ADDON_LOADED, once ClassicLootHistoryDB is loaded.

LootHistory_Defaults = {
	autoShow = true,	--Open the window on a bind-on-pickup roll (LOOT_HISTORY_AUTO_SHOW)
	numItems = 10,	--C_LootHistory.SetExpiration: rolls always kept...
	minutes = 10,	--...and how long rolls beyond that number stay
};

local function LootHistory_InitDB()
	if ( type(ClassicLootHistoryDB) ~= "table" ) then
		ClassicLootHistoryDB = {};
	end
	for key, value in pairs(LootHistory_Defaults) do
		if ( ClassicLootHistoryDB[key] == nil ) then
			ClassicLootHistoryDB[key] = value;
		end
	end
end

-- The reference doesn't say the DLL keeps these across sessions, so they are applied at every load.
-- SetExpiration also trims the history at once.
function LootHistory_ApplySettings()
	local db = ClassicLootHistoryDB;
	if ( not db ) then
		return;
	end
	C_LootHistory.SetExpiration(db.numItems, db.minutes * 60);
end

function LootHistory_ClearHistory()
	StaticPopup_Show("CONFIRM_CLEAR_LOOT_HISTORY");
end

function LootHistory_ResetWindowPosition()
	LootHistoryFrame:ClearAllPoints();
	LootHistoryFrame:SetPoint("BOTTOM", UIParent, "BOTTOM", 280, 180);	--As in the XML
	LootHistoryFrame:SetWidth(210);
	LootHistoryFrame:SetHeight(175);
end

function LootHistory_OpenOptions()
	if ( LootHistory_OptionsRoot ) then
		ClassicAPIOptionsKit:Open(LootHistory_OptionsRoot);
	end
end

local function LootHistory_BuildOptionsPanel()
	local Kit = ClassicAPIOptionsKit;
	local bind = Kit.Binder(
		function() return ClassicLootHistoryDB end,
		LootHistory_Defaults,
		Kit.Defer(LootHistory_ApplySettings));

	local root = Kit:NewPage({
		name = "Classic Loot History",
		subtitle = "The Loot Rolls window. Type /loot to open or close it.",
		bind = bind,
	});

	root:Checkbox({
		key = "autoShow",
		label = "Open automatically for bind-on-pickup rolls",
		tooltip = "Opens at the roll as it starts",
		searchTags = "BoP auto show loot rolls",
	});

	root:Header("History");
	root:Text("The newest rolls, up to the number below, are always kept. Older rolls past that number are removed once they are older than the minutes set below. Lowering either removes rolls at once.");
	root:Slider({
		key = "numItems",
		label = "Rolls to keep",
		tooltip = "Newest rolls that never expire",
		min = 5, max = 100, step = 5,
		searchTags = "loot history size",
	});
	root:Slider({
		key = "minutes",
		label = "Minutes to keep older rolls",
		tooltip = "Age at which extra rolls expire",
		min = 5, max = 120, step = 5,
		searchTags = "loot history expire",
	});

	root:Header("Window");
	root:Button({label = "Clear loot history", tooltip = "Asks before clearing", onClick = LootHistory_ClearHistory});
	root:Button({label = "Reset window position", tooltip = "Moves the window back to its start", onClick = LootHistory_ResetWindowPosition});

	LootHistory_OptionsRoot = root;
end

function LootHistory_OnAddonLoaded()
	LootHistory_InitDB();
	LootHistory_ApplySettings();
	-- Built last and inside a pcall, so an options error can't stop the window from working.
	-- The error is passed on unchanged so BugSack keeps its file:line.
	local ok, err = pcall(LootHistory_BuildOptionsPanel);
	if ( not ok ) then
		geterrorhandler()(err);
	end
end
