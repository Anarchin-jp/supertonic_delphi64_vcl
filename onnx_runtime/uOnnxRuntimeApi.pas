unit uOnnxRuntimeApi;

interface

{$Z4} // Ensure enums are 4 bytes, matching C standard enums

type
  // Opaque structure pointers
  POrtEnv = Pointer;
  POrtStatus = Pointer;
  POrtMemoryInfo = Pointer;
  POrtSession = Pointer;
  POrtValue = Pointer;
  POrtRunOptions = Pointer;
  POrtTypeInfo = Pointer;
  POrtTensorTypeAndShapeInfo = Pointer;
  POrtMapTypeInfo = Pointer;
  POrtSequenceTypeInfo = Pointer;
  POrtSessionOptions = Pointer;
  POrtCustomOpDomain = Pointer;
  POrtModelMetadata = Pointer;
  POrtThreadingOptions = Pointer;
  POrtAllocator = ^TOrtAllocator;
  POrtApi = ^TOrtApi;
  POrtApiBase = ^TOrtApiBase;

  // Enums
  TONNXTensorElementDataType = (
    ONNX_TENSOR_ELEMENT_DATA_TYPE_UNDEFINED = 0,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT = 1,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_UINT8 = 2,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_INT8 = 3,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_UINT16 = 4,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_INT16 = 5,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_INT32 = 6,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64 = 7,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_STRING = 8,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_BOOL = 9,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT16 = 10,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_DOUBLE = 11,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_UINT32 = 12,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_UINT64 = 13,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_COMPLEX64 = 14,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_COMPLEX128 = 15,
    ONNX_TENSOR_ELEMENT_DATA_TYPE_BFLOAT16 = 16
  );

  TONNXType = (
    ONNX_TYPE_UNKNOWN = 0,
    ONNX_TYPE_TENSOR = 1,
    ONNX_TYPE_SEQUENCE = 2,
    ONNX_TYPE_MAP = 3,
    ONNX_TYPE_OPAQUE = 4,
    ONNX_TYPE_SPARSETENSOR = 5,
    ONNX_TYPE_OPTIONAL = 6
  );

  TOrtLoggingLevel = (
    ORT_LOGGING_LEVEL_VERBOSE = 0,
    ORT_LOGGING_LEVEL_INFO = 1,
    ORT_LOGGING_LEVEL_WARNING = 2,
    ORT_LOGGING_LEVEL_ERROR = 3,
    ORT_LOGGING_LEVEL_FATAL = 4
  );

  TOrtErrorCode = (
    ORT_OK = 0,
    ORT_FAIL = 1,
    ORT_INVALID_ARGUMENT = 2,
    ORT_NO_SUCHFILE = 3,
    ORT_NO_MODEL = 4,
    ORT_ENGINE_ERROR = 5,
    ORT_RUNTIME_EXCEPTION = 6,
    ORT_INVALID_PROTOBUF = 7,
    ORT_MODEL_LOADED = 8,
    ORT_NOT_IMPLEMENTED = 9,
    ORT_INVALID_GRAPH = 10,
    ORT_EP_FAIL = 11,
    ORT_MODEL_LOAD_CANCELED = 12,
    ORT_MODEL_REQUIRES_COMPILATION = 13,
    ORT_NOT_FOUND = 14
  );

  TGraphOptimizationLevel = (
    ORT_DISABLE_ALL = 0,
    ORT_ENABLE_BASIC = 1,
    ORT_ENABLE_EXTENDED = 2,
    ORT_ENABLE_ALL = 99
  );

  TOrtAllocatorType = (
    OrtInvalidAllocator = -1,
    OrtDeviceAllocator = 0,
    OrtArenaAllocator = 1,
    OrtReadOnlyAllocator = 2
  );

  TOrtMemType = (
    OrtMemTypeCPUInput = -2,
    OrtMemTypeCPUOutput = -1,
    OrtMemTypeDefault = 0
  );

  // Callbacks
  TOrtLoggingFunction = procedure(
    param: Pointer;
    severity: TOrtLoggingLevel;
    const category: PAnsiChar;
    const logid: PAnsiChar;
    const code_location: PAnsiChar;
    const message: PAnsiChar
  ); cdecl;

  // Structs
  TOrtAllocator = record
    version: Cardinal;
    Alloc: function(this: POrtAllocator; size: NativeUInt): Pointer; cdecl;
    Free: procedure(this: POrtAllocator; p: Pointer); cdecl;
    Info: function(const this: POrtAllocator): POrtMemoryInfo; cdecl;
  end;

  // Full API structure containing function pointers
    TOrtApi = record
    CreateStatus: Pointer;
    GetErrorCode: function(status: POrtStatus): TOrtErrorCode; stdcall;
    GetErrorMessage: function(status: POrtStatus): PAnsiChar; stdcall;
    CreateEnv: function(log_level: TOrtLoggingLevel; const logid: PAnsiChar; out out_env: POrtEnv): POrtStatus; stdcall;
    CreateEnvWithCustomLogger: function(logging_function: TOrtLoggingFunction; logger_param: Pointer; log_level: TOrtLoggingLevel; const logid: PAnsiChar; out out_env: POrtEnv): POrtStatus; stdcall;
    EnableTelemetryEvents: function(env: POrtEnv): POrtStatus; stdcall;
    DisableTelemetryEvents: function(env: POrtEnv): POrtStatus; stdcall;
    CreateSession: function(env: POrtEnv; const model_path: PWideChar; options: POrtSessionOptions; out out_session: POrtSession): POrtStatus; stdcall;
    CreateSessionFromArray: function(env: POrtEnv; const model_data: Pointer; model_data_length: NativeUInt; options: POrtSessionOptions; out out_session: POrtSession): POrtStatus; stdcall;
    Run: function(
      session: POrtSession;
      run_options: POrtRunOptions;
      const input_names: PPAnsiChar;
      const input: PPointer;
      input_len: NativeUInt;
      const output_names: PPAnsiChar;
      output_names_len: NativeUInt;
      output: PPointer
    ): POrtStatus; stdcall;
    CreateSessionOptions: function(out options: POrtSessionOptions): POrtStatus; stdcall;
    SetOptimizedModelFilePath: Pointer;
    CloneSessionOptions: function(in_options: POrtSessionOptions; out out_options: POrtSessionOptions): POrtStatus; stdcall;
    SetSessionExecutionMode: function(options: POrtSessionOptions; execution_mode: Integer): POrtStatus; stdcall;
    EnableProfiling: Pointer;
    DisableProfiling: Pointer;
    EnableMemPattern: Pointer;
    DisableMemPattern: Pointer;
    EnableCpuMemArena: Pointer;
    DisableCpuMemArena: Pointer;
    SetSessionLogId: Pointer;
    SetSessionLogVerbosityLevel: Pointer;
    SetSessionLogSeverityLevel: Pointer;
    SetSessionGraphOptimizationLevel: function(options: POrtSessionOptions; graph_optimization_level: TGraphOptimizationLevel): POrtStatus; stdcall;
    SetIntraOpNumThreads: function(options: POrtSessionOptions; intra_op_num_threads: Integer): POrtStatus; stdcall;
    SetInterOpNumThreads: function(options: POrtSessionOptions; inter_op_num_threads: Integer): POrtStatus; stdcall;
    CreateCustomOpDomain: Pointer;
    CustomOpDomain_Add: Pointer;
    AddCustomOpDomain: Pointer;
    RegisterCustomOpsLibrary: Pointer;
    SessionGetInputCount: function(session: POrtSession; out out_count: NativeUInt): POrtStatus; stdcall;
    SessionGetOutputCount: function(session: POrtSession; out out_count: NativeUInt): POrtStatus; stdcall;
    SessionGetOverridableInitializerCount: Pointer;
    SessionGetInputTypeInfo: function(session: POrtSession; index: NativeUInt; out out_type_info: POrtTypeInfo): POrtStatus; stdcall;
    SessionGetOutputTypeInfo: function(session: POrtSession; index: NativeUInt; out out_type_info: POrtTypeInfo): POrtStatus; stdcall;
    SessionGetOverridableInitializerTypeInfo: Pointer;
    SessionGetInputName: function(session: POrtSession; index: NativeUInt; allocator: POrtAllocator; out out_name: PAnsiChar): POrtStatus; stdcall;
    SessionGetOutputName: function(session: POrtSession; index: NativeUInt; allocator: POrtAllocator; out out_name: PAnsiChar): POrtStatus; stdcall;
    SessionGetOverridableInitializerName: Pointer;
    CreateRunOptions: function(out out_options: POrtRunOptions): POrtStatus; stdcall;
    RunOptionsSetRunLogVerbosityLevel: function(options: POrtRunOptions; value: Integer): POrtStatus; stdcall;
    RunOptionsSetRunLogSeverityLevel: function(options: POrtRunOptions; value: Integer): POrtStatus; stdcall;
    RunOptionsSetRunTag: function(options: POrtRunOptions; const run_tag: PAnsiChar): POrtStatus; stdcall;
    RunOptionsGetRunLogVerbosityLevel: Pointer;
    RunOptionsGetRunLogSeverityLevel: Pointer;
    RunOptionsGetRunTag: Pointer;
    RunOptionsSetTerminate: Pointer;
    RunOptionsUnsetTerminate: Pointer;
    CreateTensorAsOrtValue: function(allocator: POrtAllocator; const shape: PInt64; shape_len: NativeUInt; type_: TONNXTensorElementDataType; out out_value: POrtValue): POrtStatus; stdcall;
    CreateTensorWithDataAsOrtValue: function(
      info: POrtMemoryInfo;
      p_data: Pointer;
      p_data_len: NativeUInt;
      const shape: PInt64;
      shape_len: NativeUInt;
      type_: TONNXTensorElementDataType;
      out out_value: POrtValue
    ): POrtStatus; stdcall;
    IsTensor: function(value: POrtValue; out out_is_tensor: Integer): POrtStatus; stdcall;
    GetTensorMutableData: function(value: POrtValue; out out_p_data: Pointer): POrtStatus; stdcall;
    FillStringTensor: Pointer;
    GetStringTensorDataLength: Pointer;
    GetStringTensorContent: Pointer;
    CastTypeInfoToTensorInfo: Pointer;
    GetOnnxTypeFromTypeInfo: Pointer;
    CreateTensorTypeAndShapeInfo: Pointer;
    SetTensorElementType: Pointer;
    SetDimensions: Pointer;
    GetTensorElementType: function(info: POrtTensorTypeAndShapeInfo; out out_type: TONNXTensorElementDataType): POrtStatus; stdcall;
    GetDimensionsCount: function(info: POrtTensorTypeAndShapeInfo; out out_dim_count: NativeUInt): POrtStatus; stdcall;
    GetDimensions: function(info: POrtTensorTypeAndShapeInfo; out_dim_values: PInt64; dim_values_length: NativeUInt): POrtStatus; stdcall;
    GetSymbolicDimensions: Pointer;
    GetTensorShapeElementCount: Pointer;
    GetTensorTypeAndShape: function(value: POrtValue; out out_type_and_shape: POrtTensorTypeAndShapeInfo): POrtStatus; stdcall;
    GetTypeInfo: Pointer;
    GetValueType: Pointer;
    CreateMemoryInfo: function(const name: PAnsiChar; allocator_type: TOrtAllocatorType; id: Integer; memory_type: TOrtMemType; out out_mem_info: POrtMemoryInfo): POrtStatus; stdcall;
    CreateCpuMemoryInfo: function(allocator_type: TOrtAllocatorType; memory_type: TOrtMemType; out out_mem_info: POrtMemoryInfo): POrtStatus; stdcall;
    CompareMemoryInfo: Pointer;
    MemoryInfoGetName: Pointer;
    MemoryInfoGetId: Pointer;
    MemoryInfoGetMemType: Pointer;
    MemoryInfoGetType: Pointer;
    AllocatorAlloc: Pointer;
    AllocatorFree: Pointer;
    AllocatorGetInfo: Pointer;
    GetAllocatorWithDefaultOptions: Pointer;
    AddFreeDimensionOverride: Pointer;
    GetValue: Pointer;
    GetValueCount: Pointer;
    CreateValue: Pointer;
    CreateOpaqueValue: Pointer;
    GetOpaqueValue: Pointer;
    KernelInfoGetAttribute_float: Pointer;
    KernelInfoGetAttribute_int64: Pointer;
    KernelInfoGetAttribute_string: Pointer;
    KernelContext_GetInputCount: Pointer;
    KernelContext_GetOutputCount: Pointer;
    KernelContext_GetInput: Pointer;
    KernelContext_GetOutput: Pointer;
    ReleaseEnv: procedure(env: POrtEnv); stdcall;
    ReleaseStatus: procedure(status: POrtStatus); stdcall;
    ReleaseMemoryInfo: procedure(info: POrtMemoryInfo); stdcall;
    ReleaseSession: procedure(session: POrtSession); stdcall;
    ReleaseValue: procedure(value: POrtValue); stdcall;
    ReleaseRunOptions: procedure(options: POrtRunOptions); stdcall;
    ReleaseTypeInfo: procedure(info: POrtTypeInfo); stdcall;
    ReleaseTensorTypeAndShapeInfo: procedure(info: POrtTensorTypeAndShapeInfo); stdcall;
    ReleaseSessionOptions: procedure(options: POrtSessionOptions); stdcall;
    ReleaseCustomOpDomain: procedure(domain: POrtCustomOpDomain); stdcall;
    GetDenotationFromTypeInfo: Pointer;
    CastTypeInfoToMapTypeInfo: Pointer;
    CastTypeInfoToSequenceTypeInfo: Pointer;
    GetMapKeyType: Pointer;
    GetMapValueType: Pointer;
    GetSequenceElementType: Pointer;
    ReleaseMapTypeInfo: Pointer;
    ReleaseSequenceTypeInfo: Pointer;
    SessionEndProfiling: Pointer;
    SessionGetModelMetadata: Pointer;
    ModelMetadataGetProducerName: Pointer;
    ModelMetadataGetGraphName: Pointer;
    ModelMetadataGetDomain: Pointer;
    ModelMetadataGetDescription: Pointer;
    ModelMetadataLookupCustomMetadataMap: Pointer;
    ModelMetadataGetVersion: Pointer;
    ReleaseModelMetadata: procedure(metadata: POrtModelMetadata); stdcall;
    CreateEnvWithGlobalThreadPools: Pointer;
    DisablePerSessionThreads: Pointer;
    CreateThreadingOptions: Pointer;
    ReleaseThreadingOptions: procedure(options: POrtThreadingOptions); stdcall;
    ModelMetadataGetCustomMetadataMapKeys: Pointer;
    AddFreeDimensionOverrideByName: Pointer;
    GetAvailableProviders: Pointer;
    ReleaseAvailableProviders: Pointer;
    GetStringTensorElementLength: Pointer;
    GetStringTensorElement: Pointer;
    FillStringTensorElement: Pointer;
    AddSessionConfigEntry: Pointer;
    CreateAllocator: function(session: POrtSession; const mem_info: POrtMemoryInfo; out out_allocator: POrtAllocator): POrtStatus; stdcall;
    ReleaseAllocator: procedure(allocator: POrtAllocator); stdcall;
    RunWithBinding: Pointer;
    CreateIoBinding: Pointer;
    ReleaseIoBinding: Pointer;
    BindInput: Pointer;
    BindOutput: Pointer;
    BindOutputToDevice: Pointer;
    GetBoundOutputNames: Pointer;
    GetBoundOutputValues: Pointer;
    ClearBoundInputs: Pointer;
    ClearBoundOutputs: Pointer;
    TensorAt: Pointer;
    CreateAndRegisterAllocator: Pointer;
    SetLanguageProjection: Pointer;
    SessionGetProfilingStartTimeNs: Pointer;
    SetGlobalIntraOpNumThreads: Pointer;
    SetGlobalInterOpNumThreads: Pointer;
    SetGlobalSpinControl: Pointer;
    AddInitializer: Pointer;
    CreateEnvWithCustomLoggerAndGlobalThreadPools: Pointer;
    SessionOptionsAppendExecutionProvider_CUDA: Pointer;
    SessionOptionsAppendExecutionProvider_ROCM: Pointer;
    SessionOptionsAppendExecutionProvider_OpenVINO: Pointer;
    SetGlobalDenormalAsZero: Pointer;
    CreateArenaCfg: Pointer;
    ReleaseArenaCfg: Pointer;
    ModelMetadataGetGraphDescription: Pointer;
    SessionOptionsAppendExecutionProvider_TensorRT: Pointer;
    SetCurrentGpuDeviceId: Pointer;
    GetCurrentGpuDeviceId: Pointer;
    KernelInfoGetAttributeArray_float: Pointer;
    KernelInfoGetAttributeArray_int64: Pointer;
    CreateArenaCfgV2: Pointer;
    AddRunConfigEntry: Pointer;
    CreatePrepackedWeightsContainer: Pointer;
    ReleasePrepackedWeightsContainer: Pointer;
    CreateSessionWithPrepackedWeightsContainer: Pointer;
    CreateSessionFromArrayWithPrepackedWeightsContainer: Pointer;
    SessionOptionsAppendExecutionProvider_TensorRT_V2: Pointer;
    CreateTensorRTProviderOptions: Pointer;
    UpdateTensorRTProviderOptions: Pointer;
    GetTensorRTProviderOptionsAsString: Pointer;
    ReleaseTensorRTProviderOptions: Pointer;
    EnableOrtCustomOps: Pointer;
    RegisterAllocator: Pointer;
    UnregisterAllocator: Pointer;
    IsSparseTensor: Pointer;
    CreateSparseTensorAsOrtValue: Pointer;
    FillSparseTensorCoo: Pointer;
    FillSparseTensorCsr: Pointer;
    FillSparseTensorBlockSparse: Pointer;
    CreateSparseTensorWithValuesAsOrtValue: Pointer;
    UseCooIndices: Pointer;
    UseCsrIndices: Pointer;
    UseBlockSparseIndices: Pointer;
    GetSparseTensorFormat: Pointer;
    GetSparseTensorValuesTypeAndShape: Pointer;
    GetSparseTensorValues: Pointer;
    GetSparseTensorIndicesTypeShape: Pointer;
    GetSparseTensorIndices: Pointer;
    HasValue: Pointer;
    KernelContext_GetGPUComputeStream: Pointer;
    GetTensorMemoryInfo: Pointer;
    GetExecutionProviderApi: Pointer;
    SessionOptionsSetCustomCreateThreadFn: Pointer;
    SessionOptionsSetCustomThreadCreationOptions: Pointer;
    SessionOptionsSetCustomJoinThreadFn: Pointer;
    SetGlobalCustomCreateThreadFn: Pointer;
    SetGlobalCustomThreadCreationOptions: Pointer;
    SetGlobalCustomJoinThreadFn: Pointer;
    SynchronizeBoundInputs: Pointer;
    SynchronizeBoundOutputs: Pointer;
    SessionOptionsAppendExecutionProvider_CUDA_V2: Pointer;
    CreateCUDAProviderOptions: Pointer;
    UpdateCUDAProviderOptions: Pointer;
    GetCUDAProviderOptionsAsString: Pointer;
    ReleaseCUDAProviderOptions: Pointer;
    SessionOptionsAppendExecutionProvider_MIGraphX: Pointer;
    AddExternalInitializers: Pointer;
    CreateOpAttr: Pointer;
    ReleaseOpAttr: Pointer;
    CreateOp: Pointer;
    InvokeOp: Pointer;
    ReleaseOp: Pointer;
    SessionOptionsAppendExecutionProvider: Pointer;
    CopyKernelInfo: Pointer;
    ReleaseKernelInfo: Pointer;
    GetTrainingApi: Pointer;
    SessionOptionsAppendExecutionProvider_CANN: Pointer;
    CreateCANNProviderOptions: Pointer;
    UpdateCANNProviderOptions: Pointer;
    GetCANNProviderOptionsAsString: Pointer;
    ReleaseCANNProviderOptions: Pointer;
    MemoryInfoGetDeviceType: Pointer;
    UpdateEnvWithCustomLogLevel: Pointer;
    SetGlobalIntraOpThreadAffinity: Pointer;
    RegisterCustomOpsLibrary_V2: Pointer;
    RegisterCustomOpsUsingFunction: Pointer;
    KernelInfo_GetInputCount: Pointer;
    KernelInfo_GetOutputCount: Pointer;
    KernelInfo_GetInputName: Pointer;
    KernelInfo_GetOutputName: Pointer;
    KernelInfo_GetInputTypeInfo: Pointer;
    KernelInfo_GetOutputTypeInfo: Pointer;
    KernelInfoGetAttribute_tensor: Pointer;
    HasSessionConfigEntry: Pointer;
    GetSessionConfigEntry: Pointer;
    SessionOptionsAppendExecutionProvider_Dnnl: Pointer;
    CreateDnnlProviderOptions: Pointer;
    UpdateDnnlProviderOptions: Pointer;
    GetDnnlProviderOptionsAsString: Pointer;
    ReleaseDnnlProviderOptions: Pointer;
    KernelInfo_GetNodeName: Pointer;
    KernelInfo_GetLogger: Pointer;
    KernelContext_GetLogger: Pointer;
    Logger_LogMessage: Pointer;
    Logger_GetLoggingSeverityLevel: Pointer;
    KernelInfoGetConstantInput_tensor: Pointer;
    CastTypeInfoToOptionalTypeInfo: Pointer;
    GetOptionalContainedTypeInfo: Pointer;
    GetResizedStringTensorElementBuffer: Pointer;
    KernelContext_GetAllocator: Pointer;
    GetBuildInfoString: Pointer;
    CreateROCMProviderOptions: Pointer;
    UpdateROCMProviderOptions: Pointer;
    GetROCMProviderOptionsAsString: Pointer;
    ReleaseROCMProviderOptions: Pointer;
    CreateAndRegisterAllocatorV2: Pointer;
    RunAsync: Pointer;
    UpdateTensorRTProviderOptionsWithValue: Pointer;
    GetTensorRTProviderOptionsByName: Pointer;
    UpdateCUDAProviderOptionsWithValue: Pointer;
    GetCUDAProviderOptionsByName: Pointer;
    KernelContext_GetResource: Pointer;
    SetUserLoggingFunction: Pointer;
    ShapeInferContext_GetInputCount: Pointer;
    ShapeInferContext_GetInputTypeShape: Pointer;
    ShapeInferContext_GetAttribute: Pointer;
    ShapeInferContext_SetOutputTypeShape: Pointer;
    SetSymbolicDimensions: Pointer;
    ReadOpAttr: Pointer;
    SetDeterministicCompute: Pointer;
    KernelContext_ParallelFor: Pointer;
    SessionOptionsAppendExecutionProvider_OpenVINO_V2: Pointer;
    SessionOptionsAppendExecutionProvider_VitisAI: Pointer;
    KernelContext_GetScratchBuffer: Pointer;
    KernelInfoGetAllocator: Pointer;
    AddExternalInitializersFromFilesInMemory: Pointer;
    CreateLoraAdapter: Pointer;
    CreateLoraAdapterFromArray: Pointer;
    ReleaseLoraAdapter: Pointer;
    RunOptionsAddActiveLoraAdapter: Pointer;
    SetEpDynamicOptions: Pointer;
    ReleaseValueInfo: Pointer;
    ReleaseNode: Pointer;
    ReleaseGraph: Pointer;
    ReleaseModel: Pointer;
    GetValueInfoName: Pointer;
    GetValueInfoTypeInfo: Pointer;
    GetModelEditorApi: Pointer;
    CreateTensorWithDataAndDeleterAsOrtValue: Pointer;
    SessionOptionsSetLoadCancellationFlag: Pointer;
    GetCompileApi: Pointer;
    CreateKeyValuePairs: Pointer;
    AddKeyValuePair: Pointer;
    GetKeyValue: Pointer;
    GetKeyValuePairs: Pointer;
    RemoveKeyValuePair: Pointer;
    ReleaseKeyValuePairs: Pointer;
    RegisterExecutionProviderLibrary: Pointer;
    UnregisterExecutionProviderLibrary: Pointer;
    GetEpDevices: Pointer;
    SessionOptionsAppendExecutionProvider_V2: Pointer;
    SessionOptionsSetEpSelectionPolicy: Pointer;
    SessionOptionsSetEpSelectionPolicyDelegate: Pointer;
    HardwareDevice_Type: Pointer;
    HardwareDevice_VendorId: Pointer;
    HardwareDevice_Vendor: Pointer;
    HardwareDevice_DeviceId: Pointer;
    HardwareDevice_Metadata: Pointer;
    EpDevice_EpName: Pointer;
    EpDevice_EpVendor: Pointer;
    EpDevice_EpMetadata: Pointer;
    EpDevice_EpOptions: Pointer;
    EpDevice_Device: Pointer;
    GetEpApi: Pointer;
    GetTensorSizeInBytes: Pointer;
    AllocatorGetStats: Pointer;
    CreateMemoryInfo_V2: Pointer;
    ValueInfo_GetValueProducer: Pointer;
    ValueInfo_GetValueNumConsumers: Pointer;
    ValueInfo_GetValueConsumers: Pointer;
    ValueInfo_GetInitializerValue: Pointer;
    ValueInfo_GetExternalInitializerInfo: Pointer;
    ValueInfo_IsRequiredGraphInput: Pointer;
    ValueInfo_IsOptionalGraphInput: Pointer;
    ValueInfo_IsGraphOutput: Pointer;
    ValueInfo_IsConstantInitializer: Pointer;
    ValueInfo_IsFromOuterScope: Pointer;
    Graph_GetName: Pointer;
    Graph_GetModelPath: Pointer;
    Graph_GetOnnxIRVersion: Pointer;
    Graph_GetNumOperatorSets: Pointer;
    Graph_GetOperatorSets: Pointer;
    Graph_GetNumInputs: Pointer;
    Graph_GetInputs: Pointer;
    Graph_GetNumOutputs: Pointer;
    Graph_GetOutputs: Pointer;
    Graph_GetNumInitializers: Pointer;
    Graph_GetInitializers: Pointer;
    Graph_GetNumNodes: Pointer;
    Graph_GetNodes: Pointer;
    Graph_GetParentNode: Pointer;
    Graph_GetGraphView: Pointer;
    Node_GetId: Pointer;
    Node_GetName: Pointer;
    Node_GetOperatorType: Pointer;
    Node_GetDomain: Pointer;
    Node_GetSinceVersion: Pointer;
    Node_GetNumInputs: Pointer;
    Node_GetInputs: Pointer;
    Node_GetNumOutputs: Pointer;
    Node_GetOutputs: Pointer;
    Node_GetNumImplicitInputs: Pointer;
    Node_GetImplicitInputs: Pointer;
    Node_GetNumAttributes: Pointer;
    Node_GetAttributes: Pointer;
    Node_GetAttributeByName: Pointer;
    OpAttr_GetTensorAttributeAsOrtValue: Pointer;
    OpAttr_GetType: Pointer;
    OpAttr_GetName: Pointer;
    Node_GetNumSubgraphs: Pointer;
    Node_GetSubgraphs: Pointer;
    Node_GetGraph: Pointer;
    Node_GetEpName: Pointer;
    ReleaseExternalInitializerInfo: Pointer;
    CreateSharedAllocator: Pointer;
    GetSharedAllocator: Pointer;
    ReleaseSharedAllocator: Pointer;
    GetTensorData: Pointer;
    GetSessionOptionsConfigEntries: Pointer;
    SessionGetMemoryInfoForInputs: Pointer;
    SessionGetMemoryInfoForOutputs: Pointer;
    SessionGetEpDeviceForInputs: Pointer;
    CreateSyncStreamForEpDevice: Pointer;
    ReleaseSyncStream: Pointer;
    CopyTensors: Pointer;
    Graph_GetModelMetadata: Pointer;
    GetModelCompatibilityForEpDevices: Pointer;
    CreateExternalInitializerInfo: Pointer;
    KernelInfo_GetConfigEntries: Pointer;
    KernelInfo_GetOperatorDomain: Pointer;
    KernelInfo_GetOperatorType: Pointer;
    KernelInfo_GetOperatorSinceVersion: Pointer;
    GetInteropApi: Pointer;
    SessionGetEpDeviceForOutputs: Pointer;
    GetNumHardwareDevices: Pointer;
    GetHardwareDevices: Pointer;
    GetHardwareDeviceEpIncompatibilityDetails: Pointer;
    DeviceEpIncompatibilityDetails_GetReasonsBitmask: Pointer;
    DeviceEpIncompatibilityDetails_GetNotes: Pointer;
    DeviceEpIncompatibilityDetails_GetErrorCode: Pointer;
    ReleaseDeviceEpIncompatibilityDetails: Pointer;
    GetCompatibilityInfoFromModel: Pointer;
    GetCompatibilityInfoFromModelBytes: Pointer;
    CreateEnvWithOptions: Pointer;
    Session_GetEpGraphAssignmentInfo: Pointer;
    EpAssignedSubgraph_GetEpName: Pointer;
    EpAssignedSubgraph_GetNodes: Pointer;
    EpAssignedNode_GetName: Pointer;
    EpAssignedNode_GetDomain: Pointer;
    EpAssignedNode_GetOperatorType: Pointer;
    GetTensorElementTypeAndShapeDataReference: Pointer;
  end;

  TOrtGetApiBase = function(): POrtApiBase; stdcall;

  TOrtApiBase = record
    GetApi: function(version: Cardinal): POrtApi; stdcall;
    GetVersionString: function(): PAnsiChar; stdcall;
  end;

function OrtGetApiBase: POrtApiBase;

implementation

uses
  Winapi.Windows, System.SysUtils;

var
  hOnnxDll: HMODULE = 0;
  _OrtGetApiBase: TOrtGetApiBase = nil;

function OrtGetApiBase: POrtApiBase;
begin
  if hOnnxDll = 0 then
  begin
    hOnnxDll := LoadLibrary('onnxruntime.dll');
    if hOnnxDll = 0 then
      raise Exception.Create('Failed to load onnxruntime.dll. Ensure the DLL is in the same folder as the EXE and the architecture matches (e.g. 64-bit DLL requires 64-bit EXE target).');

    @_OrtGetApiBase := GetProcAddress(hOnnxDll, 'OrtGetApiBase');
    if not Assigned(_OrtGetApiBase) then
      raise Exception.Create('Function "OrtGetApiBase" not found in onnxruntime.dll');
  end;

  Result := _OrtGetApiBase();
end;

initialization

finalization
  if hOnnxDll <> 0 then
    FreeLibrary(hOnnxDll);

end.
