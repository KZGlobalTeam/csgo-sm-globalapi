// =========================================================== //

#include <GlobalAPI>
#include <GlobalAPI/stocks>

// ====================== FORMATTING ========================= //

#pragma dynamic 1048576
#pragma newdecls required

// ======================= ENUMS ============================= //

enum LogType
{
    LogType_Failed,
    LogType_Started,
    LogType_Finished
};

enum LogLevel
{
    LogLevel_None = 0,
    LogLevel_Error,
    LogLevel_Info,
    LogLevel_Debug
};

// ====================== VARIABLES ========================== //

char gC_LogsDir[PLATFORM_MAX_PATH];

ConVar gCV_LoggingLevel = null;

static char gC_LogTypes[][] =
{
    "failed",
    "started",
    "finished"
};

static char gC_HTTPMethods[][] =
{
    "GET",
    "POST"
};

// ====================== PLUGIN INFO ======================== //

public Plugin myinfo =
{
    name = "GlobalAPI-Logging-Flatfile",
    author = "The KZ Global Team",
    description = "Logging for GlobalAPI in Flatfile format",
    version = GlobalAPI_Plugin_Version,
    url = GlobalAPI_Plugin_Url
};

// ======================= MAIN CODE ========================= //

public void OnPluginStart()
{
    BuildPath(Path_SM, gC_LogsDir, sizeof(gC_LogsDir), "logs/GlobalAPI");

    if (!GlobalAPI_TryCreateDirectory(gC_LogsDir))
    {
        SetFailState("Failed to create directory %s", gC_LogsDir);
    }

    gCV_LoggingLevel = CreateConVar("globalapi_logging_level", "1", "Logging level: 0 none, 1 failed, 2 + finished, 3 + started", _, true, 0.0, true, 3.0);

    AutoExecConfig(true, "globalapi-logging");
}

public void GlobalAPI_OnRequestFailed(Handle request, GlobalAPIRequestData hData)
{
    if (IsLevelEnabled(LogLevel_Error))
    {
        DoLog(LogType_Failed, hData);
    }
}

public void GlobalAPI_OnRequestStarted(Handle request, GlobalAPIRequestData hData)
{
    if (IsLevelEnabled(LogLevel_Debug))
    {
        DoLog(LogType_Started, hData);
    }
}

public void GlobalAPI_OnRequestFinished(Handle request, GlobalAPIRequestData hData)
{
    if (IsLevelEnabled(LogLevel_Info))
    {
        DoLog(LogType_Finished, hData);
    }
}

// =========================================================== //

void DoLog(LogType type, GlobalAPIRequestData hData)
{
    char logPath[PLATFORM_MAX_PATH];
    GetLogFilePathForType(type, logPath);

    char logPrefix[64];
    FormatTime(logPrefix, sizeof(logPrefix), "%m/%d/%Y - %H:%M:%S");

    char url[GlobalAPI_Max_QueryUrl_Length];
    hData.GetString("url", url, sizeof(url));

    char pluginName[GlobalAPI_Max_PluginName_Length];
    hData.GetString("pluginName", pluginName, sizeof(pluginName));

    char pluginVersion[GlobalAPI_Max_PluginVersion_Length];
    hData.GetString("pluginVersion", pluginVersion, sizeof(pluginVersion));

    char method[5] = "N/A";
    FormatEx(method, sizeof(method), gC_HTTPMethods[hData.RequestType]);

    File file = OpenFile(logPath, "a+");
    if (file == null)
    {
        LogError("Could not open log file %s", logPath);
        return;
    }

    file.WriteLine("%s HTTP %s %s", logPrefix, method, gC_LogTypes[type]);
    file.WriteLine("%s  - Caller: %s (V.%s)", logPrefix, pluginName, pluginVersion);
    WriteLongLine(file, logPrefix, "URL", url);

    if (type == LogType_Finished)
    {
        file.WriteLine("%s  - Failure: %s", logPrefix, hData.Failure ? "YES" : "NO");
    }

    if (type == LogType_Finished || type == LogType_Failed)
    {
        file.WriteLine("%s  - Status: %d", logPrefix, hData.Status);
    }

    if (hData.RequestType == GlobalAPIRequestType_GET)
    {
        char params[GlobalAPI_Max_QueryParams_Length];
        hData.ToString(params, sizeof(params));

        if (strlen(params) > 0)
        {
            WriteLongLine(file, logPrefix, "Query params", params);
        }
    }
    else if (hData.ContentType == GlobalAPIRequestContentType_OctetStream)
    {
        char bodyFile[PLATFORM_MAX_PATH];
        hData.GetBodyFile(bodyFile, sizeof(bodyFile));

        WriteLongLine(file, logPrefix, "Request body file", bodyFile);
    }
    else
    {
        int bodySize = json_encode_size(hData);
        char[] body = new char[bodySize];
        hData.Encode(body, bodySize);

        if (strlen(body) > 0)
        {
            WriteLongLine(file, logPrefix, "Request body", body);
        }
    }

    delete file;
}

// WriteLine formats into a 2048 byte buffer, which would cut long values
void WriteLongLine(File file, const char[] logPrefix, const char[] label, const char[] value)
{
    char start[128];
    FormatEx(start, sizeof(start), "%s  - %s: ", logPrefix, label);

    file.WriteString(start, false);
    file.WriteString(value, false);
    file.WriteString("\n", false);
}

bool IsLevelEnabled(LogLevel level)
{
    return gCV_LoggingLevel.IntValue >= view_as<int>(level);
}

void GetLogFilePathForType(LogType type, char buffer[PLATFORM_MAX_PATH])
{
    char date[64];
    FormatTime(date, sizeof(date), "%Y%m%d");

    Format(buffer, sizeof(buffer), "%s/%s_%s.log", gC_LogsDir, gC_LogTypes[type], date);
}
