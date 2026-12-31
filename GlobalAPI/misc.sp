// Keeps the current key when no other is found
bool ReadAPIKey()
{
    char configsPath[PLATFORM_MAX_PATH];
    BuildPath(Path_SM, configsPath, sizeof(configsPath), API_KEY_FALLBACK_FILE);

    return ReadAPIKeyFile(API_KEY_FILE) || ReadAPIKeyFile(configsPath);
}

static bool ReadAPIKeyFile(const char[] fileToRead)
{
    if (!FileExists(fileToRead))
    {
        return false;
    }

    File file = OpenFile(fileToRead, "r");
    if (file == null)
    {
        LogError("Cannot open file %s", fileToRead);
        return false;
    }

    char apiKey[GlobalAPI_Max_APIKey_Length];
    file.ReadLine(apiKey, sizeof(apiKey));
    delete file;

    // Some editors save the file with a UTF-8 BOM
    if ((apiKey[0] & 0xFF) == 0xEF && (apiKey[1] & 0xFF) == 0xBB && (apiKey[2] & 0xFF) == 0xBF)
    {
        strcopy(apiKey, sizeof(apiKey), apiKey[3]);
    }

    TrimString(apiKey);

    if (StrEqual(apiKey, ""))
    {
        return false;
    }

    gC_apiKey = apiKey;
    return true;
}

void CreateAPIKeyFile()
{
    char configsPath[PLATFORM_MAX_PATH];
    BuildPath(Path_SM, configsPath, sizeof(configsPath), API_KEY_FALLBACK_FILE);

    if (FileExists(API_KEY_FILE) || FileExists(configsPath))
    {
        return;
    }

    File file = OpenFile(API_KEY_FILE, "w");
    if (file == null)
    {
        LogError("Cannot create file %s", API_KEY_FILE);
        return;
    }

    delete file;
}

void Initialize()
{
    gB_IsInit = true;
    Call_Global_OnInitialized();
}

void FormatPathParam(char[] buffer, int maxlength, const char[] param, const char[] value)
{
    char paramKey[128];
    Format(paramKey, sizeof(paramKey), "{%s}", param);

    int encodedLength = (strlen(value) * 3) + 1;
    char[] encodedValue = new char[encodedLength];
    GlobalAPI_URLEncode(value, encodedValue, encodedLength);

    ReplaceString(buffer, maxlength, paramKey, encodedValue);
}

// This could be failure, or just success with no response body
// We do not care. We call the forward with data as null anyways
void CallForward_NoResponse(GlobalAPIRequestData hData)
{
    any data = hData.Data;
    Handle hFwd = hData.Callback;

    CallForward(hFwd, null, hData, data);
    CleanupRequestData(hData);
}

// Reads native parameters 1 and 2
GlobalAPIRequestData CreateRequestData(Handle plugin)
{
    Function callback = GetNativeCell(1);

    GlobalAPIRequestData hData = new GlobalAPIRequestData(plugin);

    Handle hFwd = CreateForward(ET_Ignore, Param_Cell, Param_Cell, Param_Cell);

    if (callback != INVALID_FUNCTION)
    {
        AddToForward(hFwd, plugin, callback);
    }

    hData.Data = GetNativeCell(2);
    hData.Callback = hFwd;

    return hData;
}

void CleanupRequestData(GlobalAPIRequestData hData)
{
    Handle hFwd = hData.Callback;

    json_cleanup_and_delete(hData);

    delete hFwd;
}

void CallForward(Handle hFwd, JSON_Object hJson, GlobalAPIRequestData hData, any data)
{
    if (hFwd != null)
    {
        GlobalAPI_DebugMessage("Called a forward!");
        Call_StartForward(hFwd);
        Call_PushCell(hJson);
        Call_PushCell(hData);
        Call_PushCell(data);
        Call_Finish();
    }

    if (hData.IsRetried && !hData.Failure)
    {
        Call_Global_OnRetriedRequestSucceeded(hJson, hData);
    }
}
