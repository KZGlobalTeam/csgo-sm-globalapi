bool HTTPGet(GlobalAPIRequestData hData)
{
    char requestParams[GlobalAPI_Max_QueryParams_Length];
    hData.ToString(requestParams, sizeof(requestParams));

    char requestUrl[GlobalAPI_Max_QueryUrl_Length];
    hData.GetString("url", requestUrl, sizeof(requestUrl));
    StrCat(requestUrl, sizeof(requestUrl), requestParams);

    // A full buffer means the query was cut
    if (strlen(requestParams) >= sizeof(requestParams) - 1 || strlen(requestUrl) >= sizeof(requestUrl) - 1)
    {
        hData.GetString("url", requestUrl, sizeof(requestUrl));
        LogError("[GlobalAPI] Query to \"%s\" is too long", requestUrl);

        CleanupRequestData(hData);
        return false;
    }

    GlobalAPIRequest request = new GlobalAPIRequest(requestUrl, k_EHTTPMethodGET);

    if (request == null)
    {
        LogError("[GlobalAPI] Could not create request to \"%s\"", requestUrl);

        hData.Failure = true;
        Call_Global_OnRequestFailed(request, hData);

        CleanupRequestData(hData);
        return false;
    }

    // Replays can take longer than any fixed limit
    if (hData.AcceptType == GlobalAPIRequestAcceptType_OctetStream)
    {
        request.SetActivityTimeout(60);
    }
    else
    {
        request.SetTimeout(15);
    }

    return PrepareAndSend(request, hData, requestUrl);
}
