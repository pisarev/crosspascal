{ ************************************************************************** }
{                                                                            }
{ LanguageRun                                                                }
{ Windows x64 console front end over TLanguageModel, the language input      }
{ codec, the result history and the tool-proposal validator. Proposed tools  }
{ are validated only, never executed. No model list; --model selects a path. }
{                                                                            }
{ Copyright (c) 2026 Yuriy Pisarev                                           }
{                                                                            }
{ ************************************************************************** }

program LanguageRun;

{$APPTYPE CONSOLE}
{$B-}
  {$IFDEF FPC}
  {$MODE DELPHIUNICODE}
  {$IF NOT DEFINED(MSWINDOWS) OR NOT DEFINED(CPUX86_64)}{$FATAL LanguageRun requires Windows x64}{$ENDIF}
  {$IFNDEF TVM_LAZY_INIT}{$FATAL LanguageRun requires the TVM_LAZY_INIT project define}{$ENDIF}
  {$ELSE}
  {$IF NOT DEFINED(MSWINDOWS) OR NOT DEFINED(CPUX64)}{$MESSAGE FATAL 'LanguageRun requires Windows x64'}{$ENDIF}
  {$IFNDEF TVM_LAZY_INIT}{$MESSAGE FATAL 'LanguageRun requires the TVM_LAZY_INIT project define'}{$ENDIF}
  {$ENDIF}

uses
  {$IFDEF FPC}SysUtils, Math, Classes{$ELSE}Winapi.Windows, System.SysUtils, System.Math,
  System.Classes{$ENDIF}, { Interlocked*; THandleStream }
  CrossPascal.WindowsArguments, CrossPascal.Json, CrossPascal.SHA256, TVM.CpuGraph,
  QwenCuda, LanguageMedia, LanguageInputCodec, LanguageGenerationResult, LanguageResultHistory,
  LanguageToolProposal, LanguageSource, LanguagePdfSegmentSource, LanguageModel,
  LanguageAudioSegmentSource, LanguageLiveCaptureSession, LanguageLiveEpochSource,
  LanguageLiveAudioAdapter, LanguageLiveVideoAdapter, LanguageLiveResultOwner, LanguageDecoderSelection,
  LanguageLiveAVAdapter, LanguageLiveConsumer, LanguageLiveProfile, LanguageAnswerMode,
  LanguageSourceMixedEvidence, LanguageTextRoles, LanguageSourceAnswer, LanguageSourceAnswerLedger,
  LanguageSourcePayload, LanguageRun.CaptureControl;

const
  Kernel32 = 'kernel32.dll';
  InvalidHandle = THandle(-1);
  InvalidAttributes = Cardinal($FFFFFFFF);
  AttrDirectory = Cardinal($10);
  ErrorFileNotFound = Cardinal(2);
  ErrorPathNotFound = Cardinal(3);
  ErrorNoMoreFiles = Cardinal(18);
  GenericRead = Cardinal($80000000);
  FileShareRead = Cardinal(1);
  OpenExisting = Cardinal(3);
  StdOutput = Cardinal($FFFFFFF5);                  { STD_OUTPUT_HANDLE (-11) }
  StdError = Cardinal($FFFFFFF4);                   { STD_ERROR_HANDLE (-12) }
  GenericWrite = Cardinal($40000000);
  CreateNew = Cardinal(1);
  AttrNormal = Cardinal($80);
  MoveWriteThrough = Cardinal(8);                   { never MOVEFILE_REPLACE_EXISTING }
  CodePageUTF8 = Cardinal(65001);
  BenignReport = '{"text":"","stop":"eos"}';       { registry pre-check only }
  HelpText = 'LanguageRun <command> --name=value ...' + #10 +
    '  inspect         --model=DIR [--output=NEWFILE]' + #10 +
    '  run             --model=DIR --sdk=DIR (--input=FILE | --prompt=TEXT [--image=FILE]...)' + #10 +
    '                  [--tokens=N] [--sampling=default|sample|greedy]' + #10 +
    '                  [--effort=full_context|brief|balanced|detailed] [--temperature=X]' + #10 +
    '                  [--answer-mode=synthesize|complete_parts]' + #10 +
    '                  [--top-p=X] [--top-k=N] [--repetition-penalty=X] [--seed=N]' + #10 +
    '                  [--system=TEXT] [--plain=true|false] [--history=DIR] [--tools=FILE]' + #10 +
    '                  [--stop-file=PATH] [--output=NEWFILE]' + #10 +
    '  history-read    --history=DIR --id=ID [--output=NEWFILE]' + #10 +
    '  history-search  --history=DIR [--query=TEXT] [--max-results=N] [--output=NEWFILE]' + #10 +
    '  proposal-check  --tools=FILE --report=FILE [--output=NEWFILE]' + #10 +
    '  pdf             --model=DIR --sdk=DIR --document=PDF --renderer=EXE --pdfium=DLL' + #10 +
    '                  --workspace=DIR --history=DIR [--state=DIR] [--prompt=TEXT] [--tile-width=N]' + #10 +
    '                  [--tile-height=N] [--first-page=N] [--page-count=N] [--dpi=X]' + #10 +
    '                  [--max-page-pixels=N] [--native-text-limit=N] [--max-payload-bytes=N] [--keep-derived-files=true|false]' + #10 +
    '                  [--tokens ... --plain as for run] [--stop-file=PATH]' + #10 +
    '                  [--output=NEWFILE]' + #10 +
    '  live-audio      --model=DIR --sdk=DIR --state=DIR --history=DIR' + #10 +
    '                  (--journal=FILE --journal-final=true|false |' + #10 +
    '                   --capture-exe=EXE --capture-dir=DIR --session-id=ID --source-id=ID' + #10 +
    '                   (--rtsp=URL [--network-transport=tcp|udp] [--network-timeout-ms=N] |' + #10 +
    '                    --device=lavfi|dshow|gdigrab --device-input=TEXT [--device-option=K=V]...)' + #10 +
    '                   [--reconnect-delay-ms=N] [--finish-file=PATH])' + #10 +
    '                  [--kind=audio|av] [--allow-missing-audio=true|false] [--prompt=TEXT]' + #10 +
    '                  [--recover-producer-lost=true|false] (journal mode, journal-final=false)' + #10 +
    '                  [--max-segments=N] [--tokens ... --plain as for run] [--stop-file=PATH]' + #10 +
    '                  [--output=NEWFILE]' + #10 +
    '  live-video      --model=DIR --sdk=DIR --state=DIR --history=DIR' + #10 +
    '                  (--journal=FILE --journal-final=true|false | capture options as for live-audio)' + #10 +
    '                  [--frames-per-window=N] [--video-stream=N] [--prompt=TEXT]' + #10 +
    '                  [--recover-producer-lost=true|false] (journal mode, journal-final=false)' + #10 +
    '                  [--max-segments=N] [--tokens ... --plain as for run] [--stop-file=PATH]' + #10 +
    '                  [--output=NEWFILE]' + #10 +
    '  live-av         --model=DIR --sdk=DIR --state=DIR --history=DIR' + #10 +
    '                  (--journal=FILE --journal-final=true|false | capture options as for live-audio)' + #10 +
    '                  [--frames-per-window=N] [--video-stream=N] [--audio-stream=N]' + #10 +
    '                  [--allow-missing-audio=true|false] [--prompt=TEXT]' + #10 +
    '                  [--recover-producer-lost=true|false] (journal mode, journal-final=false)' + #10 +
    '                  [--max-segments=N] [--tokens ... --plain as for run] [--stop-file=PATH]' + #10 +
    '                  [--output=NEWFILE]' + #10 +
    'Each command prints one UTF-8 JSON document (or writes a new --output file that' + #10 +
    'must not exist). Errors go to stderr as JSON with exit code 1. Tool proposals are' + #10 +
    'validated, never executed. --tokens=0 removes only the application cap. Ctrl+C,' + #10 +
    'Ctrl+Break or an existing --stop-file requests a cooperative stop.' + #10 +
    'pdf --answer-mode=synthesize (default) returns one answer over all selected pages.' + #10 +
    'Observations and the final answer are stored before source advancement. The same' + #10 +
    'source/model/options reuse a private job under --history, or an explicit --state.' + #10 +
    'A changed request uses a new default job; incompatible explicit state is rejected.' + #10 +
    '--answer-mode=complete_parts retains ordered per-segment output for transcription' + #10 +
    'or translation. --first-page is zero-based; --page-count=0 sends all remaining pages.' + #10 +
    '--dpi=0 selects the recorded automatic raster profile. --native-text-limit=0 sends' + #10 +
    'the full page text with tile 0; N>0 sends exact slices of N code points.' + #10 +
    '--max-page-pixels=0 and --max-payload-bytes=0 add no CLI/source cap.' + #10 +
    'Source completion and whole-original analysis are separate fields. An incomplete' + #10 +
    'result or cooperative stop leaves its held input unaccepted and keeps history/state.' + #10 +
    'History last_entry_id names the stored global answer; per-segment results can be' + #10 +
    'found with history-search and history.run_search_query. Derived files stay under' + #10 +
    '--workspace unless --keep-derived-files=false is explicit.' + #10 +
    'Tile width/height 0 (default) add no work-tile cap: the whole page raster is used.' + #10 +
    'A controlled stop or unaccepted segment still prints the summary with exit code 0.' + #10 +
    'live-audio analyzes the selected AUDIO track only; --kind=av keeps video records as' + #10 +
    'original evidence and never analyzes them. One --state directory belongs to one' + #10 +
    'original journal; rerun with --journal=<run>\events.jsonl, the same --state and the' + #10 +
    'same model/prompt/generation options to resume. Pending is not end of input. Only' + #10 +
    'a stored eos/end_of_turn result is acknowledged; any other stop halts unaccepted.' + #10 +
    '--finish-file asks capture to finish; the journal is then sealed and drained, and a' + #10 +
    'missing terminal row is an error. --max-segments=0 (default) adds no cap. Results' + #10 +
    'are per audio window, never a whole-source analysis.' + #10 +
    '--recover-producer-lost=true guards immutable original files, records their exact' + #10 +
    'known prefix and torn tail, and drains queued data with an explicit producer-loss' + #10 +
    'outcome. It never edits the original journal or manufactures a terminal event.' + #10 +
    'live-video analyzes the selected VIDEO stream only: --video-stream=N selects original' + #10 +
    'stream N, otherwise the decoder''s best video stream. Every decoded frame is offered' + #10 +
    'in order, in windows of --frames-per-window frames (default 8). This is segmentation,' + #10 +
    'not a cap: no decoded frame is skipped and the last window may be shorter; original' + #10 +
    'bytes stay in the archive. Audio streams are never decoded or analyzed. --state,' + #10 +
    'resume, finish, stop and producer-loss recovery work as for live-audio; one --state' + #10 +
    'belongs to one route, and window size and stream are part of its profile. Results' + #10 +
    'are per video window, never a whole-source analysis. The loaded model must accept' + #10 +
    'images and ordered inputs.' + #10 +
    'live-av analyzes the selected VIDEO stream and the selected AUDIO stream together:' + #10 +
    'each window holds one audio window core with the frames whose source clock falls' + #10 +
    'in it (clock policy cp.av.assign.floor_us.v2), or only audio, or up to' + #10 +
    '--frames-per-window frames (default 8) without an assignable core, including' + #10 +
    'unknown or regressing frame clocks. This is segmentation, not a cap: every decoded' + #10 +
    'frame and every audio window core is offered once, in order. --video-stream and' + #10 +
    '--audio-stream select original stream indices, otherwise the decoder''s best' + #10 +
    'streams. --allow-missing-audio=true (best audio only, never with --audio-stream)' + #10 +
    'accepts a source without audio. The loaded model must accept images, native audio' + #10 +
    'and ordered inputs, or live-av fails before capture starts. --state, resume, finish,' + #10 +
    'stop and producer-loss recovery work as for live-audio; one --state belongs to one' + #10 +
    'route. Results are per AV window, never a whole-source analysis. Example:' + #10 +
    '  LanguageRun live-av --model=C:\models\m --sdk=C:\sdk --state=C:\jobs\av1' + #10 +
    '    --history=C:\jobs\history --journal=C:\capture\run\events.jsonl --journal-final=false' + #10;

type
  ECli = class(Exception)
  private
    FUnicodeMessage: string;
  public
    constructor Create(const Text: string); reintroduce;
    property UnicodeMessage: string read FUnicodeMessage;
  end;

  TCliOptions = record
    Command: string;
    Names: TArray<string>;
    Values: TArray<string>;
    Images: TArray<string>;
    DeviceOptions: TArray<string>;
  end;

  { Borrowed by the model as its ShouldStop callback; outlives the model. }
  TStopObserver = class
  private
    FStopFile: string;
  public
    constructor Create(const StopFile: string);
    function ShouldStop: Boolean;
  end;

var
  GStopRequested: Integer = 0;

constructor ECli.Create(const Text: string);
begin
  inherited Create('Language CLI error');
  FUnicodeMessage := Text;
end;

function ErrorText(const E: Exception): string;
begin
  if E is ECli then
    Result := ECli(E).UnicodeMessage
  else
    Result := E.Message;
end;

function LrGetStdHandle(Which: Cardinal): THandle; stdcall; external Kernel32 name 'GetStdHandle';
function LrWriteFile(H: THandle; Buffer: Pointer; ToWrite: Cardinal; out Done: Cardinal;
  Overlapped: Pointer): LongBool; stdcall; external Kernel32 name 'WriteFile';
function LrCreateFileW(Name: PWideChar; Access, Share: Cardinal; Security: Pointer;
  Disposition, Flags: Cardinal; Template: THandle): THandle; stdcall; external Kernel32 name 'CreateFileW';
function LrFlushFileBuffers(H: THandle): LongBool; stdcall; external Kernel32 name 'FlushFileBuffers';
function LrCloseHandle(H: THandle): LongBool; stdcall; external Kernel32 name 'CloseHandle';
function LrMoveFileExW(Existing, NewName: PWideChar; Flags: Cardinal): LongBool; stdcall;
  external Kernel32 name 'MoveFileExW';
function LrDeleteFileW(Name: PWideChar): LongBool; stdcall; external Kernel32 name 'DeleteFileW';
function LrGetFileAttributesW(Name: PWideChar): Cardinal; stdcall;
  external Kernel32 name 'GetFileAttributesW';
function LrGetFullPathNameW(Name: PWideChar; Chars: Cardinal; Buffer: PWideChar;
  FilePart: Pointer): Cardinal; stdcall; external Kernel32 name 'GetFullPathNameW';
function LrGetLastError: Cardinal; stdcall; external Kernel32 name 'GetLastError';
function LrGetConsoleOutputCP: Cardinal; stdcall; external Kernel32 name 'GetConsoleOutputCP';
function LrSetConsoleOutputCP(CodePage: Cardinal): LongBool; stdcall;
  external Kernel32 name 'SetConsoleOutputCP';
function LrSetConsoleCtrlHandler(Handler: Pointer; Add: Integer): LongBool; stdcall;
  external Kernel32 name 'SetConsoleCtrlHandler';
procedure LrSleep(Milliseconds: Cardinal); stdcall; external Kernel32 name 'Sleep';
function LrCreateDirectoryW(Name: PWideChar; Security: Pointer): LongBool; stdcall;
  external Kernel32 name 'CreateDirectoryW';

type
  { WIN32_FIND_DATAW, 592 bytes. }
  TLrFindData = record
    Attributes: Cardinal;
    Times: array[0..5] of Cardinal;
    SizeHigh: Cardinal;
    SizeLow: Cardinal;
    Reserved0: Cardinal;
    Reserved1: Cardinal;
    FileName: array[0..259] of WideChar;
    AlternateFileName: array[0..13] of WideChar;
  end;

function LrFindFirstFileW(Name: PWideChar; out Data: TLrFindData): THandle; stdcall;
  external Kernel32 name 'FindFirstFileW';
function LrFindNextFileW(Handle: THandle; out Data: TLrFindData): LongBool; stdcall;
  external Kernel32 name 'FindNextFileW';
function LrFindClose(Handle: THandle): LongBool; stdcall; external Kernel32 name 'FindClose';

{ Runs on an OS-created thread: only one interlocked store, no heap or RTL. }
function ConsoleControl(ControlType: Cardinal): Integer; stdcall;
begin
  Result := 0;
  if (ControlType = 0) or (ControlType = 1) then
  begin
    InterlockedExchange(GStopRequested, 1);
    Result := 1;
  end;
end;

function StopRequested: Boolean;
begin
  Result := InterlockedCompareExchange(GStopRequested, 0, 0) <> 0;
end;

constructor TStopObserver.Create(const StopFile: string);
begin
  inherited Create;
  FStopFile := StopFile;
end;

{ Never creates, deletes or reads the stop file; presence alone is the request. }
function TStopObserver.ShouldStop: Boolean;
begin
  Result := StopRequested;
  if not Result and (FStopFile <> '') and
    (LrGetFileAttributesW(PWideChar(FStopFile)) <> InvalidAttributes) then
    begin
      InterlockedExchange(GStopRequested, 1);
      Result := True;
    end;
end;

procedure RaiseCode(const Text: string; const Code: Cardinal);
begin
  raise ECli.Create(Text + ' (Windows error ' + IntToStr(Code) + ')');
end;

{ No NUL, no unpaired UTF-16 surrogate: exactly the strings UTF-8 round-trips. }
function StrictText(const S: string): Boolean;
var
  I: Integer;
  C: Word;
begin
  Result := False;
  I := 1;
  while I <= Length(S) do
  begin
    C := Ord(S[I]);
    if C = 0 then Exit;
    if (C >= $D800) and (C <= $DBFF) then
    begin
      if (I = Length(S)) or (Ord(S[I + 1]) < $DC00) or (Ord(S[I + 1]) > $DFFF) then Exit;
      Inc(I);
    end
    else if (C >= $DC00) and (C <= $DFFF) then
      Exit;
    Inc(I);
  end;
  Result := True;
end;

{ Diagnostics only: replaces NUL and unpaired surrogates with U+FFFD. }
function Sanitized(const S: string): string;
var
  I: Integer;
  C: Word;
begin
  Result := S;
  I := 1;
  while I <= Length(Result) do
  begin
    C := Ord(Result[I]);
    if (C >= $D800) and (C <= $DBFF) and (I < Length(Result)) and
      (Ord(Result[I + 1]) >= $DC00) and (Ord(Result[I + 1]) <= $DFFF) then
        Inc(I, 2)
    else begin
      if (C = 0) or ((C >= $D800) and (C <= $DFFF)) then Result[I] := #$FFFD;
      Inc(I);
    end;
  end;
end;

function UTF8Of(const S: string): TBytes;
begin
  if not StrictText(S) then raise ECli.Create('Output text is not strict Unicode');
  Result := TEncoding.UTF8.GetBytes(S);
end;

procedure WriteAll(const H: THandle; const Bytes: TBytes);
var
  Offset, Chunk: Int64;
  Done, Code: Cardinal;
begin
  if (H = 0) or (H = InvalidHandle) then raise ECli.Create('The output handle is unavailable');
  Offset := 0;
  while Offset < Length(Bytes) do
  begin
    Chunk := Length(Bytes) - Offset;
    if Chunk > $40000000 then Chunk := $40000000;
    if not LrWriteFile(H, @Bytes[Offset], Cardinal(Chunk), Done, nil) then
    begin
      Code := LrGetLastError;
      RaiseCode('Writing output failed', Code);
    end;
    if Done = 0 then raise ECli.Create('Writing output made no progress');
    Inc(Offset, Done);
  end;
end;

function FullPath(const Path: string): string;
var
  N, M, Code: Cardinal;
  Normalized: string;
  I: Integer;
begin
  if (Path = '') or not StrictText(Path) then
    raise ECli.Create('A path must be nonempty strict text');
  Normalized := Path;
  for I := 1 to Length(Normalized) do
    if Normalized[I] = '/' then Normalized[I] := '\';
  N := LrGetFullPathNameW(PWideChar(Normalized), 0, nil, nil);
  if N = 0 then
  begin
    Code := LrGetLastError;
    RaiseCode('Cannot resolve path ' + Path, Code);
  end;
  SetLength(Result, N);
  M := LrGetFullPathNameW(PWideChar(Normalized), N, PWideChar(Result), nil);
  if (M = 0) or (M >= N) then raise ECli.Create('Cannot resolve path ' + Path);
  SetLength(Result, M);
end;

function FileSystemPath(const Absolute: string): string;
begin
  Result := Absolute;
  if Copy(Result, 1, 4) = '\\.\' then
    raise ECli.Create('A filesystem file path is required');
  if Copy(Result, 1, 4) = '\\?\' then
  begin
    if ((Length(Result) >= 7) and CharInSet(Result[5], ['A'..'Z', 'a'..'z']) and
      (Result[6] = ':') and (Result[7] = '\')) or
      (Copy(Result, 1, 8) = '\\?\UNC\') then Exit;
    raise ECli.Create('An extended drive or UNC file path is required');
  end;
  if Copy(Result, 1, 2) = '\\' then
    Result := '\\?\UNC\' + Copy(Result, 3, MaxInt)
  else
    if (Length(Result) >= 3) and CharInSet(Result[1], ['A'..'Z', 'a'..'z']) and
      (Result[2] = ':') and (Result[3] = '\') then
        Result := '\\?\' + Result
    else
      raise ECli.Create('An absolute drive or UNC file path is required');
end;

function LastSeparator(const S: string): Integer;
begin
  Result := Length(S);
  while (Result > 0) and (S[Result] <> '\') do Dec(Result);
end;

{ Disk file only (TModelReadStream), size bounded before allocation, strict
  UTF-8 byte round trip, optional leading BOM removed. Returns the raw text. }
function ReadTextFile(const Path: string): string;
var
  Stream: TModelReadStream;
  Size: Int64;
  Bytes, Back: TBytes;
  Start, Count: Integer;
begin
  if (Path = '') or not StrictText(Path) then
    raise ECli.Create('A file path must be nonempty strict text');
  try
    Stream := TModelReadStream.Create(FileSystemPath(FullPath(Path)));
  except
    on E: Exception do raise ECli.Create('Cannot open input file ' + Path + ': ' + ErrorText(E));
  end;
  try
    Size := Stream.Size;
    if (Size < 0) or (Size > High(Integer)) then
      raise ECli.Create('Input file exceeds the string bound: ' + Path);
    SetLength(Bytes, Size);
    if Size > 0 then Stream.ReadBuffer(Bytes[0], Size);
  finally
    Stream.Free;
  end;
  Start := 0;
  if (Length(Bytes) >= 3) and (Bytes[0] = $EF) and (Bytes[1] = $BB) and (Bytes[2] = $BF) then
    Start := 3;
  Count := Length(Bytes) - Start;
  if Count = 0 then Exit('');
  Result := TEncoding.UTF8.GetString(Bytes, Start, Count);
  Back := TEncoding.UTF8.GetBytes(Result);
  if (Length(Back) <> Count) or not CompareMem(@Back[0], @Bytes[Start], Count) or
    not StrictText(Result) then
      raise ECli.Create('Input file is not strict UTF-8 text: ' + Path);
end;

{ Obvious failures before any model load; publication re-checks atomically. }
function PreflightOutput(const Path: string): string;
var
  Attr, Code: Cardinal;
  I, P, ColonStart: Integer;
begin
  Result := FileSystemPath(FullPath(Path));
  ColonStart := 3;
  if (Length(Result) >= 7) and (Copy(Result, 1, 4) = '\\?\') and
    (Result[6] = ':') then ColonStart := 7;
  for I := ColonStart to Length(Result) do
    if Result[I] = ':' then raise ECli.Create('--output must not name an alternate stream');
  P := LastSeparator(Result);
  if (P = 0) or (P = Length(Result)) then raise ECli.Create('--output must name a file');
  Attr := LrGetFileAttributesW(PWideChar(Result));
  if Attr <> InvalidAttributes then
    raise ECli.Create('Output already exists and is never overwritten: ' + Result);
  Code := LrGetLastError;
  if Code <> ErrorFileNotFound then RaiseCode('Output path is not usable: ' + Result, Code);
  Attr := LrGetFileAttributesW(PWideChar(Copy(Result, 1, P)));
  if (Attr = InvalidAttributes) or ((Attr and AttrDirectory) = 0) then
    raise ECli.Create('Output directory does not exist: ' + Copy(Result, 1, P));
end;

{ New GUID temp in the target directory, CREATE_NEW, flush, close, then a
  write-through rename that never replaces. Only the own temp is cleaned. }
procedure Publish(const Target: string; const Bytes: TBytes);
var
  ID: TGUID;
  Temp: string;
  H: THandle;
  Code: Cardinal;
  Closed, Published: Boolean;
begin
  if CreateGUID(ID) <> 0 then raise ECli.Create('Cannot allocate a temporary output name');
  Temp := GUIDToString(ID);
  Temp := Copy(Target, 1, LastSeparator(Target)) + '.LanguageRun-' + Copy(Temp, 2, 36) + '.tmp';
  H := LrCreateFileW(PWideChar(Temp), GenericWrite, 0, nil, CreateNew, AttrNormal, 0);
  if H = InvalidHandle then
  begin
    Code := LrGetLastError;
    RaiseCode('Cannot create temporary output ' + Temp, Code);
  end;
  Published := False;
  try
    Closed := False;
    try
      WriteAll(H, Bytes);
      if not LrFlushFileBuffers(H) then
      begin
        Code := LrGetLastError;
        RaiseCode('Cannot flush temporary output ' + Temp, Code);
      end;
    finally
      Closed := LrCloseHandle(H);
    end;
    if not Closed then raise ECli.Create('Cannot close temporary output ' + Temp);
    if not LrMoveFileExW(PWideChar(Temp), PWideChar(Target), MoveWriteThrough) then
    begin
      Code := LrGetLastError;
      RaiseCode('Cannot publish ' + Target + '; an existing file is never replaced', Code);
    end;
    Published := True;
  finally
    if not Published then LrDeleteFileW(PWideChar(Temp));
  end;
end;

procedure Emit(const Text, OutputPath: string);
begin
  if OutputPath = '' then
    WriteAll(LrGetStdHandle(StdOutput), UTF8Of(Text + #10))
  else
    Publish(OutputPath, UTF8Of(Text));
end;

procedure AddOwned(const Obj: TJSONObject; const Name: string; const Value: TJSONValue);
begin
  try
    Obj.AddPair(Name, Value);
  except
    Value.Free;
    raise;
  end;
end;

function ParseObject(const Text: string): TJSONObject;
var
  V: TJSONValue;
begin
  V := ParseCrossJSON(Text);
  if not (V is TJSONObject) then
  begin
    V.Free;
    raise ECli.Create('An existing serializer returned a non-object');
  end;
  Result := TJSONObject(V);
end;

{ options }

function OptIndex(const O: TCliOptions; const Name: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(O.Names) do
    if O.Names[I] = Name then Exit(I);
  Result := -1;
end;

function OptHas(const O: TCliOptions; const Name: string): Boolean;
begin
  Result := OptIndex(O, Name) >= 0;
end;

function OptValue(const O: TCliOptions; const Name: string): string;
var
  I: Integer;
begin
  I := OptIndex(O, Name);
  if I < 0 then
    Result := ''
  else
    Result := O.Values[I];
end;

function Need(const O: TCliOptions; const Name: string): string;
begin
  if not OptHas(O, Name) then raise ECli.Create(O.Command + ' requires --' + Name);
  Result := OptValue(O, Name);
end;

function NeedNonEmpty(const O: TCliOptions; const Name: string): string;
begin
  Result := Need(O, Name);
  if Result = '' then raise ECli.Create('--' + Name + ' must not be empty');
end;

{ Diagnostics show only plain option names, never values. }
function SafeOptionName(const Name: string): string;
var
  I: Integer;
begin
  Result := '--' + Name;
  if Name = '' then Exit('an option');
  for I := 1 to Length(Name) do
    if not (((Name[I] >= 'a') and (Name[I] <= 'z')) or ((Name[I] >= '0') and (Name[I] <= '9')) or
      (Name[I] = '-')) then
        Exit('an option (name not shown)');
end;

function ParseOptions(const Args: TArray<string>; const Allowed: array of string): TCliOptions;
var
  I, J, Eq: Integer;
  Name: string;
  Known: Boolean;
begin
  Result := Default(TCliOptions);
  Result.Command := Args[1];
  for I := 2 to High(Args) do
  begin
    if not StrictText(Args[I]) then
      raise ECli.Create('Argument ' + IntToStr(I) + ' is not strict Unicode text');
    Eq := Pos('=', Args[I]);
    if (Copy(Args[I], 1, 2) <> '--') or (Eq < 4) then
      raise ECli.Create('Argument ' + IntToStr(I) + ' is not of the form --name=value (value not shown)');
    Name := Copy(Args[I], 3, Eq - 3);
    Known := False;
    for J := 0 to High(Allowed) do
      if Allowed[J] = Name then Known := True;
    if not Known then
      raise ECli.Create('Option ' + SafeOptionName(Name) + ' is not accepted by ' + Args[1]);
    if Name = 'image' then
    begin
      SetLength(Result.Images, Length(Result.Images) + 1);
      Result.Images[High(Result.Images)] := Copy(Args[I], Eq + 1, MaxInt);
      Continue;
    end;
    if Name = 'device-option' then
    begin
      SetLength(Result.DeviceOptions, Length(Result.DeviceOptions) + 1);
      Result.DeviceOptions[High(Result.DeviceOptions)] := Copy(Args[I], Eq + 1, MaxInt);
      Continue;
    end;
    if OptHas(Result, Name) then raise ECli.Create('Option --' + Name + ' is repeated');
    SetLength(Result.Names, Length(Result.Names) + 1);
    SetLength(Result.Values, Length(Result.Values) + 1);
    Result.Names[High(Result.Names)] := Name;
    Result.Values[High(Result.Values)] := Copy(Args[I], Eq + 1, MaxInt);
  end;
end;

{ Canonical ASCII integer: optional '-', no '+', no leading zeros, no -0. }
function WholeNumber(const O: TCliOptions; const Name: string): Int64;
var
  T: string;
  I, Start: Integer;
  Mag, D: UInt64;
begin
  T := Need(O, Name);
  Start := 1;
  if (T <> '') and (T[1] = '-') then Start := 2;
  if (Start > Length(T)) or ((T[Start] = '0') and ((Length(T) > Start) or (Start = 2))) then
    raise ECli.Create('--' + Name + ' must be a canonical whole number');
  Mag := 0;
  for I := Start to Length(T) do
  begin
    if (T[I] < '0') or (T[I] > '9') then
      raise ECli.Create('--' + Name + ' must be a canonical whole number');
    D := UInt64(Ord(T[I]) - Ord('0'));
    if Mag > (UInt64(High(Int64)) - D) div 10 then
      raise ECli.Create('--' + Name + ' exceeds Int64');
    Mag := Mag * 10 + D;
  end;
  Result := Int64(Mag);
  if Start = 2 then Result := -Result;
end;

{ ASCII decimal with '.', optional exponent; locale-independent conversion. }
function Decimal(const O: TCliOptions; const Name: string): Double;
var
  T: string;
  I, L: Integer;
  Ok: Boolean;

  function Digits: Boolean;
  var
    S: Integer;
  begin
    S := I;
    while (I <= L) and (T[I] >= '0') and (T[I] <= '9') do Inc(I);
    Result := I > S;
  end;

begin
  T := Need(O, Name);
  L := Length(T);
  I := 1;
  if (I <= L) and (T[I] = '-') then Inc(I);
  Ok := Digits;
  if Ok and (I <= L) and (T[I] = '.') then
  begin
    Inc(I);
    Ok := Digits;
  end;
  if Ok and (I <= L) and ((T[I] = 'e') or (T[I] = 'E')) then
  begin
    Inc(I);
    if (I <= L) and ((T[I] = '+') or (T[I] = '-')) then Inc(I);
    Ok := Digits;
  end;
  if not Ok or (I <= L) or not TryStrToFloat(T, Result, JSONInvariantFormat) then
    raise ECli.Create('--' + Name + ' must be a decimal number written with "."');
end;

function RunOptions(const O: TCliOptions): TLanguageOptions;
var
  V: string;
  N: Int64;
begin
  Result := DefaultLanguageOptions;
  if OptHas(O, 'tokens') then
  begin
    Result.MaxNewTokens := WholeNumber(O, 'tokens');
    if Result.MaxNewTokens < 0 then
      raise ECli.Create('--tokens must be 0 (no application cap) or positive');
  end;
  if OptHas(O, 'sampling') then
  begin
    V := OptValue(O, 'sampling');
    if V = 'default' then
      Result.Sampling := qsDefault
    else if V = 'sample' then
      Result.Sampling := qsSample
    else if V = 'greedy' then
      Result.Sampling := qsGreedy
    else
      raise ECli.Create('--sampling must be default, sample or greedy');
  end;
  if OptHas(O, 'effort') then
  begin
    V := OptValue(O, 'effort');
    if V = 'full_context' then
      Result.Effort := qeFullContext
    else if V = 'brief' then
      Result.Effort := qeBrief
    else if V = 'balanced' then
      Result.Effort := qeBalanced
    else if V = 'detailed' then
      Result.Effort := qeDetailed
    else
      raise ECli.Create('--effort must be full_context, brief, balanced or detailed');
  end;
  if OptHas(O, 'answer-mode') then
  begin
    V := OptValue(O, 'answer-mode');
    if (V <> 'synthesize') and (V <> 'complete_parts') then
      raise ECli.Create('--answer-mode must be synthesize or complete_parts');
    Result.AnswerMode := ParseLanguageAnswerMode(V);
  end;
  if OptHas(O, 'temperature') then Result.Temperature := Decimal(O, 'temperature');
  if OptHas(O, 'top-p') then Result.TopP := Decimal(O, 'top-p');
  if OptHas(O, 'repetition-penalty') then
    Result.RepetitionPenalty := Decimal(O, 'repetition-penalty');
  if OptHas(O, 'top-k') then
  begin
    N := WholeNumber(O, 'top-k');
    if (N < Low(Integer)) or (N > High(Integer)) then
      raise ECli.Create('--top-k does not fit Integer');
    Result.TopK := Integer(N);
  end;
  if OptHas(O, 'seed') then Result.Seed := WholeNumber(O, 'seed');
  if OptHas(O, 'system') then Result.SystemPrompt := OptValue(O, 'system');
  if OptHas(O, 'plain') then
  begin
    V := OptValue(O, 'plain');
    if V = 'true' then
      Result.PlainCompletion := True
    else if V = 'false' then
      Result.PlainCompletion := False
    else
      raise ECli.Create('--plain must be true or false');
  end;
  ValidateQwenGenerationOptions(Result);
end;

{ JSON documents }

function CapabilitiesObject(const C: TLanguageCapabilities; const Stage: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('schema', 'crosspascal.language.capabilities.v1');
    Result.AddPair('stage', Stage);
    Result.AddPair('architecture', C.Architecture);
    Result.AddPair('manifest_schema', C.Schema);
    Result.AddPair('device', C.Device);
    AddOwned(Result, 'context_tokens', JSONInteger(C.ContextTokens));
    AddOwned(Result, 'supports_images', JSONBoolean(C.SupportsImages));
    AddOwned(Result, 'supports_audio', JSONBoolean(C.SupportsAudio));
    AddOwned(Result, 'supports_ordered_inputs', JSONBoolean(C.SupportsOrderedInputs));
    AddOwned(Result, 'experimental', JSONBoolean(C.Experimental));
    if not C.SupportsImages then Result.AddPair('image_explanation', C.ImageExplanation);
    if not C.SupportsAudio then Result.AddPair('audio_explanation', C.AudioExplanation);
  except
    Result.Free;
    raise;
  end;
end;

procedure AddEntryIdentity(const Obj: TJSONObject; const E: TLanguageHistoryEntry);
begin
  Obj.AddPair('id', E.ID);
  Obj.AddPair('created_utc', E.CreatedUTC);
  Obj.AddPair('input_sha256', E.InputSHA256);
  Obj.AddPair('payload_sha256', E.PayloadSHA256);
end;

function EntryObject(const E: TLanguageHistoryEntry): TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    AddEntryIdentity(Result, E);
    Result.AddPair('input_json', E.InputJSON);   { stored text verbatim }
    AddOwned(Result, 'result', ParseObject(LanguageGenerationResultJSON(E.Result)));
  except
    Result.Free;
    raise;
  end;
end;

{ commands }

procedure CommandInspect(const O: TCliOptions);
var
  OutPath: string;
  Root: TJSONObject;
begin
  OutPath := '';
  if OptHas(O, 'output') then OutPath := PreflightOutput(NeedNonEmpty(O, 'output'));
  Root := CapabilitiesObject(TLanguageModel.Inspect(NeedNonEmpty(O, 'model')), 'manifest_preview');
  try
    AddOwned(Root, 'model_loaded', JSONBoolean(False));
    AddOwned(Root, 'bundle_verified', JSONBoolean(False));
    Emit(Root.ToJSON, OutPath);
  finally
    Root.Free;
  end;
end;

procedure CommandRun(const O: TCliOptions);
var
  ModelPath, SDK, OutPath, StopFile, ToolsText, AppendedID: string;
  Images: TArray<string>;
  Input: TLanguageInput;
  Options: TLanguageOptions;
  History: TLanguageResultHistory;
  Observer: TStopObserver;
  Model: TLanguageModel;
  Gen: TLanguageGenerationResult;
  Entry: TLanguageHistoryEntry;
  Caps: TLanguageCapabilities;
  Root, Meta: TJSONObject;
  I: Integer;
  HandlerInstalled: Boolean;
begin
  ModelPath := NeedNonEmpty(O, 'model');
  SDK := NeedNonEmpty(O, 'sdk');
  if OptHas(O, 'input') = OptHas(O, 'prompt') then
    raise ECli.Create('run needs exactly one of --input=FILE or --prompt=TEXT (which may be empty)');
  if OptHas(O, 'input') then
  begin
    if Length(O.Images) > 0 then
      raise ECli.Create('--image belongs to --prompt; list media inside --input');
    Input := ParseLanguageInputJSON(ReadTextFile(NeedNonEmpty(O, 'input')));
  end
  else begin
    SetLength(Images, Length(O.Images));
    for I := 0 to High(Images) do Images[I] := FullPath(O.Images[I]);   { lexical only, order kept }
    Input := LanguageInputFromPrompt(OptValue(O, 'prompt'), Images);
  end;
  ValidateLanguageInput(Input);
  Options := RunOptions(O);
  OutPath := '';
  if OptHas(O, 'output') then OutPath := PreflightOutput(NeedNonEmpty(O, 'output'));
  StopFile := '';
  if OptHas(O, 'stop-file') then StopFile := FullPath(NeedNonEmpty(O, 'stop-file'));
  ToolsText := '';
  if OptHas(O, 'tools') then
  begin
    ToolsText := ReadTextFile(NeedNonEmpty(O, 'tools'));
    ValidateLanguageToolProposal(ToolsText, BenignReport);   { raises on a bad registry }
  end;
  History := nil;
  Observer := nil;
  Root := nil;
  AppendedID := '';
  Caps := Default(TLanguageCapabilities);
  HandlerInstalled := False;
  try
    if OptHas(O, 'history') then
      History := TLanguageResultHistory.Create(NeedNonEmpty(O, 'history'));
    Observer := TStopObserver.Create(StopFile);
    if LrGetConsoleOutputCP <> 0 then
    begin
      if not LrSetConsoleCtrlHandler(@ConsoleControl, 1) then
        RaiseCode('Cannot register cooperative console cancellation', LrGetLastError);
      HandlerInstalled := True;
    end;
    Model := TLanguageModel.Create;
    try
      Model.ShouldStop := Observer.ShouldStop;   { assigned once, before any operation }
      Model.Load(ModelPath, SDK);
      Gen := Model.GenerateResult(Input, Options);
      Caps := Model.Capabilities;
    finally
      Model.Free;                                 { model before its borrowed observer }
    end;
    Root := TJSONObject.Create;
    Root.AddPair('schema', 'crosspascal.language.run.v1');
    AddOwned(Root, 'capabilities', CapabilitiesObject(Caps, 'loaded_session'));
    AddOwned(Root, 'input_request', LanguageInputJSON(Input));
    AddOwned(Root, 'result', ParseObject(LanguageGenerationResultJSON(Gen)));
    if OptHas(O, 'tools') then
      AddOwned(
        Root,
        'tool_validation',
        ParseObject(LanguageToolValidationJSON(ValidateLanguageToolProposal(ToolsText, Gen.ReportJSON)))
      );
    AddOwned(Root, 'tools_executed', JSONBoolean(False));
    if History <> nil then
    begin
      Entry := History.Append(Input, Gen);         { durable on its own }
      AppendedID := Entry.ID;
      Meta := TJSONObject.Create;
      AddOwned(Root, 'history', Meta);
      AddEntryIdentity(Meta, Entry);
    end;
    try
      Emit(Root.ToJSON, OutPath);
    except
      on E: Exception do
        if AppendedID <> '' then
          raise ECli.Create(ErrorText(E) + '; history entry ' + AppendedID +
            ' was already appended and is kept')
        else
          raise;
    end;
  finally
    if HandlerInstalled then LrSetConsoleCtrlHandler(@ConsoleControl, 0);
    Root.Free;
    Observer.Free;
    History.Free;
  end;
end;

procedure CommandHistoryRead(const O: TCliOptions);
var
  OutPath: string;
  History: TLanguageResultHistory;
  Root: TJSONObject;
begin
  OutPath := '';
  if OptHas(O, 'output') then OutPath := PreflightOutput(NeedNonEmpty(O, 'output'));
  Root := nil;
  History := TLanguageResultHistory.Create(NeedNonEmpty(O, 'history'));
  try
    Root := TJSONObject.Create;
    Root.AddPair('schema', 'crosspascal.language.history-read.v1');
    AddOwned(Root, 'entry', EntryObject(History.Read(NeedNonEmpty(O, 'id'))));
    Emit(Root.ToJSON, OutPath);
  finally
    Root.Free;
    History.Free;
  end;
end;

procedure CommandHistorySearch(const O: TCliOptions);
var
  OutPath: string;
  Limit: Int64;
  History: TLanguageResultHistory;
  Found: TArray<TLanguageHistoryEntry>;
  Root: TJSONObject;
  Items: TJSONArray;
  I: Integer;
begin
  OutPath := '';
  if OptHas(O, 'output') then OutPath := PreflightOutput(NeedNonEmpty(O, 'output'));
  Limit := 0;
  if OptHas(O, 'max-results') then Limit := WholeNumber(O, 'max-results');
  if (Limit < 0) or (Limit > High(Integer)) then
    raise ECli.Create('--max-results must be 0 (all) or a positive Integer');
  Root := nil;
  History := TLanguageResultHistory.Create(NeedNonEmpty(O, 'history'));
  try
    Found := History.Search(OptValue(O, 'query'), Integer(Limit));   { existing order kept }
    Root := TJSONObject.Create;
    Root.AddPair('schema', 'crosspascal.language.history-search.v1');
    Root.AddPair('query', OptValue(O, 'query'));
    AddOwned(Root, 'max_results', JSONInteger(Limit));
    Items := TJSONArray.Create;
    AddOwned(Root, 'entries', Items);
    for I := 0 to High(Found) do Items.AddElement(EntryObject(Found[I]));
    Emit(Root.ToJSON, OutPath);
  finally
    Root.Free;
    History.Free;
  end;
end;

procedure CommandProposalCheck(const O: TCliOptions);
var
  OutPath, ToolsText, ReportText: string;
begin
  OutPath := '';
  if OptHas(O, 'output') then OutPath := PreflightOutput(NeedNonEmpty(O, 'output'));
  ToolsText := ReadTextFile(NeedNonEmpty(O, 'tools'));
  ReportText := ReadTextFile(NeedNonEmpty(O, 'report'));
  Emit(LanguageToolValidationJSON(ValidateLanguageToolProposal(ToolsText, ReportText)), OutPath);
end;

{ pdf: TLanguagePdfSegmentSource -> TLanguageModel.GenerateNext -> history }

{ Absolute local drive path naming an existing file or directory. The PDF
  source rejects UNC, device namespace and alternate streams. Wide APIs only. }
function ExistingDrivePath(const O: TCliOptions; const Name: string;
  const Directory: Boolean): string;
var
  Probe: string;
  Attr, Code: Cardinal;
  I: Integer;
begin
  Result := FullPath(NeedNonEmpty(O, Name));
  Probe := FileSystemPath(Result);
  if Copy(Probe, 1, 8) = '\\?\UNC\' then
    raise ECli.Create('--' + Name + ' must be a local drive path; the PDF source rejects UNC paths');
  for I := 7 to Length(Probe) do
    if Probe[I] = ':' then raise ECli.Create('--' + Name + ' must not name an alternate stream');
  Attr := LrGetFileAttributesW(PWideChar(Probe));
  if Attr = InvalidAttributes then
  begin
    Code := LrGetLastError;
    RaiseCode('--' + Name + ' does not name an existing path: ' + Result, Code);
  end;
  if Directory and ((Attr and AttrDirectory) = 0) then
    raise ECli.Create('--' + Name + ' must name an existing directory: ' + Result);
  if not Directory and ((Attr and AttrDirectory) <> 0) then
    raise ECli.Create('--' + Name + ' must name an existing file: ' + Result);
end;

{ Fallback when absent; otherwise a canonical whole number within [Lo, Hi]. }
function WholeInRange(const O: TCliOptions; const Name: string;
  const Fallback, Lo, Hi: Int64): Int64;
begin
  if not OptHas(O, Name) then Exit(Fallback);
  Result := WholeNumber(O, Name);
  if (Result < Lo) or (Result > Hi) then
    raise ECli.Create('--' + Name + ' must be a whole number from ' + IntToStr(Lo) + ' to ' +
      IntToStr(Hi));
end;

{ 0 adds no CLI tile cap. The source protocol uses positive Integer tile
  bounds; its actual tile remains clipped to the current page raster. }
function PdfTileSize(const O: TCliOptions; const Name: string): Integer;
begin
  Result := Integer(WholeInRange(O, Name, 0, 0, High(Integer)));
  if Result = 0 then Result := High(Integer);
end;

function PdfKeepDerived(const O: TCliOptions): Boolean;
var
  Value: string;
begin
  Result := True;
  if not OptHas(O, 'keep-derived-files') then Exit;
  Value := OptValue(O, 'keep-derived-files');
  if Value = 'true' then Exit;
  if Value = 'false' then Exit(False);
  raise ECli.Create('--keep-derived-files must be true or false');
end;

{ Source contract: 0 = automatic raster profile, otherwise positive and finite. }
function PdfDPI(const O: TCliOptions): Double;
var
  T: string;
begin
  Result := 0;
  if not OptHas(O, 'dpi') then Exit;
  T := OptValue(O, 'dpi');
  if (T <> '') and (T[1] = '-') then
    raise ECli.Create('--dpi must be 0 (automatic) or a positive finite number');
  Result := Decimal(O, 'dpi');
  if IsNan(Result) or IsInfinite(Result) or (Result < 0) then
    raise ECli.Create('--dpi must be 0 (automatic) or a positive finite number');
end;

{ The report must carry the identity BindLanguageSegmentReport attached for the
  held segment, and its turn_complete must agree with the typed stop reason. }
function HeldTurnComplete(const ReportText: string; const Held: TLanguageSegment;
  const Gen: TLanguageGenerationResult): Boolean;
var
  Root, Identity: TJSONObject;
  V: TJSONValue;
begin
  Root := ParseObject(ReportText);
  try
    V := Root.GetValue('segment');
    if not (V is TJSONObject) then
      raise ECli.Create('The generation report carries no segment identity');
    Identity := TJSONObject(V);
    V := Identity.GetValue('id');
    if not (V is TJSONString) or (V is TJSONNumber) or (JSONValueText(V) <> Held.ID) then
      raise ECli.Create('The generation report is bound to another segment');
    V := Identity.GetValue('sequence');
    if not (V is TJSONNumber) or (JSONValueText(V) <> IntToStr(Held.Sequence)) then
      raise ECli.Create('The generation report is bound to another segment sequence');
    V := Identity.GetValue('turn_complete');
    if (V = nil) or not JSONIsBoolean(V) then
      raise ECli.Create('The generation report has no boolean turn_complete');
    Result := JSONIsTrue(V);
    if Result <> ((Gen.StopReason = 'eos') or (Gen.StopReason = 'end_of_turn')) then
      raise ECli.Create('turn_complete disagrees with the typed stop reason');
  finally
    Root.Free;
  end;
end;

procedure AddTextOrNull(const Obj: TJSONObject; const Name, Value: string);
begin
  if Value = '' then
    AddOwned(Obj, Name, TJSONNull.Create)
  else
    Obj.AddPair(Name, Value);
end;

function LiveEnsureDirectory(const Path: string): string; forward;

{ One held segment per model call. Every parsed result is appended to the
  history first; only a stored eos/end_of_turn result is acknowledged. Any
  other stop, a stop request or an error leaves the held segment unconsumed.
  Complete-parts keeps per-segment output. Synthesis uses the shared durable
  source-answer controller and returns one answer only after checked source EOF. }
procedure CommandPdf(const O: TCliOptions);
const
  PdfSourceID = 'pdf-document';      { stable caller identity; part of every segment ID }
  PendingWaitMs = 2;                 { pending is "no record yet", not EOF; never a spin }
var
  ModelPath, SDK, DocumentPath, HistoryPath, OutPath, StopFile, HaltReason, ReportText,
    AppendedID, LastStop, LastEntryID, WorkDirectory, OriginalSHA, StateDirectory,
    GlobalReport, PartialObservation: string;
  Config: TLanguagePdfSourceConfig;
  Original: TLanguageMediaSource;
  Options: TLanguageOptions;
  History: TLanguageResultHistory;
  Observer: TStopObserver;
  StopCallback: TLanguageStop;
  Model: TLanguageModel;
  Source: TLanguagePdfSegmentSource;
  Held, LastSegment: TLanguageSegment;
  State: TLanguageReadState;
  Gen: TLanguageGenerationResult;
  Entry: TLanguageHistoryEntry;
  Caps: TLanguageCapabilities;
  Root, Obj, Provenance, Owned: TJSONObject;
  Stored: Int64;
  Accepted, Decoded: UInt64;
  I: Integer;
  HaveLast, LastComplete, LastStored, LastAcknowledged, Completed, HandlerInstalled,
    GlobalMode, WholeAnalyzed: Boolean;

  function Kept: string;
  begin
    Result := '; ' + IntToStr(Stored) + ' history entries were already appended and are kept';
    if AppendedID <> '' then Result := Result + ' (last ' + AppendedID + ')';
    Result := Result + '; ' + IntToStr(Int64(Accepted)) +
      ' segments were accepted; the PDF source ';
    if Completed then
      Result := Result + 'had reached its end'
    else
      Result := Result + 'did not complete';
  end;

  procedure RunWholeSource;
  var
    Controller: TLanguageSourceAnswer;
    Ledger: TLanguageSourceAnswerLedger;
    Payload: TLanguageSourcePayload;
    Roles: TArray<TLanguageTextRoleAssignment>;
    AnswerState: TLanguageSourceAnswerState;
    Items: TArray<TLanguageSourceObservation>;
    BeforeFinal, FinalEntry: TLanguageHistoryEntry;
    BeforeObservations, J: Integer;
    Policy, BaseProfile, Profile: string;
    R, Side: TJSONObject;

    function PreparationSHA(const FirstPayload: string): string;
    var
      Stream: TMemoryStream;
      Bits: UInt64;

      procedure PutU64(const Value: UInt64);
      var
        Bytes: array[0..7] of Byte;
        K: Integer;
      begin
        for K := 0 to 7 do Bytes[K] := Byte((Value shr (8 * K)) and $FF);
        Stream.WriteBuffer(Bytes[0], SizeOf(Bytes));
      end;

      procedure PutText(const Value: string);
      var
        Bytes: TBytes;
      begin
        Bytes := UTF8Of(Value);PutU64(UInt64(Length(Bytes)));
        if Length(Bytes) > 0 then Stream.WriteBuffer(Bytes[0], Length(Bytes));
      end;

    begin
      Stream := TMemoryStream.Create;
      try
        PutText('crosspascal.language.pdf-source-answer-request.v1');
        PutText(FirstPayload); { actual guarded source/tools/first tile/text/roles }
        PutText(Original.ID);PutText(Original.URI);
        PutU64(Config.FirstPage);PutU64(Config.PageCount);
        PutU64(UInt64(Config.TileWidth));PutU64(UInt64(Config.TileHeight));
        Move(Config.RenderDPI, Bits, SizeOf(Bits));PutU64(Bits);
        PutU64(Config.MaxPagePixels);PutU64(UInt64(Config.NativeTextCodePointLimit));
        PutU64(Config.MaxPayloadBytes);PutU64(UInt64(Ord(Config.KeepDerivedFiles)));
        Stream.Position := 0;
        Result := LowerCase(SHA256Stream(Stream));
      finally
        Stream.Free;
      end;
    end;

  begin
    Controller := nil;
    Ledger := nil;
    Payload := nil;
    try
      repeat
        State := Source.Peek(Held);
        if State = lrsPending then LrSleep(PendingWaitMs);
      until State <> lrsPending;
      if State = lrsEnd then
      begin
        HaltReason := 'empty_source';
        Exit;
      end;
      for J := 0 to High(Held.Input.Sources) do
        if Held.Input.Sources[J].ID = PdfSourceID then
          OriginalSHA := Held.Input.Sources[J].ContentSHA256;
      if OriginalSHA = '' then
        raise ECli.Create('The PDF source supplied no pinned original identity');
      for J := 0 to High(Held.Input.Parts) do
        if (Held.Input.Parts[J].Kind = lmkImage) and
          (Held.Input.Parts[J].MaterializedFile <> '') then
            WorkDirectory := Copy(Held.Input.Parts[J].MaterializedFile, 1,
              LastSeparator(Held.Input.Parts[J].MaterializedFile) - 1);
      if not Source.HeldTextRoles(Held.ID, Roles) then
        raise ECli.Create('The PDF source supplied no trusted text roles');
      Payload := TLanguageSourcePayload.Create(Held, Roles);
      Policy := PreparationSHA(Payload.SHA256);
      FreeAndNil(Payload); { producer owns its held tile; controller takes its own guards }
      BaseProfile := SourceAnswerBaseProfileSHA256(ModelPath, OriginalSHA, Policy, Caps, Options);
      Profile := LanguageSourceAnswerProfileSHA256(BaseProfile, LiveExecutionSHA256(SDK, Caps));
      if StateDirectory = '' then
        StateDirectory := IncludeTrailingPathDelimiter(HistoryPath) + 'pdf-answer-' + Profile;
      LiveEnsureDirectory(StateDirectory);
      Ledger := TLanguageSourceAnswerLedger.Create(StateDirectory, History, 'pdf-source-answer', Profile);
      BeforeObservations := Length(Ledger.Observations);
      BeforeFinal := Ledger.FinalEntry;
      Controller := TLanguageSourceAnswer.Create(Model, Source, History, Options, StopCallback, Ledger);
      repeat
        AnswerState := Controller.Step;
        case AnswerState of
          lsaPending: LrSleep(PendingWaitMs);
          lsaObserved:;
          lsaComplete:
          begin
            HaltReason := 'source_end';
            Break;
          end;
          lsaEmpty:
          begin
            HaltReason := 'empty_source';
            Break;
          end;
          lsaPartial:
          begin
            HaltReason := 'incomplete_generation';
            Break;
          end;
          lsaStopped:
          begin
            HaltReason := 'stop_requested';
            Break;
          end;
        end;
      until False;
      GlobalReport := Controller.FinalReport;
      if GlobalReport = '' then PartialObservation := Controller.LastObservation;
      Items := Ledger.Observations;
      Stored := Length(Items) - BeforeObservations;
      if Length(Items) > 0 then AppendedID := Items[High(Items)].Entry.ID;
      FinalEntry := Ledger.FinalEntry;
      if FinalEntry.ID <> '' then
      begin
        AppendedID := FinalEntry.ID;
        if FinalEntry.ID <> BeforeFinal.ID then Inc(Stored);
      end;
      if GlobalReport <> '' then
      begin
        R := ParseObject(GlobalReport);
        try
          Side := R.GetValue('source_answer') as TJSONObject;
          WholeAnalyzed := JSONIsTrue(Side.GetValue('complete')) and
            JSONIsTrue(Side.GetValue('physical_coverage_verified'));
        finally
          R.Free;
        end;
      end;
    finally
      Payload.Free;Controller.Free;Ledger.Free;
    end;
  end;

begin
  ModelPath := NeedNonEmpty(O, 'model');
  SDK := NeedNonEmpty(O, 'sdk');
  Config := Default(TLanguagePdfSourceConfig);
  Options := RunOptions(O);
  GlobalMode := Options.AnswerMode = lamSynthesize;
  Config.Prompt := 'Describe the content of this page segment.';
  if GlobalMode then Config.Prompt := 'Describe this document.';
  if OptHas(O, 'prompt') then Config.Prompt := NeedNonEmpty(O, 'prompt');
  if Trim(Config.Prompt) = '' then raise ECli.Create('--prompt must contain non-blank text');
  Config.TileWidth := PdfTileSize(O, 'tile-width');
  Config.TileHeight := PdfTileSize(O, 'tile-height');
  Config.FirstPage := UInt64(WholeInRange(O, 'first-page', 0, 0, High(Integer) - 1));
  Config.PageCount := UInt64(WholeInRange(O, 'page-count', 0, 0, High(Integer)));
  Config.RenderDPI := PdfDPI(O);
  Config.MaxPagePixels := UInt64(WholeInRange(O, 'max-page-pixels', 0, 0, High(Int64)));
  Config.NativeTextCodePointLimit := WholeInRange(O, 'native-text-limit', 0, 0, High(Int64));
  Config.MaxPayloadBytes := UInt64(WholeInRange(O, 'max-payload-bytes', 0, 0, High(Int64)));
  Config.Password := '';                          { never accepted, stored or reported }
  Config.KeepDerivedFiles := PdfKeepDerived(O);    { history retains its materialized inputs by default }
  DocumentPath := ExistingDrivePath(O, 'document', False);
  Config.RendererExecutable := ExistingDrivePath(O, 'renderer', False);
  Config.PdfiumLibrary := ExistingDrivePath(O, 'pdfium', False);
  Config.WorkspaceDirectory := ExistingDrivePath(O, 'workspace', True);
  HistoryPath := FullPath(NeedNonEmpty(O, 'history'));
  StateDirectory := '';
  if OptHas(O, 'state') then StateDirectory := FullPath(NeedNonEmpty(O, 'state'));
  if not GlobalMode and (StateDirectory <> '') then
    raise ECli.Create('--state is used with --answer-mode=synthesize');
  OutPath := '';
  if OptHas(O, 'output') then OutPath := PreflightOutput(NeedNonEmpty(O, 'output'));
  StopFile := '';
  if OptHas(O, 'stop-file') then StopFile := FullPath(NeedNonEmpty(O, 'stop-file'));
  Original := Default(TLanguageMediaSource);
  Original.ID := PdfSourceID;
  Original.URI := DocumentPath;                   { original file, never copied or altered }
  Original.Kind := lmkDocument;                   { empty SHA: the source hashes and pins it }
  Caps := TLanguageModel.Inspect(ModelPath);      { manifest preview; no native library }
  if not Caps.SupportsImages then
    raise ECli.Create('pdf needs a model that accepts images: ' + Caps.ImageExplanation);
  History := nil;
  Observer := nil;
  Root := nil;
  Provenance := nil;
  HandlerInstalled := False;
  HaveLast := False;
  LastComplete := False;
  LastStored := False;
  LastAcknowledged := False;
  Completed := False;
  Stored := 0;
  Accepted := 0;
  Decoded := 0;
  HaltReason := '';
  AppendedID := '';
  LastStop := '';
  LastEntryID := '';
  WorkDirectory := '';
  OriginalSHA := '';
  WholeAnalyzed := False;
  GlobalReport := '';
  PartialObservation := '';
  LastSegment := Default(TLanguageSegment);
  try
    History := TLanguageResultHistory.Create(HistoryPath);
    Observer := TStopObserver.Create(StopFile);
    if LrGetConsoleOutputCP <> 0 then
    begin
      if not LrSetConsoleCtrlHandler(@ConsoleControl, 1) then
        RaiseCode('Cannot register cooperative console cancellation', LrGetLastError);
      HandlerInstalled := True;
    end;
    if Observer.ShouldStop then
      raise ECli.Create('A stop was requested before the model was loaded');
    StopCallback := Observer.ShouldStop;
    Config.ShouldStop := TCpuGraphStop(StopCallback);   { same cast as LanguageModel; borrowed }
    Model := TLanguageModel.Create;
    try
      Model.ShouldStop := StopCallback;               { assigned once, before any operation }
      Model.Load(ModelPath, SDK);
      Caps := Model.Capabilities;
      if not Caps.SupportsImages then
        raise ECli.Create('pdf needs a model that accepts images: ' + Caps.ImageExplanation);
      if not Caps.SupportsOrderedInputs then
        raise ECli.Create('pdf needs a loaded session that accepts ordered, page-positioned inputs');
      Source := TLanguagePdfSegmentSource.Create(Original, Config);
      try
        try
          if GlobalMode then
            RunWholeSource
          else begin
            while True do
            begin
              State := Source.Peek(Held);
              if State = lrsEnd then
              begin
                HaltReason := 'source_end';
                Break;
              end;
              if State = lrsPending then
              begin
                LrSleep(PendingWaitMs);                 { the next Peek re-checks ShouldStop }
                Continue;
              end;
              LastSegment := Held;
              HaveLast := True;
              LastStop := '';
              LastEntryID := '';
              LastComplete := False;
              LastStored := False;
              LastAcknowledged := False;
              State := Model.GenerateNext(Source, Options, ReportText);
              if State <> lrsReady then
                raise ECli.Create('The PDF source lost its held segment during generation');
              Gen := ParseLanguageGenerationResult(ReportText);
              LastStop := Gen.StopReason;
              LastComplete := HeldTurnComplete(ReportText, Held, Gen);
              Entry := History.Append(Held.Input, Gen); { durable before any advance }
              Inc(Stored);
              AppendedID := Entry.ID;
              LastEntryID := Entry.ID;
              LastStored := True;
              if not LastComplete then
              begin
                if Observer.ShouldStop then
                  HaltReason := 'stop_requested'
                else
                  HaltReason := 'incomplete_generation';
                Break;
              end;
              Source.Acknowledge(Held.ID);              { only a stored complete turn }
              LastAcknowledged := True;
            end;
          end;
        except
          on E: Exception do
            if (E is ECpuGraphStopped) and Observer.ShouldStop then
              HaltReason := 'stop_requested'          { held segment kept, not acknowledged }
            else if GlobalMode then
              raise ECli.Create(ErrorText(E) + ' [' + string(E.ClassName) +
                ']; PDF history ' + HistoryPath + ' and state ' + StateDirectory + ' are kept')
            else if Stored > 0 then
            begin
              Accepted := Source.AcceptedSegments;
              raise ECli.Create(ErrorText(E) + ' [' + string(E.ClassName) + ']' + Kept);
            end
            else
              raise;
        end;
        Accepted := Source.AcceptedSegments;
        Decoded := Source.DecodedPages;
        Completed := Source.Completed;
      finally
        try
          Source.Stop;                                { helper and guards; derived files kept }
        finally
          Source.Free;
        end;
      end;
    finally
      try
        Model.Unload;
      finally
        Model.Free;                                   { model and source before their observer }
      end;
    end;
    if HaveLast then
    begin
      Provenance := LanguageSegmentProvenance(LastSegment);
      for I := 0 to High(LastSegment.Input.Sources) do
        if LastSegment.Input.Sources[I].ID = PdfSourceID then
          OriginalSHA := LastSegment.Input.Sources[I].ContentSHA256;
      for I := 0 to High(LastSegment.Input.Parts) do
        if (LastSegment.Input.Parts[I].Kind = lmkImage) and
          (LastSegment.Input.Parts[I].MaterializedFile <> '') then
            WorkDirectory := Copy(LastSegment.Input.Parts[I].MaterializedFile, 1,
              LastSeparator(LastSegment.Input.Parts[I].MaterializedFile) - 1);
    end;
    Root := TJSONObject.Create;
    Root.AddPair('schema', 'crosspascal.language.pdf-run.v1');
    AddOwned(Root, 'capabilities', CapabilitiesObject(Caps, 'loaded_session'));
    Obj := TJSONObject.Create;
    AddOwned(Root, 'original_source', Obj);
    Obj.AddPair('id', PdfSourceID);
    Obj.AddPair('uri', DocumentPath);
    Obj.AddPair('kind', 'document');
    AddTextOrNull(Obj, 'sha256', OriginalSHA);
    Obj := TJSONObject.Create;
    AddOwned(Root, 'source_request', Obj);
    AddOwned(Obj, 'first_page', JSONUnsigned(Config.FirstPage));
    AddOwned(Obj, 'page_count', JSONUnsigned(Config.PageCount));
    if Config.RenderDPI = 0 then
    begin
      Obj.AddPair('render_dpi_mode', 'automatic');
      AddOwned(Obj, 'dpi', JSONInteger(0));
    end
    else begin
      Obj.AddPair('render_dpi_mode', 'explicit');
      AddOwned(Obj, 'dpi', JSONFloat(Config.RenderDPI));
    end;
    AddOwned(Obj, 'tile_width', JSONInteger(WholeInRange(O, 'tile-width', 0, 0, High(Integer))));
    AddOwned(Obj, 'tile_height', JSONInteger(WholeInRange(O, 'tile-height', 0, 0, High(Integer))));
    AddOwned(Obj, 'work_tile_width', JSONInteger(Config.TileWidth));
    AddOwned(Obj, 'work_tile_height', JSONInteger(Config.TileHeight));
    AddOwned(Obj, 'max_page_pixels', JSONUnsigned(Config.MaxPagePixels));
    AddOwned(Obj, 'native_text_code_point_limit', JSONInteger(Config.NativeTextCodePointLimit));
    AddOwned(Obj, 'max_payload_bytes', JSONUnsigned(Config.MaxPayloadBytes));
    AddOwned(Obj, 'keep_derived_files', JSONBoolean(Config.KeepDerivedFiles));
    Obj := TJSONObject.Create;
    AddOwned(Root, 'source', Obj);
    AddOwned(Obj, 'completed', JSONBoolean(Completed));       { reader EOF only }
    AddOwned(Obj, 'decoded_pages', JSONUnsigned(Decoded));
    AddOwned(Obj, 'accepted_segments', JSONUnsigned(Accepted));
    Root.AddPair('halt', HaltReason);
    AddOwned(Root, 'whole_original_source_model_analysis', JSONBoolean(WholeAnalyzed));
    Root.AddPair('answer_mode', LanguageAnswerModeName(Options.AnswerMode));
    AddTextOrNull(Root, 'state_directory', StateDirectory);
    if GlobalReport <> '' then
      AddOwned(Root, 'result',
        ParseObject(LanguageGenerationResultJSON(ParseLanguageGenerationResult(GlobalReport))))
    else
      AddOwned(Root, 'result', TJSONNull.Create);
    if PartialObservation <> '' then
      AddOwned(Root, 'incomplete_observation', ParseObject(PartialObservation));
    Obj := TJSONObject.Create;
    AddOwned(Root, 'history', Obj);
    Obj.AddPair('directory', HistoryPath);
    AddOwned(Obj, 'stored_entries', JSONInteger(Stored));
    AddTextOrNull(Obj, 'last_entry_id', AppendedID);
    AddTextOrNull(Obj, 'run_search_query', WorkDirectory);
    if HaveLast then
    begin
      Obj := TJSONObject.Create;
      AddOwned(Root, 'last_segment', Obj);
      Obj.AddPair('id', LastSegment.ID);
      AddOwned(Obj, 'sequence', JSONInteger(LastSegment.Sequence));
      AddTextOrNull(Obj, 'stop', LastStop);
      AddOwned(Obj, 'turn_complete', JSONBoolean(LastComplete));
      AddOwned(Obj, 'stored', JSONBoolean(LastStored));
      AddTextOrNull(Obj, 'history_id', LastEntryID);
      AddOwned(Obj, 'acknowledged', JSONBoolean(LastAcknowledged));
      if Provenance <> nil then
      begin
        Owned := Provenance;
        Provenance := nil;
        AddOwned(Obj, 'input_provenance', Owned);
      end;
    end
    else
      AddOwned(Root, 'last_segment', TJSONNull.Create);
    try
      Emit(Root.ToJSON, OutPath);
    except
      on E: Exception do
        if Stored > 0 then
          raise ECli.Create(ErrorText(E) + Kept)
        else
          raise;
    end;
  finally
    if HandlerInstalled then LrSetConsoleCtrlHandler(@ConsoleControl, 0);
    Provenance.Free;
    Root.Free;
    Observer.Free;
    History.Free;
  end;
end;

{ live-audio / live-video / live-av: optional TLanguageLiveCaptureSession -> journal ->
  TLanguageLiveEpochSource -> TLanguageLiveAudioAdapter (selected audio track only),
  TLanguageLiveVideoAdapter (selected video stream only) or TLanguageLiveAVAdapter
  (joint selected video + audio) -> TLanguageModel.GenerateNext
  -> TLanguageLiveResultOwner (typed history, receipt, progress) -> ACK. Not here yet:
  chat integration and release. }

type
  TLiveRoute = (lrAudio, lrVideo, lrAV);   { former Boolean: False = lrAudio, True = lrVideo }

const
  LiveAVJobSchema = 'crosspascal.language.live-av-job.v1';
  { Declared clock rule identity reported in the live-av run summary; the
    live-av profile binds the same text inside LanguageLiveProfile. }
  LiveAVClockPolicy = 'cp.av.assign.floor_us.v2';
  LiveJobName = 'job.json';
  LiveJobSchema = 'crosspascal.language.live-audio-job.v1';
  LiveVideoJobSchema = 'crosspascal.language.live-video-job.v1';
  LiveCaptureFlags: array[0..10] of string = ('capture-exe', 'capture-dir', 'session-id',
    'source-id', 'rtsp', 'device', 'device-input', 'network-transport', 'network-timeout-ms',
    'reconnect-delay-ms', 'finish-file');

function LiveFlag(const O: TCliOptions; const Name: string; const Fallback: Boolean): Boolean;
var
  V: string;
begin
  if not OptHas(O, Name) then Exit(Fallback);
  V := OptValue(O, Name);
  if V = 'true' then Exit(True);
  if V = 'false' then Exit(False);
  raise ECli.Create('--' + Name + ' must be true or false');
end;

{ Attributes, or InvalidAttributes for a missing path; other failures raise. }
function LivePathAttributes(const Path: string): Cardinal;
var
  Code: Cardinal;
begin
  Result := LrGetFileAttributesW(PWideChar(FileSystemPath(Path)));
  if Result = InvalidAttributes then
  begin
    Code := LrGetLastError;
    if (Code <> ErrorFileNotFound) and (Code <> ErrorPathNotFound) then
      RaiseCode('Cannot query path ' + Path, Code);
  end;
end;

{ Existing absolute path in the plain drive/UNC form the live units validate. }
function LivePath(const O: TCliOptions; const Name: string; const Directory: Boolean): string;
var
  Attr: Cardinal;
begin
  Result := FullPath(NeedNonEmpty(O, Name));
  if (Copy(Result, 1, 4) = '\\?\') or (Copy(Result, 1, 4) = '\\.\') then
    raise ECli.Create('--' + Name + ' must be an ordinary drive or UNC path');
  if (Length(Result) > 3) and (Result[Length(Result)] = '\') then
    SetLength(Result, Length(Result) - 1);
  Attr := LivePathAttributes(Result);
  if Attr = InvalidAttributes then
    raise ECli.Create('--' + Name + ' does not name an existing path: ' + Result);
  if Directory and ((Attr and AttrDirectory) = 0) then
    raise ECli.Create('--' + Name + ' must name an existing directory: ' + Result);
  if not Directory and ((Attr and AttrDirectory) <> 0) then
    raise ECli.Create('--' + Name + ' must name an existing file: ' + Result);
end;

function LiveChild(const Parent, Name: string): string;
begin
  Result := IncludeTrailingPathDelimiter(Parent) + Name;
end;

function LiveDirectoryHasEntries(const Directory: string): Boolean;
var
  H: THandle;
  Data: TLrFindData;
  Name: string;
  Code: Cardinal;
begin
  Result := False;
  H := LrFindFirstFileW(PWideChar(IncludeTrailingPathDelimiter(FileSystemPath(Directory)) + '*'), Data);
  if H = InvalidHandle then
  begin
    Code := LrGetLastError;
    if Code = ErrorFileNotFound then Exit;
    RaiseCode('Cannot list directory ' + Directory, Code);
  end;
  try
    repeat
      Name := string(PWideChar(@Data.FileName[0]));
      if (Name <> '.') and (Name <> '..') then Exit(True);
    until not LrFindNextFileW(H, Data);
    Code := LrGetLastError;
    if Code <> ErrorNoMoreFiles then RaiseCode('Cannot list directory ' + Directory, Code);
  finally
    LrFindClose(H);
  end;
end;

function LiveEnsureDirectory(const Path: string): string;
var
  Attr, Code: Cardinal;
begin
  Attr := LivePathAttributes(Path);
  if Attr = InvalidAttributes then
  begin
    if not LrCreateDirectoryW(PWideChar(FileSystemPath(Path)), nil) then
    begin
      Code := LrGetLastError;
      RaiseCode('Cannot create directory ' + Path, Code);
    end;
  end
  else if (Attr and AttrDirectory) = 0 then
    raise ECli.Create('A file occupies the state directory ' + Path);
  Result := Path;
end;

{ Profile identities live in LanguageLiveProfile (shared with the chat GUI).
  These forwarders keep the call sites and the CLI error contract: a failure the
  unit raises itself becomes ECli with the identical text; anything else
  (SHA-256, stream, memory) propagates unchanged, as before the extraction. }
function LiveProfileSHA256(const ModelPath, Prompt, Kind: string; const AllowMissing: Boolean;
  const Caps: TLanguageCapabilities; const Options: TLanguageOptions;
  const Audio: TLanguageAudioSourceConfig): string;
begin
  try
    Result := LanguageLiveProfile.LiveProfileSHA256(ModelPath, Prompt, Kind, AllowMissing, Caps,
      Options, Audio);
  except
    on E: ELanguageLiveProfile do raise ECli.Create(E.UnicodeMessage);
  end;
end;

function LiveVideoProfileSHA256(const ModelPath, Prompt, Decoder: string;
  const Caps: TLanguageCapabilities; const Options: TLanguageOptions; const WindowFrames: Integer;
  const HasStream: Boolean; const StreamIndex: Integer): string;
begin
  try
    Result := LanguageLiveProfile.LiveVideoProfileSHA256(ModelPath, Prompt, Decoder, Caps, Options,
      WindowFrames, HasStream, StreamIndex);
  except
    on E: ELanguageLiveProfile do raise ECli.Create(E.UnicodeMessage);
  end;
end;

function LiveAVProfileSHA256(const ModelPath, Prompt: string; const AllowMissing: Boolean;
  const Caps: TLanguageCapabilities; const Options: TLanguageOptions;
  const Audio: TLanguageAudioSourceConfig; const Selection: TLanguageDecoderSelection;
  const WindowFrames: Integer; const RepeatAudioContext: Boolean = False): string;
begin
  try
    Result := LanguageLiveProfile.LiveAVProfileSHA256(ModelPath, Prompt, AllowMissing, Caps,
      Options, Audio, Selection, WindowFrames, RepeatAudioContext);
  except
    on E: ELanguageLiveProfile do raise ECli.Create(E.UnicodeMessage);
  end;
end;

function LiveRouteName(const Route: TLiveRoute): string;
begin
  case Route of
    lrVideo: Result := 'live-video';
    lrAV: Result := 'live-av';
  else
    Result := 'live-audio';
  end;
end;

function LiveRouteJobSchema(const Route: TLiveRoute): string;
begin
  case Route of
    lrVideo: Result := LiveVideoJobSchema;
    lrAV: Result := LiveAVJobSchema;
  else
    Result := LiveJobSchema;
  end;
end;

{ 'live-audio:<sha>' is unchanged; video and AV routes have their own prefixes. }
function LiveJobID(const JournalPath: string; const Route: TLiveRoute): string;
begin
  Result := LiveRouteName(Route) + ':' + LowerCase(SHA256Bytes(UTF8Of(JournalPath)));
end;

function LiveJobText(const Obj: TJSONObject; const Name: string; const Route: TLiveRoute): string;
var
  V: TJSONValue;
begin
  V := Obj.GetValue(Name);
  if (V = nil) or not (V is TJSONString) or (V is TJSONNumber) then
    raise ECli.Create('The --state job file is not a valid ' + LiveRouteName(Route) + ' job');
  Result := JSONValueText(V);
end;

{ Profile '' checks only the journal binding (before any model load). }
procedure LiveCheckJob(const StateDir, JournalPath, Profile: string; const Route: TLiveRoute);
var
  Obj: TJSONObject;
  Other: TLiveRoute;
begin
  Obj := ParseObject(ReadTextFile(LiveChild(StateDir, LiveJobName)));
  try
    for Other := Low(TLiveRoute) to High(TLiveRoute) do
      if (Other <> Route) and (LiveJobText(Obj, 'schema', Route) = LiveRouteJobSchema(Other)) then
        raise ECli.Create('--state belongs to the ' + LiveRouteName(Other) +
          ' route; use one --state per journal and route');
    if (LiveJobText(Obj, 'schema', Route) <> LiveRouteJobSchema(Route)) or
      (LiveJobText(Obj, 'journal_path', Route) <> JournalPath) or
      (LiveJobText(Obj, 'job_id', Route) <> LiveJobID(JournalPath, Route)) then
        raise ECli.Create('--state belongs to another original journal; use one --state per journal');
    if (Profile <> '') and (LiveJobText(Obj, 'profile_sha256', Route) <> Profile) then
    begin
      if Route = lrAV then
        raise ECli.Create('--state was created with a different model, prompt, generation, ' +
          'decoder kit, audio profile, frames-per-window, stream selection or clock policy profile');
      if Route = lrVideo then
        raise ECli.Create('--state was created with a different model, prompt, generation, ' +
          'decoder, frames-per-window or video-stream profile');
      raise ECli.Create('--state was created with a different model, prompt, generation or audio profile');
    end;
  finally
    Obj.Free;
  end;
end;

procedure LiveWriteJob(const StateDir, JournalPath, Profile: string; const Route: TLiveRoute;
  const SourceExecution, ExecutionSHA: string; const RepeatAudioContext: Boolean);
var
  Obj: TJSONObject;
begin
  Obj := TJSONObject.Create;
  try
    Obj.AddPair('schema', LiveRouteJobSchema(Route));
    Obj.AddPair('job_id', LiveJobID(JournalPath, Route));
    Obj.AddPair('journal_path', JournalPath);
    Obj.AddPair('profile_sha256', Profile);
    if SourceExecution <> '' then
    begin
      Obj.AddPair('source_execution', SourceExecution);
      Obj.AddPair('execution_sha256', ExecutionSHA);
    end;
    if RepeatAudioContext then
      Obj.AddPair('supporting_audio_context', LanguageLiveSupportingAudioContextPolicy);
    Publish(FileSystemPath(LiveChild(StateDir, LiveJobName)), UTF8Of(Obj.ToJSON));  { never replaces }
  finally
    Obj.Free;
  end;
end;

function LiveCaptureStateName(const State: TLanguageLiveCaptureState): string;
begin
  case State of
    llcsStarting: Result := 'starting';
    llcsCapturing: Result := 'capturing';
    llcsRetryWait: Result := 'retry_wait';
    llcsFinished: Result := 'finished';
    llcsStopped: Result := 'stopped';
    llcsFailed: Result := 'failed';
  else
    Result := 'unknown';
  end;
end;

{ Shared live controller. lrAudio is the unchanged live-audio route; lrVideo the
  video-only route over TLanguageLiveVideoAdapter; lrAV the joint route over
  TLanguageLiveAVAdapter. Each route has its own job/profile/run schema and job ID
  prefix, so none restores another. One loop for all three. }
procedure CommandLive(const O: TCliOptions; const Route: TLiveRoute);
const
  PendingWaitMs = 2;                 { pending is "no segment yet", never EOF; not a cap }
var
  ModelPath, SDK, HistoryPath, StateDir, OutPath, StopFile, FinishFile, Prompt, Kind,
    JournalPath, JobID, Profile, HaltReason, WorkJSON, LossJSON, RouteName,
    VideoDecoder, SourceExecution, BaseProfile, ExecutionSHA: string;
  CaptureMode, JournalFinal, AllowMissing, JobExisted, FinishSent, Sealed, HandlerInstalled,
    RunEnded, RecoverLost, LossDetected, HasVideoStream: Boolean;
  VideoRoute, AVRoute, HasAudioStream, RepeatAudioContext: Boolean;
  MaxSegments, Acked, Stored, CStored, CAccepted, CRestored, CEvents, CRecords, COutcomes: Int64;
  WindowFrames, VideoStreamIndex, AudioStreamIndex: Integer;
  AVSelection: TLanguageDecoderSelection;
  AVCfg: TLanguageLiveAVAdapterConfig;
  Options: TLanguageOptions;
  CaptureCfg: TLanguageLiveCaptureConfig;
  Snap: TLanguageLiveCaptureSnapshot;
  Caps: TLanguageCapabilities;
  Audio: TLanguageAudioSourceConfig;
  AdapterCfg: TLanguageLiveAudioAdapterConfig;
  VideoCfg: TLanguageLiveVideoAdapterConfig;
  SourceCfg: TLanguageLiveEpochSourceConfig;
  OwnerCfg: TLanguageLiveResultOwnerConfig;
  History: TLanguageResultHistory;
  Observer: TStopObserver;
  Model: TLanguageModel;
  Session: TLanguageLiveCaptureSession;
  CaptureControl: TLanguageRunCaptureControl;
  CaptureControlFailure: string;
  Owner: TLanguageLiveResultOwner;
  Adapter: TLanguageLiveEpochAdapter;            { audio or video adapter; freed before Owner }
  Source: TLanguageLiveEpochSource;
  ConsumerCfg: TLanguageLiveConsumerConfig;
  Consumer: TLanguageLiveConsumer;               { borrows Model, Source, Owner; freed first }
  Outcome: TLanguageLiveStep;
  Rows, Moved: TJSONArray;
  Root, Obj: TJSONObject;
  I: Integer;

  procedure AddRow(const Acknowledged: Boolean);
  var
    Row: TJSONObject;
  begin
    Row := TJSONObject.Create;
    Rows.AddElement(Row);
    Row.AddPair('id', Outcome.SegmentID);
    AddOwned(Row, 'sequence', JSONInteger(Outcome.Sequence));
    Row.AddPair('history_id', Outcome.Staged.HistoryID);
    Row.AddPair('report_sha256', Outcome.Staged.ReportSHA256);
    Row.AddPair('stop', Outcome.Staged.StopReason);
    AddOwned(Row, 'turn_complete', JSONBoolean(Outcome.Staged.TurnComplete));
    AddOwned(Row, 'acknowledged', JSONBoolean(Acknowledged));
  end;

  procedure JoinCaptureControl;
  begin
    if CaptureControl = nil then Exit;
    CaptureControl.Terminate;
    CaptureControl.WaitFor;
    FinishSent := FinishSent or CaptureControl.FinishRequested;
    if CaptureControl.FailureText <> '' then CaptureControlFailure := CaptureControl.FailureText;
    FreeAndNil(CaptureControl);
  end;

  { Observe the producer's own terminal state, then join it (Free). }
  procedure EndCapture(const StopNow: Boolean);
  begin
    JoinCaptureControl;
    if Session = nil then Exit;
    if StopNow then Session.Stop;
    repeat
      Snap := Session.Snapshot;
      if Snap.State in [llcsFinished, llcsStopped, llcsFailed] then Break;
      LrSleep(PendingWaitMs);
    until False;
    FreeAndNil(Session);
  end;

begin
  { 1. Flags, paths and state only: nothing is started, loaded or written. }
  VideoRoute := Route = lrVideo;                     { visual-only source route only }
  AVRoute := Route = lrAV;
  RouteName := LiveRouteName(Route);
  ModelPath := NeedNonEmpty(O, 'model');
  SDK := NeedNonEmpty(O, 'sdk');
  StateDir := LivePath(O, 'state', True);
  HistoryPath := LivePath(O, 'history', True);
  Kind := '';
  AllowMissing := False;
  WindowFrames := 0;
  HasVideoStream := False;
  VideoStreamIndex := 0;
  VideoDecoder := '';
  HasAudioStream := False;
  AudioStreamIndex := 0;
  AVSelection := Default(TLanguageDecoderSelection);
  if AVRoute then
  begin
    Kind := 'av';
    Prompt := 'Describe this video window and its audio.';
    { Video-only batch size, never a cap: every decoded frame and every audio
      window core of the selected streams is offered once. }
    WindowFrames := Integer(WholeInRange(O, 'frames-per-window', 8, 1, High(Integer)));
    HasVideoStream := OptHas(O, 'video-stream');
    if HasVideoStream then
      VideoStreamIndex := Integer(WholeInRange(O, 'video-stream', 0, 0, High(Integer)));
    HasAudioStream := OptHas(O, 'audio-stream');
    if HasAudioStream then
      AudioStreamIndex := Integer(WholeInRange(O, 'audio-stream', 0, 0, High(Integer)));
    AllowMissing := LiveFlag(O, 'allow-missing-audio', False);
    if AllowMissing and HasAudioStream then
      raise ECli.Create('--allow-missing-audio applies to the best audio stream only; omit --audio-stream');
    AVSelection.HasVideoStream := HasVideoStream;
    AVSelection.VideoStreamIndex := VideoStreamIndex;
    AVSelection.HasAudioStream := HasAudioStream;
    AVSelection.AudioStreamIndex := AudioStreamIndex;
    ValidateLanguageDecoderSelection(AVSelection, True, AllowMissing);
  end
  else if VideoRoute then
  begin
    Kind := 'video';
    Prompt := 'Describe these video frames.';
    { Explicit segmentation size, never a cap: every decoded frame is offered. }
    WindowFrames := Integer(WholeInRange(O, 'frames-per-window', 8, 1, High(Integer)));
    HasVideoStream := OptHas(O, 'video-stream');
    if HasVideoStream then
      VideoStreamIndex := Integer(WholeInRange(O, 'video-stream', 0, 0, High(Integer)));
    { The SDK media kit TLanguageModel resolves for its own decoding; its folder
      is the dependency directory TLanguageLiveVideoAdapter requires. }
    VideoDecoder := LiveChild(LiveChild(LiveChild(LivePath(O, 'sdk', True), 'crosspascal-media'),
      'windows-x64'), 'crosspascal_media_decode.exe');
    if LivePathAttributes(VideoDecoder) = InvalidAttributes then
      raise ECli.Create('live-video needs the SDK media decoder ' + VideoDecoder);
  end
  else
    Prompt := 'Describe this audio segment.';
  if OptHas(O, 'prompt') then Prompt := NeedNonEmpty(O, 'prompt');
  if Trim(Prompt) = '' then raise ECli.Create('--prompt must contain non-blank text');
  if Route = lrAudio then
  begin
    Kind := 'audio';
    if OptHas(O, 'kind') then Kind := OptValue(O, 'kind');
    if (Kind <> 'audio') and (Kind <> 'av') then
      raise ECli.Create('--kind must be audio or av (av analyzes its audio track only)');
    AllowMissing := LiveFlag(O, 'allow-missing-audio', False);
    if AllowMissing and (Kind <> 'av') then
      raise ECli.Create('--allow-missing-audio needs --kind=av');
  end;
  MaxSegments := WholeInRange(O, 'max-segments', 0, 0, High(Int64));
  Options := RunOptions(O);
  OutPath := '';
  if OptHas(O, 'output') then OutPath := PreflightOutput(NeedNonEmpty(O, 'output'));
  StopFile := '';
  if OptHas(O, 'stop-file') then StopFile := FullPath(NeedNonEmpty(O, 'stop-file'));
  FinishFile := '';
  JournalPath := '';
  JobID := '';
  JournalFinal := False;
  RecoverLost := LiveFlag(O, 'recover-producer-lost', False);
  JobExisted := False;
  CaptureCfg := DefaultLanguageLiveCaptureConfig;
  CaptureMode := OptHas(O, 'capture-exe');
  if CaptureMode = OptHas(O, 'journal') then
    raise ECli.Create(RouteName + ' needs exactly one of --journal=FILE or --capture-exe=EXE');
  if CaptureMode then
  begin
    if OptHas(O, 'recover-producer-lost') then
      raise ECli.Create('--recover-producer-lost belongs to an existing --journal');
    if OptHas(O, 'journal-final') then raise ECli.Create('--journal-final belongs to --journal');
    CaptureCfg.Executable := LivePath(O, 'capture-exe', False);
    CaptureCfg.Directory := LivePath(O, 'capture-dir', True);
    CaptureCfg.SessionID := NeedNonEmpty(O, 'session-id');
    CaptureCfg.SourceID := NeedNonEmpty(O, 'source-id');
    if OptHas(O, 'rtsp') = OptHas(O, 'device') then
      raise ECli.Create('capture needs exactly one of --rtsp=URL or --device=lavfi|dshow|gdigrab');
    if OptHas(O, 'rtsp') then
    begin
      if OptHas(O, 'device-input') or (Length(O.DeviceOptions) > 0) then
        raise ECli.Create('--device-input and --device-option belong to --device');
      CaptureCfg.Input := NeedNonEmpty(O, 'rtsp');           { opaque; never printed }
      CaptureCfg.InputNetwork := True;
      if OptHas(O, 'network-transport') then
      begin
        CaptureCfg.NetworkTransport := OptValue(O, 'network-transport');
        if (CaptureCfg.NetworkTransport <> 'tcp') and (CaptureCfg.NetworkTransport <> 'udp') then
          raise ECli.Create('--network-transport must be tcp or udp');
      end;
      CaptureCfg.NetworkTimeoutMs := Cardinal(WholeInRange(O, 'network-timeout-ms', 0, 0,
        High(Integer) div 1000));
    end
    else begin
      if OptHas(O, 'network-transport') or OptHas(O, 'network-timeout-ms') then
        raise ECli.Create('--network-transport and --network-timeout-ms belong to --rtsp');
      CaptureCfg.InputDevice := OptValue(O, 'device');
      if (CaptureCfg.InputDevice <> 'lavfi') and (CaptureCfg.InputDevice <> 'dshow') and
        (CaptureCfg.InputDevice <> 'gdigrab') then
          raise ECli.Create('--device must be lavfi, dshow or gdigrab');
      CaptureCfg.Input := NeedNonEmpty(O, 'device-input');   { opaque; never printed }
      for I := 0 to High(O.DeviceOptions) do
        if Pos('=', O.DeviceOptions[I]) < 2 then
          raise ECli.Create('--device-option ' + IntToStr(I + 1) + ' must be key=value (value not shown)');
      CaptureCfg.InputOptions := Copy(O.DeviceOptions);
    end;
    if OptHas(O, 'reconnect-delay-ms') then
      CaptureCfg.ReconnectDelayMs := Cardinal(WholeInRange(O, 'reconnect-delay-ms', 0, 0, High(Cardinal)));
    if OptHas(O, 'finish-file') then FinishFile := FullPath(NeedNonEmpty(O, 'finish-file'));
    if LiveDirectoryHasEntries(StateDir) then
      raise ECli.Create('capture mode needs an empty --state directory; resume an earlier run with --journal');
  end
  else begin
    for I := Low(LiveCaptureFlags) to High(LiveCaptureFlags) do
      if OptHas(O, LiveCaptureFlags[I]) then
        raise ECli.Create('--' + LiveCaptureFlags[I] + ' belongs to capture mode, not --journal');
    if Length(O.DeviceOptions) > 0 then
      raise ECli.Create('--device-option belongs to capture mode');
    JournalPath := LivePath(O, 'journal', False);
    if not OptHas(O, 'journal-final') then
      raise ECli.Create('--journal needs an explicit --journal-final=true|false');
    JournalFinal := LiveFlag(O, 'journal-final', False);
    if RecoverLost and JournalFinal then
      raise ECli.Create('producer-loss recovery requires --journal-final=false; it preserves the unterminated journal');
    JobID := LiveJobID(JournalPath, Route);
    JobExisted := LivePathAttributes(LiveChild(StateDir, LiveJobName)) <> InvalidAttributes;
    if JobExisted then
      LiveCheckJob(StateDir, JournalPath, '', Route)
    else if LiveDirectoryHasEntries(StateDir) then
      raise ECli.Create('--state is neither empty nor a ' + RouteName + ' job directory');
  end;
  Caps := TLanguageModel.Inspect(ModelPath);             { manifest preview; no native library }
  try
    SourceExecution := ResolveLanguageLiveSourceExecution(StateDir, 'auto');
  except
    on E: ELanguageLiveProfile do raise ECli.Create(E.UnicodeMessage);
  end;
  if AVRoute then
  begin
    if not Caps.SupportsImages then
      raise ECli.Create('live-av needs a model that accepts images: ' + Caps.ImageExplanation);
    if not Caps.SupportsAudio then
      raise ECli.Create('live-av needs a model with a native audio encoder: ' + Caps.AudioExplanation);
  end
  else if VideoRoute then
  begin
    if not Caps.SupportsImages then
      raise ECli.Create('live-video needs a model that accepts images: ' + Caps.ImageExplanation);
  end
  else if not Caps.SupportsAudio then
    raise ECli.Create('live-audio needs a model with a native audio encoder: ' + Caps.AudioExplanation);
  History := nil;
  Observer := nil;
  Model := nil;
  Session := nil;
  CaptureControl := nil;
  CaptureControlFailure := '';
  Owner := nil;
  Adapter := nil;
  Source := nil;
  Consumer := nil;
  Root := nil;
  Rows := TJSONArray.Create;
  HandlerInstalled := False;
  FinishSent := False;
  Sealed := False;
  RunEnded := False;
  Acked := 0;
  Stored := 0;
  CStored := 0;
  CAccepted := 0;
  CRestored := 0;
  CEvents := 0;
  CRecords := 0;
  COutcomes := 0;
  HaltReason := '';
  WorkJSON := '';
  LossJSON := '';
  LossDetected := False;
  Profile := '';
  Snap := Default(TLanguageLiveCaptureSnapshot);
  Audio := Default(TLanguageAudioSourceConfig);
  try
    History := TLanguageResultHistory.Create(HistoryPath);  { outlives owner, adapter, source }
    Observer := TStopObserver.Create(StopFile);
    if LrGetConsoleOutputCP <> 0 then
    begin
      if not LrSetConsoleCtrlHandler(@ConsoleControl, 1) then
        RaiseCode('Cannot register cooperative console cancellation', LrGetLastError);
      HandlerInstalled := True;
    end;
    if Observer.ShouldStop then
      raise ECli.Create('A stop was requested before the model was loaded');
    Model := TLanguageModel.Create;
    try
      Model.ShouldStop := Observer.ShouldStop;             { assigned once, before any operation }
      Model.Load(ModelPath, SDK);
      Caps := Model.Capabilities;
      try
        RepeatAudioContext := ResolveLanguageLiveSupportingAudioContext(StateDir, 'auto',
          AVRoute and (SourceExecution <> '') and LiveSupportsSupportingAudioContext(Caps));
      except
        on E: ELanguageLiveProfile do raise ECli.Create(E.UnicodeMessage);
      end;
      if AVRoute then
      begin
        { Actual loaded session: images, native audio and ordered mixed parts. }
        if not Caps.SupportsImages then
          raise ECli.Create('live-av needs a model that accepts images: ' + Caps.ImageExplanation);
        if not Caps.SupportsAudio then
          raise ECli.Create('live-av needs a model with a native audio encoder: ' + Caps.AudioExplanation);
        if not Caps.SupportsOrderedInputs then
          raise ECli.Create('live-av needs a loaded session that accepts ordered image and audio windows');
        Audio := Model.ResolvedAudioSourceConfig;          { actual rate, window, decoder, resampler }
        if Length(Audio.DecoderArguments) > 0 then
          raise ECli.Create('The loaded model carries explicit audio decoder arguments; ' +
            'TLanguageLiveAVSourceConfig has no field for them, so live-av refuses instead of dropping them');
        Audio.DecoderExecutable := FullPath(Audio.DecoderExecutable);
        Audio.ResamplerLibrary := FullPath(Audio.ResamplerLibrary);
        Audio.DependencyDirectory := FullPath(Audio.DependencyDirectory);
        if (Length(Audio.DependencyDirectory) > 3) and
          (Audio.DependencyDirectory[Length(Audio.DependencyDirectory)] = '\') then
            SetLength(Audio.DependencyDirectory, Length(Audio.DependencyDirectory) - 1);
        if not SameText(ExtractFileDir(Audio.DecoderExecutable), Audio.DependencyDirectory) or
          not SameText(ExtractFileDir(Audio.ResamplerLibrary), Audio.DependencyDirectory) or
          not SameText(ExtractFileExt(Audio.ResamplerLibrary), '.dll') then
            raise ECli.Create('live-av needs the resolved decoder and resampler DLL in one decoder kit folder');
        Profile := LiveAVProfileSHA256(ModelPath, Prompt, AllowMissing, Caps, Options, Audio,
          AVSelection, WindowFrames, RepeatAudioContext);
      end
      else if VideoRoute then
      begin
        { Actual loaded session (Gemma ordered media or native Qwen video windows). }
        if not Caps.SupportsImages then
          raise ECli.Create('live-video needs a model that accepts images: ' + Caps.ImageExplanation);
        if not Caps.SupportsOrderedInputs then
          raise ECli.Create('live-video needs a loaded session that accepts ordered frame windows');
        Profile := LiveVideoProfileSHA256(ModelPath, Prompt, VideoDecoder, Caps, Options,
          WindowFrames, HasVideoStream, VideoStreamIndex);
      end
      else begin
        Audio := Model.ResolvedAudioSourceConfig;          { actual rate, window, decoder, resampler }
        if Length(Audio.DecoderArguments) > 0 then
          raise ECli.Create('The loaded model carries explicit audio decoder arguments; ' +
            'TLanguageLiveAudioAdapterConfig has no field for them, so live-audio refuses instead of dropping them');
        Profile := LiveProfileSHA256(ModelPath, Prompt, Kind, AllowMissing, Caps, Options, Audio);
      end;
      BaseProfile := Profile;
      ExecutionSHA := '';
      if SourceExecution <> '' then
      begin
        try
          ExecutionSHA := LiveExecutionSHA256(SDK, Caps);
        except
          on E: ELanguageLiveProfile do raise ECli.Create(E.UnicodeMessage);
        end;
        Profile := LanguageMixedLiveProfileSHA256(BaseProfile, ExecutionSHA, Options.AnswerMode);
      end;
      try
        if CaptureMode then
        begin
          Session := TLanguageLiveCaptureSession.Create(CaptureCfg);   { the producer starts here }
          if FinishFile <> '' then
            CaptureControl := TLanguageRunCaptureControl.StartWatching(Session, FileSystemPath(FinishFile));
          JournalPath := Session.JournalPath;
          JobID := LiveJobID(JournalPath, Route);
          LiveWriteJob(StateDir, JournalPath, Profile, Route, SourceExecution, ExecutionSHA,
            RepeatAudioContext);
        end
        else if JobExisted then
          LiveCheckJob(StateDir, JournalPath, Profile, Route)
        else
          LiveWriteJob(StateDir, JournalPath, Profile, Route, SourceExecution, ExecutionSHA,
            RepeatAudioContext);
        OwnerCfg := Default(TLanguageLiveResultOwnerConfig);
        OwnerCfg.StateDirectory := LiveEnsureDirectory(LiveChild(StateDir, 'owner'));
        OwnerCfg.JobID := JobID;
        OwnerCfg.ProfileSHA256 := Profile;
        if SourceExecution <> '' then
        begin
          OwnerCfg.MixedEvidenceBaseProfileSHA256 := BaseProfile;
          OwnerCfg.MixedEvidenceExecutionSHA256 := ExecutionSHA;
          OwnerCfg.MixedEvidenceAnswerMode := LanguageAnswerModeName(Options.AnswerMode);
        end;
        Owner := TLanguageLiveResultOwner.Create(OwnerCfg, History);
        if AVRoute then
        begin
          { ArchivePath, SourceID and EpochID stay blank: the adapter sets them from
            each actual epoch context. }
          AVCfg := DefaultLanguageLiveAVAdapterConfig;
          AVCfg.Source.DecoderExecutable := Audio.DecoderExecutable;
          AVCfg.Source.DependencyDirectory := Audio.DependencyDirectory;
          AVCfg.Source.ResamplerLibrary := Audio.ResamplerLibrary;
          AVCfg.Source.WorkspaceRoot := LiveEnsureDirectory(LiveChild(StateDir, 'replays'));
          AVCfg.Source.Prompt := Prompt;
          AVCfg.Source.WindowFrames := WindowFrames;
          AVCfg.Source.ModelRate := Audio.ModelRate;
          AVCfg.Source.AudioProfile := Audio.Profile;
          AVCfg.Source.Selection := AVSelection;
          AVCfg.Source.AllowMissingAudio := AllowMissing;
          AVCfg.Source.RepeatAudioContext := RepeatAudioContext;
          Owner.BindAdapterCallbacks(AVCfg);               { joint AV overload }
          Adapter := TLanguageLiveAVAdapter.Create(AVCfg);
        end
        else if VideoRoute then
        begin
          { ArchivePath, SourceID and EpochID stay blank: the adapter sets them from
            each actual epoch context. No audio selection is passed. }
          VideoCfg := DefaultLanguageLiveVideoAdapterConfig;
          VideoCfg.Source.DecoderExecutable := VideoDecoder;
          VideoCfg.Source.DependencyDirectory := ExtractFileDir(VideoDecoder);
          VideoCfg.Source.WorkspaceRoot := LiveEnsureDirectory(LiveChild(StateDir, 'replays'));
          VideoCfg.Source.Prompt := Prompt;
          VideoCfg.Source.WindowFrames := WindowFrames;
          VideoCfg.Source.Selection.HasVideoStream := HasVideoStream;
          VideoCfg.Source.Selection.VideoStreamIndex := VideoStreamIndex;
          Owner.BindAdapterCallbacks(VideoCfg);            { video overload }
          Adapter := TLanguageLiveVideoAdapter.Create(VideoCfg);
        end
        else begin
          AdapterCfg := DefaultLanguageLiveAudioAdapterConfig;
          AdapterCfg.DecoderExecutable := Audio.DecoderExecutable;
          AdapterCfg.ResamplerLibrary := Audio.ResamplerLibrary;
          AdapterCfg.DependencyDirectory := Audio.DependencyDirectory;
          AdapterCfg.WorkspaceRoot := LiveEnsureDirectory(LiveChild(StateDir, 'replays'));
          AdapterCfg.ModelRate := Audio.ModelRate;
          AdapterCfg.Profile := Audio.Profile;
          AdapterCfg.Prompt := Prompt;
          if Kind = 'av' then
            AdapterCfg.SourceKind := lmkVideo               { audio track only; video kept as records }
          else
            AdapterCfg.SourceKind := lmkAudio;
          AdapterCfg.AllowMissingAudio := AllowMissing;
          Owner.BindAdapterCallbacks(AdapterCfg);
          Adapter := TLanguageLiveAudioAdapter.Create(AdapterCfg);
        end;
        SourceCfg := DefaultLanguageLiveEpochSourceConfig;
        SourceCfg.Journal.JournalPath := JournalPath;
        SourceCfg.Journal.CursorPath := LiveChild(StateDir, 'cursor.json');
        SourceCfg.Work.JournalPath := JournalPath;
        SourceCfg.Work.StatePath := LiveChild(StateDir, 'work.json');
        SourceCfg.Work.JobID := JobID;
        SourceCfg.Work.ProfileSHA256 := Profile;
        Source := TLanguageLiveEpochSource.Create(SourceCfg, Adapter);
        if RecoverLost then Source.EnableProducerLostRecovery;
        if JournalFinal and not Source.ProducerLost then
        begin
          Source.SealJournal;                              { caller declared its producer joined }
          Sealed := True;
        end;
        ConsumerCfg := Default(TLanguageLiveConsumerConfig);
        ConsumerCfg.Model := Model;
        ConsumerCfg.Source := Source;
        ConsumerCfg.Owner := Owner;
        ConsumerCfg.Options := Options;
        ConsumerCfg.ShouldStop := Observer.ShouldStop;     { same callback as Model.ShouldStop }
        Consumer := TLanguageLiveConsumer.Create(ConsumerCfg);
        try
          while HaltReason = '' do
          begin
            if Observer.ShouldStop then
            begin
              HaltReason := 'stop_requested';
              Break;
            end;
            if Session <> nil then
            begin
              if CaptureControl <> nil then
              begin
                FinishSent := FinishSent or CaptureControl.FinishRequested;
                if CaptureControl.FailureText <> '' then
                  raise ECli.Create(CaptureControl.FailureText);
              end;
              if Session.Snapshot.State in [llcsFinished, llcsStopped, llcsFailed] then
              begin
                EndCapture(False);                         { terminal state observed; joined }
                if CaptureControlFailure <> '' then raise ECli.Create(CaptureControlFailure);
                Source.SealJournal;                        { a missing terminal now fails }
                Sealed := True;
              end;
            end;
            try
              Outcome := Consumer.Step;                    { at most one GenerateNext }
            except
              on E: Exception do
              begin
                Stored := Consumer.Stored;                 { a staged entry still counts }
                if E is ELanguageLiveConsumer then
                  raise ECli.Create(ELanguageLiveConsumer(E).UnicodeMessage);  { same class/text }
                raise;
              end;
            end;
            Stored := Consumer.Stored;
            case Outcome.Kind of
              llsStopped:
                begin
                  if Outcome.HasStaged then AddRow(False); { complete, stored, not ACKed }
                  HaltReason := 'stop_requested';
                end;
              llsEnd:
                if Source.ProducerLost then
                  HaltReason := 'producer_lost_drained'
                else
                  HaltReason := 'run_ended';
              llsPending: LrSleep(PendingWaitMs);
              llsIncomplete:
                begin
                  AddRow(False);
                  if Observer.ShouldStop then
                    HaltReason := 'stop_requested'
                  else
                    HaltReason := 'incomplete_generation';
                end;
              llsAcknowledged:
                begin
                  Acked := Consumer.Acknowledged;
                  AddRow(True);
                  if (MaxSegments > 0) and (Acked >= MaxSegments) then HaltReason := 'max_segments';
                end;
            end;
          end;
        except
          on E: Exception do
            if Stored > 0 then
              raise ECli.Create(ErrorText(E) + ' [' + string(E.ClassName) + ']; ' + IntToStr(Stored) +
                ' results were stored in history; journal, archives, receipts and state are kept')
            else
              raise;
        end;
        EndCapture(True);                                  { stop + join when still running }
        if CaptureControlFailure <> '' then raise ECli.Create(CaptureControlFailure);
        RunEnded := Source.RunEnded;
        WorkJSON := Source.WorkSnapshotJSON;
        LossDetected := Source.ProducerLost;
        LossJSON := Source.ProducerLostJSON;
        CStored := Owner.StoredResults;
        CAccepted := Owner.AcceptedSegments;
        CRestored := Owner.RestoredSegments;
        CEvents := Owner.EventReceipts;
        CRecords := Owner.RecordRows;
        COutcomes := Owner.EpochOutcomes;
      finally
        FreeAndNil(Consumer);                              { owns nothing; before Source/Owner }
        JoinCaptureControl;                                { borrowed session stays alive until joined }
        FreeAndNil(Session);                               { Stop + join; files kept }
        if Source <> nil then
          try
            Source.Stop;                                   { frees the replay; never ACKs }
          finally
            FreeAndNil(Source);
          end;
        FreeAndNil(Adapter);
        FreeAndNil(Owner);                                 { after source and adapter }
      end;
    finally
      try
        Model.Unload;
      finally
        FreeAndNil(Model);
      end;
    end;
    Root := TJSONObject.Create;
    if AVRoute then
      Root.AddPair('schema', 'crosspascal.language.live-av-run.v1')
    else if VideoRoute then
      Root.AddPair('schema', 'crosspascal.language.live-video-run.v1')
    else
      Root.AddPair('schema', 'crosspascal.language.live-audio-run.v1');
    AddOwned(Root, 'capabilities', CapabilitiesObject(Caps, 'loaded_session'));
    Obj := TJSONObject.Create;
    AddOwned(Root, 'analysis', Obj);
    if AVRoute then
    begin
      Obj.AddPair('analysis_scope', 'selected_av_windows');
      Obj.AddPair('analyzed_streams', 'selected_video_and_selected_audio');
      Obj.AddPair('source_media_kind', Kind);
      AddOwned(Obj, 'decoder_selection', LanguageDecoderSelectionJSON(AVSelection, True, AllowMissing));
      AddOwned(Obj, 'allow_missing_audio', JSONBoolean(AllowMissing));
      AddOwned(Obj, 'frames_per_window', JSONInteger(WindowFrames));
      Obj.AddPair('window_policy', 'audio_core_joint_windows_and_video_only_batches_of_frames_per_window');
      Obj.AddPair('source_clock_policy', LiveAVClockPolicy);
      Obj.AddPair('frame_selection', 'every_decoded_frame_of_selected_stream');
      Obj.AddPair('audio_selection', 'every_window_core_of_selected_stream');
      Obj.AddPair('audio_route', 'loaded_model_native_audio_encoder');
      AddOwned(Obj, 'asr_composition', JSONBoolean(False));
      AddOwned(Obj, 'model_rate', JSONInteger(Audio.ModelRate));
      AddOwned(Obj, 'window_maximum', JSONInteger(Audio.Profile.Maximum));
      AddOwned(Obj, 'window_left', JSONInteger(Audio.Profile.Left));
      AddOwned(Obj, 'window_right', JSONInteger(Audio.Profile.Right));
      AddOwned(Obj, 'window_quantum', JSONInteger(Audio.Profile.Quantum));
    end
    else if VideoRoute then
    begin
      Obj.AddPair('analysis_scope', 'selected_video_windows');
      Obj.AddPair('analyzed_stream', 'selected_video_only');
      Obj.AddPair('source_media_kind', Kind);
      if HasVideoStream then
        AddOwned(Obj, 'video_stream', JSONInteger(VideoStreamIndex))
      else
        Obj.AddPair('video_stream', 'best');
      AddOwned(Obj, 'frames_per_window', JSONInteger(WindowFrames));
      Obj.AddPair('window_policy', 'contiguous_selected_original_frames_fixed_count');
      Obj.AddPair('frame_selection', 'every_decoded_frame_of_selected_stream');
      AddOwned(Obj, 'audio_not_analyzed', JSONBoolean(True));
    end
    else begin
      Obj.AddPair('analyzed_track', 'selected_audio_only');
      Obj.AddPair('source_media_kind', Kind);
      AddOwned(Obj, 'allow_missing_audio', JSONBoolean(AllowMissing));
      AddOwned(Obj, 'video_frames_analyzed', JSONBoolean(False));
      AddOwned(Obj, 'model_rate', JSONInteger(Audio.ModelRate));
      AddOwned(Obj, 'window_maximum', JSONInteger(Audio.Profile.Maximum));
      AddOwned(Obj, 'window_left', JSONInteger(Audio.Profile.Left));
      AddOwned(Obj, 'window_right', JSONInteger(Audio.Profile.Right));
      AddOwned(Obj, 'window_quantum', JSONInteger(Audio.Profile.Quantum));
    end;
    AddOwned(Obj, 'max_segments', JSONInteger(MaxSegments));
    Obj := TJSONObject.Create;
    AddOwned(Root, 'source', Obj);
    if CaptureMode then
      Obj.AddPair('mode', 'capture')
    else
      Obj.AddPair('mode', 'journal');
    Obj.AddPair('journal_path', JournalPath);
    AddOwned(Obj, 'journal_sealed', JSONBoolean(Sealed));
    if CaptureMode then
    begin
      Obj.AddPair('session_id', CaptureCfg.SessionID);
      Obj.AddPair('source_id', CaptureCfg.SourceID);
      if CaptureCfg.InputNetwork then
        Obj.AddPair('input_kind', 'network_rtsp')
      else begin
        Obj.AddPair('input_kind', 'device');
        Obj.AddPair('input_device', CaptureCfg.InputDevice);
      end;
      AddOwned(Obj, 'finish_requested', JSONBoolean(FinishSent));
      Obj.AddPair('capture_run_id', Snap.RunID);
      Obj.AddPair('capture_state', LiveCaptureStateName(Snap.State));
      AddOwned(Obj, 'epochs_started', JSONInteger(Snap.EpochOrdinal));
      AddTextOrNull(Obj, 'capture_failure', Snap.FailureText);
    end
    else
      AddOwned(Obj, 'journal_final_declared', JSONBoolean(JournalFinal));
    AddOwned(Obj, 'recovery_requested', JSONBoolean(RecoverLost));
    AddOwned(Obj, 'producer_lost', JSONBoolean(LossDetected));
    if LossDetected then
      AddOwned(Obj, 'producer_lost_proof', ParseObject(LossJSON));
    Obj := TJSONObject.Create;
    AddOwned(Root, 'job', Obj);
    Obj.AddPair('state_directory', StateDir);
    Obj.AddPair('job_id', JobID);
    Obj.AddPair('profile_sha256', Profile);
    AddOwned(Obj, 'resumed_existing_job', JSONBoolean(JobExisted));
    Obj := TJSONObject.Create;
    AddOwned(Root, 'results', Obj);
    AddOwned(Obj, 'history_entries_stored', JSONInteger(CStored));
    AddOwned(Obj, 'receipts_written', JSONInteger(CAccepted));
    AddOwned(Obj, 'receipts_restored', JSONInteger(CRestored));
    AddOwned(Obj, 'acknowledged_this_run', JSONInteger(Acked));
    AddOwned(Obj, 'event_receipts_written', JSONInteger(CEvents));
    AddOwned(Obj, 'source_record_rows_written', JSONInteger(CRecords));
    AddOwned(Obj, 'epoch_outcomes_written', JSONInteger(COutcomes));
    Obj.AddPair('history_directory', HistoryPath);
    Moved := Rows;
    Rows := nil;
    AddOwned(Root, 'segments', Moved);
    Root.AddPair('halt', HaltReason);
    AddOwned(Root, 'run_ended', JSONBoolean(RunEnded));
    AddOwned(Root, 'work_state', ParseObject(WorkJSON));
    AddOwned(Root, 'whole_original_source_model_analysis', JSONBoolean(False));
    try
      Emit(Root.ToJSON, OutPath);
    except
      on E: Exception do
        if Stored > 0 then
          raise ECli.Create(ErrorText(E) + '; ' + IntToStr(Stored) +
            ' history results and all live state are kept')
        else
          raise;
    end;
  finally
    if HandlerInstalled then LrSetConsoleCtrlHandler(@ConsoleControl, 0);
    Root.Free;
    Rows.Free;
    Observer.Free;
    History.Free;
  end;
end;

procedure CommandLiveAudio(const O: TCliOptions);
begin
  CommandLive(O, lrAudio);
end;

procedure CommandLiveVideo(const O: TCliOptions);
begin
  CommandLive(O, lrVideo);
end;

procedure CommandLiveAV(const O: TCliOptions);
begin
  CommandLive(O, lrAV);
end;

procedure WriteError(const E: Exception);
var
  Obj: TJSONObject;
  Bytes: TBytes;
begin
  try
    Obj := TJSONObject.Create;
    try
      Obj.AddPair('schema', 'crosspascal.language.error.v1');
      Obj.AddPair('error', Sanitized(string(E.ClassName)));
      Obj.AddPair('message', Sanitized(ErrorText(E)));
      Obj.AddPair('stop_requested', JSONBoolean(StopRequested));
      Bytes := TEncoding.UTF8.GetBytes(Sanitized(Obj.ToJSON) + #10);
    finally
      Obj.Free;
    end;
    WriteAll(LrGetStdHandle(StdError), Bytes);
  except
    { nothing further can be reported }
  end;
end;

function IsCommand(const S: string): Boolean;
begin
  Result := (S = 'inspect') or (S = 'run') or (S = 'history-read') or
    (S = 'history-search') or (S = 'proposal-check') or (S = 'pdf') or (S = 'live-audio') or
    (S = 'live-video') or (S = 'live-av');
end;

var
  Args: TArray<string>;
  Command: string;
  OldCP: Cardinal;
begin
  OldCP := LrGetConsoleOutputCP;
  if OldCP <> 0 then LrSetConsoleOutputCP(CodePageUTF8);   { best effort, display only }
  try
    try
      Args := ReadWindowsArguments;
      if Length(Args) < 2 then raise ECli.Create('A command is required; run LanguageRun --help');
      Command := Args[1];
      if ((Command = '--help') and (Length(Args) = 2)) or
        (IsCommand(Command) and (Length(Args) = 3) and (Args[2] = '--help')) then
          WriteAll(LrGetStdHandle(StdOutput), UTF8Of(HelpText))
      else if Command = 'inspect' then
        CommandInspect(ParseOptions(Args, ['model', 'output']))
      else if Command = 'run' then
        CommandRun(ParseOptions(Args, ['model', 'sdk', 'input', 'prompt', 'image', 'history',
          'tools', 'tokens', 'sampling', 'effort', 'answer-mode', 'temperature', 'top-p', 'top-k',
          'repetition-penalty', 'seed', 'system', 'plain', 'stop-file', 'output']))
      else if Command = 'history-read' then
        CommandHistoryRead(ParseOptions(Args, ['history', 'id', 'output']))
      else if Command = 'history-search' then
        CommandHistorySearch(ParseOptions(Args, ['history', 'query', 'max-results', 'output']))
      else if Command = 'proposal-check' then
        CommandProposalCheck(ParseOptions(Args, ['tools', 'report', 'output']))
      else if Command = 'pdf' then
        CommandPdf(ParseOptions(Args, ['model', 'sdk', 'document', 'renderer', 'pdfium',
          'workspace', 'history', 'state', 'prompt', 'tokens', 'sampling', 'effort', 'answer-mode', 'temperature',
          'top-p', 'top-k', 'repetition-penalty', 'seed', 'system', 'plain', 'stop-file',
          'output', 'first-page', 'page-count', 'dpi', 'tile-width', 'tile-height',
          'max-page-pixels', 'native-text-limit', 'max-payload-bytes', 'keep-derived-files']))
      else if Command = 'live-audio' then
        CommandLiveAudio(ParseOptions(Args, ['model', 'sdk', 'state', 'history', 'prompt', 'kind',
          'allow-missing-audio', 'journal', 'journal-final', 'recover-producer-lost', 'capture-exe', 'capture-dir',
          'session-id', 'source-id', 'rtsp', 'device', 'device-input', 'device-option',
          'network-transport', 'network-timeout-ms', 'reconnect-delay-ms', 'finish-file',
          'stop-file', 'max-segments', 'output', 'tokens', 'sampling', 'effort', 'answer-mode', 'temperature',
          'top-p', 'top-k', 'repetition-penalty', 'seed', 'system', 'plain']))
      else if Command = 'live-video' then
        CommandLiveVideo(ParseOptions(Args, ['model', 'sdk', 'state', 'history', 'prompt',
          'frames-per-window', 'video-stream', 'journal', 'journal-final', 'recover-producer-lost',
          'capture-exe', 'capture-dir', 'session-id', 'source-id', 'rtsp', 'device', 'device-input',
          'device-option', 'network-transport', 'network-timeout-ms', 'reconnect-delay-ms',
          'finish-file', 'stop-file', 'max-segments', 'output', 'tokens', 'sampling', 'effort', 'answer-mode',
          'temperature', 'top-p', 'top-k', 'repetition-penalty', 'seed', 'system', 'plain']))
      else if Command = 'live-av' then
        CommandLiveAV(ParseOptions(Args, ['model', 'sdk', 'state', 'history', 'prompt',
          'frames-per-window', 'video-stream', 'audio-stream', 'allow-missing-audio', 'journal',
          'journal-final', 'recover-producer-lost', 'capture-exe', 'capture-dir', 'session-id',
          'source-id', 'rtsp', 'device', 'device-input', 'device-option', 'network-transport',
          'network-timeout-ms', 'reconnect-delay-ms', 'finish-file', 'stop-file', 'max-segments',
          'output', 'tokens', 'sampling', 'effort', 'answer-mode', 'temperature', 'top-p', 'top-k',
          'repetition-penalty', 'seed', 'system', 'plain']))
      else
        raise ECli.Create('Unknown command; run LanguageRun --help');
    except
      on E: Exception do
      begin
        WriteError(E);
        ExitCode := 1;
      end;
    end;
  finally
    if OldCP <> 0 then LrSetConsoleOutputCP(OldCP);
  end;
end.
