#pragma semicolon 1
#pragma newdecls required

enum
{
	Goal_RobotParts,
	Goal_RobotFactory_Parts,
	Goal_Gravestone_Parts,
}

enum struct APData
{
	bool Connected;
	char Host[128];
	char SlotName[128];
	char Password[128];
	char SeedName[256];
	int Slot;
	int Team;
	bool NeedSlotData;
	bool GoalTriggered;
	bool StunTrap;
	int ScaventronTrapCount;
	StringMap GameInfo;
	ArrayList SlotInfo;
	JSONObject SlotData;
	JSONArray ReceivedItems;
	JSONArray CheckedLocations;
	ArrayList ItemQueue;
	ArrayList LocationQueue;
	
	void Init()
	{
		if (!this.GameInfo)
		{
			this.GameInfo = new StringMap();
		}
		
		if (!this.SlotInfo)
		{
			this.SlotInfo = new ArrayList(sizeof(APNetworkSlot));
		}
		
		if (!this.ItemQueue)
		{
			this.ItemQueue = new ArrayList();
		}
		
		if (!this.CheckedLocations)
		{
			this.CheckedLocations = new JSONArray();
		}
		
		if (!this.LocationQueue)
		{
			this.LocationQueue = new ArrayList();
		}
	}
	
	void Reset()
	{
		if (this.SlotData)
		{
			delete this.SlotData;
		}
		
		if (this.ReceivedItems)
		{
			delete this.ReceivedItems;
		}
		
		this.ItemQueue.Clear();
		this.LocationQueue.Clear();
		this.CheckedLocations.Clear();
		this.SlotInfo.Clear();
		this.GoalTriggered = false;
		this.StunTrap = false;
		this.ScaventronTrapCount = 0;
	}
	
	void DumpGameInfo(const char[] game, JSONObject gameJson)
	{
		char path[PLATFORM_MAX_PATH];
		BuildPath(Path_SM, path, sizeof(path), "data/rf2/archipelago/datapackage", game);
		EnsureDirectory(path);
		BuildPath(Path_SM, path, sizeof(path), "data/rf2/archipelago/datapackage/%s.json", game);
		File file = OpenFile(path, "a");
		delete file;
		gameJson.ToFile(path);
	}
	
	bool LoadCachedGameInfo(const char[] game, const char[] serverChecksum)
	{
		char path[PLATFORM_MAX_PATH];
		BuildPath(Path_SM, path, sizeof(path), "data/rf2/archipelago/datapackage", game);
		EnsureDirectory(path);
		BuildPath(Path_SM, path, sizeof(path), "data/rf2/archipelago/datapackage/%s.json", game);
		if (!FileExists(path))
		{
			return false;
		}
		
		JSONObject gameJson = JSONObject.FromFile(path);
		if (!gameJson)
		{
			return false;
		}
		
		char checksum[512];
		gameJson.GetString("checksum", checksum, sizeof(checksum));
		if (!strcmp2(checksum, serverChecksum))
		{
			// datapackage has changed - return false so we reload it
			return false;
		}
		
		APGameData gameData;
		gameData.LocationNameToID = gameJson.Get("location_name_to_id");
		gameData.ItemNameToID = gameJson.Get("item_name_to_id");
		this.GameInfo.SetArray(game, gameData, sizeof(gameData));
		delete gameJson;
		return true;
	}
	
	int GetItemName(const char[] game, const char[] id, char[] buffer, int size)
	{
		static char name[4096], key[256], nameId[64];
		StringMapSnapshot snapshot = this.GameInfo.Snapshot();
		for (int i = 0; i < snapshot.Length; i++)
		{
			snapshot.GetKey(i, key, sizeof(key));
			if (strcmp2(key, game))
			{
				APGameData gameData;
				this.GameInfo.GetArray(key, gameData, sizeof(gameData));
				JSONObjIter iter = new JSONObjIter(gameData.ItemNameToID);
				while (iter.HasNext)
				{
					iter.Next(name, sizeof(name));
					if (gameData.ItemNameToID.GetInt64(name, nameId, sizeof(nameId)) && strcmp2(id, nameId))
					{
						delete iter; delete snapshot;
						return strcopy(buffer, size, name);
					}
				}
				
				delete iter;
				break;
			}
		}
		
		delete snapshot;
		return 0;
	}
	
	int GetLocationName(const char[] game, const char[] id, char[] buffer, int size)
	{
		static char name[4096], key[256], nameId[64];
		StringMapSnapshot snapshot = this.GameInfo.Snapshot();
		for (int i = 0; i < snapshot.Length; i++)
		{
			snapshot.GetKey(i, key, sizeof(key));
			if (strcmp2(key, game))
			{
				APGameData gameData;
				this.GameInfo.GetArray(key, gameData, sizeof(gameData));
				JSONObjIter iter = new JSONObjIter(gameData.LocationNameToID);
				while (iter.HasNext)
				{
					iter.Next(name, sizeof(name));
					if (gameData.LocationNameToID.GetInt64(name, nameId, sizeof(nameId)) && strcmp2(id, nameId))
					{
						delete iter; delete snapshot;
						return strcopy(buffer, size, name);
					}
				}
				
				delete iter;
				break;
			}
		}
		
		delete snapshot;
		return 0;
	}
	
	bool DumpReceivedItems()
	{
		char path[PLATFORM_MAX_PATH];
		BuildPath(Path_SM, path, sizeof(path), "data/rf2/archipelago/items");
		EnsureDirectory(path);
		BuildPath(Path_SM, path, sizeof(path), "data/rf2/archipelago/items/%s_%s.json", this.SeedName, this.SlotName);
		File file = OpenFile(path, "a");
		delete file;
		return this.ReceivedItems.ToFile(path);
	}
	
	bool LoadReceivedItems()
	{
		char path[PLATFORM_MAX_PATH];
		BuildPath(Path_SM, path, sizeof(path), "data/rf2/archipelago/items");
		EnsureDirectory(path);
		BuildPath(Path_SM, path, sizeof(path), "data/rf2/archipelago/items/%s_%s.json", this.SeedName, this.SlotName);
		if (this.ReceivedItems)
		{
			delete this.ReceivedItems;
		}
		
		if (!FileExists(path))
		{
			this.ReceivedItems = new JSONArray();
			return false;
		}
		
		this.ReceivedItems = JSONArray.FromFile(path);
		if (!this.ReceivedItems)
		{
			this.ReceivedItems = new JSONArray();
			return false;
		}
		
		JSONArray old = this.ReceivedItems;
		this.ReceivedItems = old.ToMutable();
		delete old;
		return true;
	}
	
	int GetItemCountByName(const char[] itemName)
	{
		if (!this.ReceivedItems)
			return 0;
		
		int count;
		char name[128];
		for (int i = 0; i < g_AP.ReceivedItems.Length; i++)
		{
			int id = g_AP.ReceivedItems.GetInt(i);
			g_AP.GetItemName("Risk Fortress 2", FormatRSafe("%d", id), name, sizeof(name));
			ReplaceStringEx(name, sizeof(name), "Map Pass - ", "");
			if (strcmp2(name, itemName, false))
			{
				count++;
			}
		}
		
		return count;
	}
	
	bool GetPlayerData(int id, APNetworkSlot data)
	{
		if (id+1 > this.SlotInfo.Length)
		{
			return false;
		}
		
		this.SlotInfo.GetArray(id, data, sizeof(data));
		return true;
	}
}

enum struct APGameData
{
	JSONObject LocationNameToID;
	JSONObject ItemNameToID;
}

enum struct APNetworkSlot
{
	char Name[256];
	char Game[256];
}

bool AP_IsAllowed()
{
	return g_cvArchipelagoAllowed.BoolValue && GetExtensionFileStatus("websocket.ext") >= 0 && GetExtensionFileStatus("json.ext") >= 0;
}

bool AP_IsConnected()
{
	return g_hSocket && g_hSocket.Connected && g_AP.Connected && AP_IsAllowed();
}

void AP_Open(bool noTls=false)
{
	g_AP.Init();
	AP_Disconnect();
	if (g_hSocket)
	{
		delete g_hSocket;
	}

	char url[512];
	FormatEx(url, sizeof(url), noTls ? "ws://%s" : "wss://%s", g_AP.Host);
	g_hSocket = new WebSocket(url, WebSocket_JSON);
	g_hSocket.TLSEnabled = !noTls;
	RF2_PrintToChatAll("%t", "APConnecting");
	g_hSocket.SetOpenCallback(AP_OnWebSocketOpened);
	g_hSocket.SetErrorCallback(AP_OnWebSocketError);
	g_hSocket.SetCloseCallback(AP_OnWebSocketClosed);
	g_hSocket.SetMessageCallback(AP_OnServerMessage);
	g_hSocket.Connect();
}

void AP_Disconnect()
{
	if (g_hSocket)
	{
		g_hSocket.AutoReconnect = false;
		if (g_hSocket.Connected)
		{
			g_hSocket.Disconnect();
		}
	}
	
	g_AP.Connected = false;
	g_AP.Reset();
}

void AP_Connect()
{
	JSONObject json = new JSONObject();
	json.SetString("cmd", "Connect");
	json.SetString("password", g_AP.Password);
	json.SetString("game", "Risk Fortress 2");
	json.SetString("name", g_AP.SlotName);
	json.SetString("uuid", g_AP.SlotName);
	json.SetInt("items_handling", 0b111);
	json.SetBool("slot_data", g_AP.NeedSlotData);
	JSONArray tags = new JSONArray();
	json.Set("tags", tags);
	JSONObject version = new JSONObject();
	version.SetString("class", "Version");
	version.SetInt("major", 0);
	version.SetInt("minor", 6);
	version.SetInt("build", 0);
	json.Set("version", version);
	AP_SendJSON(json);
	delete version; delete json; delete tags;
}

public void AP_OnWebSocketOpened(WebSocket ws)
{
	RF2_PrintToChatAll("%t", "APWebSocketOpened");
}

public void AP_OnWebSocketError(WebSocket ws, const char[] errMsg)
{
	RF2_PrintToChatAll("%t", "APWebSocketError", errMsg);
	if (StrContains(errMsg, "OpenSSL failed") != -1)
	{
		// TLS connection failed, probably localhost
		RF2_PrintToChatAll("%t", "APTLSFailed");
		CreateTimer(3.0, Timer_APOpenNoTLS);
	}
}

public void Timer_APOpenNoTLS(Handle timer)
{
	g_cvArchipelagoNoTLS.BoolValue = true;
	AP_Open(true);
}

public void AP_OnWebSocketClosed(WebSocket ws, int code, const char[] reason)
{
	g_AP.Connected = false;
	RF2_PrintToChatAll("%t", "APWebSocketClosed", code, reason);
}

public void AP_OnServerMessage(WebSocket ws, const JSONArray data, int wireSize)
{
	char cmd[64];
	for (int i = 0; i < data.Length; i++)
	{
		JSONObject element = JSONObject.DeepCopy(data, data.Get(i));
		element.GetString("cmd", cmd, sizeof(cmd));
		/*
		#if defined DEVONLY
		static char wholeMsg[8192*2];
		element.ToString(wholeMsg, sizeof(wholeMsg));
		DebugMsg(wholeMsg);
		#endif
		*/
		if (strcmp2(cmd, "RoomInfo"))
		{
			char seedName[256];
			element.GetString("seed_name", seedName, sizeof(seedName));
			if (!g_AP.SlotData || !strcmp2(g_AP.SeedName, seedName))
			{
				// Room has changed, load slot data and reset
				g_AP.NeedSlotData = true;
				g_AP.Reset();
			}
			
			g_AP.SeedName = seedName;
			bool needsDataPackage;
			JSONArray neededGames = new JSONArray();
			JSONObject checksums = element.Get("datapackage_checksums");
			JSONObjIter iter = new JSONObjIter(checksums);
			char key[256], checksum[512];
			while (iter.HasNext)
			{
				iter.Next(key, sizeof(key));
				checksums.GetString(key, checksum, sizeof(checksum));
				if (!g_AP.LoadCachedGameInfo(key, checksum))
				{
					needsDataPackage = true;
					neededGames.PushString(key);
				}
			}
			
			delete iter; delete checksums;
			if (needsDataPackage)
			{
				RF2_PrintToChatAll("%t", "APDataPackageLoad");
				JSONObject getData = new JSONObject();
				getData.SetString("cmd", "GetDataPackage");
				getData.Set("games", neededGames);
				AP_SendJSON(getData);
				delete getData;
			}
			else
			{
				AP_Connect();
			}
			
			delete neededGames;
		}
		else if (strcmp2(cmd, "DataPackage"))
		{
			JSONObject jsonData = element.Get("data");
			JSONObject games = jsonData.Get("games");
			delete jsonData;
			
			JSONObjIter iter = new JSONObjIter(games);
			char key[256];
			while (iter.HasNext)
			{
				iter.Next(key, sizeof(key));
				JSONObject gameObj = JSONObject.DeepCopy(games, games.Get(key));
				APGameData gameData;
				gameData.LocationNameToID = gameObj.Get("location_name_to_id");
				gameData.ItemNameToID = gameObj.Get("item_name_to_id");
				g_AP.GameInfo.SetArray(key, gameData, sizeof(gameData));
				g_AP.DumpGameInfo(key, gameObj);
				delete gameObj;
			}
			
			delete iter; delete games;
			AP_Connect();
		}
		else if (strcmp2(cmd, "Connected"))
		{
			g_AP.Connected = true;
			g_hSocket.AutoReconnect = true;
			g_AP.Slot = element.GetInt("slot");
			g_AP.Team = element.GetInt("team");
			JSONObject slotData;
			if (element.HasKey("slot_data"))
			{
				slotData = element.Get("slot_data");
			}
			
			JSONArray array = element.Get("checked_locations");
			for (int o = 0; o < array.Length; o++)
			{
				int loc = array.GetInt(o);
				if (g_AP.CheckedLocations.IndexOfInt(loc) == -1)
				{
					g_AP.CheckedLocations.PushInt(loc);
				}
			}
			
			delete array;
			if (slotData)
			{
				g_AP.SlotData = slotData;
				g_AP.NeedSlotData = false;
			}
			
			if (g_AP.SlotInfo.Length == 0)
			{
				JSONObject slotInfo = element.Get("slot_info");
				JSONObjIter iter = new JSONObjIter(slotInfo);
				char key[32];
				while (iter.HasNext)
				{
					iter.Next(key, sizeof(key));
					JSONObject info = slotInfo.Get(key);
					APNetworkSlot slot;
					info.GetString("name", slot.Name, sizeof(slot.Name));
					info.GetString("game", slot.Game, sizeof(slot.Game));
					int slotNum = StringToInt(key);
					if (g_AP.SlotInfo.Length < slotNum+1)
					{
						g_AP.SlotInfo.Resize(slotNum+1);
					}
					
					g_AP.SlotInfo.SetArray(slotNum, slot, sizeof(slot));
				}
			}
			
			RF2_PrintToChatAll("%t", "APConnectSuccess");
			g_AP.LoadReceivedItems();
			AP_CheckLocationQueue();
		}
		else if (strcmp2(cmd, "ConnectionRefused"))
		{
			char str[512];
			JSONArray list = element.Get("errors");
			list.ToString(str, sizeof(str));
			RF2_PrintToChatAll("%t", "APWebSocketError", str);
			AP_Disconnect();
			delete list;
		}
		else if (strcmp2(cmd, "ReceivedItems"))
		{
			int index = element.GetInt("index");
			if (index >= g_AP.ReceivedItems.Length)
			{
				bool newProg;
				JSONArray array = element.Get("items");
				for (int o = 0; o < array.Length; o++)
				{
					JSONObject item = array.Get(o);
					int id = item.GetInt("item");
					int flags = item.GetInt("flags");
					if (flags & 0b001)
					{
						newProg = true;
					}
					
					g_AP.ReceivedItems.PushInt(id);
					AP_OnItemReceived(id);
					delete item;
				}
				
				delete array;
				g_AP.DumpReceivedItems();
				if (newProg)
				{
					EmitSoundToAll(SND_AP_PROG);
					EmitSoundToAll(SND_AP_PROG);
				}
			}
			
			if (g_AP.SlotData.GetInt("Goal") == Goal_RobotParts)
			{
				if (AP_CanReachGoal())
				{
					AP_TriggerGoal();
				}
			}
		}
		else if (strcmp2(cmd, "RoomUpdate"))
		{
			if (element.HasKey("checked_locations"))
			{
				JSONArray array = element.Get("checked_locations");
				for (int o = 0; o < array.Length; o++)
				{
					int loc = array.GetInt(o);
					if (g_AP.CheckedLocations.IndexOfInt(loc) == -1)
					{
						g_AP.CheckedLocations.PushInt(loc);
					}
				}
				
				delete array;
			}
		}
		else if (strcmp2(cmd, "PrintJSON"))
		{
			JSONArray printData = element.Get("data");
			char msg[512], type[32], text[512], dataName[256], tag[32];
			if (element.HasKey("type"))
			{
				element.GetString("type", type, sizeof(type));
				if (strcmp2(type, "Hint", false))
				{
					if (element.GetBool("found"))
					{
						continue; // ignore found hints - it just spams the chat
					}
				}
			}
			
			for (int o = 0; o < printData.Length; o++)
			{
				JSONObject part = printData.Get(o);
				type = "";
				if (part.HasKey("type"))
				{
					part.GetString("type", type, sizeof(type));
				}
				
				part.GetString("text", text, sizeof(text));
				if (strcmp2(type, "player_id"))
				{
					int id = StringToInt(text);
					APNetworkSlot info;
					g_AP.GetPlayerData(id, info);
					if (id == g_AP.Slot)
					{
						Format(msg, sizeof(msg), "%s{yellow}%s{default}", msg, info.Name);
					}
					else
					{
						Format(msg, sizeof(msg), "%s%s", msg, info.Name);
					}
					
				}
				else if (strcmp2(type, "item_id"))
				{
					int playerId = part.GetInt("player");
					APNetworkSlot info;
					g_AP.GetPlayerData(playerId, info);
					g_AP.GetItemName(info.Game, text, dataName, sizeof(dataName));
					int flags = part.GetInt("flags");
					if (flags & 0b001)
					{
						// progression
						tag = "{lime}";
					}
					else if (flags & 0b010)
					{
						// useful
						tag = "{deepskyblue}";
					}
					else if (flags & 0b100)
					{
						// trap
						tag = "{darkorange}";
					}
					else
					{
						// filler/etc
						tag = "{lightsteelblue}";
					}
					
					Format(msg, sizeof(msg), "%s%s%s{default}", msg, tag, dataName);
				}
				else if (strcmp2(type, "location_id"))
				{
					int playerId = part.GetInt("player");
					APNetworkSlot info;
					g_AP.GetPlayerData(playerId, info);
					g_AP.GetLocationName(info.Game, text, dataName, sizeof(dataName));
					Format(msg, sizeof(msg), "%s{burlywood}%s{default}", msg, dataName);
				}
				else
				{
					Format(msg, sizeof(msg), "%s%s", msg, text);
				}
			}
			
			RF2_PrintToChatAll("{pink}[Archipelago]{default} %s", msg);
			CRemoveTags(msg, sizeof(msg));
			PrintToServer("[Archipelago] %s", msg);
		}
		
		delete element;
	}
}

void AP_SendJSON(JSONObject json)
{
	JSONArray array = new JSONArray();
	array.Push(json);
	g_hSocket.WriteJSON(array);
	delete array;
}

void AP_CheckLocationQueue()
{
	JSONArray array = new JSONArray();
	for (int i = 0; i < g_AP.LocationQueue.Length; i++)
	{
		array.PushInt(g_AP.LocationQueue.Get(i));
	}
	
	g_AP.LocationQueue.Clear();
	if (array.Length > 0)
	{
		JSONObject obj = new JSONObject();
		obj.SetString("cmd", "LocationChecks");
		obj.Set("locations", array);
		AP_SendJSON(obj);
		delete obj;
	}
	
	delete array;
}

void AP_SendLocation(int id)
{
	if (!AP_IsConnected())
	{
		if (g_AP.LocationQueue && g_AP.LocationQueue.FindValue(id) == -1)
		{
			g_AP.LocationQueue.Push(id);
		}
		
		return;
	}
	
	JSONObject obj = new JSONObject();
	obj.SetString("cmd", "LocationChecks");
	JSONArray array = new JSONArray();
	array.PushInt(id);
	obj.Set("locations", array);
	AP_SendJSON(obj);
	delete obj; delete array;
}

void AP_OnItemReceived(int id)
{
	g_AP.ItemQueue.Push(id);
}

void AP_CheckItemQueue()
{
	if (!g_AP.ItemQueue)
		return;
	
	while (g_AP.ItemQueue.Length > 0)
	{
		int item = g_AP.ItemQueue.Get(0);
		g_AP.ItemQueue.Erase(0);
		AP_DoItemEffect(item);
	}
}

void AP_DoItemEffect(int item)
{
	int quality = Quality_None;
	if (AP_IsQualityItem(item))
	{
		quality = item;
	}
	else if (item == 8)
	{
		// Stun Trap
		g_AP.StunTrap = true;
	}
	else if (item == 9)
	{
		// Scaventron Trap
		g_AP.ScaventronTrapCount++;
		
		// Force Mr. Scaventron to load if he isn't loaded already
		Enemy scavengerLord = Enemy.FindByInternalName("scavenger_lord");
		if (scavengerLord == NULL_ENEMY)
		{
			LoadEnemiesFromPack("enemies/scavenger_lord", true);
		}
	}
	
	if (quality != Quality_None)
	{
		int itemType;
		if (quality != Quality_Collectors)
		{
			itemType = GetRandomItemEx(quality);
		}
		
		for (int i = 1; i <= MaxClients; i++)
		{
			if (IsClientInGame(i) && IsPlayerSurvivor(i))
			{
				if ((quality == Quality_Strange || quality == Quality_HauntedStrange) && g_iPlayerEquipmentItem[i] != Item_Null)
				{
					// don't remove the player's equipment if they already have one
					continue;
				}
				
				if (quality == Quality_Collectors)
				{
					itemType = GetRandomCollectorItem(TF2_GetPlayerClass(i));
				}
				
				GiveItem(i, itemType, 1, true);
				ShowItemPickupMessage(i, itemType, i);
			}
		}
	}
}

bool AP_IsQualityItem(int item)
{
	// these AP item IDs correspond to quality ID for items
	return item >= 1 && item <= 6;
}

bool AP_HasMapPass(const char[] map)
{
	if (!g_AP.ReceivedItems)
	{
		return false;
	}
	
	char name[128];
	for (int i = 0; i < g_AP.ReceivedItems.Length; i++)
	{
		int id = g_AP.ReceivedItems.GetInt(i);
		g_AP.GetItemName("Risk Fortress 2", FormatRSafe("%d", id), name, sizeof(name));
		if (StrContains(name, "Map Pass - ", false) == 0)
		{
			ReplaceStringEx(name, sizeof(name), "Map Pass - ", "");
			if (StrContains(map, name, false) == 0)
			{
				return true;
			}
		}
	}
	
	return false;
}

bool AP_CanReachGoal()
{
	return g_AP.SlotData && g_AP.GetItemCountByName("Robot Part") >= g_AP.SlotData.GetInt("RequiredRobotParts") && g_iDifficultyLevel >= g_AP.SlotData.GetInt("MinimumGoalDifficulty");
}

void AP_TriggerGoal()
{
	if (!AP_IsConnected())
	{
		g_AP.GoalTriggered = true;
		return;
	}
	
	JSONObject obj = new JSONObject();
	obj.SetString("cmd", "StatusUpdate");
	obj.SetInt("status", 30);
	AP_SendJSON(obj);
	delete obj;
}

void AP_GenerateItems()
{
	DebugMsg("Attempting to spawn Archipelago locations...");
	char map[256];
	GetCurrentMap(map, sizeof(map));
	if (!AP_HasMapPass(map))
	{
		DebugMsg("Cannot spawn locations - no map pass.");
		return;
	}
	
	JSONArray array = AP_GetMapCrateLocations(map);
	if (!array || array.Length <= 0)
	{
		DebugMsg("Cannot spawn locations - map has no locations.");
		return;
	}
	
	int ent = MaxClients+1;
	RF2_Object_Crate crate;
	int count;
	while ((ent = FindEntityByClassname(ent, "rf2_object_crate")) != INVALID_ENT)
	{
		crate = RF2_Object_Crate(ent);
		if (crate.Type == Crate_Unusual || crate.Type == Crate_Haunted || crate.Type == Crate_Multi || crate.Type == Crate_Collectors)
		{
			continue;
		}
		
		crate.ArchipelagoID = array.GetInt(count);
		crate.Type = Crate_Normal;
		crate.SetModel(MODEL_GIFT);
		crate.SetPropFloat(Prop_Send, "m_flModelScale", 1.5);
		crate.ScaleHitbox(2.4);
		crate.Cost = crate.CalculateCost();
		crate.SetGlowColor(255, 150, 255, 255);
		crate.SetRenderColor(255, 255, 255, 255);
		crate.SetGlow(true);
		count++;
		if (count >= array.Length)
			break;
	}
	
	DebugMsg("Archipelago locations spawned successfully.");
	delete array;
}

JSONArray AP_GetMapCrateLocations(const char[] map, bool excludeChecked=true)
{
	if (!g_AP.SlotData)
	{
		return null;
	}
	
	JSONArray array;
	JSONObject obj = g_AP.SlotData.Get("MapLocations");
	JSONObjIter iter = new JSONObjIter(obj);
	char key[256];
	while (iter.HasNext)
	{
		iter.Next(key, sizeof(key));
		if (StrContains(map, key, false) == 0)
		{
			JSONArray tempArray = JSONObject.DeepCopy(obj, obj.Get(key));
			array = tempArray.ToMutable();
			delete tempArray;
			break;
		}
	}
	
	if (array && excludeChecked)
	{
		for (int i = array.Length-1; i >= 0 && array.Length > 0; i--)
		{
			int id = array.GetInt(i);
			if (g_AP.CheckedLocations.IndexOfInt(id) != -1)
			{
				array.Remove(i);
			}
		}
	}
	
	delete obj; delete iter;
	return array;
}

int AP_GetRemainingCrates()
{
	int ent = MaxClients+1;
	RF2_Object_Crate crate;
	int count;
	while ((ent = FindEntityByClassname(ent, "rf2_object_crate")) != INVALID_ENT)
	{
		crate = RF2_Object_Crate(ent);
		if (crate.Type == Crate_Unusual || crate.Type == Crate_Haunted || crate.Type == Crate_Multi || crate.Type == Crate_Collectors)
		{
			continue;
		}
		
		if (crate.ArchipelagoID > 0)
			count++;
	}
	
	return count;
}

bool AP_IsMapCleared(const char[] map)
{
	if (!AP_HasMapPass(map))
		return false;
	
	JSONArray remaining = AP_GetMapCrateLocations(map);
	JSONArray total = AP_GetMapCrateLocations(map, false);
	int checked = total.Length-remaining.Length;
	bool cleared = checked >= total.Length;
	delete total; delete remaining;
	return cleared;
}

public Action Timer_APGenerateItems(Handle timer)
{
	if (!g_bPluginEnabled || !AP_IsAllowed())
	{
		return Plugin_Stop;
	}
	
	if (AP_IsConnected())
	{
		AP_GenerateItems();
		return Plugin_Stop;
	}
	
	return Plugin_Continue;
}
