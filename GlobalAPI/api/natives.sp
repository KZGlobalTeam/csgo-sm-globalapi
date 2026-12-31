void CreateNatives()
{
    // Plugin
    CreateNative("GlobalAPI_IsInit", Native_IsInit);
    CreateNative("GlobalAPI_GetAPIKey", Native_GetAPIKey);
    CreateNative("GlobalAPI_HasAPIKey", Native_HasAPIKey);
    CreateNative("GlobalAPI_IsStaging", Native_IsStaging);
    CreateNative("GlobalAPI_IsDebugging", Native_IsDebugging);
    CreateNative("GlobalAPI_SendRequest", Native_SendRequest);
    CreateNative("GlobalAPI_DebugMessage", Native_DebugMessage);

    // Auth
    CreateNative("GlobalAPI_GetAuthStatus", Native_GetAuthStatus);

    // Bans
    CreateNative("GlobalAPI_GetBans", Native_GetBans);
    CreateNative("GlobalAPI_CreateBan", Native_CreateBan);

    // Jumpstats
    CreateNative("GlobalAPI_GetJumpstats", Native_GetJumpstats);
    CreateNative("GlobalAPI_CreateJumpstat", Native_CreateJumpstat);
    CreateNative("GlobalAPI_GetJumpstatTop", Native_GetJumpstatTop);
    CreateNative("GlobalAPI_GetJumpstatTop30", Native_GetJumpstatTop30);

    // Maps
    CreateNative("GlobalAPI_GetMaps", Native_GetMaps);
    CreateNative("GlobalAPI_GetMapById", Native_GetMapById);
    CreateNative("GlobalAPI_GetMapByName", Native_GetMapByName);

    // Modes
    CreateNative("GlobalAPI_GetModes", Native_GetModes);
    CreateNative("GlobalAPI_GetModeById", Native_GetModeById);
    CreateNative("GlobalAPI_GetModeByName", Native_GetModeByName);

    // Players
    CreateNative("GlobalAPI_GetPlayers", Native_GetPlayers);
    CreateNative("GlobalAPI_GetPlayerBySteamId", Native_GetPlayerBySteamId);
    CreateNative("GlobalAPI_GetPlayerBySteamIdAndIp", Native_GetPlayerBySteamIdAndIp);
    CreateNative("GlobalAPI_GetPlayerAlts", Native_GetPlayerAlts);
    CreateNative("GlobalAPI_GetBannedPlayers", Native_GetBannedPlayers);

    // Records
    CreateNative("GlobalAPI_CreateRecord", Native_CreateRecord);
    CreateNative("GlobalAPI_GetRecordPlaceById", Native_GetRecordPlaceById);
    CreateNative("GlobalAPI_GetRecordsTop", Native_GetRecordsTop);
    CreateNative("GlobalAPI_GetRecordsTopRecent", Native_GetRecordsTopRecent);
    CreateNative("GlobalAPI_GetRecordsTopWorldRecords", Native_GetRecordsTopWorldRecords);
    CreateNative("GlobalAPI_GetRecordById", Native_GetRecordById);
    CreateNative("GlobalAPI_GetRecordsRecordFilter", Native_GetRecordsRecordFilter);

    // Servers
    CreateNative("GlobalAPI_GetServers", Native_GetServers);
    CreateNative("GlobalAPI_GetServerById", Native_GetServerById);
    CreateNative("GlobalAPI_GetServersByName", Native_GetServersByName);
    CreateNative("GlobalAPI_GetServersOwned", Native_GetServersOwned);

    // Ranks
    CreateNative("GlobalAPI_GetPlayerRanks", Native_GetPlayerRanks);

    // Record Filters
    CreateNative("GlobalAPI_GetRecordFilters", Native_GetRecordFilters);
    CreateNative("GlobalAPI_GetRecordFilterDistributions", Native_GetRecordFilterDistributions);

    // Replays
    CreateNative("GlobalAPI_GetReplayList", Native_GetReplayList);
    CreateNative("GlobalAPI_GetReplayByRecordId", Native_GetReplayByRecordId);
    CreateNative("GlobalAPI_GetReplayByReplayId", Native_GetReplayByReplayId);
    CreateNative("GlobalAPI_CreateReplayForRecordId", Native_CreateReplayForRecordId);

    // Overall
    CreateNative("GlobalAPI_GetOverall", Native_GetOverall);

    // Team
    CreateNative("GlobalAPI_GetTeam", Native_GetTeam);
}

// =========================================================== //

public int Native_IsInit(Handle plugin, int numParams)
{
    return gB_IsInit;
}

// =========================================================== //

public int Native_GetAPIKey(Handle plugin, int numParams)
{
    int maxlength = GetNativeCell(2);
    SetNativeString(1, gC_apiKey, maxlength);
    return 0;
}

// =========================================================== //

public int Native_HasAPIKey(Handle plugin, int numParams)
{
    return gB_usingAPIKey;
}

// =========================================================== //

public int Native_IsStaging(Handle plugin, int numParams)
{
    return gCV_Staging.BoolValue;
}

// =========================================================== //

public int Native_IsDebugging(Handle plugin, int numParams)
{
    return gCV_Debug.BoolValue;
}

// =========================================================== //

public int Native_SendRequest(Handle plugin, int numParams)
{
    GlobalAPIRequestData hData = GetNativeCell(1);

    // Only the owner can delete a handle, so other plugins' requests are sent as our copy
    if (plugin != GetMyHandle())
    {
        hData = view_as<GlobalAPIRequestData>(hData.DeepCopy());

        if (hData.Callback != null)
        {
            hData.Callback = CloneHandle(hData.Callback);
        }
    }

    if (hData.KeyRequired && !gB_usingAPIKey && !gCV_Debug.BoolValue)
    {
        LogMessage("[GlobalAPI] Using this method requires an API key, and you don't seem to have one setup!");
        CleanupRequestData(hData);
        return false;
    }

    switch (hData.RequestType)
    {
        case GlobalAPIRequestType_GET: return HTTPGet(hData);
        case GlobalAPIRequestType_POST: return HTTPPost(hData);
    }

    CleanupRequestData(hData);
    return false;
}

// =========================================================== //

public int Native_DebugMessage(Handle plugin, int numParams)
{
    if (!gCV_Debug.BoolValue)
    {
        return false;
    }

    char message[2048];
    FormatNativeString(0, 1, 2, sizeof(message), _, message);

    LogMessage("%s", message);
    return true;
}

// =========================================================== //

#define GlobalAPI_GetAuthStatus_Endpoint "auth/status"
public int Native_GetAuthStatus(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.KeyRequired = true;
    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetAuthStatus_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetBans_Endpoint "bans"
public int Native_GetBans(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddNativeString(hData, "ban_types", 3, GlobalAPI_Max_QueryParams_Length);
    AddNativeString(hData, "ban_types_list", 4, GlobalAPI_Max_QueryParams_Length);
    hData.AddBool("is_expired", GetNativeCell(5));
    AddNativeString(hData, "ip", 6);
    AddNativeString(hData, "steamid64", 7);
    AddNativeString(hData, "steam_id", 8);
    AddNativeString(hData, "notes_contains", 9);
    AddNativeString(hData, "stats_contains", 10);
    hData.AddNum("server_id", GetNativeCell(11));
    AddNativeString(hData, "created_since", 12);
    AddNativeString(hData, "updated_since", 13);
    hData.AddNum("offset", GetNativeCell(14));
    hData.AddNum("limit", GetNativeCell(15));

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetBans_Endpoint);
}

// =========================================================== //

#define GlobalAPI_CreateBan_Endpoint "bans"
public int Native_CreateBan(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddNativeString(hData, "steam_id", 3);
    AddNativeString(hData, "ban_type", 4);
    AddNativeString(hData, "stats", 5, GlobalAPI_Max_QueryParam_Length * 8);
    AddNativeString(hData, "notes", 6, GlobalAPI_Max_QueryParam_Length * 16);
    AddNativeString(hData, "ip", 7);

    hData.KeyRequired = true;
    hData.RequestType = GlobalAPIRequestType_POST;

    return SendToEndpoint(hData, GlobalAPI_CreateBan_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetJumpstats_Endpoint "jumpstats"
public int Native_GetJumpstats(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    hData.AddNum("id", GetNativeCell(3));
    hData.AddNum("server_id", GetNativeCell(4));
    AddNativeString(hData, "steamid64", 5);
    AddNativeString(hData, "steam_id", 6);
    AddNativeString(hData, "jumptype", 7);
    AddJumpstatFilters(hData);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetJumpstats_Endpoint);
}

// =========================================================== //

#define GlobalAPI_CreateJumpstat_Endpoint "jumpstats"
public int Native_CreateJumpstat(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddNativeString(hData, "steam_id", 3);
    hData.AddNum("jump_type", GetNativeCell(4));
    hData.AddFloat("distance", GetNativeCell(5));
    AddNativeString(hData, "json_jump_info", 6, GlobalAPI_Max_QueryParam_Length * 1250);
    hData.AddNum("tickrate", GetNativeCell(7));
    hData.AddNum("msl_count", GetNativeCell(8));
    // Integers in the API, unlike the GET filters
    hData.AddNum("is_crouch_bind", GetNativeCell(9));
    hData.AddNum("is_forward_bind", GetNativeCell(10));
    hData.AddNum("is_crouch_boost", GetNativeCell(11));
    hData.AddNum("strafe_count", GetNativeCell(12));

    hData.KeyRequired = true;
    hData.RequestType = GlobalAPIRequestType_POST;

    return SendToEndpoint(hData, GlobalAPI_CreateJumpstat_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetJumpstatTop_Endpoint "jumpstats/{jump_type}/top"
public int Native_GetJumpstatTop(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char jumpType[GlobalAPI_Max_QueryParam_Length];
    GetNativeString(3, jumpType, sizeof(jumpType));

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    hData.AddNum("id", GetNativeCell(4));
    hData.AddNum("server_id", GetNativeCell(5));
    AddNativeString(hData, "steamid64", 6);
    AddNativeString(hData, "steam_id", 7);
    AddJumpstatFilters(hData);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetJumpstatTop_Endpoint, "jump_type", jumpType);
}

// =========================================================== //

#define GlobalAPI_GetJumpstatTop30_Endpoint "jumpstats/{jump_type}/top30"
public int Native_GetJumpstatTop30(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char jumpType[GlobalAPI_Max_QueryParam_Length];
    GetNativeString(3, jumpType, sizeof(jumpType));

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetJumpstatTop30_Endpoint, "jump_type", jumpType);
}

// =========================================================== //

#define GlobalAPI_GetMaps_Endpoint "maps"
public int Native_GetMaps(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddNativeString(hData, "name", 3, GlobalAPI_Max_QueryParam_Length * 4);
    hData.AddNum("larger_than_filesize", GetNativeCell(4));
    hData.AddNum("smaller_than_filesize", GetNativeCell(5));
    hData.AddBool("is_validated", GetNativeCell(6));
    hData.AddNum("difficulty", GetNativeCell(7));
    AddNativeString(hData, "created_since", 8);
    AddNativeString(hData, "updated_since", 9);
    hData.AddNum("offset", GetNativeCell(10));
    hData.AddNum("limit", GetNativeCell(11));

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetMaps_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetMapById_Endpoint "maps/{id}"
public int Native_GetMapById(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);
    int id = GetNativeCell(3);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpointInt(hData, GlobalAPI_GetMapById_Endpoint, "id", id);
}

// =========================================================== //

#define GlobalAPI_GetMapByName_Endpoint "maps/name/{map_name}"
public int Native_GetMapByName(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char name[GlobalAPI_Max_QueryParam_Length * 4];
    GetNativeString(3, name, sizeof(name));

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetMapByName_Endpoint, "map_name", name);
}

// =========================================================== //

#define GlobalAPI_GetModes_Endpoint "modes"
public int Native_GetModes(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetModes_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetModeById_Endpoint "modes/id/{id}"
public int Native_GetModeById(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);
    int id = GetNativeCell(3);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpointInt(hData, GlobalAPI_GetModeById_Endpoint, "id", id);
}

// =========================================================== //

#define GlobalAPI_GetModeByName_Endpoint "modes/name/{mode_name}"
public int Native_GetModeByName(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char name[GlobalAPI_Max_QueryParam_Length];
    GetNativeString(3, name, sizeof(name));

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetModeByName_Endpoint, "mode_name", name);
}

// =========================================================== //

#define GlobalAPI_GetPlayers_Endpoint "players"
public int Native_GetPlayers(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char name[GlobalAPI_Max_QueryParam_Length * 4];
    int offset = DEFAULT_INT;
    int limit = DEFAULT_INT;

    // Plugins compiled with the 2.1.0 include pass 7 parameters
    if (numParams >= 10)
    {
        GetNativeString(8, name, sizeof(name));
        offset = GetNativeCell(9);
        limit = GetNativeCell(10);
    }

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddNativeString(hData, "steam_id", 3);
    hData.AddBool("is_banned", GetNativeCell(4));
    hData.AddNum("total_records", GetNativeCell(5));
    AddNativeString(hData, "ip", 6);
    AddNativeString(hData, "steamid64_list", 7, GlobalAPI_Max_QueryParams_Length);
    hData.AddString("name", name);
    hData.AddNum("offset", offset);
    hData.AddNum("limit", limit);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetPlayers_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetPlayerBySteamId_Endpoint "players/steamid/{steamid}"
public int Native_GetPlayerBySteamId(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char steamId[GlobalAPI_Max_QueryParam_Length];
    GetNativeString(3, steamId, sizeof(steamId));

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetPlayerBySteamId_Endpoint, "steamid", steamId);
}

// =========================================================== //

#define GlobalAPI_GetPlayerBySteamIdAndIp_Endpoint "players/steamid/{steamid}/ip/{ip}"
public int Native_GetPlayerBySteamIdAndIp(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char steamId[GlobalAPI_Max_QueryParam_Length];
    GetNativeString(3, steamId, sizeof(steamId));

    char ip[GlobalAPI_Max_QueryParam_Length];
    GetNativeString(4, ip, sizeof(ip));

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.KeyRequired = true;
    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetPlayerBySteamIdAndIp_Endpoint, "steamid", steamId, "ip", ip);
}

// =========================================================== //

#define GlobalAPI_GetPlayerAlts_Endpoint "players/steamid/{steamid}/alts"
public int Native_GetPlayerAlts(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char steamId[GlobalAPI_Max_QueryParam_Length];
    GetNativeString(3, steamId, sizeof(steamId));

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetPlayerAlts_Endpoint, "steamid", steamId);
}

// =========================================================== //

#define GlobalAPI_GetBannedPlayers_Endpoint "players/get_banned_players/steamid"
public int Native_GetBannedPlayers(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddNativeString(hData, "steamids", 3, GlobalAPI_Max_QueryParams_Length);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetBannedPlayers_Endpoint);
}

// =========================================================== //

#define GlobalAPI_CreateRecord_Endpoint "records"
public int Native_CreateRecord(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddNativeString(hData, "steam_id", 3);
    hData.AddNum("map_id", GetNativeCell(4));
    AddNativeString(hData, "mode", 5);
    hData.AddNum("stage", GetNativeCell(6));
    hData.AddNum("tickrate", GetNativeCell(7));
    hData.AddNum("teleports", GetNativeCell(8));
    hData.AddFloat("time", GetNativeCell(9));

    hData.KeyRequired = true;
    hData.RequestType = GlobalAPIRequestType_POST;

    return SendToEndpoint(hData, GlobalAPI_CreateRecord_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetRecordPlaceById_Endpoint "records/place/{id}"
public int Native_GetRecordPlaceById(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);
    int id = GetNativeCell(3);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpointInt(hData, GlobalAPI_GetRecordPlaceById_Endpoint, "id", id);
}

// =========================================================== //

#define GlobalAPI_GetRecordsTop_Endpoint "records/top"
public int Native_GetRecordsTop(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    int serverId = DEFAULT_INT;
    bool isOverall = DEFAULT_BOOL;
    int recordFilterId = DEFAULT_INT;

    // Plugins compiled with the 2.1.0 include pass 13 parameters
    if (numParams >= 16)
    {
        serverId = GetNativeCell(14);
        isOverall = GetNativeCell(15);
        recordFilterId = GetNativeCell(16);
    }

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddNativeString(hData, "steam_id", 3);
    AddNativeString(hData, "steamid64", 4);
    hData.AddNum("map_id", GetNativeCell(5));
    AddNativeString(hData, "map_name", 6, GlobalAPI_Max_QueryParam_Length * 4);
    hData.AddNum("tickrate", GetNativeCell(7));
    hData.AddNum("stage", GetNativeCell(8));
    AddNativeString(hData, "modes_list_string", 9, GlobalAPI_Max_QueryParams_Length);
    hData.AddBool("has_teleports", GetNativeCell(10));
    AddNativeString(hData, "player_name", 11, GlobalAPI_Max_QueryParam_Length * 4);
    hData.AddNum("offset", GetNativeCell(12));
    hData.AddNum("limit", GetNativeCell(13));
    hData.AddNum("server_id", serverId);
    hData.AddBool("overall", isOverall);
    hData.AddNum("record_filter_id", recordFilterId);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetRecordsTop_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetRecordsTopRecent_Endpoint "records/top/recent"
public int Native_GetRecordsTopRecent(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddNativeString(hData, "steam_id", 3);
    AddNativeString(hData, "steamid64", 4);
    hData.AddNum("map_id", GetNativeCell(5));
    AddNativeString(hData, "map_name", 6, GlobalAPI_Max_QueryParam_Length * 4);
    hData.AddNum("tickrate", GetNativeCell(7));
    hData.AddNum("stage", GetNativeCell(8));
    AddNativeString(hData, "modes_list_string", 9, GlobalAPI_Max_QueryParams_Length);
    hData.AddNum("place_top_at_least", GetNativeCell(10));
    hData.AddNum("place_top_overall_at_least", GetNativeCell(11));
    hData.AddBool("has_teleports", GetNativeCell(12));
    AddNativeString(hData, "created_since", 13);
    AddNativeString(hData, "player_name", 14, GlobalAPI_Max_QueryParam_Length * 4);
    hData.AddNum("offset", GetNativeCell(15));
    hData.AddNum("limit", GetNativeCell(16));

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetRecordsTopRecent_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetRecordsTopWorldRecords_Endpoint "records/top/world_records"
public int Native_GetRecordsTopWorldRecords(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddRecordFilters(hData);
    AddNativeString(hData, "mapTag", 14);
    hData.AddNum("offset", GetNativeCell(15));
    hData.AddNum("limit", GetNativeCell(16));

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetRecordsTopWorldRecords_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetRecordById_Endpoint "records/{id}"
public int Native_GetRecordById(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);
    int id = GetNativeCell(3);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpointInt(hData, GlobalAPI_GetRecordById_Endpoint, "id", id);
}

// =========================================================== //

#define GlobalAPI_GetRecordsRecordFilter_Endpoint "records/record_filter"
public int Native_GetRecordsRecordFilter(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddRecordFilters(hData);
    hData.AddNum("offset", GetNativeCell(14));
    hData.AddNum("limit", GetNativeCell(15));

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetRecordsRecordFilter_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetServers_Endpoint "servers"
public int Native_GetServers(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    hData.AddNum("id", GetNativeCell(3));
    hData.AddNum("port", GetNativeCell(4));
    AddNativeString(hData, "ip", 5);
    AddNativeString(hData, "name", 6, GlobalAPI_Max_QueryParam_Length * 4);
    AddNativeString(hData, "owner_steamid64", 7);
    hData.AddNum("approval_status", GetNativeCell(8));
    hData.AddNum("offset", GetNativeCell(9));
    hData.AddNum("limit", GetNativeCell(10));

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetServers_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetServerById_Endpoint "servers/{id}"
public int Native_GetServerById(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);
    int id = GetNativeCell(3);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpointInt(hData, GlobalAPI_GetServerById_Endpoint, "id", id);
}

// =========================================================== //

#define GlobalAPI_GetServersByName_Endpoint "servers/name/{server_name}"
public int Native_GetServersByName(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char serverName[GlobalAPI_Max_QueryParam_Length * 4];
    GetNativeString(3, serverName, sizeof(serverName));

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetServersByName_Endpoint, "server_name", serverName);
}

// =========================================================== //

#define GlobalAPI_GetServersOwned_Endpoint "servers/owned"
public int Native_GetServersOwned(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    hData.AddNum("offset", GetNativeCell(3));
    hData.AddNum("limit", GetNativeCell(4));

    hData.KeyRequired = true;
    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetServersOwned_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetPlayerRanks_Endpoint "player_ranks"
public int Native_GetPlayerRanks(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char steamId64List[GlobalAPI_Max_QueryParams_Length];
    GetNativeString(7, steamId64List, sizeof(steamId64List));

    char mapTag[GlobalAPI_Max_QueryParam_Length];

    // Plugins compiled with the 2.1.0 include pass 20 parameters
    if (numParams >= 21)
    {
        GetNativeString(21, mapTag, sizeof(mapTag));
    }

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    hData.AddNum("points_greater_than", GetNativeCell(3));
    hData.AddFloat("average_greater_than", GetNativeCell(4));
    hData.AddFloat("rating_greater_than", GetNativeCell(5));
    hData.AddNum("finishes_greater_than", GetNativeCell(6));
    AddNativeIntArray(hData, "record_filter_ids", 8, 9);
    AddNativeIntArray(hData, "map_ids", 10, 11);
    AddNativeIntArray(hData, "stages", 12, 13);
    AddNativeIntArray(hData, "mode_ids", 14, 15);
    AddNativeIntArray(hData, "tickrates", 16, 17);
    hData.AddBool("has_teleports", GetNativeCell(18));
    hData.AddNum("offset", GetNativeCell(19));
    hData.AddNum("limit", GetNativeCell(20));
    hData.AddString("mapTag", mapTag);

    // Add comma-separated steamid64s
    int maxCount = 1;
    for (int i = 0; steamId64List[i] != '\0'; i++)
    {
        maxCount += view_as<int>(steamId64List[i] == ',');
    }

    char[][] steamId64s = new char[maxCount][GlobalAPI_Max_QueryParam_Length];
    ExplodeString(steamId64List, ",", steamId64s, maxCount, GlobalAPI_Max_QueryParam_Length);

    // The API rejects an empty "steamid64s="
    int count = 0;
    for (int i = 0; i < maxCount; i++)
    {
        if (steamId64s[i][0] != '\0')
        {
            strcopy(steamId64s[count++], GlobalAPI_Max_QueryParam_Length, steamId64s[i]);
        }
    }

    hData.AddStringArray("steamid64s", steamId64s, count);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetPlayerRanks_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetRecordFilters_Endpoint "record_filters"
public int Native_GetRecordFilters(Handle plugin, int numParams)
{
    return SendRecordFiltersRequest(plugin, GlobalAPI_GetRecordFilters_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetRecordFilterDistributions_Endpoint "record_filters/distributions"
public int Native_GetRecordFilterDistributions(Handle plugin, int numParams)
{
    return SendRecordFiltersRequest(plugin, GlobalAPI_GetRecordFilterDistributions_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetReplayList_Endpoint "records/replay/list"
public int Native_GetReplayList(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    hData.AddNum("offset", GetNativeCell(3));
    hData.AddNum("limit", GetNativeCell(4));

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetReplayList_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetReplayByRecordId_Endpoint "records/{record_id}/replay"
public int Native_GetReplayByRecordId(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);
    int recordId = GetNativeCell(3);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;
    hData.AcceptType = GlobalAPIRequestAcceptType_OctetStream;

    return SendToEndpointInt(hData, GlobalAPI_GetReplayByRecordId_Endpoint, "record_id", recordId);
}

// =========================================================== //

#define GlobalAPI_GetReplayByReplayId_Endpoint "records/replay/{replay_id}"
public int Native_GetReplayByReplayId(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);
    int replayId = GetNativeCell(3);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;
    hData.AcceptType = GlobalAPIRequestAcceptType_OctetStream;

    return SendToEndpointInt(hData, GlobalAPI_GetReplayByReplayId_Endpoint, "replay_id", replayId);
}

// =========================================================== //

#define GlobalAPI_CreateReplayForRecordId_Endpoint "records/{record_id}/replay"
public int Native_CreateReplayForRecordId(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);
    int recordId = GetNativeCell(3);

    char replayPath[PLATFORM_MAX_PATH];
    GetNativeString(4, replayPath, sizeof(replayPath));

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    hData.AddBodyFile(replayPath);

    hData.KeyRequired = true;
    hData.RequestType = GlobalAPIRequestType_POST;
    hData.ContentType = GlobalAPIRequestContentType_OctetStream;

    return SendToEndpointInt(hData, GlobalAPI_CreateReplayForRecordId_Endpoint, "record_id", recordId);
}

// =========================================================== //

#define GlobalAPI_GetOverall_Endpoint "overall"
public int Native_GetOverall(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddNativeIntArray(hData, "map_ids", 3, 4);
    AddNativeIntArray(hData, "mode_ids", 5, 6);
    AddNativeIntArray(hData, "stages", 7, 8);
    AddNativeIntArray(hData, "tickrates", 9, 10);
    hData.AddNum("offset", GetNativeCell(11));
    hData.AddNum("limit", GetNativeCell(12));

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetOverall_Endpoint);
}

// =========================================================== //

#define GlobalAPI_GetTeam_Endpoint "team/{role}"
public int Native_GetTeam(Handle plugin, int numParams)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    char role[GlobalAPI_Max_QueryParam_Length];
    GetNativeString(3, role, sizeof(role));

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, GlobalAPI_GetTeam_Endpoint, "role", role);
}

// =====[ PRIVATE ]=====

static bool SendToEndpointInt(GlobalAPIRequestData hData, const char[] endpoint, const char[] param, int value)
{
    char szValue[16];
    IntToString(value, szValue, sizeof(szValue));

    return SendToEndpoint(hData, endpoint, param, szValue);
}

static bool SendToEndpoint(GlobalAPIRequestData hData, const char[] endpoint, const char[] param1 = "", const char[] value1 = "",
                            const char[] param2 = "", const char[] value2 = "")
{
    char requestUrl[GlobalAPI_Max_QueryUrl_Length];
    FormatEx(requestUrl, sizeof(requestUrl), "%s/%s", gC_baseUrl, endpoint);
    hData.AddEndpoint(requestUrl);

    FormatPathParam(requestUrl, sizeof(requestUrl), param1, value1);
    FormatPathParam(requestUrl, sizeof(requestUrl), param2, value2);
    hData.AddUrl(requestUrl);

    return GlobalAPI_SendRequest(hData);
}

static void AddNativeIntArray(GlobalAPIRequestData hData, const char[] key, int arrayParam, int lengthParam)
{
    int length = GetNativeCell(lengthParam);

    if (length <= 0)
    {
        hData.SetDefault(key);
        return;
    }

    int[] values = new int[length];
    GetNativeArray(arrayParam, values, length);
    hData.AddIntArray(key, values, length);
}

static void AddNativeString(GlobalAPIRequestData hData, const char[] key, int param, int maxlength = GlobalAPI_Max_QueryParam_Length)
{
    char[] value = new char[maxlength];
    GetNativeString(param, value, maxlength);
    hData.AddString(key, value);
}

// Parameters 3 to 13
static void AddRecordFilters(GlobalAPIRequestData hData)
{
    AddNativeIntArray(hData, "ids", 3, 4);
    AddNativeIntArray(hData, "map_ids", 5, 6);
    AddNativeIntArray(hData, "stages", 7, 8);
    AddNativeIntArray(hData, "mode_ids", 9, 10);
    AddNativeIntArray(hData, "tickrates", 11, 12);
    hData.AddBool("has_teleports", GetNativeCell(13));
}

// Parameters 8 to 20
static void AddJumpstatFilters(GlobalAPIRequestData hData)
{
    AddNativeString(hData, "steamid64_list", 8, GlobalAPI_Max_QueryParams_Length);
    AddNativeString(hData, "jumptype_list", 9, GlobalAPI_Max_QueryParams_Length);
    hData.AddFloat("greater_than_distance", GetNativeCell(10));
    hData.AddFloat("less_than_distance", GetNativeCell(11));
    hData.AddBool("is_msl", GetNativeCell(12));
    hData.AddBool("is_crouch_bind", GetNativeCell(13));
    hData.AddBool("is_forward_bind", GetNativeCell(14));
    hData.AddBool("is_crouch_boost", GetNativeCell(15));
    hData.AddNum("updated_by_id", GetNativeCell(16));
    AddNativeString(hData, "created_since", 17);
    AddNativeString(hData, "updated_since", 18);
    hData.AddNum("offset", GetNativeCell(19));
    hData.AddNum("limit", GetNativeCell(20));
}

static bool SendRecordFiltersRequest(Handle plugin, const char[] endpoint)
{
    Function callback = GetNativeCell(1);
    any data = GetNativeCell(2);

    GlobalAPIRequestData hData = CreateRequestData(plugin, callback, data);
    AddRecordFilters(hData);
    hData.AddBool("is_overall", GetNativeCell(14));
    hData.AddNum("offset", GetNativeCell(15));
    hData.AddNum("limit", GetNativeCell(16));

    hData.RequestType = GlobalAPIRequestType_GET;

    return SendToEndpoint(hData, endpoint);
}
