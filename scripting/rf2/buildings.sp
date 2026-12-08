#if defined _RF2_buildings_included
 #endinput
#endif
#define _RF2_buildings_included

#pragma semicolon 1
#pragma newdecls required

bool IsBuilding(int entity)
{
	static char classname[32];
	GetEntityClassname(entity, classname, sizeof(classname));
	return StrContains(classname, "obj_") == 0;
}

int GetBuiltObject(int client, TFObjectType type, TFObjectMode mode=TFObjectMode_Entrance)
{
	int entity = MaxClients+1;
	while ((entity = FindEntityByClassname(entity, "obj_*")) != INVALID_ENT)
	{
		if (GetEntPropEnt(entity, Prop_Send, "m_hBuilder") == client && TF2_GetObjectType2(entity) == type)
		{
			if (type == TFObject_Teleporter)
			{
				if (TF2_GetObjectMode(entity) == mode)
					return entity;
			}
			else
			{
				return entity;
			}
		}
	}
	
	return INVALID_ENT;
}

public Action Timer_BuildingHealthRegen(Handle timer, int building)
{
	if ((building = EntRefToEntIndex(building)) == INVALID_ENT)
		return Plugin_Stop;
	
	int builder = GetEntPropEnt(building, Prop_Send, "m_hBuilder");
	if (IsValidClient(builder) && IsPlayerAlive(builder) 
		&& PlayerHasItem(builder, ItemEngi_Toadstool) && CanUseCollectorItem(builder, ItemEngi_Toadstool)
		&& !GetEntProp(building, Prop_Send, "m_bBuilding") && !GetEntProp(building, Prop_Send, "m_bHasSapper") 
		&& !GetEntProp(building, Prop_Send, "m_bCarried") && !GetEntProp(building, Prop_Send, "m_bPlacing"))
	{
		int health = GetEntProp(building, Prop_Send, "m_iHealth");
		int maxHealth = GetEntProp(building, Prop_Send, "m_iMaxHealth");
		if (maxHealth-health > 0)
		{
			int heal = CalcItemModInt(builder, ItemEngi_Toadstool, 0);
			SetVariantInt(heal);
			AcceptEntityInput(building, "AddHealth");
			Event event = CreateEvent("building_healed", true);
			event.SetInt("priority", 1);
			event.SetInt("building", building);
			event.SetInt("healer", builder);
			event.SetInt("amount", heal);
			event.Fire();
		}
	}
	
	return Plugin_Continue;
}

public Action Timer_SentryAmmoRegen(Handle timer, int buildingRef)
{
	int buildingIndex = EntRefToEntIndex(buildingRef);
	if (buildingIndex == INVALID_ENT_REFERENCE)
	{
		return Plugin_Stop;
	}
	
	int builder = GetEntPropEnt(buildingIndex, Prop_Send, "m_hBuilder");
	if (IsValidClient(builder) && IsPlayerAlive(builder) && CanUseCollectorItem(builder, ItemEngi_Toadstool)
		&& !GetEntProp(buildingIndex, Prop_Send, "m_bBuilding") && !GetEntProp(buildingIndex, Prop_Send, "m_bHasSapper") 
		&& !GetEntProp(buildingIndex, Prop_Send, "m_bCarried") && !GetEntProp(buildingIndex, Prop_Send, "m_bPlacing"))
	{
		int currentSentryBullet = GetEntProp(buildingIndex, Prop_Send, "m_iAmmoShells");
		int currentSentryRocket = GetEntProp(buildingIndex, Prop_Send, "m_iAmmoRockets");
		int bulletRegen = RoundToNearest(CalcItemMod(builder, ItemEngi_Toadstool, 2));
		int rocketRegen = RoundToNearest(CalcItemMod(builder, ItemEngi_Toadstool, 3));
		switch (GetEntProp(buildingIndex, Prop_Send, "m_iUpgradeLevel"))
		{
			case 1:
			{
				SetEntProp(buildingIndex, Prop_Send, "m_iAmmoShells", iclamp(currentSentryBullet + bulletRegen, 0, 150));
			}
			case 2:
			{
				SetEntProp(buildingIndex, Prop_Send, "m_iAmmoShells", iclamp(currentSentryBullet + bulletRegen, 0, 200));
			}
			case 3:
			{
				SetEntProp(buildingIndex, Prop_Send, "m_iAmmoShells", iclamp(currentSentryBullet + bulletRegen, 0, 200));
				if (g_bRocketRegenToggle[buildingIndex])
				{
					SetEntProp(buildingIndex, Prop_Send, "m_iAmmoRockets", iclamp(currentSentryRocket + rocketRegen, 0, 20));
				}
				
				g_bRocketRegenToggle[buildingIndex] = !g_bRocketRegenToggle[buildingIndex];
			}
		}
	}
	
	return Plugin_Continue;
}

bool CanTeamQuickBuild(int team)
{
	return team == TEAM_SURVIVOR && g_cvSurvivorQuickBuild.BoolValue || team == TEAM_ENEMY && g_cvEnemyQuickBuild.BoolValue;
}

void SDK_DoQuickBuild(int building, bool forceMaxLevel=false)
{
	if (g_hSDKDoQuickBuild)
	{
		SDKCall(g_hSDKDoQuickBuild, building, forceMaxLevel);
	}
}

TFObjectType TF2_GetObjectType2(int entity)
{
	static char classname[32];
	GetEntityClassname(entity, classname, sizeof(classname));
	if (strcmp2(classname, "obj_sentrygun"))
	{
		// Sometimes sentries are set to TFObject_Sapper to allow building multiple at once
		return TFObject_Sentry;
	}
	
	return TF2_GetObjectType(entity);
}

// True = Allow building (PDA out)
// False = Allow destroying
void SetSentryBuildState(int client, bool state)
{
	// if main sentry is built, reduce cost for disposables
	/*
	int wrench = GetPlayerWeaponSlot(client, WeaponSlot_Melee);
	if (wrench != INVALID_ENT)
	{
		char classname[64];
		GetEntityClassname(wrench, classname, sizeof(classname));
		if (!strcmp2(classname, "tf_weapon_robot_arm"))
		{
			int sentry = GetBuiltObject(client, TFObject_Sentry);
			if (state && sentry != INVALID_ENT)
			{
				TF2Attrib_SetByName(wrench, "mod wrench builds minisentry", 1.0);
			}
			else
			{
				TF2Attrib_RemoveByName(wrench, "mod wrench builds minisentry");
			}
		}
	}
	*/
	
	int entity = MaxClients+1;
	while ((entity = FindEntityByClassname(entity, "obj_sentrygun")) != INVALID_ENT)
	{
		if (GetEntPropEnt(entity, Prop_Send, "m_hBuilder") == client)
		{
			// Sapper object type makes game think that sentry is not built, but we need to set it back to allow destruction and show sentries in the HUD
			SetEntProp(entity, Prop_Send, "m_iObjectType", state ? TFObject_Sapper : TFObject_Sentry);
		}
	}
}

int DoBuildingTeleport(int client)
{
	float pos[3], center[3], angles[3], vecFwd[3], vecRight[3], sentryPos[3], dispPos[3], sentryCenter[3], dispCenter[3];
	GetEntPos(client, center, true);
	GetClientAbsOrigin(client, pos);
	GetClientEyeAngles(client, angles);
	angles[0] = 0.0;
	GetAngleVectors(angles, vecFwd, NULL_VECTOR, NULL_VECTOR);
	GetAngleVectors(angles, NULL_VECTOR, vecRight, NULL_VECTOR);
	NormalizeVector(vecFwd, vecFwd);
	NormalizeVector(vecRight, vecRight);
	
	// try to place the sentry and dispenser directly in the front and to the side of the player
	const float dist = 100.0;
	int sentry = GetBuiltObject(client, TFObject_Sentry);
	if (sentry != INVALID_ENT && !IsBuildingCarried(sentry))
	{
		if (GetEntProp(sentry, Prop_Send, "m_bHasSapper"))
		{
			return BUILDING_TELE_FAIL_SAPPER;
		}
		
		CopyVectors(pos, sentryPos);
		sentryPos[0] += vecFwd[0] * dist;
		sentryPos[1] += vecFwd[1] * dist;
		sentryPos[2] += vecFwd[2] * dist;
		
		// check if the top half of the bounding box is in a wall
		float mins[3], maxs[3];
		GetEntPropVector(sentry, Prop_Send, "m_vecMins", mins);
		GetEntPropVector(sentry, Prop_Send, "m_vecMaxs", maxs);
		mins[2] += maxs[2] * 0.5;
		TR_TraceHullFilter(sentryPos, sentryPos, mins, maxs, MASK_PLAYERSOLID, TraceFilter_OtherTeamPlayers, client);
		#if defined DEVONLY
		TE_DrawBoxAll(sentryPos, sentryPos, mins, maxs, 5.0, g_iBeamModel, {0, 255, 255, 255});
		#endif
		if (TR_DidHit())
		{
			return BUILDING_TELE_FAIL_TRACE;
		}
		
		// make sure we have LOS to the teleport spot too
		CopyVectors(sentryPos, sentryCenter);
		sentryCenter[2] += 40.0;
		TR_TraceRayFilter(center, sentryCenter, MASK_PLAYERSOLID_BRUSHONLY, RayType_EndPoint, TraceFilter_WallsOnly);
		if (TR_DidHit())
		{
			return BUILDING_TELE_FAIL_TRACE;
		}
	}
	
	int dispenser = GetBuiltObject(client, TFObject_Dispenser);
	if (dispenser != INVALID_ENT && !IsBuildingCarried(dispenser))
	{
		if (GetEntProp(dispenser, Prop_Send, "m_bHasSapper"))
		{
			return BUILDING_TELE_FAIL_SAPPER;
		}
		
		CopyVectors(pos, dispPos);
		dispPos[0] += vecRight[0] * dist;
		dispPos[1] += vecRight[1] * dist;
		dispPos[2] += vecRight[2] * dist;
		float mins[3], maxs[3];
		GetEntPropVector(dispenser, Prop_Send, "m_vecMins", mins);
		GetEntPropVector(dispenser, Prop_Send, "m_vecMaxs", maxs);
		mins[2] += maxs[2] * 0.5;
		TR_TraceHullFilter(dispPos, dispPos, mins, maxs, MASK_PLAYERSOLID, TraceFilter_OtherTeamPlayers, client);
		#if defined DEVONLY
		TE_DrawBoxAll(dispPos, dispPos, mins, maxs, 5.0, g_iBeamModel, {0, 255, 255, 255});
		#endif
		if (TR_DidHit())
		{
			return BUILDING_TELE_FAIL_TRACE;
		}
		
		CopyVectors(dispPos, dispCenter);
		dispCenter[2] += 40.0;
		TR_TraceRayFilter(center, dispCenter, MASK_PLAYERSOLID_BRUSHONLY, RayType_EndPoint, TraceFilter_WallsOnly);
		if (TR_DidHit())
		{
			return BUILDING_TELE_FAIL_TRACE;
		}
	}
	
	// snap to ground, fail if the distance is too big
	if (sentry != INVALID_ENT)
	{
		TR_TraceRayFilter(sentryCenter, {90.0, 0.0, 0.0}, MASK_PLAYERSOLID_BRUSHONLY, RayType_Infinite, TraceFilter_WallsOnly);
		TR_GetEndPosition(sentryPos);
		if (GetVectorDistance(sentryCenter, sentryPos) >= 120.0)
		{
			return BUILDING_TELE_FAIL_TRACE;
		}
	}
	
	if (dispenser != INVALID_ENT)
	{
		TR_TraceRayFilter(dispCenter, {90.0, 0.0, 0.0}, MASK_PLAYERSOLID_BRUSHONLY, RayType_Infinite, TraceFilter_WallsOnly);
		TR_GetEndPosition(dispPos);
		if (GetVectorDistance(dispCenter, dispPos) >= 120.0)
		{
			return BUILDING_TELE_FAIL_TRACE;
		}
	}
	
	// finally, teleport
	if (sentry != INVALID_ENT)
	{
		TeleportEntity(sentry, sentryPos, angles);
		TE_TFParticle("eyeboss_tp_player", sentryPos);
		EmitAmbientGameSound("Building_Teleporter.Send", sentryPos);
	}
	
	if (dispenser != INVALID_ENT)
	{
		TeleportEntity(dispenser, dispPos, angles);
		TE_TFParticle("eyeboss_tp_player", dispPos);
		EmitAmbientGameSound("Building_Teleporter.Send", dispPos);
	}
	
	return BUILDING_TELE_SUCCESS;
}

bool IsSentryDisposable(int sentry)
{
	return g_bDisposableSentry[sentry];
}

bool IsBuildingCarried(int building, bool firstCarry=false)
{
	char model[PLATFORM_MAX_PATH];
	GetEntPropString(building, Prop_Data, "m_ModelName", model, sizeof(model));
	if (!StrEqual(model, "models/buildables/dispenser_blueprint.mdl")
		&& !StrEqual(model, "models/buildables/sentry1_blueprint.mdl")
		&& StrContains(model, "models/buildables/teleporter_blueprint_") != 0)
	{
		return false;
	}
	
	bool carried = GetEntProp(building, Prop_Send, "m_bCarried") != 0;
	return firstCarry ? !carried : carried;
}

static bool g_bWasInSetup;
public MRESReturn DHook_StartUpgrading(int entity, DHookReturn returnVal, DHookParam params)
{
	if (!g_bPluginEnabled)
		return MRES_Ignored;
		
	// skip upgrade anim
	bool carryDeploy = asBool(GetEntProp(entity, Prop_Send, "m_bCarryDeploy"));
	if (carryDeploy || g_bGracePeriod || GetRF2GameRules().AllowQuickBuild)
	{
		// Either m_bCarryDeploy or m_bInSetup need to be true for this to work
		if (!carryDeploy)
		{
			g_bWasInSetup = asBool(GameRules_GetProp("m_bInSetup"));
			if (!g_bWasInSetup)
				GameRules_SetProp("m_bInSetup", true);
		}
		
		GameRules_SetProp("m_bPlayingMannVsMachine", true);
	}
	
	return MRES_Ignored;
}

public MRESReturn DHook_StartUpgradingPost(int entity, DHookReturn returnVal, DHookParam params)
{
	if (g_bPluginEnabled)
	{
		if (!g_bWasInSetup && !GetEntProp(entity, Prop_Send, "m_bCarryDeploy"))
		{
			GameRules_SetProp("m_bInSetup", false);
		}
		
		GameRules_SetProp("m_bPlayingMannVsMachine", false);
	}
	
	g_bWasInSetup = false;
	return MRES_Ignored;
}

public MRESReturn DHook_OnWrenchHitDispenser(int entity, DHookReturn returnVal, DHookParam params)
{
	if (GetEntProp(entity, Prop_Send, "m_bBuilding") ||
		GetEntProp(entity, Prop_Send, "m_bHasSapper") ||
		GetEntProp(entity, Prop_Send, "m_iHealth") < GetEntProp(entity, Prop_Send, "m_iMaxHealth"))
	{
		return MRES_Ignored;
	}
	
	RF2_DispenserShield shield = GetDispenserShield(entity);
	if (shield.IsValid() && shield.Battery < 100.0)
	{
		int builder = params.Get(1);
		int metal = GetEntProp(builder, Prop_Send, "m_iAmmo", _, TFAmmoType_Metal);
		if (metal <= 0)
			return MRES_Ignored;
		
		float batteryToAdd = fmin(10.0, 100.0-shield.Battery);
		int metalCost = RoundToFloor(fmin(40.0, batteryToAdd * 5.0));
		if (metal < metalCost)
		{
			batteryToAdd -= float(metalCost-metal) * 2.0;
			if (batteryToAdd <= 0.0)
				return MRES_Ignored;
		}
		
		SetEntProp(builder, Prop_Send, "m_iAmmo", imax(0, metal-metalCost), _, TFAmmoType_Metal);
		shield.Battery += batteryToAdd;
		shield.Battery = fmin(shield.Battery, 100.0);
		shield.UpdateBatteryText();
		EmitGameSoundToAll("Weapon_Wrench.HitBuilding_Success", entity);
		EmitGameSoundToAll("Weapon_Wrench.HitBuilding_Success", entity);
	}
	
	return MRES_Ignored;
}
