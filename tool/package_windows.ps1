<#
.SYNOPSIS
  Zips the Windows release build (build/windows/x64/runner/Release) into a
  folder users can unzip anywhere and run my_store.exe from.

.DESCRIPTION
  Flutter apps need the Visual C++ runtime; copying its three DLLs next to the
  exe (app-local deployment, allowed by the VC++ redistributable licence)
  means PCs without the redistributable installed still start the app.
#>
param(
  [Parameter(Mandatory = $true)][string]$Output
)

$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

$release = 'build/windows/x64/runner/Release'
if (-not (Test-Path "$release/my_store.exe")) { throw "No Windows release build at $release (run flutter build windows --release)" }

foreach ($dll in @('msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll')) {
  $source = Join-Path $env:SystemRoot "System32/$dll"
  if (Test-Path $source) { Copy-Item $source $release -Force } else { Write-Warning "$dll not found; the zip relies on the installed VC++ runtime" }
}

$staging = Join-Path ([IO.Path]::GetTempPath()) "my-store-windows-$([guid]::NewGuid())"
$folder = Join-Path $staging 'My Store'
New-Item -ItemType Directory -Force $folder | Out-Null
Copy-Item "$release/*" $folder -Recurse
if (Test-Path $Output) { Remove-Item $Output -Force }
Compress-Archive -Path $folder -DestinationPath $Output
Remove-Item -Recurse -Force $staging
Write-Host "Packaged $Output ($([math]::Round((Get-Item $Output).Length / 1MB, 1)) MB)"
