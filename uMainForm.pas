unit uMainForm;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  uSupertonicTTS;

type
  TFormMain = class(TForm)
    PanelTop: TPanel;
    PanelCenter: TPanel;
    PanelBottom: TPanel;
    LabelTitle: TLabel;
    LabelText: TLabel;
    MemoText: TMemo;
    LabelLang: TLabel;
    cbLang: TComboBox;
    LabelVoiceStyle: TLabel;
    cbVoiceStyle: TComboBox;
    LabelSpeed: TLabel;
    edtSpeed: TEdit;
    LabelStep: TLabel;
    edtStep: TEdit;
    btnGenerate: TButton;
    lblStatus: TLabel;
    LabelLog: TLabel;
    MemoLog: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnGenerateClick(Sender: TObject);
  private
    FEngine: TSupertonicTTS;
    FVoiceStylesMap: TStringList; // Maps display name to full path
    procedure LogMessage(const Msg: string);
    procedure LoadAvailableVoiceStyles(const VoiceStyleDir: string);
  public
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  System.IOUtils, MMSystem;

procedure TFormMain.FormCreate(Sender: TObject);
begin
  FVoiceStylesMap := TStringList.Create;

  // Initialize UI defaults
  MemoText.Text := 'This morning, I took a walk in the park, and the sound of the birds and the breeze was so pleasant that I stopped for a long time just to listen.';
  cbLang.ItemIndex := 0; // "en"
  lblStatus.Caption := 'Initializing engine...';

  // UI values for Speed and Step
  edtSpeed.Text := '1.05';
  edtStep.Text := '5';

  // Async load ONNX models
  TThread.CreateAnonymousThread(
    procedure
    var
      BaseDir, ModelDir, StylePath: string;
    begin
      try
        BaseDir := ExtractFilePath(ParamStr(0)); // Check if running directly in delphi_vcl

        ModelDir := TPath.Combine(BaseDir, 'assets\onnx');
        StylePath := TPath.Combine(BaseDir, 'assets\voice_styles\M1.json');

        if not TDirectory.Exists(ModelDir) then
          raise Exception.Create('Model directory not found: ' + ModelDir);
        if not TFile.Exists(StylePath) then
          raise Exception.Create('Voice style not found: ' + StylePath);

        TThread.Queue(nil, procedure
          begin
            LogMessage('Loading models from: ' + ModelDir);
            LoadAvailableVoiceStyles(TPath.Combine(BaseDir, 'assets\voice_styles'));
          end);

        FEngine := TSupertonicTTS.Create(ModelDir, StylePath);

        TThread.Queue(nil, procedure
          begin
            lblStatus.Caption := 'Engine Ready!';
            btnGenerate.Enabled := True;
            LogMessage('Initialization complete.');
          end);
      except
        on E: Exception do
        begin
          TThread.Queue(nil, procedure
            begin
              lblStatus.Caption := 'Error loading engine.';
              LogMessage('Error: ' + E.Message);
            end);
        end;
      end;
    end
  ).Start;
end;

procedure TFormMain.FormDestroy(Sender: TObject);
begin
  FEngine.Free;
  FVoiceStylesMap.Free;
end;

procedure TFormMain.LogMessage(const Msg: string);
begin
  MemoLog.Lines.Add(FormatDateTime('hh:nn:ss.zzz', Now) + ' ' + Msg);
end;

procedure TFormMain.LoadAvailableVoiceStyles(const VoiceStyleDir: string);
var
  Files: TArray<string>;
  F: string;
  StyleName: string;
begin
  cbVoiceStyle.Items.Clear;
  FVoiceStylesMap.Clear;

  if TDirectory.Exists(VoiceStyleDir) then
  begin
    Files := TDirectory.GetFiles(VoiceStyleDir, '*.json');
    for F in Files do
    begin
      StyleName := TPath.GetFileNameWithoutExtension(F);
      cbVoiceStyle.Items.Add(StyleName);
      FVoiceStylesMap.AddObject(StyleName, TObject(F.GetHashCode));
      FVoiceStylesMap.Values[StyleName] := F;
    end;
  end;

  if cbVoiceStyle.Items.Count > 0 then
    cbVoiceStyle.ItemIndex := 0;
end;

procedure TFormMain.btnGenerateClick(Sender: TObject);
var
  InputText, Lang, OutFile, StyleName, StylePath: string;
  SpeedVal: Single;
  StepVal: Integer;
begin
  if not Assigned(FEngine) then Exit;

  InputText := MemoText.Text;
  Lang := cbLang.Text;

  StyleName := cbVoiceStyle.Text;
  StylePath := FVoiceStylesMap.Values[StyleName];

  SpeedVal := StrToFloatDef(edtSpeed.Text, 1.05);
  StepVal := StrToIntDef(edtStep.Text, 5);

  btnGenerate.Enabled := False;
  lblStatus.Caption := 'Generating audio...';
  LogMessage('Starting inference for text: ' + Copy(InputText, 1, 30) + '...');

  TThread.CreateAnonymousThread(
    procedure
    var
      DurationSec: Single;
    begin
      try
        // Setup new voice style securely inside thread before inference
        if (StylePath <> '') then
          FEngine.SetVoiceStyle(StylePath);

        OutFile := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'output.wav');
        DurationSec := FEngine.GenerateAudio(InputText, Lang, OutFile, StepVal, SpeedVal);

        TThread.Queue(nil, procedure
          begin
            LogMessage(Format('Generation successful. Audio duration: %.2fs', [DurationSec]));
            LogMessage('Saved to: ' + OutFile);
            lblStatus.Caption := 'Audio generated successfully!';
            btnGenerate.Enabled := True;

            // Play audio
            PlaySound(PChar(OutFile), 0, SND_ASYNC or SND_FILENAME);
          end);
      except
        on E: Exception do
        begin
          TThread.Queue(nil, procedure
            begin
              lblStatus.Caption := 'Generation failed.';
              LogMessage('Error generating audio: ' + E.Message);
              btnGenerate.Enabled := True;
            end);
        end;
      end;
    end
  ).Start;
end;

end.

