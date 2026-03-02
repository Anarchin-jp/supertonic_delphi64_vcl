object FormMain: TFormMain
  Left = 0
  Top = 0
  Caption = 'Supertonic TTS (ONNX Runtime Delphi)'
  ClientHeight = 450
  ClientWidth = 600
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object PanelTop: TPanel
    Left = 0
    Top = 0
    Width = 600
    Height = 50
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object LabelTitle: TLabel
      Left = 16
      Top = 13
      Width = 253
      Height = 25
      Caption = 'Supertonic TTS (Delphi VCL)'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -19
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
  end
  object PanelCenter: TPanel
    Left = 0
    Top = 50
    Width = 600
    Height = 250
    Align = alClient
    BevelOuter = bvNone
    Padding.Left = 10
    Padding.Top = 10
    Padding.Right = 10
    Padding.Bottom = 10
    TabOrder = 1
    object LabelText: TLabel
      Left = 10
      Top = 10
      Width = 580
      Height = 15
      Align = alTop
      Caption = 'Enter Text to Synthesize:'
      ExplicitWidth = 126
    end
    object LabelLang: TLabel
      Left = 10
      Top = 145
      Width = 55
      Height = 15
      Caption = 'Language:'
    end
    object LabelVoiceStyle: TLabel
      Left = 180
      Top = 145
      Width = 59
      Height = 15
      Caption = 'Voice Style:'
    end
    object LabelSpeed: TLabel
      Left = 390
      Top = 145
      Width = 35
      Height = 15
      Caption = 'Speed:'
    end
    object LabelStep: TLabel
      Left = 490
      Top = 145
      Width = 26
      Height = 15
      Caption = 'Step:'
    end
    object lblStatus: TLabel
      Left = 180
      Top = 192
      Width = 51
      Height = 15
      Caption = 'Waiting...'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsItalic]
      ParentFont = False
    end
    object MemoText: TMemo
      Left = 10
      Top = 25
      Width = 580
      Height = 100
      Align = alTop
      ScrollBars = ssVertical
      TabOrder = 0
    end
    object cbLang: TComboBox
      Left = 80
      Top = 142
      Width = 80
      Height = 23
      Style = csDropDownList
      ItemIndex = 0
      TabOrder = 1
      Text = 'en'
      Items.Strings = (
        'en'
        'ko'
        'es'
        'pt'
        'fr')
    end
    object cbVoiceStyle: TComboBox
      Left = 250
      Top = 142
      Width = 120
      Height = 23
      Style = csDropDownList
      TabOrder = 2
    end
    object edtSpeed: TEdit
      Left = 430
      Top = 142
      Width = 50
      Height = 23
      TabOrder = 3
      Text = '1.05'
    end
    object edtStep: TEdit
      Left = 520
      Top = 142
      Width = 50
      Height = 23
      TabOrder = 4
      Text = '5'
    end
    object btnGenerate: TButton
      Left = 10
      Top = 180
      Width = 150
      Height = 40
      Caption = 'Generate Audio'
      Enabled = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 5
      OnClick = btnGenerateClick
    end
  end
  object PanelBottom: TPanel
    Left = 0
    Top = 300
    Width = 600
    Height = 150
    Align = alBottom
    BevelOuter = bvNone
    Padding.Left = 10
    Padding.Top = 10
    Padding.Right = 10
    Padding.Bottom = 10
    TabOrder = 2
    object LabelLog: TLabel
      Left = 10
      Top = 10
      Width = 580
      Height = 15
      Align = alTop
      Caption = 'Application Log:'
      ExplicitWidth = 87
    end
    object MemoLog: TMemo
      Left = 10
      Top = 25
      Width = 580
      Height = 115
      Align = alClient
      ReadOnly = True
      ScrollBars = ssVertical
      TabOrder = 0
    end
  end
end
