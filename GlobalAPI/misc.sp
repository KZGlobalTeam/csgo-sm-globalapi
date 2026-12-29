// Keeps the current key when no other is found
bool ReadAPIKey()
{
    char configsPath[PLATFORM_MAX_PATH];
    BuildPath(Path_SM, configsPath, sizeof(configsPath), "configs/globalapi-key.cfg");

    return ReadAPIKeyFile("cfg/sourcemod/globalapi-key.cfg") || ReadAPIKeyFile(configsPath);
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

void Initialize()
{
    gC_baseUrl = gCV_Staging.BoolValue ? GlobalAPI_Staging_BaseUrl : GlobalAPI_BaseUrl;

    gB_IsInit = true;
    Call_Global_OnInitialized();
}

bool FormatRequestUrl(char[] buffer, int maxlength, char[] endpoint)
{
    return Format(buffer, maxlength, "%s/%s", gC_baseUrl, endpoint) > 0;
}

void FormatPathParam(char[] buffer, int maxlength, char[] param, char[] value = "", int intValue = -1)
{
    char paramKey[128];
    Format(paramKey, sizeof(paramKey), "{%s}", param);

    if (intValue != -1)
    {
        char tempBuffer[64];
        IntToString(intValue, tempBuffer, sizeof(tempBuffer));
        ReplaceString(buffer, maxlength, paramKey, tempBuffer);
    }
    else
    {
        int encodedLength = (strlen(value) * 3) + 1;
        char[] encodedValue = new char[encodedLength];
        GlobalAPI_URLEncode(value, encodedValue, encodedLength);

        ReplaceString(buffer, maxlength, paramKey, encodedValue);
    }
}

// This could be failure, or just success with no response body
// We do not care. We call the forward with data as null anyways
void CallForward_NoResponse(GlobalAPIRequestData hData)
{
    any data = hData.Data;
    Handle hFwd = hData.Callback;

    CallForward(hFwd, null, hData, data);

    // Cleanup
    json_cleanup_and_delete(hData);

    delete hFwd;
}

GlobalAPIRequestData CreateRequestData(Handle plugin, Function callback, any data)
{
    GlobalAPIRequestData hData = new GlobalAPIRequestData(plugin);

    Handle hFwd = CreateForward(ET_Ignore, Param_Cell, Param_Cell, Param_Cell);

    if (callback != INVALID_FUNCTION)
    {
        AddToForward(hFwd, plugin, callback);
    }

    hData.Data = data;
    hData.Callback = hFwd;

    return hData;
}

// For requests that never started, nothing else will free these
void CleanupRequestData(GlobalAPIRequestData hData)
{
    Handle hFwd = hData.Callback;

    json_cleanup_and_delete(hData);

    delete hFwd;
}

int GetNativeIntArray(int arrayParam, int lengthParam, int[] buffer, int maxlength)
{
    int length = GetNativeCell(lengthParam);

    if (length <= 0)
    {
        return 0;
    }

    if (length > maxlength)
    {
        length = maxlength;
    }

    GetNativeArray(arrayParam, buffer, length);

    return length;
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
