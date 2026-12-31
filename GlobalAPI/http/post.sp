bool HTTPPost(GlobalAPIRequestData hData)
{
    char requestUrl[GlobalAPI_Max_QueryUrl_Length];
    hData.GetString("url", requestUrl, sizeof(requestUrl));

    GlobalAPIRequest request = new GlobalAPIRequest(requestUrl, k_EHTTPMethodPOST);

    if (request == null)
    {
        LogError("[GlobalAPI] Could not create request to \"%s\"", requestUrl);

        // Without a url every resend would fail too
        if (requestUrl[0] != '\0')
        {
            hData.Failure = true;
            Call_Global_OnRequestFailed(request, hData);
        }

        CleanupRequestData(hData);
        return false;
    }

    if (hData.ContentType == GlobalAPIRequestContentType_OctetStream)
    {
        char file[PLATFORM_MAX_PATH];
        hData.GetString("bodyFile", file, sizeof(file));

        // SteamWorks throws when it cannot open the file
        File bodyFile = FileExists(file) ? OpenFile(file, "rb") : null;
        bool readable = bodyFile != null;
        delete bodyFile;

        if (!readable || !request.SetBodyFromFile(hData, file))
        {
            LogError("[GlobalAPI] Could not set request body from file %s", file);

            delete request;
            CleanupRequestData(hData);
            return false;
        }

        // Steam only counts received data, so this limits the whole upload
        request.SetActivityTimeout(300);

        hData.BodyLength = FileSize(file);
    }
    else
    {
        int maxlength = json_encode_size(hData);
        char[] body = new char[maxlength];

        hData.Encode(body, maxlength);
        request.SetBody(hData, body, strlen(body));
        request.SetTimeout(15);

        hData.BodyLength = strlen(body);
    }

    return PrepareAndSend(request, hData, requestUrl);
}
