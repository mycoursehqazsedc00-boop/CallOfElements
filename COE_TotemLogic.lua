--[[

	CALL OF ELEMENTS
	The All-In-One Shaman Addon
	
	by Wyverex (2006)
	
	
	Totem Module / Logical
	
]]

if( not COE_Totem ) then 
	COE_Totem = {};
end 

--[[ ----------------------------------------------------------------
	stores the original functions hooked by SetupTimerHooks()
-------------------------------------------------------------------]]
COE_Totem["TimerHooks"] = {};


--[[ =============================================================================================

										L O G I C

================================================================================================]]

--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:Rescan
	
	PURPOSE: Scans the totems and totem sets 
-------------------------------------------------------------------]]
function COE_Totem:Rescan()
	COE:ScanTotems();
	COE:InitTotemSets();
	
	-- Reset all active totems
	-- ------------------------
	COE_Totem:DeactivateTimer( COE.ActiveTotems.Earth );
	COE_Totem:DeactivateTimer( COE.ActiveTotems.Fire );
	COE_Totem:DeactivateTimer( COE.ActiveTotems.Water );
	COE_Totem:DeactivateTimer( COE.ActiveTotems.Air );
	COE.ActiveTotems.Earth = nil;
	COE.ActiveTotems.Fire = nil;
	COE.ActiveTotems.Water = nil;
	COE.ActiveTotems.Air = nil;
	
	COE_Totem:UpdateAllFrames();
	COETotemFrame.Reconfigure = true;
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:ThrowTotem
	
	PURPOSE: Throws the totem with the specified named id 
-------------------------------------------------------------------]]
function COE_Totem:ThrowTotem( element, id )

	if( not COE.Initialized ) then
		return;
	end

	-- get associated button
	-- ----------------------
	local button = getglobal( "COETotem" .. element .. id );
	if( button == nil ) then
		COE:Message( "Invalid Totem" );
		return;
	end

	local totem = button.totem;
	if( totem == nil ) then
		COE:Message( COESTR_NOTOTEM );
		return;
	end
	
	-- throw totem
	-- ------------	
	CastSpellByName( totem.SpellName );

end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:RankModifierDown
	
	PURPOSE: Returns if the rank 1 modifier is currently pressed 
-------------------------------------------------------------------]]
function COE_Totem:RankModifierDown()

	local overridekey = COE_Config:GetSaved( COEOPT_OVERRIDERANK );
		
	-- check if the override key is down
	-- ----------------------------------
	if( overridekey == COEMODE_OVERRIDESHIFT and IsShiftKeyDown() ) then
		return true;

	elseif( overridekey == COEMODE_OVERRIDEALT and IsAltKeyDown() ) then
		return true;
	
	elseif( overridekey == COEMODE_OVERRIDECTRL and IsControlKeyDown() ) then
		return true;
	end
	
	return false;

end


--[[ ----------------------------------------------------------------
	METHOD: COESched_AdviseTotem
	
	PURPOSE: If the totem warning is still active, a notification
		is displayed and the function rescheduled 
-------------------------------------------------------------------]]
function COESched_AdviseTotem( totem, msg )

	if( COE_Config:GetSaved( COEOPT_ADVISOR ) == 1 and totem.Warn ) then
		-- issue warning
		-- --------------
		COE:Notification( string.format( COESTR_CLEANSINGTOTEM, msg ), COECOL_TOTEMCLEANSING );
		
		-- reschedule
		-- -----------
		COE:Schedule( "COEAdvise" .. msg, COE.AdvisorWarningInterval, COESched_AdviseTotem, totem, msg );
	end		

end


--[[ ----------------------------------------------------------------
	METHOD: COESched_RunAdvisor
	
	PURPOSE: Scans the party/raid for debuffs that are curable by
		totems and shows a notification if it finds such 
-------------------------------------------------------------------]]
local HAS_XP3 = false;

local function IsUnitInTotemRange( unit )
	if( not HAS_XP3 or unit == "player" ) then
		return true;
	end
	local dist = UnitXP( "distanceBetween", "player", unit );
	if( dist and dist > 30 ) then
		return false;
	end
	return true;
end

function COESched_RunAdvisor()

	HAS_XP3 = pcall( UnitXP, "nop", "nop" );

	-- advisor still activated?
	-- -------------------------
	if( COE_Config:GetSaved( COEOPT_ADVISOR ) == 0 ) then
		return;
	end

	local warnPoison, warnDisease, warnTremor = false, false, false;
	local poison, disease, tremor;
	
	-- scan player first
	-- ------------------
	poison, disease, tremor = COE_Totem:ScanTargetForDebuff( "player" );
	
	warnPoison = warnPoison or poison;
	warnDisease = warnDisease or disease;
	warnTremor = warnTremor or tremor;
	
	-- scan party (within 30yd totem range if UnitXP SP3 is present)
	-- -------------------------------------------------------------
	local i;
	for i = 1, GetNumPartyMembers() do
		if( warnPoison and warnDisease and warnTremor ) then
			break;
		end

		local partyUnit = "party" .. i;
		if( IsUnitInTotemRange( partyUnit ) ) then
			poison, disease, tremor = COE_Totem:ScanTargetForDebuff( partyUnit );
			
			warnPoison = warnPoison or poison;
			warnDisease = warnDisease or disease;
			warnTremor = warnTremor or tremor;
		end

		local petUnit = "partypet" .. i;
		if( UnitExists( petUnit ) and IsUnitInTotemRange( petUnit ) ) then
			poison, disease, tremor = COE_Totem:ScanTargetForDebuff( petUnit );
		
			warnPoison = warnPoison or poison;
			warnDisease = warnDisease or disease;
			warnTremor = warnTremor or tremor;
		end
	end

	-- issue warnings if necessary
	-- ----------------------------
	if( warnTremor and COE.CleansingTotems.Tremor.Totem and
		(COE.ActiveTotems["Earth"] ~= COE.CleansingTotems.Tremor.Totem or
		not COE_Totem:IsTimerActive( COE.ActiveTotems["Earth"] )) ) then
		
		if( not COE.CleansingTotems.Tremor.Warn ) then
			COE.CleansingTotems.Tremor.Warn = true;
			COESched_AdviseTotem( COE.CleansingTotems.Tremor, COESTR_TOTEMTREMOR );
		end
	else
		COE.CleansingTotems.Tremor.Warn = false;
	end

	if( warnDisease and COE.CleansingTotems.Disease.Totem and
		(COE.ActiveTotems["Water"] ~= COE.CleansingTotems.Disease.Totem or
		not COE_Totem:IsTimerActive( COE.ActiveTotems["Water"] )) ) then

		if( not COE.CleansingTotems.Disease.Warn ) then
			COE.CleansingTotems.Disease.Warn = true;
			COESched_AdviseTotem( COE.CleansingTotems.Disease, COESTR_TOTEMDISEASE );
		end
	else
		COE.CleansingTotems.Disease.Warn = false;
	end

	if( warnPoison and COE.CleansingTotems.Poison.Totem and
		(COE.ActiveTotems["Water"] ~= COE.CleansingTotems.Poison.Totem or
		not COE_Totem:IsTimerActive( COE.ActiveTotems["Water"] )) ) then

		if( not COE.CleansingTotems.Poison.Warn ) then
			COE.CleansingTotems.Poison.Warn = true;
			COESched_AdviseTotem( COE.CleansingTotems.Poison, COESTR_TOTEMPOISON );
		end
	else
		COE.CleansingTotems.Poison.Warn = false;
	end
	
	-- Event-driven: re-runs on UNIT_AURA / PARTY_MEMBERS_CHANGED (0% idle CPU)
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:ScanTargetForDebuff
	
	PURPOSE: Scans the specified target for debuffs that are 
		curable by totems 
-------------------------------------------------------------------]]
local _debuffBuf = {};

function COE_Totem:ScanTargetForDebuff( target )

	local slot = 1;
	local poison, disease, tremor = false, false, false;

	-- iterate over all possible 16 debuff slots using C_UnitAuras (reusable buf = 0 GC)
	-- ----------------------------------------------------------------------------------
	local aura = C_UnitAuras.GetDebuffDataByIndex( target, slot, nil, _debuffBuf );
	while( aura and slot <= 16 and not(poison and disease and tremor) ) do
		local debufftype = aura.dispelName;
		local debuffname = aura.name;

		if( debufftype == COESTR_POISON ) then
			poison = true;
		elseif( debufftype == COESTR_DISEASE ) then
			disease = true;
		end

		if( not tremor and debuffname ) then
			local debuff;
			for debuff in COESTR_TREMOR do
				if( debuffname == COESTR_TREMOR[debuff] ) then
					tremor = true;
					break;
				end
			end
		end

		slot = slot + 1;
		aura = C_UnitAuras.GetDebuffDataByIndex( target, slot, nil, _debuffBuf );
	end

	return poison, disease, tremor;
	
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:ThrowAdvisedTotem
	
	PURPOSE: If there is an advised totem waiting to be thrown
		is is done here
-------------------------------------------------------------------]]
function COE_Totem:ThrowAdvisedTotem()

	if( COE.CleansingTotems.Tremor.Warn and
		(COE.ActiveTotems.Earth ~= COE.CleansingTotems.Tremor.Totem or
		not COE_Totem:IsTimerActive( COE.ActiveTotems["Earth"] )) ) then
		
		CastSpellByName( COE.CleansingTotems.Tremor.Totem.SpellName );
		
	elseif( COE.CleansingTotems.Disease.Warn and
		(COE.ActiveTotems.Water ~= COE.CleansingTotems.Disease.Totem or
		not COE_Totem:IsTimerActive( COE.ActiveTotems["Water"] )) ) then
		
		CastSpellByName( COE.CleansingTotems.Disease.Totem.SpellName );
		
	elseif( COE.CleansingTotems.Poison.Warn and
		(COE.ActiveTotems.Water ~= COE.CleansingTotems.Poison.Totem or
		not COE_Totem:IsTimerActive( COE.ActiveTotems["Water"] )) ) then
		
		CastSpellByName( COE.CleansingTotems.Poison.Totem.SpellName );

	end
	
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:IsAdvisedTotem
	
	PURPOSE: Returns if the specified totem is an advised totem
-------------------------------------------------------------------]]
function COE_Totem:IsAdvisedTotem( totem )

	if( (COE.CleansingTotems.Tremor.Warn and totem == COE.CleansingTotems.Tremor.Totem) or
		(COE.CleansingTotems.Disease.Warn and totem == COE.CleansingTotems.Disease.Totem) or
		(COE.CleansingTotems.Poison.Warn and totem == COE.CleansingTotems.Poison.Totem) ) then
		return true;
	else
		return false;
	end 

end


--[[ =============================================================================================

								T O T E M   -   S E T S

================================================================================================]]


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:SwitchNamedSet
	
	PURPOSE: If there exists a custom set with the name of the
		playertarget and the target is hostile, switch to this set
-------------------------------------------------------------------]]
function COE_Totem:SwitchNamedSet()

	if( COE_Config:GetSaved( COEOPT_ENABLESETS ) == 1 ) then
	
		if( UnitIsEnemy( "player", "target" ) ) then
		
			-- iterate over all custom sets
			-- -----------------------------
			local i;
			for i = 1, table.getn( COE_CustomTotemSets ) do
				
				if( COE_CustomTotemSets[i].Name == UnitName( "target" ) ) then
					COE_Totem:SwitchToSet( COE_CustomTotemSets[i].Name );
					return true;
				end
			end		
		end		
	end

	return false;
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:SwitchPVPSet
	
	PURPOSE: If the playertarget is a hostile player, activate the
		class totem set, else switch back to the last active set
-------------------------------------------------------------------]]
function COE_Totem:SwitchPVPSet()

	if( COE_Config:GetSaved( COEOPT_ENABLESETS ) == 1 and 
		COE_Config:GetSaved( COEOPT_AUTOSWITCH ) == 1 ) then
			
		if( UnitIsEnemy( "player", "target" ) ) then
			if( UnitIsPlayer( "target" ) ) then
				-- switch to pvp set
				-- ------------------
				local class = UnitClass( "target" );
				if( class ) then
					COE_Totem:SwitchToSet( "[PVP] " .. class );
				end

			elseif( UnitExists( "target" ) ) then
				-- targeted a mob. switch back to the last set
				-- --------------------------------------------
				if( COE.LastActiveSet ~= nil ) then
					COE_Totem:SwitchToSet( COE.LastActiveSet );
				else
					COE_Totem:SwitchToSet( COEUI_DEFAULTSET );
				end;

			end
		end
						
	end

end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:SwitchToNextSet
	
	PURPOSE: If a pvp set is activated, the default set is activated
		Otherwise the next custom set is activated
-------------------------------------------------------------------]]
function COE_Totem:SwitchToNextSet()

	if( COE_Config:GetSaved( COEOPT_ENABLESETS ) == 1 ) then
		local activeset = COE_Config:GetSaved( COEOPT_ACTIVESET );
		 
		if( activeset < COESET_DEFAULT ) then
			-- pvp set is active
			-- switch to default set
			-- ----------------------
			COE_Totem:SwitchToSet( COEUI_DEFAULTSET );

		elseif( activeset == COE.TotemSetCount ) then
			-- last custom set is active or none available
			-- switch to default set
			-- --------------------------------------------
			COE_Totem:SwitchToSet( COEUI_DEFAULTSET );

		elseif( activeset == COESET_DEFAULT ) then
			-- default set is active
			-- switch to first custom set
			-- ---------------------------
			COE_Totem:SwitchToSet( COE_CustomTotemSets[1].Name );

		else
			-- switch to next custom set
			-- --------------------------
			COE_Totem:SwitchToSet( COE_CustomTotemSets[activeset - COESET_DEFAULT + 1].Name );
		end
	
	end 
	
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:SwitchToPriorSet
	
	PURPOSE: If a pvp set is activated, the default set is activated
		Otherwise the next custom set is activated
-------------------------------------------------------------------]]
function COE_Totem:SwitchToPriorSet()

	if( COE_Config:GetSaved( COEOPT_ENABLESETS ) == 1 ) then
		local activeset = COE_Config:GetSaved( COEOPT_ACTIVESET );
		 
		if( activeset < COESET_DEFAULT ) then
			-- pvp set is active
			-- switch to default set
			-- ----------------------
			COE_Totem:SwitchToSet( COEUI_DEFAULTSET );

		elseif( activeset == COESET_DEFAULT ) then
			-- default set is active
			-- switch to last custom set (if any)
			-- -----------------------------------
			local lastIdx = COE.TotemSetCount - COESET_DEFAULT;
			if( lastIdx > 0 and COE_CustomTotemSets[lastIdx] ) then
				COE_Totem:SwitchToSet( COE_CustomTotemSets[lastIdx].Name );
			end

		elseif( activeset == COESET_DEFAULT + 1 ) then
			-- first custom set is active
			-- switch to default set
			-- ---------------------------
			COE_Totem:SwitchToSet( COEUI_DEFAULTSET );

		else
			-- switch to prior custom set
			-- ---------------------------
			COE_Totem:SwitchToSet( COE_CustomTotemSets[activeset - COESET_DEFAULT - 1].Name );
		end
	
	end 
	
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:SwitchToSet
	
	PURPOSE: Activates the specified totem set
-------------------------------------------------------------------]]
function COE_Totem:SwitchToSet( name )

	if( COE_Config:GetSaved( COEOPT_ENABLESETS ) == 0 ) then
		return;
	end

	local pvpset = false;
	
	-- check for pvp sets
	-- -------------------
	local i, set;
	for i = 1, table.getn( COE_SavedTotemSets ) do
		if( COE_SavedTotemSets[i].Name == name ) then
			-- set found
			-- ----------
			set = i;
			pvpset = i ~= COESET_DEFAULT;
			break;
		end
	end

	-- check for custom sets
	-- ----------------------
	if( not set ) then
		for i = 1, table.getn( COE_CustomTotemSets ) do
			if( COE_CustomTotemSets[i].Name == name ) then
				-- set found
				-- ----------
				set = COESET_DEFAULT + i;
				break;
			end
		end
	end
	
	if( not set ) then
		return;
	end

	-- activate set if not already active
	-- chech this to stop notification spamming in a duel
	-- ---------------------------------------------------
	if( COE_Config:GetSaved( COEOPT_ACTIVESET ) ~= set ) then
		COE_Config:ActivateSet( set );
		
		if( not pvpset ) then
			COE.LastActiveSet = name;
		end
		
		-- reset set cycle
		-- ----------------
		COE_Totem:ResetSetCycle();

		-- notify player
		-- --------------
		COE:Message( string.format( COESTR_SWITCHTOSET, name ) );
	end
	
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:ThrowSet
	
	PURPOSE: Throws the next totem in the active set that is not
		yet thrown
-------------------------------------------------------------------]]
function COE_Totem:ThrowSet()

	if( COE_Config:GetSaved( COEOPT_ENABLESETS ) == 1 ) then
	
		-- =======================================================================			
		-- check which totem to throw
		-- =======================================================================			
		local activeset = COE_Config:GetSaved( COEOPT_ACTIVESET );
		if( not COE.TotemSets[activeset] ) then
			return;
		end

		local k;
		for k = 1,4 do
		
			local element = COE:LocalizedElement( COE.TotemSets[activeset].CastOrder[k] );
			local totem = element and COE.TotemSets[activeset][element]; 
		
			if( COE.SetCycle[element] == false and totem  ) then
				
				if( totem.isTrinket ) then
				
					if( totem.TrinketSlot ) then
						-- first check if the trinket is already usable
						-- ---------------------------------------------
						local start, duration = GetInventoryItemCooldown( "player", totem.TrinketSlot );
							
						if( start == 0 and duration == 0 ) then
							UseInventoryItem( totem.TrinketSlot );
							return;
						end
					end
				
				else
					-- first check if the totem is already usable
					-- -------------------------------------------
					local start, duration = GetSpellCooldown( totem.Ranks[totem.MaxRank].SpellID, BOOKTYPE_SPELL );
					
					if( start == 0 and duration == 0 ) then
						CastSpellByName( COE.TotemSets[activeset][element].SpellName );
						return;
					end
				end
			end
		end
	end
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:ResetSetCycle
	
	PURPOSE: Marks all totems of the current set as not yet thrown
-------------------------------------------------------------------]]
function COE_Totem:ResetSetCycle()

	COE:Message( COESTR_RESTARTINGSET );
	COE.SetCycle = { Earth = false, Fire = false, Water = false, Air = false };

end


--[[ =============================================================================================

								T I M E R   -   L O G I C

================================================================================================]]

--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:SetPendingTotem
	
	PURPOSE: Sets up or clears a pending totem
		The pending totem's timer is activated on the next
		successful SPELLCAST_STOP or removed if it times out first 
-------------------------------------------------------------------]]
local TOTEM_SLOT_ELEMENT = {
	[1] = "Fire",
	[2] = "Earth",
	[3] = "Water",
	[4] = "Air",
};

function COE_Totem:SyncAllTotemSlots()
	local slot;
	for slot = 1, 4 do
		COE_Totem:OnTotemSlotUpdate( slot );
	end
end

function COE_Totem:OnTotemSlotUpdate( slot )
	if( COE_Config:GetSaved( COEOPT_ENABLETIMERS ) == 0 ) then
		return;
	end
	local element = TOTEM_SLOT_ELEMENT[slot];
	if( not element ) then
		return;
	end

	local haveTotem, totemName, startTime, duration, icon, modRate, spellID = GetTotemInfo( slot );
	if( startTime and startTime > 0 ) then
		local totem = nil;
		local rank = nil;
		if( spellID and spellID > 0 and COE.TotemBySpellID and COE.TotemBySpellID[spellID] ) then
			totem = COE.TotemBySpellID[spellID].totem;
			rank = COE.TotemBySpellID[spellID].rank;
		end
		if( not totem and totemName and totemName ~= "" ) then
			local i;
			for i = 1, COE.TotemCount do
				if( COE.TotemData[i].SpellName == totemName ) then
					totem = COE.TotemData[i];
					rank = totem.MaxRank;
					break;
				end
			end
		end
		if( not totem and icon and icon ~= "" ) then
			local i;
			for i = 1, COE.TotemCount do
				if( COE.TotemData[i].Element == element and COE.TotemData[i].Texture == icon ) then
					totem = COE.TotemData[i];
					rank = totem.MaxRank;
					break;
				end
			end
		end

		if( totem ) then
			-- Skip duplicate PLAYER_TOTEM_UPDATE fired when creature name arrives
			if( totem.isActive and totem.TimerStart == startTime ) then
				return;
			end
			COE_Totem:ActivateTotemFromEngine( totem, rank or totem.MaxRank, startTime, duration );
		end
	else
		local active = COE.ActiveTotems[element];
		if( active and active.isActive ) then
			local wasDestroyed = (active.TimerStart and active.CurDuration and (GetTime() < active.TimerStart + active.CurDuration - 1.0));
			if( wasDestroyed and COE_Config:GetSaved( COEOPT_TIMERNOTIFICATIONS ) == 1 ) then
				local label = active.isTrinket and COESTR_TRINKET_TOTEM or active.SpellName;
				COE:Notification( string.format( COESTR_TOTEMDESTROYED, label ), COECOL_TOTEMDESTROYED );
			end
			COE_Totem:DeactivateTimer( active );
			COE.ActiveTotems[element] = nil;
		end
	end
end

function COE_Totem:ActivateTotemFromEngine( totem, useRank, startTime, engineDuration )
	if( not totem ) then
		return;
	end
	local rankData = totem.Ranks[useRank] or totem.Ranks[totem.MaxRank] or totem.Ranks[0];

	local active = COE.ActiveTotems[totem.Element];
	if( active and active ~= totem ) then
		COE_Totem:DeactivateTimer( active );
	end

	local dur = (engineDuration and engineDuration > 0) and engineDuration or (rankData and rankData.Duration or 0);
	totem.TimerStart = startTime or GetTime();
	totem.CurDuration = dur;
	totem.CurHealth = rankData and rankData.Health or 0;

	if( rankData and rankData.Cooldown and rankData.Cooldown > 0 ) then
		totem.CurCooldown = rankData.Cooldown;
		totem.CooldownStart = totem.TimerStart;
		COE:Schedule( "COECooldownSwitch" .. totem.SpellName, totem.CurCooldown, COESched_CooldownEnd, totem );
	end

	if( totem.CurDuration >= 10 ) then
		COE:Schedule( "COEWarn10" .. totem.SpellName, totem.CurDuration - 10, COESched_ExpirationWarning, 10, totem );
	end
	if( totem.CurDuration >= 5 ) then
		COE:Schedule( "COEWarn5" .. totem.SpellName, totem.CurDuration - 5, COESched_ExpirationWarning, 5, totem );
	end
	if( totem.CurDuration > 0 ) then
		COE:Schedule( "COEWarn0" .. totem.SpellName, totem.CurDuration, COESched_ExpirationWarning, 0, totem );
	end

	COE.ActiveTotems[totem.Element] = totem;
	totem.isActive = true;

	if( COE_Config:GetSaved( COEOPT_TIMERFRAME ) == 1 ) then
		local timerBtn = getglobal( "COETimer" .. totem.Element );
		if( timerBtn ) then
			timerBtn.totem = totem;
			COETimerFrame:Show();
		end
	end

	local activeset = COE_Config:GetSaved( COEOPT_ACTIVESET );
	if( COE.TotemSets[activeset] and COE.TotemSets[activeset][totem.Element] and
		COE.TotemSets[activeset][totem.Element].SpellName == totem.SpellName ) then
		COE.SetCycle[totem.Element] = true;
	end

	local elementFrame = getglobal( "COE" .. totem.Element .. "Frame" );
	if( elementFrame ) then
		if( COE_Config:GetSaved( COEOPT_DISPLAYMODE ) == COEMODE_TIMERSONLY ) then
			COE_Totem:Invalidate( elementFrame, true, true, true );
			COETotemFrame.Reconfigure = true;
		else
			COE_Totem:Invalidate( elementFrame, false, false, true );
		end
	end
end

function COE_Totem:SetPendingTotem( totem, rank )

	if( totem ) then
		COE:DebugMessage( "Setting pending totem: " .. totem.SpellName .. " with rank: " .. rank );
		COE.TotemPending.Totem = totem;
		COE.TotemPending.UseRank = rank;
		
		-- get the current lag
		-- --------------------
		local _,_,lag = GetNetStats();
		local timeout = lag / 1000 + COE.TotemPending.Timeout;
		
		-- use lag + 0.5 seconds as pending timeout
		-- -----------------------------------------
		COE:DebugMessage( "Setting pending timeout to: " .. timeout .. " msec" ); 
		
		COE:Schedule( "COE_Pending", timeout, COESched_CheckPendingTotem );
	else
		COE.TotemPending.Totem = nil;
		COE.TotemPending.UseRank = 0; 
	end

end


--[[ ----------------------------------------------------------------
	METHOD: COESched_CheckPendingTotem
	
	PURPOSE: Clears the pending totem if it is still active
-------------------------------------------------------------------]]
function COESched_CheckPendingTotem()
	
	-- if there is still a pending totem it has timed out
	-- ---------------------------------------------------
	if( COE.TotemPending.Totem ) then
		COE:DebugMessage( "Pending totem has timed out: " .. COE.TotemPending.Totem.SpellName );
		COE_Totem:SetPendingTotem( nil );
	end
	
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:ActivatePendingTotem
	
	PURPOSE: Activates the pending totem timer and deactivates a
		still active timer of the same element 
-------------------------------------------------------------------]]
function COE_Totem:ActivatePendingTotem( totem )
	
	local pending = COE.TotemPending.Totem;
	if( not totem or not pending ) then
		COE_Totem:SetPendingTotem( nil );
		return;
	end

	local rankData = pending.Ranks[COE.TotemPending.UseRank] or pending.Ranks[pending.MaxRank] or pending.Ranks[0];
	if( not rankData ) then
		COE_Totem:SetPendingTotem( nil );
		return;
	end

	-- deactivate still active totem of the same element
	-- --------------------------------------------------
	local active = COE.ActiveTotems[pending.Element]; 
	if( active ) then
		COE_Totem:DeactivateTimer( active );
	end

	-- activate timer
	-- ---------------
	totem.TimerStart = GetTime();
	totem.CurDuration = rankData.Duration or 0;
	totem.CurHealth = rankData.Health or 0;

	-- activate cooldown timer if this totem has a cooldown
	-- -----------------------------------------------------
	if( rankData.Cooldown and rankData.Cooldown > 0 ) then
		totem.CurCooldown = rankData.Cooldown;
		totem.CooldownStart = GetTime();
		COE:Schedule( "COECooldownSwitch" .. totem.SpellName, totem.CurCooldown, COESched_CooldownEnd, totem );	
	end

	-- activate warning timers
	-- ------------------------
	if( totem.CurDuration >= 10 ) then
		COE:Schedule( "COEWarn10" .. totem.SpellName, totem.CurDuration - 10, COESched_ExpirationWarning, 10, totem );
	end
	if( totem.CurDuration >= 5 ) then
		COE:Schedule( "COEWarn5" .. totem.SpellName, totem.CurDuration - 5, COESched_ExpirationWarning, 5, totem );
	end
	if( totem.CurDuration > 0 ) then
		COE:Schedule( "COEWarn0" .. totem.SpellName, totem.CurDuration, COESched_ExpirationWarning, 0, totem );
	end

	-- mark totem as active
	-- ---------------------
	COE.ActiveTotems[pending.Element] = totem;
	totem.isActive = true;
	
	-- set totem in timer frame
	-- -------------------------
	if( COE_Config:GetSaved( COEOPT_TIMERFRAME ) == 1 ) then
		local timerBtn = getglobal( "COETimer" .. pending.Element );
		if( timerBtn ) then
			timerBtn.totem = totem;
			COETimerFrame:Show();
		end
	end 
	
	-- mark totem as thrown if in current set
	-- ---------------------------------------
	local activeset = COE_Config:GetSaved( COEOPT_ACTIVESET );
	
	if( COE.TotemSets[activeset] and COE.TotemSets[activeset][totem.Element] and 
		COE.TotemSets[activeset][totem.Element].SpellName == totem.SpellName ) then
		
		COE:DebugMessage( "Element " .. totem.Element .. " in current cycle: SET" );
		COE.SetCycle[totem.Element] = true;
	end

	-- clear pending totem
	-- --------------------
	COE_Totem:SetPendingTotem( nil );
	
	-- if in timers only mode, reconfigure the totem bar
	-- --------------------------------------------------
	local elementFrame = getglobal( "COE" .. totem.Element .. "Frame" );
	if( elementFrame ) then
		if( COE_Config:GetSaved( COEOPT_DISPLAYMODE ) == COEMODE_TIMERSONLY ) then
			COE_Totem:Invalidate( elementFrame, true, true, true );
			COETotemFrame.Reconfigure = true;
		else
			-- otherwise just invalidate the dynamic buttons
			-- ----------------------------------------------
			COE_Totem:Invalidate( elementFrame, false, false, true );
		end
	end
	
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:DeactivateTimer
	
	PURPOSE: Deactivates an active totem timer 
-------------------------------------------------------------------]]
function COE_Totem:DeactivateTimer( totem )

	if( totem and totem.isActive ) then
	
		COE:DebugMessage( "Deactivating totem: " .. totem.SpellName );
		
		-- end timers
		-- -----------	
		totem.TimerStart = 0;
		COE:Unschedule( "COEWarn10" .. totem.SpellName ); 
		COE:Unschedule( "COEWarn5" .. totem.SpellName ); 
		COE:Unschedule( "COEWarn0" .. totem.SpellName ); 

		-- reset totem data
		-- ------------------
		totem.CurDuration = 0;
		totem.CurHealth = 0;
		totem.isActive = false;
	
		-- unset totem in timerframe
		-- --------------------------
		local timer = getglobal( "COETimer" .. totem.Element ); 
		if( timer ) then
			timer.totem = nil;
		end
		COETimerFrame:StopMovingOrSizing();

		-- mark totem as unthrown if in current set
		-- -----------------------------------------
		local activeset = COE_Config:GetSaved( COEOPT_ACTIVESET );
	
		if( COE.TotemSets[activeset] and COE.TotemSets[activeset][totem.Element] and 
			COE.TotemSets[activeset][totem.Element].SpellName == totem.SpellName ) then
		
			COE:DebugMessage( "Element " .. totem.Element .. " in current cycle: UNSET" );
			COE.SetCycle[totem.Element] = false;
		end
		
		-- invalidate dynamic buttons
		-- ---------------------------
		local elementFrame = getglobal( "COE" .. totem.Element .. "Frame" );
		if( elementFrame ) then
			COE_Totem:Invalidate( elementFrame, false, false, true );
		end
		
	end

end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:IsTimerActive
	
	PURPOSE: Returns if the specified totem timer is active  
-------------------------------------------------------------------]]
function COE_Totem:IsTimerActive( totem )

	if( not totem or not totem.CurDuration or totem.CurDuration <= 0 or not totem.TimerStart or totem.TimerStart <= 0 ) then
		return false;
	end
	
	return (totem.TimerStart + totem.CurDuration) > GetTime();

end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:GetTimeLeft
	
	PURPOSE: Returns the amount of seconds left on the totem timer  
-------------------------------------------------------------------]]
function COE_Totem:GetTimeLeft( totem )

	if( not totem or not totem.CurDuration or totem.CurDuration == 0 or not totem.TimerStart or totem.TimerStart <= 0 ) then
		return 0;
	else
		local rem = (totem.TimerStart + totem.CurDuration) - GetTime();
		return (rem > 0) and rem or 0;
	end  

end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:GetCooldownLeft
	
	PURPOSE: Returns the amount of seconds left on the totem cooldown  
-------------------------------------------------------------------]]
function COE_Totem:GetCooldownLeft( totem )

	if( not totem or not totem.CurCooldown or totem.CurCooldown == 0 or not totem.CooldownStart or totem.CooldownStart <= 0 ) then
		return 0;
	else
		local rem = (totem.CooldownStart + totem.CurCooldown) - GetTime();
		return (rem > 0) and rem or 0;
	end  

end


--[[ ----------------------------------------------------------------
	METHOD: COESched_ExpirationWarning
	
	PURPOSE: Issues an expiration warning for the specified totem  
-------------------------------------------------------------------]]
function COESched_ExpirationWarning( timemark, totem )

	if( COE_Config:GetSaved( COEOPT_ENABLETOTEMBAR ) == 1 and
		COE_Config:GetSaved( COEOPT_ENABLETIMERS ) == 1 and 
		COE_Config:GetSaved( COEOPT_TIMERNOTIFICATIONS ) == 1 ) then
		
		local text;
		if( totem.isTrinket ) then
			text = COESTR_TRINKET_TOTEM;
		else
			text = totem.SpellName;
		end
		
		if( timemark > 0 ) then
			COE:Notification( string.format( COESTR_TOTEMWARNING, text, timemark ), COECOL_TOTEMWARNING );
		else
			COE:Notification( string.format( COESTR_TOTEMEXPIRED, text ), COECOL_TOTEMDESTROYED );
			COE_Totem:DeactivateTimer( totem );
		end
	end

end


--[[ ----------------------------------------------------------------
	METHOD: COESched_CooldownEnd
	
	PURPOSE: Stops the cooldown timer of the totem when the 
		cooldown has ended  
-------------------------------------------------------------------]]
function COESched_CooldownEnd( totem )

	totem.CooldownStart = 0;
	totem.CurCooldown = 0;

end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:TotemDamage
	
	PURPOSE: Assigns damage to the totem being hit and triggers
		a notification if the totem is destroyed  
-------------------------------------------------------------------]]
function COE_Totem:TotemDamage()
	if( not arg1 ) then
		return;
	end
	local num, regex, i;
	for num, regex in COESTR_TOTEMDAMAGE do
		local _, _, totemName, dmgText = string.find( arg1, regex );
		local dmg = tonumber( dmgText );
		if ( totemName and dmg ) then
				
			-- find totem
			-- -----------
			for i = 1, COE.TotemCount do
				if( COE.TotemData[i].SpellName == totemName ) then
				
					-- subtract damage
					-- ----------------
					COE.TotemData[i].CurHealth = COE.TotemData[i].CurHealth - dmg;
						
					-- totem destroyed?
					-- -----------------
					if( COE_Config:GetSaved( COEOPT_ENABLETIMERS ) == 1 ) then
						if( COE.TotemData[i].CurHealth <= 0 ) then
							COE:DebugMessage( totemName .. " destroyed" );

							if( COE_Config:GetSaved( COEOPT_TIMERNOTIFICATIONS ) == 1 ) then							
						  		COE:Notification( string.format( COESTR_TOTEMDESTROYED, COE.TotemData[i].SpellName ), 
									COECOL_TOTEMDESTROYED );
							end

							COE_Totem:DeactivateTimer( COE.TotemData[i] );
						else							
							COE:DebugMessage( totemName .. " took " .. dmg .. " damage. " .. 
								COE.TotemData[i].CurHealth .. " health left" );
						end
					end
					break;
				end
			end
			
			break;
		end
	end

end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:ResetTimers
	
	PURPOSE: Resets all active timers to zero 
-------------------------------------------------------------------]]
function COE_Totem:ResetTimers()

	local k;
	for k = 1, 4 do
		if( COE.ActiveTotems[COE_Element[k]] ) then
			COE_Totem:DeactivateTimer( COE.ActiveTotems[COE_Element[k]] );
		end
	end
	COE:DebugMessage( COESTR_RESET );
	
end


--[[ =============================================================================================

								T I M E R   -   H O O K S 

================================================================================================]]

--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:SetupTimerHooks
	
	PURPOSE: Stores the CastSpell, CastSpellByName, UseAction
		and UseInventoryItem functions and replaces them with
		a call to the corresponding hook functions and the
		original function afterwards 
-------------------------------------------------------------------]]
function COE_Totem:SetupTimerHooks()

	COE_Totem.TimerHooks["UseAction"] = UseAction;
	UseAction = function( id, book, onself ) 
		COE_Totem:HookUseAction( id, book ); 
		COE_Totem.TimerHooks["UseAction"]( id, book, onself ); 
	end;

	COE_Totem.TimerHooks["CastSpell"] = CastSpell;
	CastSpell = function( id, book ) 
		COE_Totem:HookCastSpell( id, book ); 
		COE_Totem.TimerHooks["CastSpell"]( id, book ); 
	end;

	COE_Totem.TimerHooks["CastSpellByName"] = CastSpellByName;
	CastSpellByName = function( SpellName, onSelf )
		COE_Totem:HookCastSpellByName( SpellName );
		COE_Totem.TimerHooks["CastSpellByName"]( SpellName, onSelf );
	end;

	COE_Totem.TimerHooks["UseInventoryItem"] = UseInventoryItem;
	UseInventoryItem = function( slotid )
		COE_Totem:HookUseInventoryItem( slotid );
		COE_Totem.TimerHooks["UseInventoryItem"]( slotid );
	end;

end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:HookUseAction
	
	PURPOSE: Setup the totem timer if the action triggered
		a totem  
-------------------------------------------------------------------]]
function COE_Totem:HookUseAction( id, book )

	-- use only when timers are enabled
	-- ---------------------------------
	if( COE_Config:GetSaved( COEOPT_ENABLETIMERS ) == 0 ) then
		return;
	end
	
	-- get action tooltip
	-- -------------------
	COETotemTT:SetAction( id );
	
	-- check if this triggered a totem
	-- --------------------------------
	local text = COETotemTTTextLeft1:GetText();
	local i, rank, ranktext, trinket;

	-- check if this triggered the trinket
	-- ------------------------------------
	trinket = text == COESTR_TRINKET_TOOLTIP;

	for i = 1, COE.TotemCount do
		if( (trinket and COE.TotemData[i].isTrinket) or COE.TotemData[i].SpellName == text ) then
			
			if( COE.TotemData[i].isTrinket ) then
				rank = 0;
			
			else
				-- get rank information
				-- Since WOW doesn't seem to clear the rank information
				-- when setting a tooltip for an action that doesn't
				-- have such, we need to test if the rank info is 
				-- actually shown first
				-- -----------------------------------------------------
				if( COETotemTTTextRight1:IsShown() ) then 
					ranktext = COETotemTTTextRight1:GetText();
				end
				if( ranktext ) then
					_,_,rank = string.find( ranktext, COESTR_TOTEMRANK );
					rank = tonumber( rank );
				end
				if( not rank ) then
					rank = COE.TotemData[i].MaxRank;
				end
			end 
		
			-- set pending totem
			-- ------------------
			COE_Totem:SetPendingTotem( COE.TotemData[i], rank );
			
			return;
		end
	
	end
	

	-- no totem spell. remove pending totem if set
	-- --------------------------------------------
	COE_Totem:SetPendingTotem( nil );

end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:HookCastSpell
	
	PURPOSE: Setup the totem timer if the spell triggered
		a totem  
-------------------------------------------------------------------]]
function COE_Totem:HookCastSpell( id, book )

	-- use only when timers are enabled
	-- ---------------------------------
	if( COE_Config:GetSaved( COEOPT_ENABLETIMERS ) == 0 ) then
		return;
	end

	if( book and book ~= BOOKTYPE_SPELL ) then
		COE_Totem:SetPendingTotem( nil );
		return;
	end
	
	-- get the associated totem object
	-- --------------------------------
	local i, k, totem;
	for i = 1, COE.TotemCount do
		for k = 1, COE.TotemData[i].MaxRank do
			if( COE.TotemData[i].Ranks[k] and COE.TotemData[i].Ranks[k].SpellID == id ) then
				-- totem found. mark it as pending
				-- --------------------------------
				COE_Totem:SetPendingTotem( COE.TotemData[i], k );
				
				return;
			end
		end
	end

	-- no totem spell. remove pending totem if set
	-- --------------------------------------------
	COE_Totem:SetPendingTotem( nil );
	
end

 
--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:HookCastSpellByName
	
	PURPOSE: Setup the totem timer if the spell triggered
		a totem  
-------------------------------------------------------------------]]
function COE_Totem:HookCastSpellByName( SpellName )

	-- use only when timers are enabled
	-- ---------------------------------
	if( COE_Config:GetSaved( COEOPT_ENABLETIMERS ) == 0 ) then
		return;
	end
	
	-- extract rank information
	-- -------------------------
	local _,_,rank = string.find( SpellName, COESTR_CASTBYNAME );
	local spell = string.gsub( SpellName, COESTR_CASTBYNAME, "" );
	
	-- get the associated totem object
	-- --------------------------------
	local i, k, totem;
	for i = 1, COE.TotemCount do
		if( COE.TotemData[i].SpellName == spell ) then
			if( rank ) then
				rank = tonumber( rank );
			else
				rank = COE.TotemData[i].MaxRank;
			end
			
			-- totem found. mark it as pending
			-- --------------------------------
			COE_Totem:SetPendingTotem( COE.TotemData[i], rank );
			
			return;
		end
	end

	-- no totem spell. remove pending totem if set
	-- --------------------------------------------
	COE_Totem:SetPendingTotem( nil );
	
end


--[[ ----------------------------------------------------------------
	METHOD: COE_Totem:HookUseInventoryItem
	
	PURPOSE: Setup the totem timer if the item triggered
		a totem  
-------------------------------------------------------------------]]
function COE_Totem:HookUseInventoryItem( slotid )

	-- use only when timers are enabled
	-- ---------------------------------
	if( COE_Config:GetSaved( COEOPT_ENABLETIMERS ) == 0 ) then
		return;
	end
	
	-- only use for trinket slots
	-- ---------------------------
	if( slotid ~= GetInventorySlotInfo( "Trinket0Slot" ) and slotid ~= GetInventorySlotInfo( "Trinket1Slot" ) ) then
		return;	
	end	
	
	-- iterate through out totems and find the trinket totem
	-- ------------------------------------------------------
	local i;
	for i = 1, COE.TotemCount do
		if( COE.TotemData[i].isTrinket ) then
			-- does the totem have the same slot id?
			-- --------------------------------------
			if( COE.TotemData[i].TrinketSlot == slotid ) then
				-- our trinket totem was cast
				-- ---------------------------
				COE_Totem:SetPendingTotem( COE.TotemData[i], 0 );
		
				return;		
			end
		end
	end

	-- no totem spell. remove pending totem if set
	-- --------------------------------------------
	COE_Totem:SetPendingTotem( nil );
	
end
 

