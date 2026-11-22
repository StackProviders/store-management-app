<#
.SYNOPSIS
  Packages the Windows release build (build/windows/x64/runner/Release): a zip
  users can unzip anywhere and run my_store.exe from, and with -Installer a
  setup.exe (windows/installer/my_store.iss, needs Inno Setup 6).

.DESCRIPTION
  Flutter apps need the Visual C++ runtime; copying its three DLLs next to the
  exe (app-local deployment, allowed by the VC++ redistributable licence)
  means PCs without the redistributable installed still start the app.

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

foreach ($dll in @('msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll')) {
  $source = Join-Path $env:SystemRoot "System32/$dll"
  if (Test-Path $source) { Copy-Item $source $release -Force } else { Write-Warning "$dll not found; the package relies on the installed VC++ runtime" }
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
