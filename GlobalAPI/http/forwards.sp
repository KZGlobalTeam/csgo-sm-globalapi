void Global_HTTP_Started(Handle request, GlobalAPIRequestData hData)
{
    hData.SetInt("_requestStartTime", GetSysTickCount());
    hData.SetHidden("_requestStartTime", true);

    Call_Global_OnRequestStarted(request, hData);
}

public void Global_HTTP_Completed(Handle request, bool failure, bool requestSuccessful, EHTTPStatusCode statusCode, GlobalAPIRequestData hData)
{
    hData.Status = view_as<int>(statusCode);
    hData.Failure = (failure || !requestSuccessful || !IsHTTPStatusSuccess(statusCode));
    hData.ResponseTime = CalculateResponseTime(hData);

    Call_Global_OnRequestFinished(request, hData);

    if (hData.Failure)
    {
        Call_Global_OnRequestFailed(request, hData);
        CallForward_NoResponse(hData);
    }

    else
    {
        int responseBodySize = 0;
        SteamWorks_GetHTTPResponseBodySize(request, responseBodySize);

        if (responseBodySize <= 0)
        {
            CallForward_NoResponse(hData);
        }
        else if (hData.AcceptType == GlobalAPIRequestAcceptType_OctetStream)
        {
            // Only the callback learns the path, so without one the file would stay forever
            if (hData.Callback != null && GetForwardFunctionCount(hData.Callback) > 0)
            {
                // Replays can be larger than the plugin heap
                SaveResponseBody(request, hData);
            }

            CallForward_NoResponse(hData);
        }
        else if (responseBodySize > MAX_RESPONSE_SIZE)
        {
            char requestUrl[GlobalAPI_Max_QueryUrl_Length];
            hData.GetString("url", requestUrl, sizeof(requestUrl));
            LogError("[GlobalAPI] Response from \"%s\" is too large (%d bytes)", requestUrl, responseBodySize);

            CallForward_NoResponse(hData);
        }
        else if (!SteamWorks_GetHTTPResponseBodyCallback(request, Global_HTTP_Data, hData))
        {
            CallForward_NoResponse(hData);
        }
    }

    delete request;
}

public void Global_HTTP_Data(const char[] response, GlobalAPIRequestData hData)
{
    GlobalAPI_DebugMessage("HTTP Response data...");

    JSON_Object hJson = json_decode(response);

    if (hJson == null)
    {
        hJson = DecodeBareValue(response, hData);
    }

    CallForward(hJson, hData);

    // Cleanup
    json_cleanup_and_delete(hJson);
    CleanupRequestData(hData);
}

// =====[ PRIVATE ]=====

static void SaveResponseBody(Handle request, GlobalAPIRequestData hData)
{
    char path[PLATFORM_MAX_PATH];

    // Downloads finishing in the same frame get the same time
    for (int i = 0; ; i++)
    {
        BuildPath(Path_SM, path, sizeof(path), "%s/%d_%f_%d.%s",
                                                DATA_DIR,
                                                GetTime(),
                                                GetEngineTime(),
                                                i,
                                                GlobalAPI_Data_File_Extension);

        if (!FileExists(path))
        {
            break;
        }
    }

    // SteamWorks throws instead of returning false when it cannot create the file
    File file = OpenFile(path, "wb");
    bool created = file != null;
    delete file;

    if (created && SteamWorks_WriteHTTPResponseBodyToFile(request, path))
    {
        hData.AddDataPath(path);
    }
    else
    {
        LogError("[GlobalAPI] Could not write response body to %s", path);
        DeleteFile(path);
    }
}

// records/place returns a bare number, json_decode only takes objects and arrays
static JSON_Object DecodeBareValue(const char[] response, GlobalAPIRequestData hData)
{
    char error[256];
    json_get_last_error(error, sizeof(error));

    // Fixed size, a copy of a large body would not fit the heap
    char wrapped[1024];
    FormatEx(wrapped, sizeof(wrapped), "{\"result\":%s}", response);

    JSON_Object hJson = json_decode(wrapped);

    if (hJson == null)
    {
        char requestUrl[GlobalAPI_Max_QueryUrl_Length];
        hData.GetString("url", requestUrl, sizeof(requestUrl));
        LogError("[GlobalAPI] Could not decode response from \"%s\": %s", requestUrl, error);
    }

    // A "null" response stays null
    else if (hJson.GetType("result") == JSON_Type_Object)
    {
        json_cleanup_and_delete(hJson);
    }

    return hJson;
}

static int CalculateResponseTime(GlobalAPIRequestData hData)
{
    int startTime = hData.GetInt("_requestStartTime");

    // Remove temporary key
    hData.Remove("_requestStartTime");

    int elapsed = GetSysTickCount() - startTime;

    // On Linux the tick count goes from INT_MAX back to 0
    return elapsed < 0 ? elapsed + 0x7FFFFFFF : elapsed;
}
