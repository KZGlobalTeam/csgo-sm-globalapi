// ====================== DEFINITIONS ======================== //

#define DATA_PATH "data/GlobalAPI-Retrying"
#define DATA_FILE "retrying_%s_%s_%d.dat"

#define MAGIC_BYTES 0x6c617069
#define FORMAT_VERSION 2

// =========================================================== //

#include <GlobalAPI>
#include <GlobalAPI/stocks>

// ====================== FORMATTING ========================= //

#pragma dynamic 1048576
#pragma newdecls required

// ====================== PLUGIN INFO ======================== //

public Plugin myinfo =
{
    name = "GlobalAPI-Retrying-Binary",
    author = "The KZ Global Team",
    description = "Retrying for GlobalAPI in binary format",
    version = GlobalAPI_Plugin_Version,
    url = GlobalAPI_Plugin_Url
};

// ====================== VARIABLES ========================== //

// Data files stay on disk until their resend finishes
StringMap gH_ResendingFiles = null;

// =========================================================== //

public void OnPluginStart()
{
    gH_ResendingFiles = new StringMap();

    char rootDirPath[PLATFORM_MAX_PATH];
    BuildPath(Path_SM, rootDirPath, sizeof(rootDirPath), "%s", DATA_PATH);

    if (!GlobalAPI_TryCreateDirectory(rootDirPath))
    {
        SetFailState("Failed to create directory %s", rootDirPath);
    }

    char filesDirPath[PLATFORM_MAX_PATH];
    BuildPath(Path_SM, filesDirPath, sizeof(filesDirPath), "%s/files", DATA_PATH);

    if (!GlobalAPI_TryCreateDirectory(filesDirPath))
    {
        SetFailState("Failed to create directory %s", filesDirPath);
    }

    DeleteOrphanedBodyFiles(rootDirPath, filesDirPath);

    CreateTimer(30.0, CheckForRequests, _, TIMER_REPEAT);
}

// ======================= MAIN CODE ========================= //

public void OnLibraryAdded(const char[] name)
{
    // Requests in flight end without a forward when GlobalAPI is reloaded
    if (StrEqual(name, "GlobalAPI"))
    {
        gH_ResendingFiles.Clear();
    }
}

public void GlobalAPI_OnRequestFailed(Handle request, GlobalAPIRequestData hData)
{
    // Debug mode sends these without a key, a key added later would submit such tests
    if (hData.KeyRequired && !GlobalAPI_HasAPIKey())
    {
        return;
    }

    // A retried request still has its file
    if (!hData.IsRetried && IsRetryableRequest(hData))
    {
        SaveRequestAsBinary(hData);
    }
}

public void GlobalAPI_OnRequestFinished(Handle request, GlobalAPIRequestData hData)
{
    char dataFile[PLATFORM_MAX_PATH];

    if (!hData.IsRetried || !hData.GetString("retryFile", dataFile, sizeof(dataFile)))
    {
        return;
    }

    gH_ResendingFiles.Remove(dataFile);

    if (hData.Failure && IsRetryableRequest(hData))
    {
        char newPath[PLATFORM_MAX_PATH];
        MoveToQueueEnd(dataFile, newPath);
        return;
    }

    if (hData.Failure)
    {
        LogError("Dropping retrying file %s, the API answered it with %d", dataFile, hData.Status);
    }

    DeleteFile(dataFile);

    char bodyFilePath[PLATFORM_MAX_PATH];
    hData.GetBodyFile(bodyFilePath, sizeof(bodyFilePath));

    if (bodyFilePath[0] != '\0')
    {
        DeleteFile(bodyFilePath);
    }
}

bool IsRetryableRequest(GlobalAPIRequestData hData)
{
    int status = hData.Status;

    return hData.RequestType == GlobalAPIRequestType_POST
        // 401 and 403 are about the API key, not the request
        && (status == 0 || status == 401 || status == 403 || status == 408 || status == 429 || status >= 500);
}

void SaveRequestAsBinary(GlobalAPIRequestData hData)
{
    char path[PLATFORM_MAX_PATH];
    char bodyFilePath[PLATFORM_MAX_PATH];
    GetNewFilePaths(path, bodyFilePath);

    File binaryFile = OpenFile(path, "wb");
    if (binaryFile == null)
    {
        LogError("Could not open or create binary file %s", path);
        return;
    }

    // Assume binary files have been set as files
    if (hData.ContentType == GlobalAPIRequestContentType_OctetStream)
    {
        char srcFilePath[PLATFORM_MAX_PATH];
        hData.GetBodyFile(srcFilePath, sizeof(srcFilePath));

        File srcFile = OpenFile(srcFilePath, "rb");
        File destFile = OpenFile(bodyFilePath, "wb");

        bool copied = srcFile != null && destFile != null;

        int buffer[4096];

        while (copied && !srcFile.EndOfFile())
        {
            int readCount = srcFile.Read(buffer, sizeof(buffer), 1);
            copied = readCount >= 0 && destFile.Write(buffer, readCount, 1);
        }

        delete srcFile;
        delete destFile;

        // The request cannot be retried without its body,
        // so leave no files of it behind
        if (!copied)
        {
            LogError("Could not copy body file %s for retrying", srcFilePath);

            delete binaryFile;

            DeleteFile(path);
            DeleteFile(bodyFilePath);
            return;
        }
    }
    else
    {
        bodyFilePath[0] = '\0';
    }

    int urlSize = hData.GetSize("url");
    char[] url = new char[urlSize];
    hData.GetString("url", url, urlSize);

    int paramsSize = json_encode_size(hData);
    char[] params = new char[paramsSize];
    hData.Encode(params, paramsSize);

    binaryFile.WriteInt32(MAGIC_BYTES);
    binaryFile.WriteInt8(FORMAT_VERSION);
    binaryFile.WriteInt16(strlen(url));
    binaryFile.WriteString(url, false);
    binaryFile.WriteInt32(strlen(params));
    binaryFile.WriteString(params, false);
    binaryFile.WriteInt8(hData.KeyRequired);
    binaryFile.WriteInt8(hData.RequestType);
    binaryFile.WriteInt32(hData.BodyLength);
    binaryFile.WriteInt32(GetTime());
    binaryFile.WriteInt16(strlen(bodyFilePath));
    binaryFile.WriteString(bodyFilePath, false);

    delete binaryFile;
}

public Action CheckForRequests(Handle timer)
{
    // Requests need a key, without one they would only be dropped
    if (!GlobalAPI_HasAPIKey() && !GlobalAPI_IsDebugging())
    {
        return Plugin_Continue;
    }

    char path[PLATFORM_MAX_PATH];
    BuildPath(Path_SM, path, sizeof(path), DATA_PATH);

    DirectoryListing dataFiles = OpenDirectory(path);
    if (dataFiles == null)
    {
        LogError("Could not open directory %s", path);
        return Plugin_Continue;
    }

    char dataFile[PLATFORM_MAX_PATH];
    FileType fileType = FileType_Unknown;

    ArrayList foundFiles = new ArrayList(ByteCountToCells(sizeof(dataFile)));

    while (dataFiles.GetNext(dataFile, sizeof(dataFile), fileType))
    {
        if (fileType == FileType_File)
        {
            Format(dataFile, sizeof(dataFile), "%s/%s", path, dataFile);

            if (!gH_ResendingFiles.ContainsKey(dataFile))
            {
                foundFiles.PushString(dataFile);
            }
        }
    }

    delete dataFiles;

    // File names start with the time they were saved
    SortADTArray(foundFiles, Sort_Ascending, Sort_String);

    GlobalAPIRequestData requestData = null;

    // Files we cannot deserialize are skipped,
    // otherwise they would block the queue on every check
    for (int i = 0; i < foundFiles.Length; i++)
    {
        foundFiles.GetString(i, dataFile, sizeof(dataFile));

        bool isCorrupt = false;
        requestData = Deserialize(dataFile, isCorrupt);

        if (requestData != null)
        {
            break;
        }

        if (isCorrupt)
        {
            LogError("Deleting corrupt retrying file %s", dataFile);
            DeleteFile(dataFile);
        }
    }

    delete foundFiles;

    if (requestData == null)
    {
        return Plugin_Continue;
    }

    char bodyFilePath[PLATFORM_MAX_PATH];
    requestData.GetBodyFile(bodyFilePath, sizeof(bodyFilePath));

    if (bodyFilePath[0] != '\0' && FileSize(bodyFilePath) <= 0)
    {
        LogError("Dropping retrying file %s, its body file %s is missing or empty", dataFile, bodyFilePath);

        json_cleanup_and_delete(requestData);
        DeleteFile(dataFile);
        DeleteFile(bodyFilePath);
        return Plugin_Continue;
    }

    requestData.SetString("retryFile", dataFile);
    requestData.SetHidden("retryFile", true);

    // GlobalAPI sends a copy
    bool sent = GlobalAPI_SendRequest(requestData);
    json_cleanup_and_delete(requestData);

    if (sent)
    {
        gH_ResendingFiles.SetValue(dataFile, true);
    }
    else
    {
        char newPath[PLATFORM_MAX_PATH];
        MoveToQueueEnd(dataFile, newPath);

        LogError("Could not resend %s, queued again as %s", dataFile, newPath);
    }

    return Plugin_Continue;
}

// isCorrupt is set for files that cannot be read as requests, unknown format versions are skipped
GlobalAPIRequestData Deserialize(char filePath[PLATFORM_MAX_PATH], bool &isCorrupt)
{
    isCorrupt = false;

    // In text mode Windows stops reading at a 0x1A byte
    File file = OpenFile(filePath, "rb");
    if (file == null)
    {
        LogError("Could not open binary file %s", filePath);
        return null;
    }

    // Files from 2.0.6 and earlier have no header and no body file
    int magicBytes;
    bool legacy = !file.ReadInt32(magicBytes) || magicBytes != MAGIC_BYTES;

    if (legacy)
    {
        // 2.0.6 wrote these in text mode, which Windows only reads back in text mode
        delete file;
        file = OpenFile(filePath, "r");
        if (file == null)
        {
            LogError("Could not open binary file %s", filePath);
            return null;
        }
    }
    else
    {
        int formatVersion;
        if (!file.ReadInt8(formatVersion) || formatVersion != FORMAT_VERSION)
        {
            // Unsupported format version
            delete file;
            return null;
        }
    }

    int fileSize = FileSize(filePath);
    int length;
    bool ok = true;

    ok = ok && ReadLength(file, false, fileSize, length);
    char[] url = new char[length + 1];
    ok = ok && file.ReadString(url, length + 1, length) == length;
    url[length] = '\0';

    ok = ok && ReadLength(file, true, fileSize, length);
    char[] params = new char[length + 1];
    ok = ok && file.ReadString(params, length + 1, length) == length;
    params[length] = '\0';

    bool keyRequired;
    ok = ok && file.ReadInt8(keyRequired);

    int requestType;
    ok = ok && file.ReadInt8(requestType);

    // Windows text mode ends a 2.0.6 file early at a 0x1A byte, resending does not need these two
    int bodyLength;
    ok = ok && (file.ReadInt32(bodyLength) || legacy);

    int timestamp;
    ok = ok && (file.ReadInt32(timestamp) || legacy);

    length = 0;
    ok = ok && (legacy || ReadLength(file, false, fileSize, length));
    char[] bodyFilePath = new char[length + 1];
    ok = ok && file.ReadString(bodyFilePath, length + 1, length) == length;
    bodyFilePath[length] = '\0';

    JSON_Object hParams = ok ? json_decode(params) : null;
    if (hParams == null)
    {
        // Truncated file or undecodable params
        isCorrupt = true;
        delete file;
        return null;
    }

    GlobalAPIRequestData hData = new GlobalAPIRequestData(GetMyHandle());

    hData.AddUrl(url);
    hData.Merge(hParams);
    // Shallow cleanup since hData now references the nested objects
    hParams.Super.Cleanup();

    // These are set to null until
    // We have a reliable way of retrieving
    // The handles from the original plugin
    hData.Data = INVALID_HANDLE;
    hData.Callback = INVALID_HANDLE;

    hData.IsRetried = true;
    hData.KeyRequired = keyRequired;
    hData.RequestType = requestType;

    if (strlen(bodyFilePath) > 0)
    {
        hData.AddBodyFile(bodyFilePath);
        // contentType is hidden, so the saved params lack it
        hData.ContentType = GlobalAPIRequestContentType_OctetStream;
    }

    delete file;
    return hData;
}

// =====[ PRIVATE ]=====

// Copies are left behind when their data file was corrupt
static void DeleteOrphanedBodyFiles(const char[] rootDirPath, const char[] filesDirPath)
{
    StringMap usedFiles = new StringMap();

    char path[PLATFORM_MAX_PATH];
    char name[PLATFORM_MAX_PATH];
    char bodyFilePath[PLATFORM_MAX_PATH];
    FileType fileType = FileType_Unknown;
    bool allRead = true;

    DirectoryListing dataFiles = OpenDirectory(rootDirPath);
    while (dataFiles != null && dataFiles.GetNext(path, sizeof(path), fileType))
    {
        if (fileType != FileType_File)
        {
            continue;
        }

        Format(path, sizeof(path), "%s/%s", rootDirPath, path);

        bool isCorrupt = false;
        GlobalAPIRequestData hData = Deserialize(path, isCorrupt);

        // A file of another format version may still need its copy
        if (hData == null)
        {
            allRead = allRead && isCorrupt;
            continue;
        }

        hData.GetBodyFile(bodyFilePath, sizeof(bodyFilePath));
        usedFiles.SetValue(bodyFilePath, true);
        json_cleanup_and_delete(hData);
    }
    delete dataFiles;

    DirectoryListing bodyFiles = allRead ? OpenDirectory(filesDirPath) : null;
    while (bodyFiles != null && bodyFiles.GetNext(name, sizeof(name), fileType))
    {
        // Saved paths come from BuildPath too, which writes backslashes on Windows
        BuildPath(Path_SM, path, sizeof(path), "%s/files/%s", DATA_PATH, name);

        if (fileType == FileType_File && !usedFiles.ContainsKey(path))
        {
            LogMessage("Deleting orphaned retrying body file %s", path);
            DeleteFile(path);
        }
    }
    delete bodyFiles;

    delete usedFiles;
}

// The queue is sorted by name
static void MoveToQueueEnd(const char[] dataFile, char newPath[PLATFORM_MAX_PATH])
{
    char newBodyFilePath[PLATFORM_MAX_PATH];
    GetNewFilePaths(newPath, newBodyFilePath);
    RenameFile(newPath, dataFile);
}

// Same-frame failures get the same time, and body copies can outlive data files
static void GetNewFilePaths(char path[PLATFORM_MAX_PATH], char bodyFilePath[PLATFORM_MAX_PATH])
{
    char szTimestamp[32];
    IntToString(GetTime(), szTimestamp, sizeof(szTimestamp));

    char szGameTime[32];
    FloatToString(GetEngineTime(), szGameTime, sizeof(szGameTime));

    char dataFile[PLATFORM_MAX_PATH];

    for (int i = 0; ; i++)
    {
        FormatEx(dataFile, sizeof(dataFile), DATA_FILE, szTimestamp, szGameTime, i);
        BuildPath(Path_SM, path, sizeof(path), "%s/%s", DATA_PATH, dataFile);
        BuildPath(Path_SM, bodyFilePath, sizeof(bodyFilePath), "%s/files/%s", DATA_PATH, dataFile);

        if (!FileExists(path) && !FileExists(bodyFilePath))
        {
            break;
        }
    }
}

// Corrupt lengths must not reach new char[],
// a runtime error there would skip deleting the file
static bool ReadLength(File file, bool isInt32, int maxLength, int &length)
{
    bool read = isInt32 ? file.ReadInt32(length) : file.ReadInt16(length);
    if (!read || length < 0 || length > maxLength)
    {
        length = 0;
        return false;
    }

    return true;
}
