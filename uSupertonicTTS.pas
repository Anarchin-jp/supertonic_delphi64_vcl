unit uSupertonicTTS;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.JSON, System.Math, System.IOUtils,
  RegularExpressions, uOnnxRuntimeApi, uOnnxRuntimeWrapper;

type
  { Config Classes }
  TAEConfig = record
    SampleRate: Integer;
    BaseChunkSize: Integer;
  end;

  TTTLConfig = record
    ChunkCompressFactor: Integer;
    LatentDim: Integer;
  end;

  TTTSConfig = record
    AE: TAEConfig;
    TTL: TTTLConfig;
  end;

  { Style Class }
  TVoiceStyle = class
  public
    Ttl: TArray<Single>;
    TtlShape: TArray<Int64>;
    Dp: TArray<Single>;
    DpShape: TArray<Int64>;
    constructor Create(const ATtl: TArray<Single>; const ATtlShape: TArray<Int64>;
                       const ADp: TArray<Single>; const ADpShape: TArray<Int64>);
  end;

  { Unicode Processor }
  TUnicodeProcessor = class
  private
    FIndexer: TDictionary<Integer, Int64>;
    function RemoveEmojis(const Text: string): string;
    function PreprocessText(const Text, Lang: string): string;
    function TextToUnicodeValues(const Text: string): TArray<Integer>;
    function GetTextMask(const TextIdsLengths: TArray<Int64>): TArray<TArray<TArray<Single>>>;
    function NormalizeStringNFKD(const Input: string): string;
  public
    constructor Create(const IndexerJsonPath: string);
    destructor Destroy; override;
    procedure Process(const TextList, LangList: TArray<string>;
                      out TextIds: TArray<TArray<Int64>>;
                      out TextMask: TArray<TArray<TArray<Single>>>);
  end;

  { Supertonic TTS Engine Wrapper }
  TSupertonicTTS = class
  private
    FEnv: TOnnxEnv;
    FSessionOptions: TOnnxSessionOptions;

    // ONNX Sessions
    FDport: TOnnxSession;
    FTextEncOrt: TOnnxSession;
    FVectorEstOrt: TOnnxSession;
    FVocoderOrt: TOnnxSession;

    FCfg: TTTSConfig;
    FProcessor: TUnicodeProcessor;
    FStyle: TVoiceStyle;

    function LoadCfgs(const OnnxDir: string): TTTSConfig;
    function LoadVoiceStyle(const JsonPath: string): TVoiceStyle;
    procedure SampleNoisyLatent(const Durations: TArray<Single>;
                                out NoisyLatent, LatentMask: TArray<TArray<TArray<Single>>>);

    // Helpers to convert 2D/3D Delphi arrays to contiguous 1D memory and then to ONNX Tensor
    function ArrayToTensor1D(const Arr3D: TArray<TArray<TArray<Single>>>; const Dims: TArray<Int64>): TArray<Single>;
    function IntArrayToTensor1D(const Arr2D: TArray<TArray<Int64>>; const Dims: TArray<Int64>): TArray<Int64>;

    procedure InternalInfer(const TextList, LangList: TArray<string>; TotalStep: Integer; Speed: Single;
                            out WavData: TArray<Single>; out Durations: TArray<Single>);
  public
    constructor Create(const OnnxDir, StyleJsonPath: string);
    destructor Destroy; override;

    // Generates audio and saves to WAV file, returns duration in seconds
    function GenerateAudio(const Text, Lang, OutWavPath: string; TotalStep: Integer = 5; Speed: Single = 1.05): Single;

    // Updates the voice style dynamically
    procedure SetVoiceStyle(const JsonPath: string);

    property VoiceStyle: TVoiceStyle read FStyle;
  end;

implementation

{ TVoiceStyle }

constructor TVoiceStyle.Create(const ATtl: TArray<Single>; const ATtlShape: TArray<Int64>;
  const ADp: TArray<Single>; const ADpShape: TArray<Int64>);
begin
  Ttl := ATtl;
  TtlShape := ATtlShape;
  Dp := ADp;
  DpShape := ADpShape;
end;

{ TUnicodeProcessor }

constructor TUnicodeProcessor.Create(const IndexerJsonPath: string);
var
  JsonText: string;
  JsonArray: TJSONArray;
  I: Integer;
begin
  inherited Create;
  FIndexer := TDictionary<Integer, Int64>.Create;

  JsonText := TFile.ReadAllText(IndexerJsonPath);
  JsonArray := TJSONObject.ParseJSONValue(JsonText) as TJSONArray;
  try
    if Assigned(JsonArray) then
    begin
      for I := 0 to JsonArray.Count - 1 do
        FIndexer.Add(I, (JsonArray.Items[I] as TJSONNumber).AsInt64);
    end else
      raise Exception.Create('Failed to parse unicode_indexer.json');
  finally
    JsonArray.Free;
  end;
end;

destructor TUnicodeProcessor.Destroy;
begin
  FIndexer.Free;
  inherited;
end;

function NormalizeStringLocal(NormForm: Integer; lpSrcString: PWideChar; cwSrcLength: Integer; lpDstString: PWideChar; cwDstLength: Integer): Integer; stdcall; external 'Normaliz.dll' name 'NormalizeString';

function TUnicodeProcessor.NormalizeStringNFKD(const Input: string): string;
const
  NormalizationKD = 6;
var
  RequiredLen: Integer;
begin
  if Input = '' then
    Exit('');

  // Call once to get required length
  RequiredLen := NormalizeStringLocal(NormalizationKD, PChar(Input), Length(Input), nil, 0);
  if RequiredLen <= 0 then
    Exit(Input); // Return original if error

  SetLength(Result, RequiredLen + 1);
  RequiredLen := NormalizeStringLocal(NormalizationKD, PChar(Input), Length(Input), PChar(Result), RequiredLen + 1);

  if RequiredLen > 0 then
    SetLength(Result, RequiredLen)
  else
    Result := Input;
end;

function TUnicodeProcessor.RemoveEmojis(const Text: string): string;
var
  I: Integer;
  CodePoint: Integer;
  IsEmoji: Boolean;
  Res: TStringBuilder;
begin
  Res := TStringBuilder.Create;
  try
    I := 1;
    while I <= Length(Text) do
    begin
      if CharInSet(Text[I], [#$D800..#$DBFF]) and (I < Length(Text)) and CharInSet(Text[I+1], [#$DC00..#$DFFF]) then
      begin
        // Surrogate pair
        CodePoint := $10000 + (Ord(Text[I]) - $D800) * $0400 + (Ord(Text[I+1]) - $DC00);
        Inc(I, 2);
      end else
      begin
        CodePoint := Ord(Text[I]);
        Inc(I);
      end;

      IsEmoji := ((CodePoint >= $1F600) and (CodePoint <= $1F64F)) or
                 ((CodePoint >= $1F300) and (CodePoint <= $1F5FF)) or
                 ((CodePoint >= $1F680) and (CodePoint <= $1F6FF)) or
                 ((CodePoint >= $1F700) and (CodePoint <= $1F77F)) or
                 ((CodePoint >= $1F780) and (CodePoint <= $1F7FF)) or
                 ((CodePoint >= $1F800) and (CodePoint <= $1F8FF)) or
                 ((CodePoint >= $1F900) and (CodePoint <= $1F9FF)) or
                 ((CodePoint >= $1FA00) and (CodePoint <= $1FA6F)) or
                 ((CodePoint >= $1FA70) and (CodePoint <= $1FAFF)) or
                 ((CodePoint >= $2600) and (CodePoint <= $26FF)) or
                 ((CodePoint >= $2700) and (CodePoint <= $27BF)) or
                 ((CodePoint >= $1F1E6) and (CodePoint <= $1F1FF));

      if not IsEmoji then
      begin
        if CodePoint > $FFFF then
        begin
          Res.Append(Char($D800 + ((CodePoint - $10000) div $0400)));
          Res.Append(Char($DC00 + ((CodePoint - $10000) mod $0400)));
        end else
          Res.Append(Char(CodePoint));
      end;
    end;
    Result := Res.ToString;
  finally
    Res.Free;
  end;
end;

function TUnicodeProcessor.PreprocessText(const Text, Lang: string): string;
var
  S: string;
begin
  S := Text;
  S := NormalizeStringNFKD(S);
  S := RemoveEmojis(S);

  // Basic replacements similar to Helper.cs
  S := StringReplace(S, '–', '-', [rfReplaceAll]);
  S := StringReplace(S, '—', '-', [rfReplaceAll]);
  S := StringReplace(S, '_', ' ', [rfReplaceAll]);
  S := StringReplace(S, '“', '"', [rfReplaceAll]);
  S := StringReplace(S, '”', '"', [rfReplaceAll]);
  S := StringReplace(S, '‘', '''', [rfReplaceAll]);
  S := StringReplace(S, '’', '''', [rfReplaceAll]);
  S := StringReplace(S, '`', '''', [rfReplaceAll]);
  S := StringReplace(S, '|', ' ', [rfReplaceAll]);

  S := StringReplace(S, '@', ' at ', [rfReplaceAll]);
  S := StringReplace(S, 'e.g.,', 'for example, ', [rfReplaceAll]);
  S := StringReplace(S, 'i.e.,', 'that is, ', [rfReplaceAll]);

  S := TRegEx.Replace(S, ' ,', ',');
  S := TRegEx.Replace(S, ' \.', '.');
  S := TRegEx.Replace(S, ' !', '!');
  S := TRegEx.Replace(S, ' \?', '?');

  S := Trim(TRegEx.Replace(S, '\s+', ' '));

  if not TRegEx.IsMatch(S, '[.!?;:,''''"\)\]}…。」』】〉》›»]$') then
    S := S + '.';

  Result := '<' + Lang + '>' + S + '</' + Lang + '>';
end;

function TUnicodeProcessor.TextToUnicodeValues(const Text: string): TArray<Integer>;
var
  I: Integer;
begin
  SetLength(Result, Length(Text));
  for I := 1 to Length(Text) do
    Result[I-1] := Ord(Text[I]);
end;

function TUnicodeProcessor.GetTextMask(const TextIdsLengths: TArray<Int64>): TArray<TArray<TArray<Single>>>;
var
  MaxLen, I, J: Int64;
begin
  MaxLen := 0;
  for I := 0 to High(TextIdsLengths) do
    MaxLen := Max(MaxLen, TextIdsLengths[I]);

  SetLength(Result, Length(TextIdsLengths));
  for I := 0 to High(TextIdsLengths) do
  begin
    SetLength(Result[I], 1);
    SetLength(Result[I][0], MaxLen);
    for J := 0 to MaxLen - 1 do
    begin
      if J < TextIdsLengths[I] then Result[I][0][J] := 1.0 else Result[I][0][J] := 0.0;
    end;
  end;
end;

procedure TUnicodeProcessor.Process(const TextList, LangList: TArray<string>;
  out TextIds: TArray<TArray<Int64>>; out TextMask: TArray<TArray<TArray<Single>>>);
var
  I, J: Integer;
  ProcessedTexts: TArray<string>;
  TextIdsLengths: TArray<Int64>;
  MaxLen: Int64;
  UnicodeVals: TArray<Integer>;
  Val: Int64;
begin
  SetLength(ProcessedTexts, Length(TextList));
  SetLength(TextIdsLengths, Length(TextList));
  MaxLen := 0;

  for I := 0 to High(TextList) do
  begin
    ProcessedTexts[I] := PreprocessText(TextList[I], LangList[I]);
    TextIdsLengths[I] := Length(ProcessedTexts[I]);
    MaxLen := Max(MaxLen, TextIdsLengths[I]);
  end;

  SetLength(TextIds, Length(TextList));
  for I := 0 to High(ProcessedTexts) do
  begin
    SetLength(TextIds[I], MaxLen);
    // Fill with 0
    FillChar(TextIds[I][0], MaxLen * SizeOf(Int64), 0);

    UnicodeVals := TextToUnicodeValues(ProcessedTexts[I]);
    for J := 0 to High(UnicodeVals) do
    begin
      if FIndexer.TryGetValue(UnicodeVals[J], Val) then
        TextIds[I][J] := Val;
    end;
  end;

  TextMask := GetTextMask(TextIdsLengths);
end;

{ TSupertonicTTS }

constructor TSupertonicTTS.Create(const OnnxDir, StyleJsonPath: string);
begin
  inherited Create;
  FEnv := TOnnxEnv.Create(ORT_LOGGING_LEVEL_WARNING, 'SupertonicTTS');
  FSessionOptions := TOnnxSessionOptions.Create;
  FSessionOptions.SetIntraOpNumThreads(4);
  FSessionOptions.SetInterOpNumThreads(1); // Keep inter-op low to prevent thread pool explosion
  FSessionOptions.SetExecutionMode(0); // 0 = ORT_SEQUENTIAL
  FSessionOptions.SetGraphOptimizationLevel(ORT_ENABLE_BASIC);

  FCfg := LoadCfgs(OnnxDir);
  FProcessor := TUnicodeProcessor.Create(TPath.Combine(OnnxDir, 'unicode_indexer.json'));
  FStyle := LoadVoiceStyle(StyleJsonPath);

  FDport := TOnnxSession.Create(FEnv, TPath.Combine(OnnxDir, 'duration_predictor.onnx'), FSessionOptions);
  FTextEncOrt := TOnnxSession.Create(FEnv, TPath.Combine(OnnxDir, 'text_encoder.onnx'), FSessionOptions);
  FVectorEstOrt := TOnnxSession.Create(FEnv, TPath.Combine(OnnxDir, 'vector_estimator.onnx'), FSessionOptions);
  FVocoderOrt := TOnnxSession.Create(FEnv, TPath.Combine(OnnxDir, 'vocoder.onnx'), FSessionOptions);
end;

destructor TSupertonicTTS.Destroy;
begin
  FVocoderOrt.Free;
  FVectorEstOrt.Free;
  FTextEncOrt.Free;
  FDport.Free;
  FStyle.Free;
  FProcessor.Free;
  FSessionOptions.Free;
  FEnv.Free;
  inherited;
end;

function TSupertonicTTS.LoadCfgs(const OnnxDir: string): TTTSConfig;
var
  JsonPath, JsonText: string;
  JsonObj, AeObj, TtlObj: TJSONObject;
begin
  JsonPath := TPath.Combine(OnnxDir, 'tts.json');
  JsonText := TFile.ReadAllText(JsonPath);
  JsonObj := TJSONObject.ParseJSONValue(JsonText) as TJSONObject;
  try
    AeObj := JsonObj.GetValue('ae') as TJSONObject;
    TtlObj := JsonObj.GetValue('ttl') as TJSONObject;

    Result.AE.SampleRate := (AeObj.GetValue('sample_rate') as TJSONNumber).AsInt;
    Result.AE.BaseChunkSize := (AeObj.GetValue('base_chunk_size') as TJSONNumber).AsInt;
    Result.TTL.ChunkCompressFactor := (TtlObj.GetValue('chunk_compress_factor') as TJSONNumber).AsInt;
    Result.TTL.LatentDim := (TtlObj.GetValue('latent_dim') as TJSONNumber).AsInt;
  finally
    JsonObj.Free;
  end;
end;

function TSupertonicTTS.LoadVoiceStyle(const JsonPath: string): TVoiceStyle;
var
  JsonText: string;
  RootObj, TtlObj, DpObj: TJSONObject;

  function ExtractDims(Obj: TJSONObject): TArray<Int64>;
  var
    Arr: TJSONArray;
    I: Integer;
  begin
    Arr := Obj.GetValue('dims') as TJSONArray;
    SetLength(Result, Arr.Count);
    for I := 0 to Arr.Count - 1 do
      Result[I] := (Arr.Items[I] as TJSONNumber).AsInt64;
  end;

  function FlattenData(Obj: TJSONObject): TArray<Single>;
  var
    Arr3D, Arr2D, Arr1D: TJSONArray;
    I, J, K: Integer;
    Idx: Integer;
    TotalSize: Integer;
  begin
    Arr3D := Obj.GetValue('data') as TJSONArray;
    TotalSize := 0;

    // Calculate total size for preallocation
    for I := 0 to Arr3D.Count - 1 do
    begin
      Arr2D := Arr3D.Items[I] as TJSONArray;
      for J := 0 to Arr2D.Count - 1 do
      begin
        Arr1D := Arr2D.Items[J] as TJSONArray;
        TotalSize := TotalSize + Arr1D.Count;
      end;
    end;

    SetLength(Result, TotalSize);
    Idx := 0;

    for I := 0 to Arr3D.Count - 1 do
    begin
      Arr2D := Arr3D.Items[I] as TJSONArray;
      for J := 0 to Arr2D.Count - 1 do
      begin
        Arr1D := Arr2D.Items[J] as TJSONArray;
        for K := 0 to Arr1D.Count - 1 do
        begin
          Result[Idx] := (Arr1D.Items[K] as TJSONNumber).AsDouble;
          Inc(Idx);
        end;
      end;
    end;
  end;

var
  TtlDims, DpDims: TArray<Int64>;
  TtlData, DpData: TArray<Single>;
begin
  JsonText := TFile.ReadAllText(JsonPath);
  RootObj := TJSONObject.ParseJSONValue(JsonText) as TJSONObject;
  try
    TtlObj := RootObj.GetValue('style_ttl') as TJSONObject;
    DpObj := RootObj.GetValue('style_dp') as TJSONObject;

    TtlDims := ExtractDims(TtlObj);
    DpDims := ExtractDims(DpObj);
    TtlData := FlattenData(TtlObj);
    DpData := FlattenData(DpObj);

    Result := TVoiceStyle.Create(TtlData, TtlDims, DpData, DpDims);
  finally
    RootObj.Free;
  end;
end;

procedure TSupertonicTTS.SampleNoisyLatent(const Durations: TArray<Single>;
  out NoisyLatent, LatentMask: TArray<TArray<TArray<Single>>>);
var
  Bsz, B, D, T: Integer;
  WavLenMax, MaxLen: Single;
  ChunkSize, LatentLen, LatentDim: Integer;
  WavLengths, LatentLengths: TArray<Int64>;
  U1, U2: Double;
begin
  Bsz := Length(Durations);
  WavLenMax := 0;
  SetLength(WavLengths, Bsz);
  for B := 0 to Bsz - 1 do
  begin
    WavLengths[B] := Round(Durations[B] * FCfg.AE.SampleRate);
    WavLenMax := Max(WavLenMax, Durations[B] * FCfg.AE.SampleRate);
  end;

  ChunkSize := FCfg.AE.BaseChunkSize * FCfg.TTL.ChunkCompressFactor;
  LatentLen := Trunc((WavLenMax + ChunkSize - 1) / ChunkSize);
  LatentDim := FCfg.TTL.LatentDim * FCfg.TTL.ChunkCompressFactor;

  // Generate Noise
  SetLength(NoisyLatent, Bsz);
  for B := 0 to Bsz - 1 do
  begin
    SetLength(NoisyLatent[B], LatentDim);
    for D := 0 to LatentDim - 1 do
    begin
      SetLength(NoisyLatent[B][D], LatentLen);
      for T := 0 to LatentLen - 1 do
      begin
        // Box-Muller transform
        U1 := 1.0 - Random;
        U2 := 1.0 - Random;
        NoisyLatent[B][D][T] := Sqrt(-2.0 * Ln(U1)) * Cos(2.0 * Pi * U2);
      end;
    end;
  end;

  // Mask
  SetLength(LatentLengths, Bsz);
  MaxLen := 0;
  for B := 0 to Bsz - 1 do
  begin
    LatentLengths[B] := (WavLengths[B] + ChunkSize - 1) div ChunkSize;
    MaxLen := Max(MaxLen, LatentLengths[B]);
  end;

  SetLength(LatentMask, Bsz);
  for B := 0 to Bsz - 1 do
  begin
    SetLength(LatentMask[B], 1);
    SetLength(LatentMask[B][0], Trunc(MaxLen));
    for T := 0 to Trunc(MaxLen) - 1 do
      if T < LatentLengths[B] then LatentMask[B][0][T] := 1.0 else LatentMask[B][0][T] := 0.0;
  end;

  // Apply Mask
  for B := 0 to Bsz - 1 do
    for D := 0 to LatentDim - 1 do
      for T := 0 to LatentLen - 1 do
        NoisyLatent[B][D][T] := NoisyLatent[B][D][T] * LatentMask[B][0][T];
end;

function TSupertonicTTS.ArrayToTensor1D(const Arr3D: TArray<TArray<TArray<Single>>>; const Dims: TArray<Int64>): TArray<Single>;
var
  Idx, MaxSize: Integer;
  B, R, C: Integer;
begin
  MaxSize := Dims[0] * Dims[1] * Dims[2];
  SetLength(Result, MaxSize);
  Idx := 0;
  for B := 0 to High(Arr3D) do
    for R := 0 to High(Arr3D[B]) do
      for C := 0 to High(Arr3D[B][R]) do
      begin
        Result[Idx] := Arr3D[B][R][C];
        Inc(Idx);
      end;
end;

function TSupertonicTTS.IntArrayToTensor1D(const Arr2D: TArray<TArray<Int64>>; const Dims: TArray<Int64>): TArray<Int64>;
var
  Idx, MaxSize: Integer;
  R, C: Integer;
begin
  MaxSize := Dims[0] * Dims[1];
  SetLength(Result, MaxSize);
  Idx := 0;
  for R := 0 to High(Arr2D) do
    for C := 0 to High(Arr2D[R]) do
    begin
      Result[Idx] := Arr2D[R][C];
      Inc(Idx);
    end;
end;

procedure TSupertonicTTS.InternalInfer(const TextList, LangList: TArray<string>; TotalStep: Integer;
  Speed: Single; out WavData: TArray<Single>; out Durations: TArray<Single>);
var
  Bsz: Integer;
  TextIds: TArray<TArray<Int64>>;
  TextMask: TArray<TArray<TArray<Single>>>;

  FlatTextIds: TArray<Int64>;
  FlatTextMask: TArray<Single>;

  T_TextIds, T_StyleDp, T_TextMask, T_StyleTtl: TOnnxTensor;
  DPOuts, TEOuts, VEstOuts, VocOuts: TArray<TOnnxTensor>;
  DurPtr, DenoisePtr: PSingle;

  NoisyLatent, LatentMask: TArray<TArray<TArray<Single>>>;
  FlatLatent, FlatLatentMask: TArray<Single>;
  LatentShape: TArray<Int64>;

  Step: Integer;
  TotalStepArr, CurStepArr: TArray<Single>;
  T_NoisyLatent, T_TextEmb, T_LatentMask, T_TotalStep, T_CurStep: TOnnxTensor;

  I, B, D, T, Idx: Integer;
  VocOutElems: Integer;
begin
  Bsz := Length(TextList);

  // 1. Process Text
  FProcessor.Process(TextList, LangList, TextIds, TextMask);

  FlatTextIds := IntArrayToTensor1D(TextIds, [Bsz, Length(TextIds[0])]);
  FlatTextMask := ArrayToTensor1D(TextMask, [Bsz, 1, Length(TextMask[0][0])]);

  T_TextIds := TOnnxTensor.Create(@FlatTextIds[0], Length(FlatTextIds) * SizeOf(Int64), [Bsz, Length(TextIds[0])], ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64);
  T_TextMask := TOnnxTensor.Create(@FlatTextMask[0], Length(FlatTextMask) * SizeOf(Single), [Bsz, 1, Length(TextMask[0][0])], ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT);
  T_StyleDp := TOnnxTensor.Create(@FStyle.Dp[0], Length(FStyle.Dp) * SizeOf(Single), FStyle.DpShape, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT);
  T_StyleTtl := TOnnxTensor.Create(@FStyle.Ttl[0], Length(FStyle.Ttl) * SizeOf(Single), FStyle.TtlShape, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT);

  try
    // 2. Duration Predictor
    DPOuts := FDport.Run(['text_ids', 'style_dp', 'text_mask'],
                         [T_TextIds, T_StyleDp, T_TextMask],
                         ['duration']);
    SetLength(Durations, Bsz);
    DurPtr := DPOuts[0].GetMutableData;
    for I := 0 to Bsz - 1 do
    begin
      Durations[I] := DurPtr^ / Speed;
      Inc(DurPtr);
    end;

    // DEBUG DURATION

    DPOuts[0].Free;

    // 3. Text Encoder
    TEOuts := FTextEncOrt.Run(['text_ids', 'style_ttl', 'text_mask'],
                              [T_TextIds, T_StyleTtl, T_TextMask],
                              ['text_emb']);
    T_TextEmb := TEOuts[0];

    // 4. Sample Latent
    SampleNoisyLatent(Durations, NoisyLatent, LatentMask);
    LatentShape := [Bsz, Length(NoisyLatent[0]), Length(NoisyLatent[0][0])];

    FlatLatentMask := ArrayToTensor1D(LatentMask, [Bsz, 1, Length(LatentMask[0][0])]);
    T_LatentMask := TOnnxTensor.Create(@FlatLatentMask[0], Length(FlatLatentMask) * SizeOf(Single), [Bsz, 1, Length(LatentMask[0][0])], ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT);

    SetLength(TotalStepArr, Bsz);
    for I := 0 to Bsz - 1 do TotalStepArr[I] := TotalStep;
    T_TotalStep := TOnnxTensor.Create(@TotalStepArr[0], Length(TotalStepArr) * SizeOf(Single), [Bsz], ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT);

    SetLength(CurStepArr, Bsz);

    // 5. Denoise Loop
    for Step := 0 to TotalStep - 1 do
    begin
      for I := 0 to Bsz - 1 do CurStepArr[I] := Step;
      T_CurStep := TOnnxTensor.Create(@CurStepArr[0], Length(CurStepArr) * SizeOf(Single), [Bsz], ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT);

      FlatLatent := ArrayToTensor1D(NoisyLatent, LatentShape);
      T_NoisyLatent := TOnnxTensor.Create(@FlatLatent[0], Length(FlatLatent) * SizeOf(Single), LatentShape, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT);

      VEstOuts := FVectorEstOrt.Run(
        ['noisy_latent', 'text_emb', 'style_ttl', 'text_mask', 'latent_mask', 'total_step', 'current_step'],
        [T_NoisyLatent, T_TextEmb, T_StyleTtl, T_TextMask, T_LatentMask, T_TotalStep, T_CurStep],
        ['denoised_latent']
      );

      // Copy back
      DenoisePtr := VEstOuts[0].GetMutableData;
      Idx := 0;
      for B := 0 to Bsz - 1 do
        for D := 0 to LatentShape[1] - 1 do
          for T := 0 to LatentShape[2] - 1 do
          begin
            NoisyLatent[B][D][T] := DenoisePtr^;
            Inc(DenoisePtr);
          end;

      VEstOuts[0].Free;
      T_NoisyLatent.Free;
      T_CurStep.Free;
    end;

    // 6. Vocoder
    FlatLatent := ArrayToTensor1D(NoisyLatent, LatentShape);
    T_NoisyLatent := TOnnxTensor.Create(@FlatLatent[0], Length(FlatLatent) * SizeOf(Single), LatentShape, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT);

    VocOuts := FVocoderOrt.Run(['latent'], [T_NoisyLatent], ['wav_tts']);

    VocOutElems := 1;
    for I := 0 to High(VocOuts[0].GetShape) do
      VocOutElems := VocOutElems * VocOuts[0].GetShape[I];

    SetLength(WavData, VocOutElems);
    Move(VocOuts[0].GetMutableData^, WavData[0], VocOutElems * SizeOf(Single));

    VocOuts[0].Free;
    T_NoisyLatent.Free;

  finally
    T_TotalStep.Free;
    T_LatentMask.Free;
    T_TextEmb.Free;
    T_StyleTtl.Free;
    T_StyleDp.Free;
    T_TextMask.Free;
    T_TextIds.Free;
  end;
end;

procedure TSupertonicTTS.SetVoiceStyle(const JsonPath: string);
begin
  if Assigned(FStyle) then
    FStyle.Free;
  FStyle := LoadVoiceStyle(JsonPath);
end;

function TSupertonicTTS.GenerateAudio(const Text, Lang, OutWavPath: string; TotalStep: Integer = 5; Speed: Single = 1.05): Single;
var
  WavData: TArray<Single>;
  Durations: TArray<Single>;
  F: TFileStream;

  procedure WriteString(const S: AnsiString);
  begin
    F.WriteBuffer(PAnsiChar(S)^, Length(S));
  end;

  procedure WriteInt(const I: Integer);
  begin
    F.WriteBuffer(I, 4);
  end;

  procedure WriteShort(const S: SmallInt);
  begin
    F.WriteBuffer(S, 2);
  end;

var
  NumChannels, BitsPerSample, ByteRate: Integer;
  DataSize: Integer;
  BlockAlign: SmallInt;
  I: Integer;
  Clamped: Single;
  Sample: SmallInt;
begin
  Randomize; // Seed for noise generation
  InternalInfer([Text], [Lang], TotalStep, Speed, WavData, Durations);

  Result := Durations[0];

  // Write WAV file
  F := TFileStream.Create(OutWavPath, fmCreate);
  try
    NumChannels := 1;
    BitsPerSample := 16;
    ByteRate := FCfg.AE.SampleRate * NumChannels * BitsPerSample div 8;
    BlockAlign := NumChannels * BitsPerSample div 8;
    DataSize := Length(WavData) * BitsPerSample div 8;

    WriteString('RIFF');
    WriteInt(36 + DataSize);
    WriteString('WAVE');

    WriteString('fmt ');
    WriteInt(16);
    WriteShort(1); // PCM
    WriteShort(NumChannels);
    WriteInt(FCfg.AE.SampleRate);
    WriteInt(ByteRate);
    WriteShort(BlockAlign);
    WriteShort(BitsPerSample);

    WriteString('data');
    WriteInt(DataSize);

    for I := 0 to High(WavData) do
    begin
      Clamped := Max(-1.0, Min(1.0, WavData[I]));
      Sample := Round(Clamped * 32767);

      WriteShort(Sample);
    end;
  finally
    F.Free;
  end;
end;

end.

