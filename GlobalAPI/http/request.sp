static char gC_mediaTypePhrases[][] =
{
    "application/json",
    "application/octet-stream"
};

// =========================================================== //

methodmap GlobalAPIRequest < Handle
{
   /**
    * Creates a new GlobalAPIRequest
    *
    * @param url        URL of the request
    * @param method     SteamWorks k_EHTTPMethod of the request
    * @return           A new GlobalAPIRequest handle
    */
    public GlobalAPIRequest(char[] url, EHTTPMethod method)
    {
        Handle request = SteamWorks_CreateHTTPRequest(method, url);
        return view_as<GlobalAPIRequest>(request);
    }

   /**
    * Sets request timeout
    *
    * @param seconds    Timeout in seconds
    * @return           Whether the operation was successful
    */
    public bool SetTimeout(int seconds)
    {
        return SteamWorks_SetHTTPRequestAbsoluteTimeoutMS(this, seconds * 1000);
    }

   /**
    * Sets how long the request may go without receiving data
    *
    * @note             Sent data does not count, so this limits a whole upload
    * @param seconds    Timeout in seconds
    * @return           Whether the operation was successful
    */
    public bool SetActivityTimeout(int seconds)
    {
        return SteamWorks_SetHTTPRequestNetworkActivityTimeout(this, seconds);
    }

   /**
    * Sets request body
    *
    * @param hData      GlobalAPIRequestData containing contentType
    * @param body       Request body to set
    * @param maxlength  Maxlength of the body
    * @return           Whether the operation was successful
    */
    public bool SetBody(GlobalAPIRequestData hData, char[] body, int maxlength)
    {
        return SteamWorks_SetHTTPRequestRawPostBody(this, gC_mediaTypePhrases[hData.ContentType], body, maxlength);
    }

   /**
    * Sets request body from a file
    *
    * @param hData      GlobalAPIRequestData containing contentType
    * @return           Whether the operation was successful
    */
    public bool SetBodyFromFile(GlobalAPIRequestData hData, char[] file)
    {
        return SteamWorks_SetHTTPRequestRawPostBodyFromFile(this, gC_mediaTypePhrases[hData.ContentType], file);
    }

   /**
    * Sets a request context value
    *
    * @param data       Any data to pass
    * @return           Whether the operation was successful
    */
    public bool SetData(any data1, any data2 = 0)
    {
        return SteamWorks_SetHTTPRequestContextValue(this, data1, data2);
    }

   /**
    * Sets predefined HTTP callbacks
    *
    * @note             Predefined values:
    * @note             Global_HTTP_Completed
    * @noreturn
    */
    public void SetCallbacks()
    {
        SteamWorks_SetHTTPCallbacks(this, Global_HTTP_Completed);
    }

   /**
    * Sets "Accept" header
    *
    * @param hData      GlobalAPIRequestData containing acceptType
    * @return           Whether the operation was successful
    */
    public bool SetAcceptHeaders(GlobalAPIRequestData hData)
    {
        return SteamWorks_SetHTTPRequestHeaderValue(this, "Accept", gC_mediaTypePhrases[hData.AcceptType]);
    }

   /**
    * Sets "powered by" header
    *
    * @return           Whether the operation was successful
    */
    public bool SetPoweredByHeader()
    {
        return SteamWorks_SetHTTPRequestHeaderValue(this, "X-Powered-By", GlobalAPI_Plugin_NameVersion);
    }

   /**
    * Sets authentication header
    *
    * @return           Whether the operation was successful
    */
    public bool SetAuthenticationHeader(char[] apiKey)
    {
        return SteamWorks_SetHTTPRequestHeaderValue(this, "X-ApiKey", apiKey);
    }

   /**
    * Sets environment headers (MetaMod & SourceMod)
    *
    * @param mmVersion  MetaMod version string
    * @param smVersion  SourceMod version string
    * @return           Whether the operation was successful
    */
    public bool SetEnvironmentHeaders(char[] mmVersion, char[] smVersion)
    {
        return SteamWorks_SetHTTPRequestHeaderValue(this, "X-MetaMod-Version", mmVersion)
        && SteamWorks_SetHTTPRequestHeaderValue(this, "X-SourceMod-Version", smVersion);
    }

   /**
    * Sets content type header
    *
    * @param hData      GlobalAPIRequestData containing contentType
    * @return           Whether the operation was successful
    */
    public bool SetContentTypeHeader(GlobalAPIRequestData hData)
    {
        return SteamWorks_SetHTTPRequestHeaderValue(this, "Content-Type", gC_mediaTypePhrases[hData.ContentType]);
    }

   /**
    * Sets request origin header
    *
    * @param hData      GlobalAPIRequestData containing pluginName
    * @return           Whether the operation was successful
    */
    public bool SetRequestOriginHeader(GlobalAPIRequestData hData)
    {
        char pluginName[GlobalAPI_Max_PluginName_Length];
        hData.GetString("pluginName", pluginName, sizeof(pluginName));

        char pluginVersion[GlobalAPI_Max_PluginVersion_Length + 2];
        hData.GetString("pluginVersion", pluginVersion, sizeof(pluginVersion));

        char fullPluginDisplay[sizeof(pluginName) + sizeof(pluginVersion) + 6];
        Format(fullPluginDisplay, sizeof(fullPluginDisplay), "%s (V.%s)", pluginName, pluginVersion);

        return SteamWorks_SetHTTPRequestHeaderValue(this, "X-Request-Origin", fullPluginDisplay);
    }

   /**
    * Sends our request with all available data
    *
    * @param hData      GlobalAPIRequestData handle with all required keys
    * @return           Whether the operation was successful
    */
    public bool Send(GlobalAPIRequestData hData)
    {
        if (!SteamWorks_SendHTTPRequest(this))
        {
            return false;
        }

        Global_HTTP_Started(this, hData);
        return true;
    }
}

// =========================================================== //

bool PrepareAndSend(GlobalAPIRequest request, GlobalAPIRequestData hData, const char[] requestUrl)
{
    request.SetData(hData);
    request.SetCallbacks();
    request.SetPoweredByHeader();
    request.SetEnvironmentHeaders(gC_MetamodVersion, gC_SourcemodVersion);
    request.SetAcceptHeaders(hData);
    request.SetContentTypeHeader(hData);
    request.SetRequestOriginHeader(hData);

    // Other plugins can send requests to any url
    if (StrContains(requestUrl, GlobalAPI_BaseUrl) == 0 || StrContains(requestUrl, GlobalAPI_Staging_BaseUrl) == 0)
    {
        request.SetAuthenticationHeader(gC_apiKey);
    }

    if (!request.Send(hData))
    {
        LogError("[GlobalAPI] Could not send request to \"%s\"", requestUrl);

        hData.Failure = true;
        Call_Global_OnRequestFailed(request, hData);

        delete request;
        CleanupRequestData(hData);
        return false;
    }

    return true;
}
