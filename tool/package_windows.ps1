<#
.SYNOPSIS
  Packages the Windows release build (build/windows/x64/runner/Release): a zip
  users can unzip anywhere and run my_store.exe from, and with -Installer a
  setup.exe (windows/installer/my_store.iss, needs Inno Setup 6).

.DESCRIPTION
  Flutter apps need the Visual C++ runtime. windows/CMakeLists.txt puts its
  DLLs next to the exe (app-local deployment, allowed by the VC++
  redistributable licence), so PCs without the redistributable still start the
  app. This script refuses a build where any exe or DLL needs a runtime DLL
  that is not bundled.

  The installer is the download the web page offers: per-user install with
  Start menu and desktop shortcuts, upgrades in place, uninstalls cleanly.

.EXAMPLE
  ./tool/package_windows.ps1 -Output my-store-windows-x64.zip -Installer my-store-windows-x64-setup.exe
#>
param(
  [Parameter(Mandatory = $true)][string]$Output,
  [string]$Installer
)

$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

# Paths relative to the repo root, resolved by PowerShell (not .NET's process cwd).
function Resolve-Out([string]$Path) { $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path) }

$release = 'build/windows/x64/runner/Release'
if (-not (Test-Path "$release/my_store.exe")) { throw "No Windows release build at $release (run flutter build windows --release)" }
# flutter_onnxruntime links it at load time: without it the exe doesn't start
# (or picks up an older copy from System32). windows/CMakeLists.txt provides it.
if (-not (Test-Path "$release/onnxruntime.dll")) { throw "onnxruntime.dll is missing from ${release}: the build did not bundle ONNX Runtime" }

# The DLL names a PE file (exe or DLL) loads, from its import and delay-load
# directories.
function Get-DllImport([string]$Path) {
  $b = [IO.File]::ReadAllBytes($Path)
  $pe = [BitConverter]::ToInt32($b, 0x3C)
  if ([BitConverter]::ToUInt32($b, $pe) -ne 0x4550) { throw "$Path is not a PE file" }
  $sectionCount = [BitConverter]::ToUInt16($b, $pe + 6)
  $optional = $pe + 24
  $sectionTable = $optional + [BitConverter]::ToUInt16($b, $pe + 20)
  # Data directories: after 112 bytes in PE32+ (64-bit), 96 in PE32.
  $directories = $optional + $(if ([BitConverter]::ToUInt16($b, $optional) -eq 0x20b) { 112 } else { 96 })
  function Get-FileOffset([uint32]$Rva) {
    for ($i = 0; $i -lt $sectionCount; $i++) {
      $s = $sectionTable + 40 * $i
      $va = [BitConverter]::ToUInt32($b, $s + 12)
      $size = [Math]::Max([BitConverter]::ToUInt32($b, $s + 8), [BitConverter]::ToUInt32($b, $s + 16))
      if ($Rva -ge $va -and $Rva -lt $va + $size) { return $Rva - $va + [BitConverter]::ToUInt32($b, $s + 20) }
    }
    throw "RVA $Rva is outside every section of $Path"
  }
  function Get-AsciiZ([uint32]$Rva) {
    $start = Get-FileOffset $Rva
    $end = [Array]::IndexOf($b, [byte]0, [int]$start)
    [Text.Encoding]::ASCII.GetString($b, $start, $end - $start)
  }
  # Directory 1 (imports): 20-byte entries, name RVA at +12. Directory 13
  # (delay-load imports): 32-byte entries, name RVA at +4.
  foreach ($kind in @(@{ Index = 1; Entry = 20; Name = 12 }, @{ Index = 13; Entry = 32; Name = 4 })) {
    $rva = [BitConverter]::ToUInt32($b, $directories + 8 * $kind.Index)
    if ($rva -eq 0) { continue }
    for ($at = Get-FileOffset $rva; ($name = [BitConverter]::ToUInt32($b, $at + $kind.Name)) -ne 0; $at += $kind.Entry) {
      Get-AsciiZ $name
    }
  }
}

# Every Visual C++ runtime DLL a bundled binary loads must be bundled as well
# (windows/CMakeLists.txt installs them): a PC without the VC++ Redistributable
# has none, and Windows refuses to start the app. Builds packaged before this
# check lacked msvcp140_1.dll, which onnxruntime.dll needs.
if ((Get-DllImport "$release/my_store.exe") -notcontains 'flutter_windows.dll') {
  throw "Could not read the imports of my_store.exe (flutter_windows.dll is not among them)"
}
$bundled = @(Get-ChildItem $release -File | ForEach-Object Name)
$vcRuntime = '^(msvcp140|vcruntime140|concrt140|vccorlib140|vcomp140|mfc140|mfcm140)(_\w+)?d?\.dll$'
$missing = @(foreach ($binary in Get-ChildItem "$release/*" -Include *.exe, *.dll -File) {
    foreach ($dll in Get-DllImport $binary.FullName) {
      if ($dll -match $vcRuntime -and $bundled -notcontains $dll) { "$($binary.Name) needs $dll" }
    }
  })
if ($missing) {
  throw "Visual C++ runtime DLLs are missing from ${release}, so PCs without the VC++ Redistributable could not start the app: $($missing -join '; '). windows/CMakeLists.txt installs them from Visual Studio's redist folder (check the build log for its warning)."
}

$staging = Join-Path ([IO.Path]::GetTempPath()) "my-store-windows-$([guid]::NewGuid())"
$folder = Join-Path $staging 'My Store'
New-Item -ItemType Directory -Force $folder | Out-Null
Copy-Item "$release/*" $folder -Recurse
if (Test-Path $Output) { Remove-Item $Output -Force }
Compress-Archive -Path $folder -DestinationPath $Output
Remove-Item -Recurse -Force $staging
Write-Host "Packaged $Output ($([math]::Round((Get-Item $Output).Length / 1MB, 1)) MB)"

if (-not $Installer) { return }

$iscc = @(
  (Get-Command iscc -ErrorAction SilentlyContinue).Source,
  "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
  "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
  "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 not found (ISCC.exe): install it from https://jrsoftware.org/isdl.php' }

$match = Select-String -Path pubspec.yaml -Pattern '^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$'
if (-not $match) { throw 'pubspec.yaml version must look like 1.2.3+45' }
$version = $match.Matches[0].Groups[1].Value
$build = $match.Matches[0].Groups[2].Value

$target = Resolve-Out $Installer
if (-not $target.EndsWith('.exe')) { throw '-Installer must be an .exe path' }
if (Test-Path $target) { Remove-Item $target -Force }
& $iscc /Q "/DAppVersion=$version" "/DBuildNumber=$build" "/DSourceDir=$(Resolve-Out $release)" `
  "/DOutputDir=$(Split-Path -Parent $target)" "/DOutputName=$([IO.Path]::GetFileNameWithoutExtension($target))" windows/installer/my_store.iss
if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed (exit code $LASTEXITCODE)" }
if (-not (Test-Path $target)) { throw "Inno Setup reported success but $target is missing" }
Write-Host "Installer $Installer ($([math]::Round((Get-Item $target).Length / 1MB, 1)) MB), version $version+$build"
