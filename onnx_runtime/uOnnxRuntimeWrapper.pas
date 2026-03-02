unit uOnnxRuntimeWrapper;

interface

uses
  System.SysUtils, System.Classes, uOnnxRuntimeApi;

type
  EOnnxException = class(Exception);

  { TOnnxApi }
  // Singleton wrapper to load and provide access to the ONNX Runtime API structure
  TOnnxApi = class
  private
    class var FApi: POrtApi;
  public
    class constructor Create;
    class property Api: POrtApi read FApi;
    class procedure CheckStatus(Status: POrtStatus);
  end;

  { TOnnxEnv }
  // Wrapper for the ONNX Runtime Environment
  TOnnxEnv = class
  private
    FEnv: POrtEnv;
  public
    constructor Create(LogLevel: TOrtLoggingLevel = ORT_LOGGING_LEVEL_WARNING; const LogId: string = 'OnnxWrapper');
    destructor Destroy; override;
    property Env: POrtEnv read FEnv;
  end;

  { TOnnxSessionOptions }
  // Wrapper for Session Options (threads, execution providers, etc.)
  TOnnxSessionOptions = class
  private
    FOptions: POrtSessionOptions;
  public
    constructor Create;
    destructor Destroy; override;
    procedure SetIntraOpNumThreads(NumThreads: Integer);
    procedure SetInterOpNumThreads(NumThreads: Integer);
    procedure SetGraphOptimizationLevel(Level: TGraphOptimizationLevel);
    procedure SetExecutionMode(Mode: Integer);
    property Options: POrtSessionOptions read FOptions;
  end;

  { TOnnxTensor }
  // Wrapper for a Tensor (OrtValue)
  TOnnxTensor = class
  private
    FValue: POrtValue;
    FMemoryInfo: POrtMemoryInfo;
  public
    // Create an input tensor from existing contiguous memory (caller must ensure Data lives while Tensor is used)
    constructor Create(Data: Pointer; DataLenInBytes: NativeUInt; const Shape: TArray<Int64>; ElementType: TONNXTensorElementDataType); overload;
    // Wrap an existing OrtValue (e.g. returned from Session.Run)
    constructor Create(AValue: POrtValue); overload;
    destructor Destroy; override;

    function GetMutableData: Pointer;
    function GetShape: TArray<Int64>;
    function GetElementType: TONNXTensorElementDataType;

    property Value: POrtValue read FValue;
  end;

  { TOnnxSession }
  // Wrapper for the Inference Session
  TOnnxSession = class
  private
    FSession: POrtSession;
    FEnv: TOnnxEnv;
    FRunOptions: POrtRunOptions;
  public
    constructor Create(Env: TOnnxEnv; const ModelPath: string; Options: TOnnxSessionOptions = nil);
    destructor Destroy; override;

    // Run inference synchronously
    function Run(const InputNames: TArray<string>; const Inputs: TArray<TOnnxTensor>; const OutputNames: TArray<string>): TArray<TOnnxTensor>;

    // Get model I/O counts
    function GetInputCount: NativeUInt;
    function GetOutputCount: NativeUInt;

    property Session: POrtSession read FSession;
  end;

implementation

{ TOnnxApi }

class constructor TOnnxApi.Create;
begin
  // ORT_API_VERSION is typically 24 in v1.24.1. Adjust if necessary.
  FApi := OrtGetApiBase().GetApi(24);
  if FApi = nil then
    raise EOnnxException.Create('Failed to get ONNX Runtime API structure.');
end;

class procedure TOnnxApi.CheckStatus(Status: POrtStatus);
var
  Code: TOrtErrorCode;
  MsgPtr: PAnsiChar;
  ErrorMsg: string;
begin
  if Status <> nil then
  begin
    Code := FApi.GetErrorCode(Status);
    MsgPtr := FApi.GetErrorMessage(Status);
    ErrorMsg := string(AnsiString(MsgPtr));
    FApi.ReleaseStatus(Status);
    raise EOnnxException.CreateFmt('ONNX Runtime Error (Code: %d): %s', [Ord(Code), ErrorMsg]);
  end;
end;

{ TOnnxEnv }

constructor TOnnxEnv.Create(LogLevel: TOrtLoggingLevel; const LogId: string);
var
  AnsiLogId: AnsiString;
begin
  inherited Create;
  AnsiLogId := AnsiString(LogId);
  TOnnxApi.CheckStatus(TOnnxApi.Api.CreateEnv(LogLevel, PAnsiChar(AnsiLogId), FEnv));
end;

destructor TOnnxEnv.Destroy;
begin
  if FEnv <> nil then
  begin
    TOnnxApi.Api.ReleaseEnv(FEnv);
    FEnv := nil;
  end;
  inherited;
end;

{ TOnnxSessionOptions }

constructor TOnnxSessionOptions.Create;
begin
  inherited Create;
  TOnnxApi.CheckStatus(TOnnxApi.Api.CreateSessionOptions(FOptions));
end;

destructor TOnnxSessionOptions.Destroy;
begin
  if FOptions <> nil then
  begin
    TOnnxApi.Api.ReleaseSessionOptions(FOptions);
    FOptions := nil;
  end;
  inherited;
end;

procedure TOnnxSessionOptions.SetIntraOpNumThreads(NumThreads: Integer);
begin
  TOnnxApi.CheckStatus(TOnnxApi.Api.SetIntraOpNumThreads(FOptions, NumThreads));
end;

procedure TOnnxSessionOptions.SetInterOpNumThreads(NumThreads: Integer);
begin
  TOnnxApi.CheckStatus(TOnnxApi.Api.SetInterOpNumThreads(FOptions, NumThreads));
end;

procedure TOnnxSessionOptions.SetGraphOptimizationLevel(Level: TGraphOptimizationLevel);
begin
  TOnnxApi.CheckStatus(TOnnxApi.Api.SetSessionGraphOptimizationLevel(FOptions, Level));
end;

procedure TOnnxSessionOptions.SetExecutionMode(Mode: Integer);
begin
  TOnnxApi.CheckStatus(TOnnxApi.Api.SetSessionExecutionMode(FOptions, Mode));
end;

    { TOnnxTensor }

constructor TOnnxTensor.Create(Data: Pointer; DataLenInBytes: NativeUInt; const Shape: TArray<Int64>; ElementType: TONNXTensorElementDataType);
begin
  inherited Create;
  // A memory info object tells ONNX Runtime where the memory lives
  TOnnxApi.CheckStatus(TOnnxApi.Api.CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, FMemoryInfo));

  // Creates a tensor mapping directly to our pre-allocated memory buffer in Delphi
  // The Data pointer must remain valid across the tensor's lifetime!
  TOnnxApi.CheckStatus(TOnnxApi.Api.CreateTensorWithDataAsOrtValue(
    FMemoryInfo,
    Data,
    DataLenInBytes,
    @Shape[0],
    Length(Shape),
    ElementType,
    FValue
  ));
end;

constructor TOnnxTensor.Create(AValue: POrtValue);
begin
  inherited Create;
  FValue := AValue;
  FMemoryInfo := nil;
end;

destructor TOnnxTensor.Destroy;
begin
  if FValue <> nil then
  begin
    TOnnxApi.Api.ReleaseValue(FValue);
    FValue := nil;
  end;

  if FMemoryInfo <> nil then
  begin
    TOnnxApi.Api.ReleaseMemoryInfo(FMemoryInfo);
    FMemoryInfo := nil;
  end;
  inherited;
end;

function TOnnxTensor.GetMutableData: Pointer;
begin
  TOnnxApi.CheckStatus(TOnnxApi.Api.GetTensorMutableData(FValue, Result));
end;

function TOnnxTensor.GetShape: TArray<Int64>;
var
  Info: POrtTensorTypeAndShapeInfo;
  DimCount: NativeUInt;
begin
  TOnnxApi.CheckStatus(TOnnxApi.Api.GetTensorTypeAndShape(FValue, Info));
  try
    TOnnxApi.CheckStatus(TOnnxApi.Api.GetDimensionsCount(Info, DimCount));
    SetLength(Result, DimCount);
    if DimCount > 0 then
      TOnnxApi.CheckStatus(TOnnxApi.Api.GetDimensions(Info, @Result[0], DimCount));
  finally
    TOnnxApi.Api.ReleaseTensorTypeAndShapeInfo(Info);
  end;
end;

function TOnnxTensor.GetElementType: TONNXTensorElementDataType;
var
  Info: POrtTensorTypeAndShapeInfo;
begin
  TOnnxApi.CheckStatus(TOnnxApi.Api.GetTensorTypeAndShape(FValue, Info));
  try
    TOnnxApi.CheckStatus(TOnnxApi.Api.GetTensorElementType(Info, Result));
  finally
    TOnnxApi.Api.ReleaseTensorTypeAndShapeInfo(Info);
  end;
end;

{ TOnnxSession }

constructor TOnnxSession.Create(Env: TOnnxEnv; const ModelPath: string; Options: TOnnxSessionOptions);
var
  OptHandle: POrtSessionOptions;
begin
  inherited Create;
  FEnv := Env;

  if Assigned(Options) then
    OptHandle := Options.Options
  else
    OptHandle := nil;

  // On Windows, paths are typically wide strings (UTF-16)
  TOnnxApi.CheckStatus(TOnnxApi.Api.CreateSession(Env.Env, PWideChar(ModelPath), OptHandle, FSession));
  TOnnxApi.CheckStatus(TOnnxApi.Api.CreateRunOptions(FRunOptions));
end;

destructor TOnnxSession.Destroy;
begin
  if FRunOptions <> nil then
  begin
    TOnnxApi.Api.ReleaseRunOptions(FRunOptions);
    FRunOptions := nil;
  end;

  if FSession <> nil then
  begin
    TOnnxApi.Api.ReleaseSession(FSession);
    FSession := nil;
  end;
  inherited;
end;

function TOnnxSession.GetInputCount: NativeUInt;
begin
  TOnnxApi.CheckStatus(TOnnxApi.Api.SessionGetInputCount(FSession, Result));
end;

function TOnnxSession.GetOutputCount: NativeUInt;
begin
  TOnnxApi.CheckStatus(TOnnxApi.Api.SessionGetOutputCount(FSession, Result));
end;

function TOnnxSession.Run(const InputNames: TArray<string>; const Inputs: TArray<TOnnxTensor>; const OutputNames: TArray<string>): TArray<TOnnxTensor>;
var
  AInNames, AOutNames: TArray<AnsiString>;
  PInNames, POutNames: TArray<PAnsiChar>;
  OrtInputs, OrtOutputs: TArray<POrtValue>;
  I: Integer;
begin
  // Prepare Input Names
  SetLength(AInNames, Length(InputNames));
  SetLength(PInNames, Length(InputNames));
  SetLength(OrtInputs, Length(Inputs));
  for I := 0 to High(InputNames) do
  begin
    AInNames[I] := AnsiString(InputNames[I]);
    PInNames[I] := PAnsiChar(AInNames[I]);
  end;

  // Prepare Input Values
  for I := 0 to High(Inputs) do
  begin
    OrtInputs[I] := Inputs[I].Value;
  end;

  // Prepare Output Names
  SetLength(AOutNames, Length(OutputNames));
  SetLength(POutNames, Length(OutputNames));
  SetLength(OrtOutputs, Length(OutputNames));
  for I := 0 to High(OutputNames) do
  begin
    AOutNames[I] := AnsiString(OutputNames[I]);
    POutNames[I] := PAnsiChar(AOutNames[I]);
    OrtOutputs[I] := nil; // API will allocate the output
  end;

  // Execute INFERENCE
  TOnnxApi.CheckStatus(TOnnxApi.Api.Run(
    FSession,
    FRunOptions,
    @PInNames[0],
    PPointer(@OrtInputs[0]), // Cast array pointer to PPointer
    Length(OrtInputs),
    @POutNames[0],
    Length(OrtOutputs),
    PPointer(@OrtOutputs[0]) // Cast array pointer to PPointer
  ));

  // Wrap outputs into TOnnxTensor classes returning true memory ownership to them
  SetLength(Result, Length(OrtOutputs));
  for I := 0 to High(OrtOutputs) do
  begin
    Result[I] := TOnnxTensor.Create(OrtOutputs[I]);
  end;
end;

end.

