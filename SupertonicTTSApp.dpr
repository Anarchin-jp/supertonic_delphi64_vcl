program SupertonicTTSApp;

uses
  Vcl.Forms,
  uMainForm in 'uMainForm.pas' {FormMain},
  uSupertonicTTS in 'uSupertonicTTS.pas',
  uOnnxRuntimeApi in 'onnx_runtime\uOnnxRuntimeApi.pas',
  uOnnxRuntimeWrapper in 'onnx_runtime\uOnnxRuntimeWrapper.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TFormMain, FormMain);
  Application.Run;
end.
