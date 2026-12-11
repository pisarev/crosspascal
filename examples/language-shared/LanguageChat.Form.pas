unit LanguageChat.Form;

{$IFDEF FPC}{$MODE DELPHIUNICODE}{$ENDIF}
{$B-}

interface

uses
  CrossPascal.NativeIO, {$IFDEF FPC}Classes, SysUtils, Controls, Forms, Graphics, StdCtrls, ExtCtrls,
  Dialogs, Windows, {$ELSE}System.Classes, System.SysUtils, Vcl.Controls, Vcl.Forms,
  Vcl.Graphics, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Dialogs, Winapi.Windows, {$ENDIF}
  QwenCuda, LanguageMedia, LanguageModel, LanguageQwenVideoSource, ExampleDefaults,
  LanguageLiveConsumer, LanguageLiveJob, LanguageAnswerMode;

type
  TLanguageChatForm = class;
  TModelAction = (maLoad, maGenerate, maUnload);
  { Input of the next request. Files keeps the attachment list; the other
    modes run one native live job window by window. }
  TLanguageChatSource = (lcsFiles, lcsJournal, lcsRTSP, lcsDevice, lcsDesktop);

  { One user-selected file. List order is the request order. }
  TLanguageChatAttachment = record
    Kind: TLanguageMediaKind;
    Path: string;
  end;

  TLanguageWorker = class(TThread)
  private
    FForm: TLanguageChatForm;
    FAction: TModelAction;
    FBundle: string;
    FRuntime: string;
    FPrompt: string;
    FInput: TLanguageInput;
    FAllowVisualOnlyVideo: Boolean;
    FOptions: TLanguageOptions;
    FStatus: string;
    FText: string;
    FError: string;
    FReport: string;
    { Live input: copied by the constructor on the UI thread. }
    FLive: Boolean;
    FLiveCapture: Boolean;                 { immutable after Create; read by the UI }
    FLiveConfig: TLanguageLiveJobConfig;
    FLiveMax: Int64;
    FLiveSource: string;
    { Worker thread only. }
    FLiveText: string;
    FLiveStream: string;
    FLiveWindows: Integer;
    FLiveStatus: string;
    FLastWindowReport: string;
    FFinishFlag: Integer;                  { UI sets it with Interlocked*; worker reads }
    procedure ShowStatus;
    procedure ShowText;
    procedure ReportStatus(const Value: string);
    procedure ReportText(const Value: string);
    procedure ReportLiveText(const Value: string);
    function Stopping: Boolean;
    function FinishWanted: Boolean;
    function LivePrefix: string;
    function LiveHeader(const Number: Integer; const Sequence: Int64): string;
    procedure PublishLiveText;
    procedure AppendLiveNote(const Text: string);
    procedure AddLiveWindow(const Step: TLanguageLiveStep);
    function LiveOutcome(const Job: TLanguageLiveJob; const Snapshot: string;
      const LimitReached: Boolean): string;
    procedure RunLive;
  protected
    procedure Execute; override;
  public
    constructor Create(const Form: TLanguageChatForm; const Action: TModelAction);
    { UI thread: raises the atomic flag observed by the recorder worker. }
    procedure RequestFinish;
  end;

  TLanguageChatForm = class(TForm)
  private
    FModel: TLanguageModel;
    FContent: TScrollBox;
    FAdvanced: TScrollBox;
    FSettingsToggle: TButton;
    FWorker: TLanguageWorker;
    FTimer: TTimer;
    FBundle: TEdit;
    FRuntime: TEdit;
    FMaxTokens: TEdit;
    FTemperature: TEdit;
    FTopP: TEdit;
    FTopK: TEdit;
    FPenalty: TEdit;
    FSeed: TEdit;
    FSampling: TComboBox;
    FEffort: TComboBox;
    FAnswerMode: TComboBox;
    FPrompt: TMemo;
    FOutput: TMemo;
    FSystem: TMemo;
    FPlain: TCheckBox;
    FAllowVisualOnlyVideo: TCheckBox;
    FLoad: TButton;
    FUnload: TButton;
    FRun: TButton;
    FStop: TButton;
    FSave: TButton;
    FAttach: TButton;
    FRemove: TButton;
    FMoveUp: TButton;
    FMoveDown: TButton;
    FAttachKind: TComboBox;
    FAttachmentList: TListBox;
    FAttachmentInfo: TLabel;
    FBundleBrowse: TButton;
    FRuntimeBrowse: TButton;
    FCapability: TLabel;
    FStatus: TLabel;
    FSettings: TGroupBox;
    FAttachments: TArray<TLanguageChatAttachment>;
    FLastJSON: string;
    FLoadedBundle: string;
    FLoadedRuntime: string;
    FClosing: Boolean;
    FSourceMode: TComboBox;
    FLiveRoute: TComboBox;
    FSourceInput: TEdit;
    FSourceBrowse: TButton;
    FFinish: TButton;
    FWorkRoot: TEdit;
    FWorkRootBrowse: TButton;
    FNewJob: TButton;
    FStateFolder: TEdit;
    FStateBrowse: TButton;
    FHistoryFolder: TEdit;
    FHistoryBrowse: TButton;
    FCaptureFolder: TEdit;
    FCaptureBrowse: TButton;
    FWindowFrames: TEdit;
    FMaxWindows: TEdit;
    FVideoStream: TEdit;
    FAudioStream: TEdit;
    FAudioFromVideo: TCheckBox;
    FAllowMissingAudio: TCheckBox;
    FJournalFinal: TCheckBox;
    FRecoverLost: TCheckBox;
    FDeviceOptions: TMemo;
    FShownSource: TLanguageChatSource;
    FSourceTexts: array[TLanguageChatSource] of string;   { per mode, memory only }
    FLiveFinishSent: Boolean;
    FStatusBase: string;                   { UI thread: last real status of the running worker }
    FWorkStart: UInt64;                    { LcGetTickCount64 when the worker action started }
    FShownSeconds: Int64;                  { elapsed second on screen; -1 forces a redraw }
    procedure FitOnScreen(Sender: TObject);
    procedure ToggleSettings(Sender: TObject);
    procedure BrowseBundle(Sender: TObject);
    procedure BrowseRuntime(Sender: TObject);
    procedure AttachFiles(Sender: TObject);
    procedure RemoveAttachment(Sender: TObject);
    procedure MoveAttachmentUp(Sender: TObject);
    procedure MoveAttachmentDown(Sender: TObject);
    procedure AttachmentSelected(Sender: TObject);
    procedure AddAttachment(const Kind: TLanguageMediaKind; const Path: string);
    procedure MoveAttachment(const Delta: Integer);
    procedure ShowAttachments(Selected: Integer);
    function AttachmentCapabilities: TLanguageCapabilities;
    function AttachmentProblem(const Info: TLanguageCapabilities): string;
    procedure LoadClick(Sender: TObject);
    procedure UnloadClick(Sender: TObject);
    procedure RunClick(Sender: TObject);
    procedure StopClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure Tick(Sender: TObject);
    procedure CheckClose(Sender: TObject; var CanClose: Boolean);
    procedure RefreshControls;
    procedure StartAction(const Action: TModelAction);
    procedure SetWorkStatus(const Base: string);
    procedure ShowElapsed;
    function ReadOptions: TLanguageOptions;
    function CurrentSource: TLanguageChatSource;
    function CurrentRoute: TLanguageLiveRoute;
    function ReadLiveConfig(out MaxWindows: Int64): TLanguageLiveJobConfig;
    function LiveProblem(const Info: TLanguageCapabilities): string;
    procedure ShowSourceMode;
    procedure SourceModeChanged(Sender: TObject);
    procedure LiveOptionChanged(Sender: TObject);
    procedure BrowseJournal(Sender: TObject);
    procedure BrowseFolderInto(const Edit: TEdit; const Title: string);
    procedure BrowseWorkRoot(Sender: TObject);
    procedure BrowseState(Sender: TObject);
    procedure BrowseHistory(Sender: TObject);
    procedure BrowseCapture(Sender: TObject);
    procedure NewJobClick(Sender: TObject);
    procedure FinishClick(Sender: TObject);
  protected
    procedure SetDemoTitle(const Title: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

procedure WriteNewReport(const Path, JSONText: string);

implementation

uses
  TVM.Threads, {$IFNDEF FPC}Vcl.FileCtrl,{$ENDIF} CrossPascal.Json, LanguageReport,
  LanguageGenerationResult;

type TUIText = {$IFDEF FPC}UTF8String{$ELSE}string{$ENDIF};

function ToUI(const Value: string): TUIText;
begin
  Result := {$IFDEF FPC}UTF8Encode(Value){$ELSE}Value{$ENDIF};
end;

function FromUI(const Value: TUIText): string;
begin
  Result := {$IFDEF FPC}UTF8Decode(Value){$ELSE}Value{$ENDIF};
end;

function FolderFromUI(const Value: TUIText): string;
var
  I: Integer;
begin
  Result := Trim(FromUI(Value));
  for I := 1 to Length(Result) do
    if Result[I] = '/' then Result[I] := PathDelim;
end;

function ChooseFolder(const Title: string; var Path: string; Owner: TWinControl): Boolean;
{$IFDEF FPC}
var
  D: TSelectDirectoryDialog;
{$ENDIF}
begin
  {$IFDEF FPC}
  D := TSelectDirectoryDialog.Create(Owner);
  try
    D.Title := UTF8Encode(Title);
    D.InitialDir := UTF8Encode(Path);
    Result := D.Execute;
    if Result then Path := UTF8Decode(D.FileName);
  finally
    D.Free;
  end;
  {$ELSE}
  Result := SelectDirectory(Title, '', Path, [sdNewUI, sdNewFolder], Owner);
  {$ENDIF}
end;

procedure WriteNewReport(const Path, JSONText: string);
var
  H: THandle;
  Stream: THandleStream;
  Bytes: TBytes;
  Identifier: TGUID;
  Destination, Temporary: string;
begin
  if (Path = '') or (Pos(#0, Path) <> 0) then
    raise EWriteError.Create('Choose a new output file.');
  Destination := ExpandFileName(Path);
  Bytes := TEncoding.UTF8.GetBytes(JSONText + sLineBreak);
  if CreateGUID(Identifier) <> 0 then
    raise EWriteError.Create('A temporary report name could not be generated.');
  Temporary := ExtractFilePath(Destination) + '.crosspascal-report-' +
    GUIDToString(Identifier) + '.tmp';
  H := CreateFileW(PWideChar(Temporary), GENERIC_WRITE, 0, nil,
    CREATE_NEW, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    Stream := THandleStream.Create(H);
    try
      if Length(Bytes) > 0 then Stream.WriteBuffer(Bytes[0], Length(Bytes));
    finally
      Stream.Free;
    end;
    if not FlushFileBuffers(H) then RaiseLastOSError;
    if not CloseHandle(H) then RaiseLastOSError;
    H := INVALID_HANDLE_VALUE;
    if not MoveFileExW(PWideChar(Temporary), PWideChar(Destination), 0) then
      RaiseLastOSError;
    Temporary := '';
  finally
    if H <> INVALID_HANDLE_VALUE then CloseHandle(H);
    if Temporary <> '' then DeleteFileW(PWideChar(Temporary));
  end;
end;

function FindSDK: string;
var
  Current, Parent: string;
  I: Integer;
begin
  Result := '';
  Current := ExcludeTrailingPathDelimiter(ExtractFilePath(NativeParamStr(0)));
  for I := 0 to 10 do
  begin
    if DirectoryExists(IncludeTrailingPathDelimiter(Current) + 'crosspascal-tvm') then
      Exit(Current);
    Parent := ExtractFileDir(Current);
    if SameText(Parent, Current) then Break;
    Current := Parent;
  end;
end;

{ Wide kernel32 imports: Unicode (CJK, emoji) paths and environment values never
  pass through an ANSI code page. Own declarations avoid FPC/Delphi signature drift. }
function LcGetFileAttributesW(Name: PWideChar): Cardinal; stdcall;
  external 'kernel32.dll' name 'GetFileAttributesW';
function LcCreateDirectoryW(Name: PWideChar; Security: Pointer): LongBool; stdcall;
  external 'kernel32.dll' name 'CreateDirectoryW';
function LcGetFullPathNameW(Name: PWideChar; Chars: Cardinal; Buffer: PWideChar;
  FilePart: Pointer): Cardinal; stdcall; external 'kernel32.dll' name 'GetFullPathNameW';
function LcGetEnvironmentVariableW(Name, Buffer: PWideChar; Size: Cardinal): Cardinal; stdcall;
  external 'kernel32.dll' name 'GetEnvironmentVariableW';
function LcGetLastError: Cardinal; stdcall; external 'kernel32.dll' name 'GetLastError';
{ Monotonic milliseconds (Vista+); no 49.7-day wrap, unaffected by clock changes. }
function LcGetTickCount64: UInt64; stdcall; external 'kernel32.dll' name 'GetTickCount64';

const
  LcNoAttributes = Cardinal($FFFFFFFF);
  LcDirectoryAttribute = Cardinal($10);
  LiveAnswerLimit = 200000;   { characters kept in the Answer view; history keeps all }
  LiveSourceKeys: array[TLanguageChatSource] of string = ('files', 'journal', 'rtsp',
    'device', 'desktop');
  LiveSourceNames: array[TLanguageChatSource] of string = ('files', 'recording journal',
    'RTSP stream', 'camera or microphone', 'desktop');
  LiveSourcePlaceholders: array[TLanguageChatSource] of string = ('Not used for Files',
    'Path of a recording journal (events.jsonl)', 'rtsp://camera-address:554/stream',
    'video=Camera name:audio=Microphone name', 'desktop or title=Window title');
  LiveSourceHints: array[TLanguageChatSource] of string = (
    'Files mode sends the attachment list. Choose a live source to type its input here.',
    'Journal written by an earlier recording. Keep the same state folder to resume its job.',
    'RTSP address of the stream. It is used only to connect and is never saved in reports.',
    'DirectShow device as video=NAME, audio=NAME or video=NAME:audio=NAME, using the names ' +
    'shown in Windows camera and sound settings. Never saved in reports.',
    'desktop records all screens; title=Window title records one window.');
  LiveSourceStatus: array[TLanguageChatSource] of string = (
    'Files: attachments are sent in list order before the message.',
    'Recording journal: analyzed window by window with the state and history folders from Settings.',
    'RTSP stream: recorded into the capture folder from Settings and analyzed window by window.',
    'Camera or microphone: recorded into the capture folder from Settings and analyzed window by window.',
    'Desktop video: the screen is recorded into the capture folder and analyzed as video windows.');
  LiveSourceMissing: array[TLanguageChatSource] of string = ('',
    'Choose an existing recording journal (events.jsonl) as the source.',
    'Enter the RTSP address of the stream.',
    'Enter the camera or microphone device, for example video=NAME or audio=NAME.',
    'Enter desktop, or title= followed by a window title.');
  LiveRouteNames: array[TLanguageLiveRoute] of string = ('audio', 'video', 'video + audio');

function PathAttributes(const Path: string): Cardinal;
begin
  if (Path = '') or (Pos(#0, Path) <> 0) then Exit(LcNoAttributes);
  Result := LcGetFileAttributesW(PWideChar(Path));
end;

function WideDirectoryExists(const Path: string): Boolean;
var
  Attributes: Cardinal;
begin
  Attributes := PathAttributes(Path);
  Result := (Attributes <> LcNoAttributes) and ((Attributes and LcDirectoryAttribute) <> 0);
end;

function WideFileExists(const Path: string): Boolean;
var
  Attributes: Cardinal;
begin
  Attributes := PathAttributes(Path);
  Result := (Attributes <> LcNoAttributes) and ((Attributes and LcDirectoryAttribute) = 0);
end;

{ Absolute form without a trailing separator (except a drive root); '' on failure. }
function FullFolder(const Path: string): string;
var
  N, M: Cardinal;
begin
  Result := '';
  if (Path = '') or (Pos(#0, Path) <> 0) then Exit;
  N := LcGetFullPathNameW(PWideChar(Path), 0, nil, nil);
  if N = 0 then Exit;
  SetLength(Result, N);
  M := LcGetFullPathNameW(PWideChar(Path), N, PWideChar(Result), nil);
  if (M = 0) or (M >= N) then Exit('');
  SetLength(Result, M);
  if (Length(Result) > 3) and (Result[Length(Result)] = '\') then
    SetLength(Result, Length(Result) - 1);
end;

function EnvironmentText(const Name: string): string;
var
  N, M: Cardinal;
begin
  Result := '';
  N := LcGetEnvironmentVariableW(PWideChar(Name), nil, 0);
  if N = 0 then Exit;
  SetLength(Result, N);
  M := LcGetEnvironmentVariableW(PWideChar(Name), PWideChar(Result), N);
  if (M = 0) or (M >= N) then Exit('');
  SetLength(Result, M);
end;

{ %LOCALAPPDATA%\CrossPascal\jobs; '' when the variable is missing. }
function DefaultWorkRoot: string;
var
  Base: string;
begin
  Base := FullFolder(EnvironmentText('LOCALAPPDATA'));
  if Base = '' then Exit('');
  Result := IncludeTrailingPathDelimiter(Base) + 'CrossPascal\jobs';
end;

{ CreateDirectoryW fails on an existing path: nothing is reused, replaced or
  deleted. Returns 0 or the Windows error code. }
function CreateFreshDirectory(const Path: string): Cardinal;
begin
  if (Path = '') or (Pos(#0, Path) <> 0) then Exit(Cardinal(123));
  if LcCreateDirectoryW(PWideChar(Path), nil) then Exit(0);
  Result := LcGetLastError;
  if Result = 0 then Result := Cardinal($FFFFFFFF);
end;

{ Capture session identity: the job-<uuid> folder holding the state folder
  (New job layout); otherwise a fresh identity for this single-use capture job. }
function JobNameOf(const StateFolder: string): string;
var
  Identifier: TGUID;
begin
  Result := ExtractFileName(ExtractFileDir(FullFolder(StateFolder)));
  if (Length(Result) = 40) and (Copy(Result, 1, 4) = 'job-') then Exit;
  if CreateGUID(Identifier) <> 0 then
    raise Exception.Create('A job identifier could not be generated.');
  Result := 'job-' + LowerCase(Copy(GUIDToString(Identifier), 2, 36));
end;

function ReadStreamIndex(const Edit: TEdit; const What: string; out Index: Integer): Boolean;
begin
  Index := 0;
  Result := Trim(Edit.Text) <> '';
  if Result and (not TryStrToInt(Trim(Edit.Text), Index) or (Index < 0)) then
    raise Exception.Create(What + ' stream index must be empty (best stream) or a whole ' +
      'number from 0.');
end;

{ Fixed producer failure summary from the job snapshot (never the input). }
function CaptureFailure(const Snapshot: string): string;
var
  Root, Source, Value: TJSONValue;
begin
  Result := '';
  Root := ParseCrossJSON(Snapshot);
  try
    if not (Root is TJSONObject) then Exit;
    Source := TJSONObject(Root).GetValue('source');
    if not (Source is TJSONObject) then Exit;
    Value := TJSONObject(Source).GetValue('capture_failure');
    if (Value is TJSONString) and not (Value is TJSONNumber) then
      Result := JSONValueText(Value);
  finally
    Root.Free;
  end;
end;

{ Saved live result: the job snapshot (identities, folders, counters, halt,
  work state; never a capture address) and the last stored window report. }
function LiveResultJSON(const Snapshot, LastReport: string): string;
var
  Root: TJSONObject;
  Value: TJSONValue;
begin
  Root := TJSONObject.Create;
  try
    Value := ParseCrossJSON(Snapshot);
    Root.AddPair('live_job', Value);
    if LastReport = '' then
      Value := TJSONNull.Create
    else
      Value := ParseCrossJSON(LastReport);
    Root.AddPair('last_window_report', Value);
    Result := Root.ToJSON;
  finally
    Root.Free;
  end;
end;

function WindowAnswer(const ReportText, Streamed: string): string;
begin
  Result := '';
  if ReportText <> '' then
    try
      Result := ParseLanguageGenerationResult(ReportText).Text;
    except
      on Exception do Result := '';
    end;
  if Result = '' then Result := Streamed;
end;

const
  AttachmentKinds: array[0..2] of TLanguageMediaKind = (lmkImage, lmkAudio, lmkVideo);
  AttachmentKindNames: array[TLanguageMediaKind] of string = ('Text', 'Image', 'Audio', 'Video', 'Document');

{ Called on the main thread before Start, so the worker owns fresh arrays.
  Attachment order is kept and the prompt is the final text part; IDs equal
  LanguageInputFromPrompt for image-only lists. }
function AttachmentInput(const Prompt: string;
  const Items: TArray<TLanguageChatAttachment>): TLanguageInput;
var
  I: Integer;
begin
  Result := Default(TLanguageInput);
  SetLength(Result.Sources, Length(Items));
  SetLength(Result.Parts, Length(Items) + 1);
  for I := 0 to High(Items) do
  begin
    Result.Sources[I].ID := LanguageMediaKindName(Items[I].Kind) + '-' + IntToStr(I);
    Result.Sources[I].URI := Items[I].Path;
    Result.Sources[I].Kind := Items[I].Kind;
    Result.Parts[I].ID := 'part-' + IntToStr(I);
    Result.Parts[I].Kind := Items[I].Kind;
    Result.Parts[I].SourceID := Result.Sources[I].ID;
  end;
  Result.Parts[Length(Items)].ID := 'text';
  Result.Parts[Length(Items)].Kind := lmkText;
  Result.Parts[Length(Items)].Text := Prompt;
end;

function CapabilityText(const Info: TLanguageCapabilities): string;
begin
  Result := Info.Architecture + ' / ' + Info.Device + ' / context ' + IntToStr(Info.ContextTokens);
  if Info.SupportsImages and Info.SupportsAudio then
    Result := Result + ' / text + images + audio'
  else if Info.SupportsImages then
    Result := Result + ' / text + images'
  else if Info.SupportsAudio then
    Result := Result + ' / text + audio'
  else
    Result := Result + ' / text only';
end;

{ m:ss below one hour, then h:mm:ss. Time passed only; no estimate. }
function ElapsedText(const Seconds: Int64): string;
begin
  if Seconds >= 3600 then
    Result := Format('%d:%.2d:%.2d', [Seconds div 3600, (Seconds div 60) mod 60, Seconds mod 60])
  else
    Result := Format('%d:%.2d', [Seconds div 60, Seconds mod 60]);
end;

constructor TLanguageWorker.Create(const Form: TLanguageChatForm; const Action: TModelAction);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FForm := Form;
  FAction := Action;
  FBundle := FolderFromUI(Form.FBundle.Text);
  FRuntime := FolderFromUI(Form.FRuntime.Text);
  FPrompt := FromUI(Form.FPrompt.Text);
  if Action = maGenerate then
  begin
    FOptions := Form.ReadOptions;
    FLive := Form.CurrentSource <> lcsFiles;
    if FLive then
    begin
      { Fresh strings and options array; the capture input is opaque and
        lives only in this config. }
      FLiveConfig := Form.ReadLiveConfig(FLiveMax);
      FLiveCapture := FLiveConfig.OwnCapture;
      FLiveSource := LiveSourceNames[Form.CurrentSource];
    end
    else begin
      FAllowVisualOnlyVideo := Form.FAllowVisualOnlyVideo.Checked;
      { An empty list keeps the established text-only call (see Execute). }
      if Length(Form.FAttachments) > 0 then
        FInput := AttachmentInput(FPrompt, Form.FAttachments);
    end;
  end
  else
    FOptions := DefaultLanguageOptions;
end;

procedure TLanguageWorker.ShowStatus;
begin
  { Synchronized: the UI thread keeps the real status and adds elapsed time. }
  FForm.SetWorkStatus(FStatus);
end;

procedure TLanguageWorker.ShowText;
begin
  FForm.FOutput.Text := ToUI(FText);
  FForm.FOutput.SelStart := Length(FForm.FOutput.Text);
end;

procedure TLanguageWorker.ReportStatus(const Value: string);
begin
  FStatus := Value;
  Synchronize(ShowStatus);
end;

procedure TLanguageWorker.ReportText(const Value: string);
begin
  FText := Value;
  Synchronize(ShowText);
end;

function TLanguageWorker.Stopping: Boolean;
begin
  Result := Terminated;
end;

procedure TLanguageWorker.RequestFinish;
begin
  InterlockedExchange(FFinishFlag, 1);
end;

function TLanguageWorker.FinishWanted: Boolean;
begin
  Result := InterlockedCompareExchange(FFinishFlag, 0, 0) <> 0;
end;

function TLanguageWorker.LivePrefix: string;
begin
  Result := FLiveText;
  if Result <> '' then Result := Result + sLineBreak + sLineBreak;
end;

function TLanguageWorker.LiveHeader(const Number: Integer; const Sequence: Int64): string;
begin
  Result := 'Window ' + IntToStr(Number) + ' - ' + LiveRouteNames[FLiveConfig.Route] +
    ' from ' + FLiveSource;
  if Sequence >= 0 then Result := Result + ' (sequence ' + IntToStr(Sequence) + ')';
  Result := Result + sLineBreak;
end;

{ Model.OnText: cumulative text of the current window after this run's
  finished windows. }
procedure TLanguageWorker.ReportLiveText(const Value: string);
begin
  FLiveStream := Value;
  ReportText(LivePrefix + LiveHeader(FLiveWindows + 1, -1) + Value);
end;

{ Bounded Answer view: whole old windows are dropped from the view only;
  every result stays in the history folder. }
procedure TLanguageWorker.PublishLiveText;
var
  Tail: string;
  Cut: Integer;
begin
  if Length(FLiveText) > LiveAnswerLimit then
  begin
    Tail := Copy(FLiveText, Length(FLiveText) - LiveAnswerLimit div 2 + 1, MaxInt);
    Cut := Pos(sLineBreak + sLineBreak + 'Window ', Tail);
    if Cut > 0 then
      FLiveText := '(Earlier windows are not shown here; all results are in the history ' +
        'folder.)' + sLineBreak + sLineBreak + Copy(Tail, Cut + 2 * Length(sLineBreak), MaxInt);
  end;
  ReportText(FLiveText);
end;

procedure TLanguageWorker.AppendLiveNote(const Text: string);
begin
  FLiveText := LivePrefix + Text;
  PublishLiveText;
end;

procedure TLanguageWorker.AddLiveWindow(const Step: TLanguageLiveStep);
var
  Block, Note: string;
begin
  if not Step.HasStaged and ((Step.Kind <> llsStopped) or (FLiveStream = '')) then
  begin
    FLiveStream := '';
    Exit;
  end;
  Inc(FLiveWindows);
  Note := '';
  if Step.HasStaged then
  begin
    FLastWindowReport := Step.ReportText;
    Block := LiveHeader(FLiveWindows, Step.Sequence) + WindowAnswer(Step.ReportText, FLiveStream);
    if Step.Kind = llsIncomplete then
      Note := '[Not accepted: ' + GenerationSummary(Step.ReportText) +
        ' Kept in history; analyzed again when the job resumes.]'
    else if Step.Kind = llsStopped then
      Note := '[Stored in history but not accepted because Stop was pressed; analyzed again ' +
        'when the job resumes.]';
  end
  else begin
    Block := LiveHeader(FLiveWindows, -1) + FLiveStream;
    Note := '[Stopped before this window was stored; analyzed again when the job resumes.]';
  end;
  if Note <> '' then Block := Block + sLineBreak + Note;
  FLiveText := LivePrefix + Block;
  FLiveStream := '';
  PublishLiveText;
end;

function TLanguageWorker.LiveOutcome(const Job: TLanguageLiveJob; const Snapshot: string;
  const LimitReached: Boolean): string;
var
  Halt, Count, Failure: string;
begin
  Halt := Job.HaltReason;
  Count := IntToStr(Job.Acknowledged) + ' window(s) accepted in this run.';
  if Halt = 'run_ended' then
    Result := 'Input drained: every queued window was processed. ' + Count +
      ' Each answer describes its own window.'
  else if Halt = 'producer_lost_drained' then
    Result := 'The recorder was lost; the windows it recorded were processed. ' + Count
  else if Halt = 'stop_requested' then
    Result := 'Stopped. ' + Count + ' State and history are kept.'
  else if Halt = 'incomplete_generation' then
    Result := 'Paused: the last window has no complete answer. ' +
      GenerationSummary(FLastWindowReport) + ' ' + Count + ' State and history are kept.'
  else if LimitReached then
    Result := 'Paused at the window limit. ' + Count + ' State and history are kept.'
  else
    Result := 'Live job ended. ' + Count;
  if (Halt = 'run_ended') or (Halt = 'producer_lost_drained') then
  begin
    if Job.CaptureMode then
      Result := Result + ' Click New job folders before the next recording.';
  end
  else if Job.CaptureMode then
    Result := Result + ' To continue, choose Recording journal with the journal shown in the ' +
      'answer, keep the state and history folders, and check Journal is final.'
  else
    Result := Result + ' Click Start with the same journal and folders to continue.';
  if Job.CaptureMode then
  begin
    Failure := CaptureFailure(Snapshot);
    if Failure <> '' then Result := 'Recorder error: ' + Failure + '. ' + Result;
  end;
end;

{ One native live job on this worker thread. It borrows the loaded model and
  this worker's stop callback and is freed here, before Execute clears the
  model callbacks. Each Step makes at most one model call. }
procedure TLanguageWorker.RunLive;
var
  Config: TLanguageLiveJobConfig;
  Job: TLanguageLiveJob;
  Step: TLanguageLiveStep;
  Snapshot: string;
  FinishSent, LimitReached: Boolean;
begin
  if (FLiveConfig.Route <> llrVideo) and not FForm.FModel.Capabilities.SupportsAudio then
    raise Exception.Create('The loaded model has no native audio input, so the Audio and ' +
      'Video + audio routes are not available; audio is never transcribed by another model. ' +
      'Choose the Video route or a model with native audio.');
  Config := FLiveConfig;
  Config.Model := FForm.FModel;
  Config.ModelFolder := FBundle;          { exactly what Model.Load received }
  Config.SDKFolder := FRuntime;
  Config.Options := FOptions;
  Config.ShouldStop := Stopping;          { the same callback as Model.ShouldStop }
  if Config.OwnCapture then
    Config.Capture.ShouldFinish := FinishWanted; { atomic query; recorder never waits for Step }
  if Config.OwnCapture then
    ReportStatus('Checking the job, then starting the recorder...')
  else
    ReportStatus('Checking the job and opening the recording journal...');
  Job := TLanguageLiveJob.Create(Config);
  try
    if Job.CaptureMode then
      ReportStatus('Recording and analyzing. Finish ends the recording; Stop cancels.')
    else if Job.ResumedExistingJob then
      ReportStatus('Resuming the job from its saved state...')
    else
      ReportStatus('Analyzing the recording journal...');
    FinishSent := False;
    LimitReached := False;
    repeat
      if Job.CaptureMode and not FinishSent and FinishWanted then
      begin
        Job.RequestFinish;
        FinishSent := True;
        ReportStatus('Finishing the recording. Windows already recorded are still analyzed.');
      end;
      Step := Job.Step;
      if Step.Kind = llsPending then
      begin
        Sleep(2);
        Continue;
      end;
      AddLiveWindow(Step);
      if Step.Kind = llsAcknowledged then
        ReportStatus('Window ' + IntToStr(FLiveWindows) + ' accepted. Waiting for the next window...');
      LimitReached := (FLiveMax > 0) and (Job.Acknowledged >= FLiveMax);
    until Job.Terminal or LimitReached;
    Job.Stop; { joins our recorder before its final snapshot; no ACK or synthetic EOS }
    Snapshot := Job.SnapshotJSON;
    FLiveStatus := LiveOutcome(Job, Snapshot, LimitReached);
    if Job.CaptureMode then AppendLiveNote('Recording journal: ' + Job.JournalPath);
    FReport := LiveResultJSON(Snapshot, FLastWindowReport);
  finally
    Job.Free;                             { stops/joins an owned recorder; model stays loaded }
  end;
end;

procedure TLanguageWorker.Execute;
var
  VideoConfig: TQwenVideoFileConfig;
begin
  FForm.FModel.OnStatus := ReportStatus;
  if FLive then
    FForm.FModel.OnText := ReportLiveText
  else
    FForm.FModel.OnText := ReportText;
  FForm.FModel.ShouldStop := Stopping;
  try
    try
      if FAction = maUnload then
        FForm.FModel.Unload
      else begin
        if not FForm.FModel.Loaded or (FBundle <> FForm.FLoadedBundle) or
          (FRuntime <> FForm.FLoadedRuntime) then FForm.FModel.Load(FBundle, FRuntime);
        if (FAction = maGenerate) and not Terminated and FLive then
          RunLive
        else if (FAction = maGenerate) and not Terminated then
        begin
          VideoConfig := FForm.FModel.VideoSourceConfig;
          VideoConfig.VisualOnlyRequested := FAllowVisualOnlyVideo and
            not FForm.FModel.Capabilities.SupportsAudio;
          FForm.FModel.VideoSourceConfig := VideoConfig;
          if Length(FInput.Parts) = 0 then
            FReport := FForm.FModel.Generate(FPrompt, FOptions, [])
          else
            FReport := FForm.FModel.Generate(FInput, FOptions);
        end;
      end;
    except
      on E: ELanguageLiveJob do FError := E.ClassName + ': ' + E.UnicodeMessage;
      on E: ELanguageLiveConsumer do FError := E.ClassName + ': ' + E.UnicodeMessage;
      on E: Exception do FError := E.ClassName + ': ' + E.Message;
    end;
  finally
    try
      FForm.FModel.OnStatus := nil;
      FForm.FModel.OnText := nil;
      FForm.FModel.ShouldStop := nil;
    finally
      if not FinishTVMThread(FError) then FReport := '';
    end;
  end;
end;

procedure TLanguageChatForm.FitOnScreen(Sender: TObject);
var
  Area: TRect;
  AvailableWidth, AvailableHeight: Integer;
begin
  Area := Monitor.WorkareaRect;
  AvailableWidth := Area.Right - Area.Left;
  AvailableHeight := Area.Bottom - Area.Top;
  if Constraints.MinWidth > AvailableWidth then Constraints.MinWidth := AvailableWidth;
  if Constraints.MinHeight > AvailableHeight then Constraints.MinHeight := AvailableHeight;
  if Width > AvailableWidth then Width := AvailableWidth;
  if Height > AvailableHeight then Height := AvailableHeight;
  if Left + Width > Area.Right then Left := Area.Right - Width;
  if Top + Height > Area.Bottom then Top := Area.Bottom - Height;
  if Left < Area.Left then Left := Area.Left;
  if Top < Area.Top then Top := Area.Top;
end;

constructor TLanguageChatForm.Create(AOwner: TComponent);
var
  Header, ModelRow, Actions, Composer, Attachments, PromptPanel: TPanel;
  AnswerPanel, SettingsBody, Footer, Row, Field: TPanel;
  SourceRow, SourceCell: TPanel;
  Heading: TLabel;
  SettingsY: Integer;
  PreparedImage: string;

  function Panel(Parent: TWinControl; Alignment: TAlign; Size: Integer): TPanel;
  begin
    Result := TPanel.Create(Self);
    Result.BevelOuter := bvNone;
    Result.Caption := '';
    if Alignment = alTop then Result.Top := 30000;
    if Alignment = alLeft then Result.Left := 30000;
    if Alignment in [alTop, alBottom] then Result.Height := Size;
    if Alignment in [alLeft, alRight] then Result.Width := Size;
    Result.Align := Alignment;
    Result.Parent := Parent;
  end;

  function LabelOn(Parent: TWinControl; const Text: string; Alignment: TAlign): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := Parent;
    Result.AutoSize := False;
    Result.Align := Alignment;
    Result.Height := 24;
    Result.Caption := ToUI(Text);
    Result.Layout := tlCenter;
  end;

  function ButtonOn(Parent: TWinControl; const Text: string; Width: Integer; Alignment: TAlign;
    Handler: TNotifyEvent): TButton;
  var
    Cell: TPanel;
  begin
    Cell := Panel(Parent, Alignment, Width);
    Cell.BorderWidth := 2;
    Cell.TabStop := False;
    Result := TButton.Create(Self);
    Result.Parent := Cell;
    Result.Align := alClient;
    Result.TabOrder := 0;
    Result.Caption := ToUI(Text);
    Result.OnClick := Handler;
  end;

  function SettingRow(const Text: string; Height: Integer): TPanel;
  var
    Cell: TPanel;
  begin
    Cell := Panel(SettingsBody, alTop, Height + 12);
    Cell.Top := SettingsY;
    Result := Panel(Cell, alTop, Height);
    if Text <> '' then LabelOn(Result, Text, alTop);
    Inc(SettingsY, Height + 12);
  end;

  function SettingEdit(const Text, Value: string): TEdit;
  var
    Field: TPanel;
  begin
    Field := SettingRow(Text, 52);
    Result := TEdit.Create(Self);
    Result.Parent := Field;
    Result.Align := alClient;
    Result.Text := ToUI(Value);
  end;

  function SettingCombo(const Text, Items: string): TComboBox;
  var
    Field: TPanel;
  begin
    Field := SettingRow(Text, 52);
    Result := TComboBox.Create(Self);
    Result.Parent := Field;
    Result.Align := alClient;
    Result.Style := csDropDownList;
    Result.Items.Text := ToUI(Items);
    Result.ItemIndex := 0;
  end;

  function SettingCheck(const Text, Tip: string): TCheckBox;
  begin
    Result := TCheckBox.Create(Self);
    Result.Parent := SettingRow('', 32);
    Result.Align := alClient;
    Result.Caption := ToUI(Text);
    Result.ShowHint := True;
    Result.Hint := ToUI(Tip);
  end;

  { Folder edit and a compact browse button on one baseline. }
  function FolderSetting(const Text, Tip: string; Handler: TNotifyEvent;
    out Button: TButton): TEdit;
  var
    Line, Cell: TPanel;
  begin
    Line := Panel(SettingRow(Text, 56), alBottom, 32);
    Button := ButtonOn(Line, '...', 32, alRight, Handler);
    Button.ShowHint := True;
    Button.Hint := ToUI('Choose the ' + LowerCase(Text) + '.');
    Cell := Panel(Line, alClient, 0);
    Cell.BorderWidth := 2;
    Result := TEdit.Create(Self);
    Result.Parent := Cell;
    Result.AutoSize := False;
    Result.Align := alClient;
    Result.ShowHint := True;
    Result.Hint := ToUI(Tip);
    Cell.TabOrder := 0;
    Button.Parent.TabOrder := 1;
  end;

begin
  inherited CreateNew(AOwner);
  Caption := 'CrossPascal Language Chat';
  Position := poScreenCenter;
  OnShow := FitOnScreen;
  Font.Name := 'Segoe UI';
  Font.Size := 10;
  ClientWidth := 1080;
  ClientHeight := 740;
  Constraints.MinWidth := 760;
  Constraints.MinHeight := 560;
  FModel := TLanguageModel.Create;
  FContent := TScrollBox.Create(Self);
  FContent.Parent := Self;
  FContent.Align := alClient;
  FContent.BorderStyle := bsNone;
  FContent.AutoScroll := False;
  Header := Panel(FContent, alTop, 132);
  Header.BorderWidth := 12;
  Heading := LabelOn(Header, 'Model', alTop);
  Heading.Font.Style := [fsBold];
  ModelRow := Panel(Header, alTop, 36);
  ModelRow.DisableAlign;
  FUnload := ButtonOn(ModelRow, 'Unload', 86, alRight, UnloadClick);
  FLoad := ButtonOn(ModelRow, 'Load model', 110, alRight, LoadClick);
  FBundleBrowse := ButtonOn(ModelRow, 'Browse...', 92, alRight, BrowseBundle);
  Row := Panel(ModelRow, alClient, 0);
  Row.BorderWidth := 2;
  FBundle := TEdit.Create(Self);
  FBundle.Parent := Row;
  FBundle.Align := alClient;
  FBundle.AutoSize := False;
  FBundle.ShowHint := True;
  FBundle.Hint := 'Select the converted folder containing model.json.';
  FBundleBrowse.Parent.Left := 100;
  FLoad.Parent.Left := 200;
  FUnload.Parent.Left := 300;
  ModelRow.EnableAlign;
  Row := Panel(Header, alClient, 0);
  FSettingsToggle := ButtonOn(Row, 'Settings', 110, alRight, ToggleSettings);
  FCapability := LabelOn(Row, 'Choose a model to see its supported inputs.', alClient);
  FCapability.WordWrap := True;
  Footer := Panel(FContent, alBottom, 44);
  Footer.BorderWidth := 8;
  FStatus := LabelOn(Footer, 'Ready. Load a model, then enter a message.', alClient);
  FStatus.WordWrap := True;
  FAdvanced := TScrollBox.Create(Self);
  FAdvanced.Parent := FContent;
  FAdvanced.Align := alRight;
  FAdvanced.Width := 300;
  FAdvanced.BorderStyle := bsNone;
  FAdvanced.HorzScrollBar.Visible := False;
  FAdvanced.Visible := False;
  FSettings := TGroupBox.Create(Self);
  FSettings.Parent := FAdvanced;
  FSettings.Caption := 'Settings';
  FSettings.SetBounds(8, 0, 278, 964);
  FSettings.Anchors := [akLeft, akTop, akRight];
  SettingsBody := Panel(FSettings, alClient, 0);
  SettingsBody.BorderWidth := 8;
  SettingsBody.DisableAlign;
  SettingsY := 8;
  FMaxTokens := SettingEdit('New tokens (0 = automatic)', '0');
  FSampling := SettingCombo('Sampling', 'Auto' + sLineBreak + 'Sample' + sLineBreak + 'Greedy');
  FEffort := SettingCombo('Answer budget', 'Full context' + sLineBreak + 'Brief (128)' +
    sLineBreak + 'Balanced (512)' + sLineBreak + 'Detailed (1024)');
  FAnswerMode := SettingCombo('Answer mode', 'Whole source answer' + sLineBreak +
    'Complete ordered output');
  FAnswerMode.ShowHint := True;
  FAnswerMode.Hint := 'Complete ordered output retains every part for transcription, OCR or translation. ' +
    'Whole source answer combines the evidence for one response.';
  FTemperature := SettingEdit('Temperature', '0.7');
  FTopP := SettingEdit('Top P', '0.8');
  FTopK := SettingEdit('Top K', '20');
  FPenalty := SettingEdit('Repetition penalty', '1.1');
  FSeed := SettingEdit('Seed (-1 = random)', '-1');
  Row := SettingRow('', 32);
  FPlain := TCheckBox.Create(Self);
  FPlain.Parent := Row;
  FPlain.Align := alClient;
  FPlain.Caption := 'Plain completion';
  Row := SettingRow('', 32);
  FAllowVisualOnlyVideo := TCheckBox.Create(Self);
  FAllowVisualOnlyVideo.Parent := Row;
  FAllowVisualOnlyVideo.Align := alClient;
  FAllowVisualOnlyVideo.Caption := 'Allow video without soundtrack';
  FAllowVisualOnlyVideo.ShowHint := True;
  FAllowVisualOnlyVideo.Hint := 'For models without native audio only. Otherwise the video soundtrack is analyzed.';
  Row := SettingRow('Instructions', 100);
  FSystem := TMemo.Create(Self);
  FSystem.Parent := Row;
  FSystem.Align := alClient;
  FSystem.Text := 'You are a helpful assistant.';
  FSystem.ScrollBars := ssVertical;
  Row := SettingRow('Installed SDK folder', 56);
  Row := Panel(Row, alBottom, 32);
  FRuntimeBrowse := ButtonOn(Row, '...', 32, alRight, BrowseRuntime);
  Field := Panel(Row, alClient, 0);
  Field.BorderWidth := 2;
  FRuntime := TEdit.Create(Self);
  FRuntime.Parent := Field;
  FRuntime.AutoSize := False;
  FRuntime.Align := alClient;
  FRuntime.Text := ToUI(FindSDK);
  Heading := LabelOn(SettingRow('', 24), 'Live input', alClient);
  Heading.Font.Style := [fsBold];
  FWorkRoot := FolderSetting('Work folder for new jobs',
    'New job folders creates a fresh job folder inside this existing folder.',
    BrowseWorkRoot, FWorkRootBrowse);
  FWorkRoot.Text := ToUI(DefaultWorkRoot);
  Row := SettingRow('', 32);
  FNewJob := ButtonOn(Row, 'New job folders', 150, alLeft, NewJobClick);
  FNewJob.ShowHint := True;
  FNewJob.Hint := 'Create a fresh job folder with state, history and capture folders. ' +
    'Existing folders are never changed or deleted.';
  FStateFolder := FolderSetting('State folder',
    'Existing folder with the job progress. Reuse it with the same journal to resume.',
    BrowseState, FStateBrowse);
  FHistoryFolder := FolderSetting('History folder',
    'Existing folder where every window result is stored.', BrowseHistory, FHistoryBrowse);
  FCaptureFolder := FolderSetting('Capture folder',
    'Existing folder for new recordings from an RTSP stream, camera, microphone or desktop.',
    BrowseCapture, FCaptureBrowse);
  FWindowFrames := SettingEdit('Frames per video window', '8');
  FWindowFrames.ShowHint := True;
  FWindowFrames.Hint := 'Frames in each analyzed video window. It splits the input and never ' +
    'limits how much is analyzed.';
  FMaxWindows := SettingEdit('Window limit (0 = no limit)', '0');
  FMaxWindows.ShowHint := True;
  FMaxWindows.Hint := 'Pause after this many accepted windows. State and history are kept.';
  FVideoStream := SettingEdit('Video stream index (empty = best)', '');
  FAudioStream := SettingEdit('Audio stream index (empty = best)', '');
  FAudioFromVideo := SettingCheck('Audio route: source has video',
    'Analyze the audio track of a source that also carries video. The video stays in the ' +
    'recording and is not analyzed.');
  FAllowMissingAudio := SettingCheck('Allow missing audio',
    'Continue when the source has no audio. Uses the best audio stream only, so leave the ' +
    'audio stream index empty.');
  FJournalFinal := SettingCheck('Journal is final',
    'Check only when the recording that wrote this journal has ended. The job then ends ' +
    'after its last window.');
  FRecoverLost := SettingCheck('Recover after a lost recorder',
    'Analyze what a lost recorder wrote. Only for a journal that is not marked final.');
  Row := SettingRow('Device options (key=value lines)', 96);
  FDeviceOptions := TMemo.Create(Self);
  FDeviceOptions.Parent := Row;
  FDeviceOptions.Align := alClient;
  FDeviceOptions.ScrollBars := ssVertical;
  FDeviceOptions.ShowHint := True;
  FDeviceOptions.Hint := 'Optional, for Camera or microphone and Desktop video. One key=value ' +
    'per line, for example framerate=15 or video_size=1280x720.';
  FAudioFromVideo.OnClick := LiveOptionChanged;
  FAllowMissingAudio.OnClick := LiveOptionChanged;
  FSettings.Height := SettingsY + 40;
  SettingsBody.EnableAlign;
  AnswerPanel := Panel(FContent, alClient, 0);
  AnswerPanel.BorderWidth := 12;
  Composer := Panel(AnswerPanel, alBottom, 276);
  Composer.BorderWidth := 0;
  Heading := LabelOn(Composer, 'Message', alTop);
  Heading.Font.Style := [fsBold];
  Actions := Panel(Composer, alBottom, 40);
  Actions.Top := 30000;
  FStop := ButtonOn(Actions, 'Stop', 82, alRight, StopClick);
  FFinish := ButtonOn(Actions, 'Finish', 82, alRight, FinishClick);
  FFinish.ShowHint := True;
  FFinish.Hint := 'End the recording made by this job. Windows already recorded are still analyzed.';
  FRun := ButtonOn(Actions, 'Generate', 116, alRight, RunClick);
  FSave := ButtonOn(Actions, 'Save result...', 126, alLeft, SaveClick);
  Attachments := Panel(Composer, alBottom, 92);
  Attachments.Top := 20000;
  Row := Panel(Attachments, alTop, 32);
  Row.DisableAlign;
  Field := Panel(Row, alLeft, 92);
  Field.BorderWidth := 2;
  FAttachKind := TComboBox.Create(Self);
  FAttachKind.Parent := Field;
  FAttachKind.Align := alClient;
  FAttachKind.Style := csDropDownList;
  FAttachKind.Items.Text := 'Image' + sLineBreak + 'Audio' + sLineBreak + 'Video';
  FAttachKind.ItemIndex := 0;
  FAttachKind.ShowHint := True;
  FAttachKind.Hint := 'Kind of the files chosen with Attach...';
  FAttach := ButtonOn(Row, 'Attach...', 76, alLeft, AttachFiles);
  FRemove := ButtonOn(Row, 'Remove', 76, alLeft, RemoveAttachment);
  FMoveUp := ButtonOn(Row, 'Up', 76, alLeft, MoveAttachmentUp);
  FMoveDown := ButtonOn(Row, 'Down', 76, alLeft, MoveAttachmentDown);
  FAttachmentInfo := LabelOn(Row, '', alClient);
  Field.Left := 0;
  FAttach.Parent.Left := 100;
  FRemove.Parent.Left := 200;
  FMoveUp.Parent.Left := 300;
  FMoveDown.Parent.Left := 400;
  Row.EnableAlign;
  FAttachmentList := TListBox.Create(Self);
  FAttachmentList.Parent := Attachments;
  FAttachmentList.Align := alClient;
  FAttachmentList.ShowHint := True;
  FAttachmentList.OnClick := AttachmentSelected;
  { Source row: mode, explicit route and source input; advanced live fields
    are in Settings. Top keys order the bottom rows as for Actions/Attachments. }
  SourceRow := Panel(Composer, alBottom, 32);
  SourceRow.Top := 10000;
  SourceRow.DisableAlign;
  Field := Panel(SourceRow, alLeft, 184);
  Field.BorderWidth := 2;
  FSourceMode := TComboBox.Create(Self);
  FSourceMode.Parent := Field;
  FSourceMode.Align := alClient;
  FSourceMode.Style := csDropDownList;
  FSourceMode.Items.Text := ToUI('Files' + sLineBreak + 'Recording journal' + sLineBreak +
    'RTSP stream' + sLineBreak + 'Camera or microphone' + sLineBreak + 'Desktop video');
  FSourceMode.ItemIndex := 0;
  FSourceMode.ShowHint := True;
  FSourceMode.Hint := 'Input of the next request: attached files, or live input analyzed ' +
    'window by window.';
  FSourceMode.OnChange := SourceModeChanged;
  Row := Panel(SourceRow, alLeft, 128);
  Row.BorderWidth := 2;
  FLiveRoute := TComboBox.Create(Self);
  FLiveRoute.Parent := Row;
  FLiveRoute.Align := alClient;
  FLiveRoute.Style := csDropDownList;
  FLiveRoute.Items.Text := ToUI('Audio' + sLineBreak + 'Video' + sLineBreak + 'Video + audio');
  FLiveRoute.ItemIndex := Ord(llrVideo);
  FLiveRoute.ShowHint := True;
  FLiveRoute.Hint := 'What the model analyzes in each live window. Audio needs a model with ' +
    'native audio input; it is never transcribed by another model.';
  FLiveRoute.OnChange := LiveOptionChanged;
  FSourceBrowse := ButtonOn(SourceRow, '...', 32, alRight, BrowseJournal);
  FSourceBrowse.ShowHint := True;
  FSourceBrowse.Hint := 'Choose a recording journal (events.jsonl).';
  SourceCell := Panel(SourceRow, alClient, 0);
  SourceCell.BorderWidth := 2;
  FSourceInput := TEdit.Create(Self);
  FSourceInput.Parent := SourceCell;
  FSourceInput.Align := alClient;
  FSourceInput.AutoSize := False;
  FSourceInput.ShowHint := True;
  Field.Left := 0;
  Row.Left := 200;
  SourceRow.EnableAlign;
  Field.TabOrder := 0;
  Row.TabOrder := 1;
  SourceCell.TabOrder := 2;
  FSourceBrowse.Parent.TabOrder := 3;
  FSourceTexts[lcsDesktop] := 'desktop';
  PromptPanel := Panel(Composer, alClient, 0);
  PromptPanel.BorderWidth := 0;
  FPrompt := TMemo.Create(Self);
  FPrompt.Parent := PromptPanel;
  FPrompt.Align := alClient;
  FPrompt.Text := 'Say hello in English.';
  FPrompt.ScrollBars := ssVertical;
  Heading := LabelOn(AnswerPanel, 'Answer', alTop);
  Heading.Font.Style := [fsBold];
  FOutput := TMemo.Create(Self);
  FOutput.Parent := AnswerPanel;
  FOutput.Align := alClient;
  FOutput.ReadOnly := True;
  FOutput.ScrollBars := ssVertical;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 40;
  FTimer.OnTimer := Tick;
  OnCloseQuery := CheckClose;
  if HasPreparedExample then
  begin
    FBundle.Text := ToUI(PreparedPath('model'));
    FRuntime.Text := ToUI(PreparedPath('sdk', FindSDK));
    FPrompt.Text := ToUI(PreparedValue('prompt', 'Say hello in English.'));
    PreparedImage := PreparedPath('image');
    if PreparedImage <> '' then AddAttachment(lmkImage, PreparedImage);
    FStatus.Caption := 'Prepared example. Click Load model, then Generate.';
  end;
  Header.TabOrder := 0;
  FAdvanced.TabOrder := 1;
  AnswerPanel.TabOrder := 2;
  Footer.TabOrder := 3;
  ModelRow.TabOrder := 0;
  FSettingsToggle.Parent.Parent.TabOrder := 1;
  FBundle.Parent.TabOrder := 0;
  FBundleBrowse.Parent.TabOrder := 1;
  FLoad.Parent.TabOrder := 2;
  FUnload.Parent.TabOrder := 3;
  FBundle.TabOrder := 0;
  FOutput.TabOrder := 0;
  Composer.TabOrder := 1;
  PromptPanel.TabOrder := 0;
  SourceRow.TabOrder := 1;
  Attachments.TabOrder := 2;
  Actions.TabOrder := 3;
  FPrompt.TabOrder := 0;
  FAttach.Parent.Parent.TabOrder := 0;
  FAttachmentList.TabOrder := 1;
  FAttachKind.Parent.TabOrder := 0;
  FAttach.Parent.TabOrder := 1;
  FRemove.Parent.TabOrder := 2;
  FMoveUp.Parent.TabOrder := 3;
  FMoveDown.Parent.TabOrder := 4;
  FSave.Parent.TabOrder := 0;
  FFinish.Parent.TabOrder := 1;
  FStop.Parent.TabOrder := 2;
  FRun.Parent.TabOrder := 3;
  FFinish.Parent.Left := 100;
  FStop.Parent.Left := 200;
  FRun.Parent.Left := 300;
  FRuntime.Parent.TabOrder := 0;
  FRuntime.TabOrder := 0;
  FRuntimeBrowse.Parent.TabOrder := 1;
  ShowAttachments(0);
  ShowSourceMode;
  RefreshControls;
end;

procedure TLanguageChatForm.ToggleSettings(Sender: TObject);
begin
  FAdvanced.Visible := not FAdvanced.Visible;
  if FAdvanced.Visible then
    FSettingsToggle.Caption := 'Hide settings'
  else
    FSettingsToggle.Caption := 'Settings';
end;

procedure TLanguageChatForm.SetDemoTitle(const Title: string);
begin
  Caption := ToUI(Title);
end;

function TLanguageChatForm.ReadOptions: TLanguageOptions;
var
  FS: TFormatSettings;
begin
  Result := DefaultLanguageOptions;
  FS := JSONInvariantFormat;
  if not TryStrToInt64(FMaxTokens.Text, Result.MaxNewTokens) then
    raise Exception.Create('New tokens must be an integer; 0 means automatic.');
  Result.Sampling := TQwenSamplingMode(FSampling.ItemIndex);
  Result.Effort := TQwenAnswerEffort(FEffort.ItemIndex);
  Result.AnswerMode := TLanguageAnswerMode(FAnswerMode.ItemIndex);
  if not TryStrToFloat(FTemperature.Text, Result.Temperature, FS) then
    raise Exception.Create('Invalid temperature. Use a decimal point.');
  if not TryStrToFloat(FTopP.Text, Result.TopP, FS) then raise Exception.Create('Invalid Top P.');
  if not TryStrToInt(FTopK.Text, Result.TopK) then raise Exception.Create('Invalid Top K.');
  if not TryStrToFloat(FPenalty.Text, Result.RepetitionPenalty, FS) then
    raise Exception.Create('Invalid repetition penalty.');
  if not TryStrToInt64(FSeed.Text, Result.Seed) then raise Exception.Create('Invalid seed.');
  Result.SystemPrompt := FromUI(FSystem.Text);
  Result.PlainCompletion := FPlain.Checked;
  ValidateQwenGenerationOptions(Result);
end;

procedure TLanguageChatForm.BrowseBundle(Sender: TObject);
var
  Path: string;
  Info: TLanguageCapabilities;
begin
  Path := FolderFromUI(FBundle.Text);
  if not ChooseFolder('Select a converted model bundle', Path, Self) then Exit;
  FBundle.Text := ToUI(Path);
  try
    Info := TLanguageModel.Inspect(Path);
    if Info.SupportsImages or Info.SupportsAudio then
      FCapability.Caption := ToUI(CapabilityText(Info))
    else
      FCapability.Caption := ToUI(CapabilityText(Info) + '. ' + Info.ImageExplanation);
  except
    on E: Exception do FCapability.Caption := ToUI(E.Message);
  end;
end;

procedure TLanguageChatForm.BrowseRuntime(Sender: TObject);
var
  Path: string;
begin
  Path := FolderFromUI(FRuntime.Text);
  if ChooseFolder('Select the installed SDK root', Path, Self) then FRuntime.Text := ToUI(Path);
end;

procedure TLanguageChatForm.AddAttachment(const Kind: TLanguageMediaKind; const Path: string);
var
  N: Integer;
begin
  N := Length(FAttachments);
  SetLength(FAttachments, N + 1);
  FAttachments[N].Kind := Kind;
  FAttachments[N].Path := Path;
end;

procedure TLanguageChatForm.ShowAttachments(Selected: Integer);
var
  I: Integer;
begin
  FAttachmentList.Items.BeginUpdate;
  try
    FAttachmentList.Items.Clear;
    for I := 0 to High(FAttachments) do
      FAttachmentList.Items.Add(ToUI(IntToStr(I + 1) + '. ' +
        AttachmentKindNames[FAttachments[I].Kind] + ': ' + ExtractFileName(FAttachments[I].Path)));
  finally
    FAttachmentList.Items.EndUpdate;
  end;
  if Selected > High(FAttachments) then Selected := High(FAttachments);
  FAttachmentList.ItemIndex := Selected;
  AttachmentSelected(nil);
  case Length(FAttachments) of
    0: FAttachmentInfo.Caption := 'No attachments. The message is sent as text only.';
    1: FAttachmentInfo.Caption := '1 attachment, sent before the message.';
  else
    FAttachmentInfo.Caption := ToUI(IntToStr(Length(FAttachments)) +
      ' attachments, sent in list order before the message.');
  end;
end;

procedure TLanguageChatForm.AttachmentSelected(Sender: TObject);
var
  I: Integer;
begin
  I := FAttachmentList.ItemIndex;
  if (I >= 0) and (I <= High(FAttachments)) then
    FAttachmentList.Hint := ToUI(FAttachments[I].Path)
  else
    FAttachmentList.Hint := 'Attachments are sent in this order, before the message.';
end;

function TLanguageChatForm.AttachmentCapabilities: TLanguageCapabilities;
var
  Bundle: string;
begin
  { A matching loaded session reports its actual flags; otherwise the
    manifest preview is used. Generate(Input) still performs the
    authoritative route checks. }
  Bundle := FolderFromUI(FBundle.Text);
  if FModel.Loaded and (Bundle = FLoadedBundle) and
    (FolderFromUI(FRuntime.Text) = FLoadedRuntime) then
      Result := FModel.Capabilities
  else
    Result := TLanguageModel.Inspect(Bundle);
end;

function TLanguageChatForm.AttachmentProblem(const Info: TLanguageCapabilities): string;
var
  I: Integer;
  Images, Audio, Video: Boolean;
begin
  Result := '';
  Images := False;
  Audio := False;
  Video := False;
  for I := 0 to High(FAttachments) do
    case FAttachments[I].Kind of
      lmkImage: Images := True;
      lmkAudio: Audio := True;
      lmkVideo: Video := True;
    end;
  if Images and not Info.SupportsImages then
    Result := 'This bundle does not accept images. Remove the image attachments or ' +
      'choose a bundle with image input.'
  else if Audio and not Info.SupportsAudio then
    Result := 'This bundle has no native audio input; audio is not transcribed by another ' +
      'model. Remove the audio attachments or choose a bundle with native audio.'
  else if Video and not (Info.SupportsImages and Info.SupportsOrderedInputs) then
    Result := 'This bundle has no native video input. Remove the video attachments or ' +
      'choose a bundle with ordered visual input.'
  else
    if Video and not Info.SupportsAudio and
      ((Info.Architecture = 'gemma3n') or (Info.Architecture = 'gemma4')) then
    { The Gemma ordered route encodes video frames and soundtrack together. }
        Result := 'Gemma video input includes the soundtrack and needs native audio, which ' +
          'this bundle lacks. Remove the video attachments or choose a bundle with native audio.'
    else if Video and not Info.SupportsAudio and not FAllowVisualOnlyVideo.Checked then
      Result := 'This model cannot analyze the video soundtrack. In Settings, explicitly allow video ' +
        'without soundtrack, or choose a model with native audio.';
end;

procedure TLanguageChatForm.AttachFiles(Sender: TObject);
const
  Titles: array[0..2] of string = ('Attach images', 'Attach audio', 'Attach video');
  Filters: array[0..2] of string = (
    'Images|*.png;*.jpg;*.jpeg;*.bmp|All files|*.*',
    'Audio|*.wav;*.flac;*.mp3;*.ogg;*.opus;*.m4a|All files|*.*',
    'Video|*.mp4;*.mkv;*.webm;*.mov;*.avi|All files|*.*');
var
  D: TOpenDialog;
  Choice, First, I: Integer;
  Problem: string;
begin
  Choice := FAttachKind.ItemIndex;
  if (FWorker <> nil) or (CurrentSource <> lcsFiles) or (Choice < Low(AttachmentKinds)) or
    (Choice > High(AttachmentKinds)) then
      Exit;
  D := TOpenDialog.Create(Self);
  try
    D.Title := Titles[Choice];
    D.Filter := Filters[Choice];
    D.Options := D.Options + [ofAllowMultiSelect, ofPathMustExist, ofFileMustExist];
    if not D.Execute then Exit;
    First := Length(FAttachments);
    if D.Files.Count = 0 then
      AddAttachment(AttachmentKinds[Choice], FromUI(D.FileName))
    else
      for I := 0 to D.Files.Count - 1 do
        AddAttachment(AttachmentKinds[Choice], FromUI(D.Files[I]));
    ShowAttachments(First);
    FStatus.Caption := ToUI(IntToStr(Length(FAttachments) - First) +
      ' file(s) added in the order returned by the dialog. Use Up and Down to reorder.');
    if Trim(FBundle.Text) <> '' then
      try
        Problem := AttachmentProblem(AttachmentCapabilities);
        if Problem <> '' then FStatus.Caption := ToUI(Problem);
      except
        on E: Exception do FStatus.Caption := ToUI(E.Message);
      end;
    RefreshControls;
  finally
    D.Free;
  end;
end;

procedure TLanguageChatForm.RemoveAttachment(Sender: TObject);
var
  I, J: Integer;
begin
  if FWorker <> nil then Exit;
  I := FAttachmentList.ItemIndex;
  if (I < 0) or (I > High(FAttachments)) then
  begin
    FStatus.Caption := 'Select an attachment to remove.';
    Exit;
  end;
  for J := I to High(FAttachments) - 1 do FAttachments[J] := FAttachments[J + 1];
  SetLength(FAttachments, Length(FAttachments) - 1);
  ShowAttachments(I);
  if Length(FAttachments) = 0 then
    FStatus.Caption := 'Attachments removed. The next request will contain text only.'
  else
    FStatus.Caption := 'Attachment removed. The order of the others is unchanged.';
  RefreshControls;
end;

procedure TLanguageChatForm.MoveAttachment(const Delta: Integer);
var
  I: Integer;
  Item: TLanguageChatAttachment;
begin
  if FWorker <> nil then Exit;
  I := FAttachmentList.ItemIndex;
  if (I < 0) or (I > High(FAttachments)) then
  begin
    FStatus.Caption := 'Select an attachment to move.';
    Exit;
  end;
  if (I + Delta < 0) or (I + Delta > High(FAttachments)) then Exit;
  Item := FAttachments[I];
  FAttachments[I] := FAttachments[I + Delta];
  FAttachments[I + Delta] := Item;
  ShowAttachments(I + Delta);
end;

procedure TLanguageChatForm.MoveAttachmentUp(Sender: TObject);
begin
  MoveAttachment(-1);
end;

procedure TLanguageChatForm.MoveAttachmentDown(Sender: TObject);
begin
  MoveAttachment(1);
end;

function TLanguageChatForm.CurrentSource: TLanguageChatSource;
var
  I: Integer;
begin
  I := FSourceMode.ItemIndex;
  if (I < 0) or (I > Ord(High(TLanguageChatSource))) then
    Result := lcsFiles
  else
    Result := TLanguageChatSource(I);
end;

function TLanguageChatForm.CurrentRoute: TLanguageLiveRoute;
var
  I: Integer;
begin
  I := FLiveRoute.ItemIndex;
  if CurrentSource = lcsDesktop then
    Result := llrVideo                          { a screen recording is video only }
  else if (I < 0) or (I > Ord(High(TLanguageLiveRoute))) then
    Result := llrVideo
  else
    Result := TLanguageLiveRoute(I);
end;

{ UI thread, before the worker exists. Flags and paths are checked here and
  again by TLanguageLiveJob.Create before any producer starts. The capture
  input is opaque (FromUI only, never FolderFromUI) and never in a message. }
function TLanguageChatForm.ReadLiveConfig(out MaxWindows: Int64): TLanguageLiveJobConfig;
var
  Mode: TLanguageChatSource;
  Index, I, Count: Integer;
  Text, SDK, Prefix: string;
  Options: TArray<string>;
begin
  Mode := CurrentSource;
  if Mode = lcsFiles then raise Exception.Create('Choose a live source first.');
  Result := DefaultLanguageLiveJobConfig;
  Result.SourceExecution := 'auto';
  Result.Route := CurrentRoute;
  Text := FromUI(FPrompt.Text);
  if Trim(Text) <> '' then Result.Prompt := Text;     { empty: the route's window prompt }
  Result.StateDirectory := FolderFromUI(FStateFolder.Text);
  Result.HistoryDirectory := FolderFromUI(FHistoryFolder.Text);
  if not WideDirectoryExists(Result.StateDirectory) or
    not WideDirectoryExists(Result.HistoryDirectory) then
      raise Exception.Create('Live input needs existing state and history folders. In ' +
        'Settings, choose them or click New job folders.');
  if not TryStrToInt64(Trim(FMaxWindows.Text), MaxWindows) or (MaxWindows < 0) then
    raise Exception.Create('Window limit must be 0 (no limit) or a positive whole number.');
  if Result.Route <> llrAudio then
  begin
    if not TryStrToInt(Trim(FWindowFrames.Text), Index) or (Index <= 0) then
      raise Exception.Create('Frames per video window must be a positive whole number ' +
        '(default 8).');
    Result.FramesPerWindow := Index;
    Result.Selection.HasVideoStream := ReadStreamIndex(FVideoStream, 'Video', Index);
    Result.Selection.VideoStreamIndex := Index;
  end;
  case Result.Route of
    llrAV:
      begin
        Result.AllowMissingAudio := FAllowMissingAudio.Checked;
        Result.Selection.HasAudioStream := ReadStreamIndex(FAudioStream, 'Audio', Index);
        Result.Selection.AudioStreamIndex := Index;
        if Result.AllowMissingAudio and Result.Selection.HasAudioStream then
          raise Exception.Create('Allow missing audio uses the best audio stream. Clear the ' +
            'audio stream index or uncheck Allow missing audio.');
      end;
    llrAudio:
      begin
        Result.AudioKindAV := FAudioFromVideo.Checked;
        Result.AllowMissingAudio := Result.AudioKindAV and FAllowMissingAudio.Checked;
      end;
  end;
  if Mode = lcsJournal then
  begin
    Result.JournalPath := FolderFromUI(FSourceInput.Text);
    if not WideFileExists(Result.JournalPath) then
      raise Exception.Create(LiveSourceMissing[Mode]);
    Result.JournalFinal := FJournalFinal.Checked;
    Result.RecoverProducerLost := FRecoverLost.Checked;
    if Result.JournalFinal and Result.RecoverProducerLost then
      raise Exception.Create('Recover after a lost recorder needs Journal is final unchecked.');
    Exit;
  end;
  Result.OwnCapture := True;                          { journal flags stay False }
  Result.Capture.Directory := FolderFromUI(FCaptureFolder.Text);
  if not WideDirectoryExists(Result.Capture.Directory) then
    raise Exception.Create('Recording needs an existing capture folder. In Settings, choose ' +
      'it or click New job folders.');
  SDK := FolderFromUI(FRuntime.Text);
  Result.Capture.Executable := IncludeTrailingPathDelimiter(SDK) +
    'crosspascal-media\windows-x64\crosspascal_media_decode.exe';
  if (SDK = '') or not WideFileExists(Result.Capture.Executable) then
    raise Exception.Create('The SDK media tool crosspascal-media\windows-x64\' +
      'crosspascal_media_decode.exe was not found in the installed SDK folder.');
  Result.Capture.Input := FromUI(FSourceInput.Text);  { opaque: no trim, no slash change }
  if Trim(Result.Capture.Input) = '' then
    raise Exception.Create(LiveSourceMissing[Mode]);
  Result.Capture.SessionID := JobNameOf(Result.StateDirectory);
  Result.Capture.SourceID := Result.Capture.SessionID + '-' + LiveSourceKeys[Mode];
  if Mode = lcsRTSP then
  begin
    Prefix := LowerCase(Copy(Result.Capture.Input, 1, 8));
    if (Copy(Prefix, 1, 7) <> 'rtsp://') and (Prefix <> 'rtsps://') then
      raise Exception.Create('Enter an RTSP address that starts with rtsp://.');
    Result.Capture.InputNetwork := True;              { default transport/timeout/reconnect }
    Exit;
  end;
  if Mode = lcsDesktop then
    Result.Capture.InputDevice := 'gdigrab'
  else begin
    Result.Capture.InputDevice := 'dshow';
    Prefix := LowerCase(Copy(Result.Capture.Input, 1, 6));
    if (Prefix <> 'video=') and (Prefix <> 'audio=') then
      raise Exception.Create(LiveSourceMissing[Mode]);
  end;
  Count := 0;
  SetLength(Options, FDeviceOptions.Lines.Count);
  for I := 0 to FDeviceOptions.Lines.Count - 1 do
  begin
    Text := Trim(FromUI(FDeviceOptions.Lines[I]));
    if Text = '' then Continue;
    if Pos('=', Text) <= 1 then
      raise Exception.Create('Each device option must be key=value with a nonempty key.');
    Options[Count] := Text;
    Inc(Count);
  end;
  SetLength(Options, Count);
  Result.Capture.InputOptions := Options;
end;

function TLanguageChatForm.LiveProblem(const Info: TLanguageCapabilities): string;
var
  Route: TLanguageLiveRoute;
begin
  Result := '';
  Route := CurrentRoute;
  if (Route <> llrVideo) and not Info.SupportsAudio then
    Result := 'This model has no native audio input, and audio is never transcribed by ' +
      'another model. Choose the Video route or a model with native audio.'
  else if (Route <> llrAudio) and not (Info.SupportsImages and Info.SupportsOrderedInputs) then
    Result := 'This model has no native video input. Choose the Audio route or a model with ' +
      'ordered visual input.';
end;

procedure TLanguageChatForm.ShowSourceMode;
var
  Mode: TLanguageChatSource;
begin
  Mode := CurrentSource;
  if Mode = lcsDesktop then FLiveRoute.ItemIndex := Ord(llrVideo);
  FSourceInput.Hint := ToUI(LiveSourceHints[Mode]);
  FSourceInput.TextHint := ToUI(LiveSourcePlaceholders[Mode]);
  if Mode = lcsFiles then
    ShowAttachments(FAttachmentList.ItemIndex)
  else
    FAttachmentInfo.Caption := 'Kept for Files mode; not sent with live input.';
end;

procedure TLanguageChatForm.SourceModeChanged(Sender: TObject);
var
  Mode: TLanguageChatSource;
begin
  Mode := CurrentSource;
  if Mode <> FShownSource then
  begin
    FSourceTexts[FShownSource] := FromUI(FSourceInput.Text);
    FShownSource := Mode;
    FSourceInput.Text := ToUI(FSourceTexts[Mode]);
  end;
  ShowSourceMode;
  if Mode = lcsFiles then
    FStatus.Caption := ToUI(LiveSourceStatus[Mode])
  else
    FStatus.Caption := ToUI(LiveSourceStatus[Mode] + ' The message is sent with every ' +
      'window; leave it empty for the default prompt.');
  RefreshControls;
end;

procedure TLanguageChatForm.LiveOptionChanged(Sender: TObject);
begin
  RefreshControls;
end;

procedure TLanguageChatForm.BrowseJournal(Sender: TObject);
var
  D: TOpenDialog;
begin
  if (FWorker <> nil) or (CurrentSource <> lcsJournal) then Exit;
  D := TOpenDialog.Create(Self);
  try
    D.Title := 'Choose a recording journal';
    D.Filter := 'Recording journal|*.jsonl|All files|*.*';
    D.Options := D.Options + [ofPathMustExist, ofFileMustExist];
    if D.Execute then FSourceInput.Text := ToUI(FromUI(D.FileName));
  finally
    D.Free;
  end;
end;

procedure TLanguageChatForm.BrowseFolderInto(const Edit: TEdit; const Title: string);
var
  Path: string;
begin
  if FWorker <> nil then Exit;
  Path := FolderFromUI(Edit.Text);
  if ChooseFolder(Title, Path, Self) then Edit.Text := ToUI(Path);
end;

procedure TLanguageChatForm.BrowseWorkRoot(Sender: TObject);
begin
  BrowseFolderInto(FWorkRoot, 'Select the work folder for new jobs');
end;

procedure TLanguageChatForm.BrowseState(Sender: TObject);
begin
  BrowseFolderInto(FStateFolder, 'Select the job state folder');
end;

procedure TLanguageChatForm.BrowseHistory(Sender: TObject);
begin
  BrowseFolderInto(FHistoryFolder, 'Select the result history folder');
end;

procedure TLanguageChatForm.BrowseCapture(Sender: TObject);
begin
  BrowseFolderInto(FCaptureFolder, 'Select the capture folder');
end;

{ Fresh owned folders only: job-<uuid>\state, \history, \capture inside an
  existing work folder; only the default %LOCALAPPDATA%\CrossPascal\jobs is
  created on demand. Nothing existing is changed or deleted. }
procedure TLanguageChatForm.NewJobClick(Sender: TObject);
var
  Root, JobRoot: string;
  Paths: array[0..5] of string;
  Identifier: TGUID;
  Code: Cardinal;
  Count, I: Integer;
begin
  if FWorker <> nil then Exit;
  Root := FullFolder(FolderFromUI(FWorkRoot.Text));
  if Root = '' then
  begin
    FStatus.Caption := 'Choose an existing work folder for new jobs in Settings.';
    Exit;
  end;
  Count := 0;
  if not WideDirectoryExists(Root) then
  begin
    if Root <> DefaultWorkRoot then
    begin
      FStatus.Caption := 'The work folder does not exist. Choose an existing folder in Settings.';
      Exit;
    end;
    if not WideDirectoryExists(ExtractFileDir(Root)) then
    begin
      Paths[Count] := ExtractFileDir(Root);
      Inc(Count);
    end;
    Paths[Count] := Root;
    Inc(Count);
  end;
  if CreateGUID(Identifier) <> 0 then
  begin
    FStatus.Caption := 'A job identifier could not be generated.';
    Exit;
  end;
  JobRoot := IncludeTrailingPathDelimiter(Root) + 'job-' +
    LowerCase(Copy(GUIDToString(Identifier), 2, 36));
  Paths[Count] := JobRoot;
  Paths[Count + 1] := JobRoot + '\state';
  Paths[Count + 2] := JobRoot + '\history';
  Paths[Count + 3] := JobRoot + '\capture';
  Inc(Count, 4);
  for I := 0 to Count - 1 do
  begin
    Code := CreateFreshDirectory(Paths[I]);
    if Code <> 0 then
    begin
      FStatus.Caption := ToUI('Cannot create the folder ' + Paths[I] + ' (Windows error ' +
        IntToStr(Int64(Code)) + '). Existing folders were not changed.');
      Exit;
    end;
  end;
  FWorkRoot.Text := ToUI(Root);
  FStateFolder.Text := ToUI(JobRoot + '\state');
  FHistoryFolder.Text := ToUI(JobRoot + '\history');
  FCaptureFolder.Text := ToUI(JobRoot + '\capture');
  FStatus.Caption := ToUI('New job folders created in ' + JobRoot + '.');
end;

procedure TLanguageChatForm.FinishClick(Sender: TObject);
begin
  if (FWorker = nil) or not FWorker.FLiveCapture or FLiveFinishSent then Exit;
  FWorker.RequestFinish;                    { flag only; recorder observes it independently }
  FLiveFinishSent := True;
  SetWorkStatus('Finishing the recording. Windows already recorded are still analyzed.');
  RefreshControls;
end;

procedure TLanguageChatForm.StartAction(const Action: TModelAction);
var
  Problem: string;
begin
  if FWorker <> nil then Exit;
  try
    if (Action <> maUnload) and (Trim(FBundle.Text) = '') then
    begin
      FStatus.Caption := 'Choose a model bundle, then click Load model or Generate.';
      Exit;
    end;
    if (Action = maGenerate) and (CurrentSource <> lcsFiles) then
    begin
      Problem := LiveProblem(AttachmentCapabilities);
      if Problem <> '' then
      begin
        FStatus.Caption := ToUI(Problem);
        Exit;
      end;
    end
    else if (Action = maGenerate) and (Length(FAttachments) > 0) then
    begin
      Problem := AttachmentProblem(AttachmentCapabilities);
      if Problem <> '' then
      begin
        FStatus.Caption := ToUI(Problem);
        Exit;
      end;
    end;
    FWorker := TLanguageWorker.Create(Self, Action);
    FLiveFinishSent := False;
    if Action = maGenerate then
    begin
      FOutput.Clear;
      FLastJSON := '';
    end;
    FWorkStart := LcGetTickCount64;
    SetWorkStatus('Working...'); RefreshControls; FWorker.Start;
  except
    on E: Exception do
    begin
      if FWorker <> nil then
        SetWorkStatus(E.Message)          { Start failed: Tick keeps redrawing the base }
      else
        FStatus.Caption := ToUI(E.Message);
      RefreshControls;
    end;
  end;
end;

procedure TLanguageChatForm.LoadClick(Sender: TObject);
begin
  StartAction(maLoad);
end;

procedure TLanguageChatForm.UnloadClick(Sender: TObject);
begin
  StartAction(maUnload);
end;

procedure TLanguageChatForm.RunClick(Sender: TObject);
begin
  StartAction(maGenerate);
end;

procedure TLanguageChatForm.StopClick(Sender: TObject);
begin
  if FWorker <> nil then
  begin
    FWorker.Terminate;
    SetWorkStatus('Stopping at the next safe operation boundary...');
  end;
end;

procedure TLanguageChatForm.SaveClick(Sender: TObject);
var
  D: TSaveDialog;
begin
  if FLastJSON = '' then Exit;
  D := TSaveDialog.Create(Self);
  try
    D.Title := 'Save generation report';
    D.DefaultExt := 'json';
    D.Filter := 'JSON report|*.json';
    if D.Execute then
      WriteNewReport({$IFDEF FPC}UTF8Decode(D.FileName){$ELSE}D.FileName{$ENDIF}, FLastJSON);
  finally
    D.Free;
  end;
end;

procedure TLanguageChatForm.RefreshControls;
var
  Idle, Live: Boolean;
  Mode: TLanguageChatSource;
  Route: TLanguageLiveRoute;
begin
  Idle := FWorker = nil;
  Mode := CurrentSource;
  Route := CurrentRoute;
  Live := Mode <> lcsFiles;
  FBundle.Enabled := Idle;
  FRuntime.Enabled := Idle;
  FBundleBrowse.Enabled := Idle;
  FRuntimeBrowse.Enabled := Idle;
  FPrompt.Enabled := Idle;
  FSystem.Enabled := Idle;
  FSettings.Enabled := Idle;
  FLoad.Enabled := Idle;
  FUnload.Enabled := Idle and FModel.Loaded;
  FRun.Enabled := Idle;
  if Live then
    FRun.Caption := 'Start'
  else
    FRun.Caption := 'Generate';
  FStop.Enabled := not Idle;
  { Finish only ends a recording this job owns; Stop stays the cancel. }
  FFinish.Enabled := not Idle and FWorker.FLiveCapture and not FLiveFinishSent;
  FAnswerMode.Enabled := Idle;
  FSourceMode.Enabled := Idle;
  FLiveRoute.Enabled := Idle and Live and (Mode <> lcsDesktop);
  FSourceInput.Enabled := Idle and Live;
  FSourceBrowse.Enabled := Idle and (Mode = lcsJournal);
  { Attachments stay listed for Files mode and are never sent with live input. }
  FAttachKind.Enabled := Idle and not Live;
  FAllowVisualOnlyVideo.Enabled := Idle and not Live;
  FAttach.Enabled := Idle and not Live;
  FAttachmentList.Enabled := Idle and not Live;
  FRemove.Enabled := Idle and not Live and (Length(FAttachments) > 0);
  FMoveUp.Enabled := Idle and not Live and (Length(FAttachments) > 1);
  FMoveDown.Enabled := Idle and not Live and (Length(FAttachments) > 1);
  FWorkRoot.Enabled := Idle;
  FWorkRootBrowse.Enabled := Idle;
  FNewJob.Enabled := Idle;
  FStateFolder.Enabled := Idle;
  FStateBrowse.Enabled := Idle;
  FHistoryFolder.Enabled := Idle;
  FHistoryBrowse.Enabled := Idle;
  FCaptureFolder.Enabled := Idle and Live and (Mode <> lcsJournal);
  FCaptureBrowse.Enabled := FCaptureFolder.Enabled;
  FWindowFrames.Enabled := Idle and Live and (Route <> llrAudio);
  FMaxWindows.Enabled := Idle and Live;
  FVideoStream.Enabled := Idle and Live and (Route <> llrAudio);
  FAudioStream.Enabled := Idle and Live and (Route = llrAV);
  FAudioFromVideo.Enabled := Idle and Live and (Route = llrAudio);
  FAllowMissingAudio.Enabled := Idle and Live and ((Route = llrAV) or
    ((Route = llrAudio) and FAudioFromVideo.Checked));
  FJournalFinal.Enabled := Idle and (Mode = lcsJournal);
  FRecoverLost.Enabled := Idle and (Mode = lcsJournal);
  FDeviceOptions.Enabled := Idle and (Mode in [lcsDevice, lcsDesktop]);
  FSave.Enabled := Idle and (FLastJSON <> '');
end;

{ UI thread only. Base is the last real status; the suffix is rebuilt from it,
  never appended to the caption. }
procedure TLanguageChatForm.SetWorkStatus(const Base: string);
begin
  FStatusBase := Base;
  FShownSeconds := -1;
  ShowElapsed;
end;

{ Redraws only when the whole elapsed second changes. }
procedure TLanguageChatForm.ShowElapsed;
var
  Seconds: Int64;
begin
  Seconds := Int64((LcGetTickCount64 - FWorkStart) div 1000);
  if Seconds = FShownSeconds then Exit;
  FShownSeconds := Seconds;
  FStatus.Caption := ToUI(FStatusBase + ' (elapsed ' + ElapsedText(Seconds) + ')');
end;

procedure TLanguageChatForm.Tick(Sender: TObject);
var
  Info: TLanguageCapabilities;
begin
  if FWorker = nil then Exit;
  if not FWorker.Finished then
  begin
    ShowElapsed;
    Exit;
  end;
  FWorker.WaitFor;
  if FWorker.FError <> '' then
    FStatus.Caption := ToUI(FWorker.FError)
  else begin
    if FModel.Loaded then
    begin
      FLoadedBundle := FWorker.FBundle;
      FLoadedRuntime := FWorker.FRuntime;
      Info := FModel.Capabilities;
      FCapability.Caption := ToUI(CapabilityText(Info));
      if FWorker.FLive then
      begin
        if FWorker.FLiveStatus <> '' then
          FStatus.Caption := ToUI(FWorker.FLiveStatus)
        else
          FStatus.Caption := 'Model loaded. The live job was not started.';
      end
      else if FWorker.FReport <> '' then
        FStatus.Caption := ToUI(GenerationSummary(FWorker.FReport, Info.ContextTokens))
      else
        FStatus.Caption := 'Model loaded. Enter a message and click Generate.';
    end
    else
      FStatus.Caption := 'Model unloaded. Memory released.';
    if FWorker.FReport <> '' then FLastJSON := FWorker.FReport;
  end;
  FreeAndNil(FWorker);
  FLiveFinishSent := False; RefreshControls;
  if FClosing then Close;
end;

procedure TLanguageChatForm.CheckClose(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := FWorker = nil;
  if not CanClose then
  begin
    FClosing := True; StopClick(nil);
  end;
end;

destructor TLanguageChatForm.Destroy;
begin
  if FTimer <> nil then FTimer.Enabled := False;
  FModel.Free;
  inherited;
end;

end.
