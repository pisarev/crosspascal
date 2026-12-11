{ Copyright (c) 2026 Yuriy Pisarev }
unit LanguageRun.CaptureControl;

{$IFDEF FPC}{$MODE DELPHIUNICODE}{$ENDIF}
{$B-}

interface

uses
  {$IFDEF FPC}Windows, SysUtils, Classes{$ELSE}Winapi.Windows, System.SysUtils,
  System.Classes{$ENDIF}, LanguageLiveCaptureSession;

type
  { Borrows Session. The owner must terminate/join/free this control before
    freeing Session. No model operation or TVM call runs on this thread. }
  TLanguageRunCaptureControl = class(TThread)
  private
    FSession: TLanguageLiveCaptureSession;
    FFinishPath: string;
    FRequested: Integer;
    FDone: Integer;
    FWatchingStarted: Boolean;
    FFailure: string;
  protected
    procedure Execute; override;
  public
    constructor Create(const Session: TLanguageLiveCaptureSession; const FinishPath: string);
    class function StartWatching(const Session: TLanguageLiveCaptureSession;
      const FinishPath: string): TLanguageRunCaptureControl; static;
    destructor Destroy; override;
    function FinishRequested: Boolean;
    function FailureText: string;
  end;

implementation

constructor TLanguageRunCaptureControl.Create(const Session: TLanguageLiveCaptureSession;
  const FinishPath: string);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FSession := Session;
  FFinishPath := FinishPath;
end;

class function TLanguageRunCaptureControl.StartWatching(const Session: TLanguageLiveCaptureSession;
  const FinishPath: string): TLanguageRunCaptureControl;
begin
  Result := TLanguageRunCaptureControl.Create(Session, FinishPath);
  try
    Result.Start;
    Result.FWatchingStarted := True;
  except
    Result.Free;
    raise;
  end;
end;

destructor TLanguageRunCaptureControl.Destroy;
begin
  if FWatchingStarted then
  begin
    Terminate;
    WaitFor;
  end;
  inherited;
end;

function TLanguageRunCaptureControl.FinishRequested: Boolean;
begin
  Result := InterlockedCompareExchange(FRequested, 0, 0) <> 0;
end;

function TLanguageRunCaptureControl.FailureText: string;
begin
  Result := '';
  if InterlockedCompareExchange(FDone, 0, 0) <> 0 then Result := FFailure;
end;

procedure TLanguageRunCaptureControl.Execute;
var
  Attributes, Code: DWORD;
begin
  try
    try
      if (FSession = nil) or (FFinishPath = '') or (Pos(#0, FFinishPath) <> 0) then
        raise Exception.Create('Invalid capture finish control');
      while not Terminated do
      begin
        Attributes := GetFileAttributesW(PWideChar(FFinishPath));
        if Attributes <> INVALID_FILE_ATTRIBUTES then
        begin
          FSession.RequestFinish;
          InterlockedExchange(FRequested, 1);
          Exit;
        end;
        Code := GetLastError;
        if (Code <> ERROR_FILE_NOT_FOUND) and (Code <> ERROR_PATH_NOT_FOUND) then
          raise Exception.Create('Capture finish control failed with Windows error ' +
            IntToStr(Int64(Code)));
        Sleep(10);
      end;
    except
      on E: Exception do
      begin
        {$IFDEF FPC}FFailure := string(E.ClassName) + ': ' + UTF8Decode(E.Message);
        {$ELSE}FFailure := E.ClassName + ': ' + E.Message;{$ENDIF}
        if FSession <> nil then FSession.Stop;
      end;
    end;
  finally
    InterlockedExchange(FDone, 1);
  end;
end;

end.
