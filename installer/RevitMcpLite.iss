; Inno Setup 6 script for Revit MCP Lite.
; Build with scripts\build.ps1, which stages ..\dist and then runs ISCC on this file.
;
; Installs per-user (no admin rights needed):
;   %AppData%\Autodesk\Revit\Addins\<year>\RevitMcpLite.addin + RevitMcpLite\   (one per selected Revit version)
;   %LocalAppData%\RevitMcpLite\server\                                        (MCP server + bundled node.exe, shared)
;   %LocalAppData%\RevitMcpLite\mcp-config.json                                (config snippet for any MCP client)

#define AppName "Revit MCP Lite"
#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
#define DistDir "..\dist"
#define AddinsDir "{userappdata}\Autodesk\Revit\Addins"

[Setup]
AppId={{162A788E-23D1-4E75-9A8E-0C33125358C0}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=TripleZeroLabs
AppPublisherURL=https://github.com/TripleZeroLabs/Revit-MCP-Server-Lite
DefaultDirName={localappdata}\RevitMcpLite
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#DistDir}\installer
OutputBaseFilename=RevitMcpLite-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#AppName}

[Tasks]
Name: "claudedesktop"; Description: "Add {#AppName} to Claude Desktop's configuration"; GroupDescription: "AI client:"

[Files]
Source: "{#DistDir}\addin\2023\*"; DestDir: "{#AddinsDir}\2023"; Flags: ignoreversion recursesubdirs createallsubdirs; Check: InstallFor('2023')
Source: "{#DistDir}\addin\2024\*"; DestDir: "{#AddinsDir}\2024"; Flags: ignoreversion recursesubdirs createallsubdirs; Check: InstallFor('2024')
Source: "{#DistDir}\addin\2025\*"; DestDir: "{#AddinsDir}\2025"; Flags: ignoreversion recursesubdirs createallsubdirs; Check: InstallFor('2025')
Source: "{#DistDir}\addin\2026\*"; DestDir: "{#AddinsDir}\2026"; Flags: ignoreversion recursesubdirs createallsubdirs; Check: InstallFor('2026')
Source: "{#DistDir}\addin\2027\*"; DestDir: "{#AddinsDir}\2027"; Flags: ignoreversion recursesubdirs createallsubdirs; Check: InstallFor('2027')
Source: "{#DistDir}\server\*"; DestDir: "{app}\server"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "configure-client.ps1"; DestDir: "{app}"; Flags: ignoreversion

[Run]
; Always write the generic config snippet; only touch Claude Desktop's config when the task is selected.
Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\configure-client.ps1"" -InstallDir ""{app}"""; Flags: runhidden; StatusMsg: "Writing MCP configuration..."
Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\configure-client.ps1"" -InstallDir ""{app}"" -ClaudeDesktop"; Flags: runhidden; StatusMsg: "Configuring Claude Desktop..."; Tasks: claudedesktop
Filename: "notepad.exe"; Parameters: """{app}\mcp-config.json"""; Description: "Show the MCP config snippet (for Claude Code, Cursor and other clients)"; Flags: postinstall nowait skipifsilent unchecked

[UninstallRun]
Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\configure-client.ps1"" -InstallDir ""{app}"" -Remove"; Flags: runhidden; RunOnceId: "RemoveClientConfig"

[UninstallDelete]
; Files created at runtime (logs, port file, generated config).
Type: filesandordirs; Name: "{#AddinsDir}\2023\RevitMcpLite"
Type: filesandordirs; Name: "{#AddinsDir}\2024\RevitMcpLite"
Type: filesandordirs; Name: "{#AddinsDir}\2025\RevitMcpLite"
Type: filesandordirs; Name: "{#AddinsDir}\2026\RevitMcpLite"
Type: filesandordirs; Name: "{#AddinsDir}\2027\RevitMcpLite"
Type: files; Name: "{app}\mcp-config.json"

[Code]
const
  FirstYear = 2023;
  YearCount = 5;

var
  VersionsPage: TInputOptionWizardPage;

function IsRevitInstalled(Year: String): Boolean;
begin
  // Default install location, or the machine-wide Addins folder Revit creates
  // (covers installs on another drive).
  Result := FileExists(ExpandConstant('{commonpf64}\Autodesk\Revit ' + Year + '\Revit.exe'))
    or DirExists(ExpandConstant('{commonappdata}\Autodesk\Revit\Addins\' + Year));
end;

procedure InitializeWizard;
var
  I: Integer;
  Year: String;
begin
  VersionsPage := CreateInputOptionPage(wpWelcome,
    'Revit versions',
    'Which Revit versions should get the add-in?',
    'Versions found on this computer are pre-selected. You can also select a version you plan to install later.',
    False, False);

  for I := 0 to YearCount - 1 do
  begin
    Year := IntToStr(FirstYear + I);
    if IsRevitInstalled(Year) then
      VersionsPage.Add('Revit ' + Year)
    else
      VersionsPage.Add('Revit ' + Year + ' (not detected)');
    VersionsPage.Values[I] := IsRevitInstalled(Year);
  end;
end;

function InstallFor(Year: String): Boolean;
begin
  Result := VersionsPage.Values[StrToInt(Year) - FirstYear];
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  I: Integer;
  AnySelected: Boolean;
begin
  Result := True;
  if CurPageID = VersionsPage.ID then
  begin
    AnySelected := False;
    for I := 0 to YearCount - 1 do
      if VersionsPage.Values[I] then
        AnySelected := True;
    if not AnySelected then
    begin
      MsgBox('Select at least one Revit version.', mbError, MB_OK);
      Result := False;
    end;
  end;
end;
