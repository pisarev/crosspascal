{ ************************************************************************** }
{                                                                            }
{ CrossPascalConvert.Form                                                    }
{                                                                            }
{ Copyright © 2026 Yuriy Pisarev                                             }
{                                                                            }
{ ************************************************************************** }

unit CrossPascalConvert.Form;

{$IFDEF FPC}{$MODE DELPHIUNICODE}{$ENDIF}

interface

uses
  {$IFDEF FPC}Windows, Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls
  {$ELSE}Winapi.Windows, System.Classes, System.SysUtils, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls{$ENDIF},
  CrossPascalConvert.Native, CrossPascalConvert.Yolo;

type
  TConverterForm = class(TForm)
  private
    FProfile: TComboBox;
    FYolo: TYoloConverter;
    FSourceLabel: TLabel;
    FSource: TEdit;
    FProjector: TEdit;
    FProjectorLabel: TLabel;
    FOutput: TEdit;
    FArchitecture: TEdit;
    FContext: TEdit;
    FChunk: TEdit;
    FProjectorBrowse: TButton;
    FPreview: TButton;
    FBuild: TButton;
    FOpenOutput: TButton;
    FReport: TMemo;
    FTimer: TTimer;
    FProcess: THandle;
    FLogFile: string;
    FLogSize: Int64;
    FDestination: string;
    FInspecting: Boolean;
    function Selected: TConverterProfile;
    function IsYoloSelected: Boolean;
    function YoloIndex: Integer;
    function SelectedTitle: string;
    function AddLabel(const CaptionText: string; const Left, Top: Integer): TLabel;
    function AddEdit(const Left, Top, Width: Integer; const Stretch: Boolean): TEdit;
    function AddButton(const CaptionText: string; const Left, Top: Integer;
      const OnPressed: TNotifyEvent; const OnRight: Boolean = False): TButton;
    function Request: TConversionCommand;
    procedure ProfileChanged(Sender: TObject);
    procedure BrowseSource(Sender: TObject);
    procedure BrowseProjector(Sender: TObject);
    procedure BrowseOutput(Sender: TObject);
    procedure Preview(Sender: TObject);
    procedure Build(Sender: TObject);
    procedure ShowOutput(Sender: TObject);
    procedure UpdateProgress(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  ConverterForm: TConverterForm;

implementation

uses
  {$IFDEF FPC}Dialogs, ShellAPI{$ELSE}Vcl.Dialogs, Vcl.FileCtrl, Winapi.ShellAPI{$ENDIF};

const
  Margin = 16;
  ButtonWidth = 112;
  ControlHeight = 30;
  FieldWidth = 482;
  RightButton = Margin + FieldWidth + 8;

function UIString(const Value: UnicodeString): {$IFDEF FPC}UTF8String{$ELSE}string{$ENDIF};
begin
  {$IFDEF FPC}Result := UTF8Encode(Value);
  {$ELSE}Result := Value;{$ENDIF}
end;

function EditText(const Edit: TEdit): string;
begin
  {$IFDEF FPC}Result := UTF8Decode(Edit.Text);
  {$ELSE}Result := Edit.Text;{$ENDIF}
end;

function SelectFolder(const Title: string; var Folder: string): Boolean;
{$IFDEF FPC}
var
  Dialog: TSelectDirectoryDialog;
{$ENDIF}
begin
  {$IFDEF FPC}
  Dialog := TSelectDirectoryDialog.Create(nil);
  try
    Dialog.Title := UIString(Title);
    if DirectoryExists(Folder) then Dialog.InitialDir := UIString(Folder);
    Result := Dialog.Execute;
    if Result then Folder := UTF8Decode(Dialog.FileName);
  finally
    Dialog.Free;
  end;
  {$ELSE}
  Result := Vcl.FileCtrl.SelectDirectory(Title, '', Folder);
  {$ENDIF}
end;

function SelectFile(const Title, Filter: string; var FileName: string): Boolean;
var
  Dialog: TOpenDialog;
begin
  Dialog := TOpenDialog.Create(nil);
  try
    Dialog.Title := UIString(Title);
    Dialog.Filter := UIString(Filter);
    Dialog.Options := Dialog.Options + [ofFileMustExist, ofPathMustExist, ofNoChangeDir];
    Dialog.FileName := UIString(FileName);
    Result := Dialog.Execute;
    if Result then
      {$IFDEF FPC}FileName := UTF8Decode(Dialog.FileName);
      {$ELSE}FileName := Dialog.FileName;{$ENDIF}
  finally
    Dialog.Free;
  end;
end;

function TConverterForm.AddLabel(const CaptionText: string; const Left, Top: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.Caption := UIString(CaptionText);
  Result.Left := Left;
  Result.Top := Top;
end;

function TConverterForm.AddEdit(const Left, Top, Width: Integer; const Stretch: Boolean): TEdit;
begin
  Result := TEdit.Create(Self);
  Result.Parent := Self;
  Result.AutoSize := False;
  Result.SetBounds(Left, Top, Width, ControlHeight);
  if Stretch then Result.Anchors := [akLeft, akTop, akRight];
end;

function TConverterForm.AddButton(const CaptionText: string; const Left, Top: Integer;
  const OnPressed: TNotifyEvent; const OnRight: Boolean): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := Self;
  Result.Caption := UIString(CaptionText);
  Result.SetBounds(Left, Top, ButtonWidth, ControlHeight);
  if OnRight then Result.Anchors := [akTop, akRight];
  Result.OnClick := OnPressed;
end;

constructor TConverterForm.Create(AOwner: TComponent);
var
  Profile: TConverterProfile;
  I: Integer;
begin
  inherited CreateNew(AOwner);
  Caption := 'CrossPascal Converter';
  Position := poScreenCenter;
  ClientWidth := RightButton + ButtonWidth + Margin;
  ClientHeight := 542;
  Constraints.MinWidth := ClientWidth;
  Constraints.MinHeight := 450;
  AddLabel('Model profile', Margin, 12);
  FProfile := TComboBox.Create(Self);
  FProfile.Parent := Self;
  FProfile.Style := csDropDownList;
  FProfile.SetBounds(Margin, 32, FieldWidth, ControlHeight);
  FProfile.Anchors := [akLeft, akTop, akRight];
  for Profile := Low(TConverterProfile) to High(TConverterProfile) do
    FProfile.Items.Add(UIString(ProfileTitles[Profile]));
  FProfile.ItemIndex := 0;
  FProfile.OnChange := ProfileChanged;
  FSourceLabel := AddLabel('Original checkpoint', Margin, 72);
  FSource := AddEdit(Margin, 92, FieldWidth, True);
  AddButton('Browse...', RightButton, 92, BrowseSource, True);
  FProjectorLabel := AddLabel('Image projector (optional)', Margin, 134);
  FProjector := AddEdit(Margin, 154, FieldWidth, True);
  FProjectorBrowse := AddButton('Browse...', RightButton, 154, BrowseProjector, True);
  AddLabel('New output folder', Margin, 196);
  FOutput := AddEdit(Margin, 216, FieldWidth, True);
  AddButton('Choose parent...', RightButton, 216, BrowseOutput, True);
  AddLabel('CUDA target', Margin, 258);
  FArchitecture := AddEdit(Margin, 278, ButtonWidth, False);
  FArchitecture.Text := UIString(DefaultCUDAArchitecture);
  FArchitecture.TextHint := 'sm_XX';
  FArchitecture.Hint := 'Detected CUDA device 0. Edit the target to build for another card: ' +
    'sm_75, sm_86, sm_89 or sm_120.';
  FArchitecture.ShowHint := True;
  AddLabel('Context tokens', Margin + 128, 258);
  FContext := AddEdit(Margin + 128, 278, ButtonWidth, False);
  FContext.Text := '2048';
  AddLabel('Prefill tokens', Margin + 256, 258);
  FChunk := AddEdit(Margin + 256, 278, ButtonWidth, False);
  FChunk.Text := '16';
  FPreview := AddButton('Preview', Margin, 324, Preview);
  FBuild := AddButton('Build', Margin + 120, 324, Build);
  FOpenOutput := AddButton('Open output', Margin + 240, 324, ShowOutput);
  FOpenOutput.Enabled := False;
  FReport := TMemo.Create(Self);
  FReport.Parent := Self;
  FReport.SetBounds(Margin, 366, ClientWidth - 2 * Margin, ClientHeight - 382);
  FReport.Anchors := [akLeft, akTop, akRight, akBottom];
  FReport.ReadOnly := True;
  FReport.ScrollBars := ssBoth;
  FReport.WordWrap := False;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 300;
  FTimer.Enabled := False;
  FTimer.OnTimer := UpdateProgress;
  if FileExists(IncludeTrailingPathDelimiter(ExecutableFolder) + 'index.json') then
    try
      FYolo := TYoloConverter.Create(ExecutableFolder);
      for I := 0 to FYolo.Count - 1 do FProfile.Items.Add(UIString(FYolo.Title(I)));
    except
      on E: Exception do FReport.Text := UIString('YOLO catalog: ' + E.Message);
    end;
  ProfileChanged(nil);
end;

destructor TConverterForm.Destroy;
begin
  if FProcess <> 0 then CloseHandle(FProcess);
  FYolo.Free;
  inherited;
end;

function TConverterForm.IsYoloSelected: Boolean;
begin
  Result := (FYolo <> nil) and (FProfile.ItemIndex > Ord(High(TConverterProfile)));
end;

function TConverterForm.YoloIndex: Integer;
begin
  Result := FProfile.ItemIndex - Ord(High(TConverterProfile)) - 1;
end;

function TConverterForm.SelectedTitle: string;
begin
  if IsYoloSelected then
    Result := FYolo.Title(YoloIndex)
  else
    Result := ProfileTitles[Selected];
end;

function TConverterForm.Selected: TConverterProfile;
begin
  if IsYoloSelected then raise Exception.Create('Use the YOLO catalog for this profile.');
  Result := TConverterProfile(FProfile.ItemIndex);
end;

procedure TConverterForm.ProfileChanged(Sender: TObject);
var
  Profile: TConverterProfile;
begin
  if IsYoloSelected then
  begin
    FSourceLabel.Caption := 'Original trained YOLO checkpoint (.pt)';
    FProjectorLabel.Caption := 'Image projector (optional)';
    FProjector.Enabled := False;
    FProjectorBrowse.Enabled := False;
    FArchitecture.Enabled := FYolo.UsesCUDA(YoloIndex);
    FContext.Enabled := False;
    FChunk.Enabled := False;
    Exit;
  end;
  Profile := SourceProfile(Selected);
  if Profile = cpGemma3nVision then
    FSourceLabel.Caption := 'Existing Gemma 3n text bundle'
  else if NeedsProjector(Profile) or IsHuihuiGemma(Profile) or (Profile = cpQwen35GGUFCPU) then
    FSourceLabel.Caption := 'Original GGUF checkpoint'
  else if Profile in [cpGemma2, cpQwen2, cpQwenVL, cpQwen35BF16CUDA, cpGemma4CPU] then
    FSourceLabel.Caption := 'Original Safetensors folder'
  else if Profile in [cpYoloDetection, cpYoloClassification] then
    FSourceLabel.Caption := 'Original YOLO checkpoint or ONNX file'
  else if Profile = cpOmDet then
    FSourceLabel.Caption := 'OmDet ONNX source-pack folder'
  else if Profile = cpRtDetr then
    FSourceLabel.Caption := 'Original RT-DETR Safetensors or ONNX file'
  else
    FSourceLabel.Caption := 'Original ONNX file or source-pack folder';
  if IsQwen35(Profile) or IsQwen25(Profile) then
    FProjectorLabel.Caption := 'Source identity JSON (repository, revision and license)'
  else if IsGemma4(Profile) then
    FProjectorLabel.Caption := 'Source identity JSON (optional)'
  else if IsGemma3nGrowing(Profile) then
    FProjectorLabel.Caption := 'Shared image and audio projector GGUF'
  else if Profile = cpGemma3nVision then
    FProjectorLabel.Caption := 'Image projector GGUF'
  else
    FProjectorLabel.Caption := 'Image projector (optional)';
  FProjector.Enabled := NeedsProjector(Profile) or IsQwen35(Profile) or IsQwen25(Profile) or
    IsGemma4(Profile);
  FProjectorBrowse.Enabled := FProjector.Enabled;
  FArchitecture.Enabled := UsesCUDA(Selected);
  FContext.Enabled := Profile in [cpGemma2, cpQwen2, cpQwen35GGUFCPU, cpQwen35BF16CUDA, cpQwenVL];
  FChunk.Enabled := Profile in [cpGemma2, cpQwen2];
  if IsQwen35(Profile) or IsQwen25(Profile) then
    FContext.Text := '0'
  else if FContext.Enabled then
    FContext.Text := '2048';
  if IsGemma4(Profile) or IsGemma3nGrowing(Profile) then
  begin
    FContext.Text := 'From source';
    FChunk.Text := 'Automatic';
  end
  else if not FChunk.Enabled then
    FChunk.Text := 'Automatic'
  else if StrToIntDef(EditText(FChunk), 0) < 2 then
    FChunk.Text := '16';
end;

procedure TConverterForm.BrowseSource(Sender: TObject);
var
  Path: string;
  Profile: TConverterProfile;
begin
  Path := EditText(FSource);
  if IsYoloSelected then
  begin
    if SelectFile('Select the original trained YOLO checkpoint', 'YOLO checkpoint (*.pt)|*.pt', Path) then
      FSource.Text := UIString(Path);
    Exit;
  end;
  Profile := SourceProfile(Selected);
  if Profile = cpGemma3nVision then
  begin
    if not SelectFolder('Select the Gemma 3n text bundle', Path) then Exit;
  end
  else if NeedsProjector(Profile) or IsHuihuiGemma(Profile) or (Profile = cpQwen35GGUFCPU) then
  begin
    if not SelectFile('Select the original GGUF checkpoint', 'GGUF models (*.gguf)|*.gguf', Path) then
      Exit;
  end
  else if Profile = cpOmDet then
  begin
    if not SelectFolder('Select the OmDet ONNX source pack', Path) then Exit;
  end
  else if Profile in [cpGemma2, cpQwen2, cpQwenVL, cpQwen35BF16CUDA, cpGemma4CPU] then
  begin
    if not SelectFolder('Select the original Safetensors folder', Path) then Exit;
  end
  else if Profile in [cpYoloDetection, cpYoloClassification] then
  begin
    if not SelectFile('Select the original YOLO checkpoint',
      'YOLO models (*.pt;*.onnx)|*.pt;*.onnx', Path) then
        Exit;
  end
  else if Profile = cpRtDetr then
  begin
    if not SelectFile('Select the original RT-DETR checkpoint',
      'RT-DETR models (*.safetensors;*.onnx)|*.safetensors;*.onnx', Path) then Exit;
  end
  else if not SelectFile('Select the original ONNX file', 'ONNX models (*.onnx)|*.onnx', Path) then
    Exit;
  FSource.Text := UIString(Path);
end;

procedure TConverterForm.BrowseProjector(Sender: TObject);
var
  Path: string;
begin
  Path := EditText(FProjector);
  if IsQwen35(Selected) or IsQwen25(Selected) or IsGemma4(Selected) then
  begin
    if SelectFile('Select the source identity', 'JSON source identity (*.json)|*.json', Path) then
      FProjector.Text := UIString(Path);
    Exit;
  end;
  if SelectFile('Select the image projector GGUF', 'GGUF models (*.gguf)|*.gguf', Path) then
    FProjector.Text := UIString(Path);
end;

procedure TConverterForm.BrowseOutput(Sender: TObject);
var
  Path: string;
begin
  Path := ExtractFileDir(EditText(FOutput));
  if SelectFolder('Select the parent of the new bundle directory', Path) then
    FOutput.Text := UIString(IncludeTrailingPathDelimiter(Path) + 'tvm-model');
end;

function TConverterForm.Request: TConversionCommand;
begin
  if IsYoloSelected then
    Exit(FYolo.Prepare(YoloIndex, Unquoted(EditText(FSource)), Unquoted(EditText(FOutput)),
      EditText(FArchitecture)));
  Result := PrepareConversion(
    ExecutableFolder,
    EditText(FSource),
    EditText(FProjector),
    EditText(FOutput),
    EditText(FArchitecture),
    Selected,
    StrToIntDef(
      EditText(FContext),
      0
    ),
    StrToIntDef(
      EditText(FChunk),
      0
    )
  );
end;

procedure TConverterForm.Preview(Sender: TObject);
var
  Command: TConversionCommand;
begin
  if FProcess <> 0 then Exit;
  try
    Command := Request;
    if IsYoloSelected then
    begin
      Command.Arguments := Command.Arguments + ['--validate'];
      FProcess := StartConversion(Command, FLogFile);
      FInspecting := True;
      FDestination := '';
      FLogSize := -1;
      FBuild.Enabled := False;
      FPreview.Enabled := False;
      FProfile.Enabled := False;
      FOpenOutput.Enabled := False;
      FReport.Text := UIString('Checking checkpoint, trained weights and graph contract: ' + SelectedTitle);
      FTimer.Enabled := True;
      Exit;
    end;
    if IsQwen35(Command.Profile) or IsQwen25(Command.Profile) or IsGemma4(Command.Profile) or
      IsGemma3nGrowing(Command.Profile) then
      begin
        if IsGemma3nGrowing(Command.Profile) then
          Command.Arguments[0] := '--launcher-inspect-growing'
        else
          Command.Arguments[0] := '--launcher-inspect';
        FProcess := StartConversion(Command, FLogFile);
        FInspecting := True;
        FDestination := '';
        FLogSize := -1;
        FBuild.Enabled := False;
        FPreview.Enabled := False;
        FOpenOutput.Enabled := False;
        if IsGemma3nGrowing(Command.Profile) or IsGemma4(Command.Profile) then
          FReport.Text := UIString('Checking source files and the native conversion profile...')
        else
          FReport.Text := UIString('Inspecting source architecture and tensor shapes...');
        FTimer.Enabled := True;
        Exit;
      end;
    FReport.Text := UIString(ProfileTitles[Command.Profile] + sLineBreak + sLineBreak +
      'Source  ' + Command.Source + sLineBreak + 'Output  ' + Command.Destination + sLineBreak +
      'Compiler  ' + ExtractFileName(Command.Executable));
  except
    on E: Exception do FReport.Text := UIString(E.Message);
  end;
end;

procedure TConverterForm.Build(Sender: TObject);
var
  Command: TConversionCommand;
begin
  if FProcess <> 0 then Exit;
  try
    Command := Request;
    FInspecting := False;
    FProcess := StartConversion(Command, FLogFile);
    FDestination := Command.Destination;
    FLogSize := -1;
    FBuild.Enabled := False;
    FPreview.Enabled := False;
    FProfile.Enabled := not IsYoloSelected;
    FOpenOutput.Enabled := False;
    FReport.Text := UIString('Building ' + SelectedTitle + sLineBreak + 'Log  ' + FLogFile);
    FTimer.Enabled := True;
  except
    on E: Exception do FReport.Text := UIString(E.Message);
  end;
end;

procedure TConverterForm.UpdateProgress(Sender: TObject);
const
  MaxVisibleBytes = 128 * 1024;
var
  Stream: TFileStream;
  Raw: UTF8String;
  Size: Int64;
  Status: DWORD;
begin
  try
    Stream := TFileStream.Create(FLogFile, fmOpenRead or fmShareDenyNone);
    try
      Size := Stream.Size;
      if (Size > 0) and (Size <> FLogSize) then
      begin
        if Size > MaxVisibleBytes then Stream.Position := Size - MaxVisibleBytes;
        SetLength(Raw, Size - Stream.Position);
        Stream.ReadBuffer(Raw[1], Length(Raw));
        FReport.Text := UIString(UTF8Decode(Raw));
        FReport.SelStart := Length(FReport.Text);
        FLogSize := Size;
      end;
    finally
      Stream.Free;
    end;
  except
    on EFOpenError do;
  end;
  if WaitForSingleObject(FProcess, 0) <> WAIT_OBJECT_0 then Exit;
  if not GetExitCodeProcess(FProcess, Status) then Status := DWORD(-1);
  CloseHandle(FProcess);
  FProcess := 0;
  FTimer.Enabled := False;
  FBuild.Enabled := True;
  FPreview.Enabled := True;
  FProfile.Enabled := True;
  FOpenOutput.Enabled := not FInspecting and (Status = 0) and DirectoryExists(FDestination);
  if FInspecting and (Status = 0) then
    FReport.Lines.Add(UIString('Source inspection complete. Build compiles a new bundle for the inputs listed above.'))
  else if FOpenOutput.Enabled then
    FReport.Lines.Add(UIString('Bundle ready  ' + FDestination))
  else
    FReport.Lines.Add(UIString('Conversion ended with exit code ' + IntToStr(Status) + '. Log  ' + FLogFile));
end;

procedure TConverterForm.ShowOutput(Sender: TObject);
begin
  if DirectoryExists(FDestination) then
    ShellExecuteW(Handle, 'open', PWideChar(FDestination), nil, nil, SW_SHOWNORMAL);
end;

end.
