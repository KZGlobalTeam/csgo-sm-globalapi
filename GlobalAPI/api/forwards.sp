static Handle H_Global_OnInitialized = null;
static Handle H_Global_RequestFailed = null;
static Handle H_Global_RequestStarted = null;
static Handle H_Global_RequestFinished = null;
static Handle H_Global_RetriedRequestSucceeded = null;

void CreateForwards()
{
    H_Global_OnInitialized = CreateGlobalForward("GlobalAPI_OnInitialized", ET_Ignore);
    H_Global_RequestFailed = CreateGlobalForward("GlobalAPI_OnRequestFailed", ET_Ignore, Param_Cell, Param_Cell);
    H_Global_RequestStarted = CreateGlobalForward("GlobalAPI_OnRequestStarted", ET_Ignore, Param_Cell, Param_Cell);
    H_Global_RequestFinished = CreateGlobalForward("GlobalAPI_OnRequestFinished", ET_Ignore, Param_Cell, Param_Cell);
    H_Global_RetriedRequestSucceeded = CreateGlobalForward("GlobalAPI_OnRetriedRequestSucceeded", ET_Ignore, Param_Cell, Param_Cell);
}

void Call_Global_OnInitialized()
{
    Call_StartForward(H_Global_OnInitialized);
    Call_Finish();
}

void Call_Global_OnRequestFailed(Handle request, GlobalAPIRequestData hData)
{
    Call_StartForward(H_Global_RequestFailed);
    Call_PushCell(request);
    Call_PushCell(hData);
    Call_Finish();
}

void Call_Global_OnRequestStarted(Handle request, GlobalAPIRequestData hData)
{
    Call_StartForward(H_Global_RequestStarted);
    Call_PushCell(request);
    Call_PushCell(hData);
    Call_Finish();
}

void Call_Global_OnRequestFinished(Handle request, GlobalAPIRequestData hData)
{
    Call_StartForward(H_Global_RequestFinished);
    Call_PushCell(request);
    Call_PushCell(hData);
    Call_Finish();
}

void Call_Global_OnRetriedRequestSucceeded(JSON_Object hResponse, GlobalAPIRequestData hData)
{
    Call_StartForward(H_Global_RetriedRequestSucceeded);
    Call_PushCell(hResponse);
    Call_PushCell(hData);
    Call_Finish();
}
