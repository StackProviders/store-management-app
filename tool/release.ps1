<#
.SYNOPSIS
  Builds signed release APKs and publishes them as a GitHub Release. Installed
  apps find it through the API (GET /app/releases/latest) and update in place.

.DESCRIPTION
  1. Checks: clean, pushed git tree; env/prod.json and android/key.properties
     present; pubspec version higher than the latest release.
  2. Runs `flutter analyze` and `flutter test` (skip with -SkipTests).
  3. Builds per-ABI APKs (what the updater downloads, ~30 MB) and a universal
     APK (one file for first installs), obfuscated, with debug symbols.
  4. Verifies every APK: signed with the My Store upload key (pinned below),
     versionCode = pubspec build number.
  5. Creates a draft release, uploads the APKs + a symbols zip, checks GitHub
     has them, then publishes. "Latest" never points at a half-uploaded release.

.EXAMPLE
  ./tool/release.ps1 -Notes "- Faster sync`n- Fix receipt totals"

.EXAMPLE
  # Force everyone below 1.2.0 to update (the API answers 426 until they do).
  ./tool/release.ps1 -NotesFile notes.md -MinSupportedVersion 1.2.0

.EXAMPLE
  # An important update: everyone on an older version must update first.
  ./tool/release.ps1 -NotesFile notes.md -UpdateType important
#>
param(
  # Markdown release notes. Default: commit subjects since the last release.
  [string]$Notes,
  [string]$NotesFile,
  # Versions below this must update. Overrides -UpdateType. Default: this
  # version for an important update, else carried over from the last release.
  [string]$MinSupportedVersion,
  # How hard to push it: normal = a banner shops can put off; important =
  # everyone older must update before using the app again; auto = important
  # for a new major version (3.0.0), normal otherwise.
  [ValidateSet('auto', 'normal', 'important')]
  [string]$UpdateType = 'auto',
  [switch]$SkipTests,
  # Build and verify everything, but don't publish.
  [switch]$DryRun,
  # Where the release is published. A separate PUBLIC repo that holds only the
  # downloadable builds, so this repo (the source) can stay private. Must match
  # the server's mobileConfig.releases.repo, or the app won't see the update.
  [string]$ReleasesRepo = 'StackProviders/my-store-releases'
)

$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

# SHA-256 of the upload certificate (CN=My Store). An APK signed with any other
# key can't update installed copies, so the script refuses to publish one.
$ExpectedCertSha256 = 'cdae7d0dfbedfe64b64b91b118723db81ffa6f33af67abe0a5df8a4aa5d4faca'
# The WEB OAuth client (the server's GOOGLE_CLIENT_ID). Any other ID, e.g. the
# Android client's, breaks Google sign-in with "[28444] Developer console is
# not set up correctly".
$ExpectedGoogleClientId = '959617281729-qle3i4o02mea6kdu6ps0u9imqvvdhu1q.apps.googleusercontent.com'
$Abis = @('arm64-v8a', 'armeabi-v7a', 'x86_64')

function Fail([string]$Message) {
  Write-Host "ERROR: $Message" -ForegroundColor Red
  exit 1
}
function Step([string]$Message) { Write-Host "`n==> $Message" -ForegroundColor Cyan }

# Runs a native command whose failure is expected and handled (exit code only).
# Windows PowerShell turns redirected stderr into terminating errors under 'Stop'.
function Invoke-Quiet([scriptblock]$Command) {
  $previous = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try { & $Command 2>$null } finally { $ErrorActionPreference = $previous }
}

function Assert-Exit([string]$What) {
  if ($LASTEXITCODE -ne 0) { Fail "$What failed (exit code $LASTEXITCODE)" }
}

function Write-Utf8([string]$Path, [string]$Text) {
  [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding $false))
}

# ── Tools ─────────────────────────────────────────────────────────────────────
$flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
if (-not $flutter) { $flutter = Join-Path $env:USERPROFILE 'develop\flutter\bin\flutter.bat' }
if (-not (Test-Path $flutter)) { Fail 'flutter not found: add it to PATH' }
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { Fail 'GitHub CLI (gh) not found' }

$sdk = $env:ANDROID_HOME
if (-not $sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$buildTools = Get-ChildItem (Join-Path $sdk 'build-tools') -Directory -ErrorAction SilentlyContinue | Sort-Object { [version]$_.Name } | Select-Object -Last 1
if (-not $buildTools) { Fail "Android build-tools not found under $sdk" }
$apksigner = Join-Path $buildTools.FullName 'apksigner.bat'
$aapt = Join-Path $buildTools.FullName 'aapt.exe'
if (-not $env:JAVA_HOME) {
  $jbr = Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'
  if (Test-Path $jbr) { $env:JAVA_HOME = $jbr } else { Fail 'Set JAVA_HOME (apksigner needs Java)' }
}

$login = Invoke-Quiet { gh api user --jq .login }
if ($LASTEXITCODE -ne 0) { Fail "gh is not signed in: run 'gh auth login'" }
$repo = Invoke-Quiet { gh repo view --json nameWithOwner --jq .nameWithOwner }
if ($LASTEXITCODE -ne 0 -or -not $repo) { Fail 'Could not tell which GitHub repo this is' }

# ── Version and preconditions ─────────────────────────────────────────────────
$match = Select-String -Path pubspec.yaml -Pattern '^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$'
if (-not $match) { Fail 'pubspec.yaml version must look like 1.2.3+45' }
$version = $match.Matches[0].Groups[1].Value
$build = [int]$match.Matches[0].Groups[2].Value
$label = "$version+$build"
$tag = "v$version"

if (-not (Test-Path env/prod.json)) { Fail 'env/prod.json is missing' }
$googleClientId = (Get-Content env/prod.json -Raw | ConvertFrom-Json).GOOGLE_SERVER_CLIENT_ID
if ($googleClientId -ne $ExpectedGoogleClientId) {
  Fail "env/prod.json GOOGLE_SERVER_CLIENT_ID is '$googleClientId', not the web client $ExpectedGoogleClientId"
}
if (-not (Test-Path android/key.properties)) {
  Fail 'android/key.properties is missing: the build would be signed with the debug key and could never update installed copies'
}
if (git status --porcelain) { Fail 'Commit or stash your changes first (the release must match a pushed commit)' }
$head = (git rev-parse HEAD).Trim()
Invoke-Quiet { git merge-base --is-ancestor HEAD '@{u}' } | Out-Null
if ($LASTEXITCODE -ne 0) { Fail 'Push this commit first: the release tag points at it on GitHub' }

$previous = $null
$raw = Invoke-Quiet { gh api "repos/$ReleasesRepo/releases/latest" }
if ($LASTEXITCODE -eq 0 -and $raw) { $previous = ($raw -join "`n") | ConvertFrom-Json }
if ($previous) {
  $previousVersion = ($previous.tag_name -replace '^v', '') -replace '\+.*$', ''
  if ([version]$version -le [version]$previousVersion) {
    Fail "pubspec version $version must be higher than the latest release ($previousVersion)"
  }
  if (-not $PSBoundParameters.ContainsKey('MinSupportedVersion') -and $previous.body -match '<!--\s*app-release:\s*(\{[^}]*\})\s*-->') {
    $MinSupportedVersion = ($Matches[1] | ConvertFrom-Json).minSupportedVersion
  }
}
$kind = $UpdateType
if ($kind -eq 'auto') {
  $kind = 'normal'
  if ($previous -and ([version]$version).Major -gt ([version]$previousVersion).Major) { $kind = 'important' }
}
# An explicit minimum wins; an important update raises it to this version.
if ($kind -eq 'important' -and -not $PSBoundParameters.ContainsKey('MinSupportedVersion')) { $MinSupportedVersion = $version }
Invoke-Quiet { gh api "repos/$ReleasesRepo/git/ref/tags/$tag" } | Out-Null
if ($LASTEXITCODE -eq 0) { Fail "Tag $tag already exists in ${ReleasesRepo}: bump the version in pubspec.yaml" }
# The source commit is tagged here too, once the release is live.
Invoke-Quiet { gh api "repos/$repo/git/ref/tags/$tag" } | Out-Null
if ($LASTEXITCODE -eq 0) { Fail "Tag $tag already exists in ${repo}: bump the version in pubspec.yaml" }
if ($MinSupportedVersion) {
  if ($MinSupportedVersion -notmatch '^\d+\.\d+\.\d+$') { Fail '-MinSupportedVersion must look like 1.2.0' }
  if ([version]$MinSupportedVersion -gt [version]$version) { Fail "-MinSupportedVersion can't be above the version being released ($version)" }
}

if ($NotesFile) {
  $Notes = [IO.File]::ReadAllText((Resolve-Path $NotesFile))
} elseif (-not $Notes) {
  Invoke-Quiet { git fetch --quiet --tags } | Out-Null
  $range = @('--max-count=20', 'HEAD')
  if ($previous) {
    Invoke-Quiet { git rev-parse --verify --quiet "refs/tags/$($previous.tag_name)" } | Out-Null
    if ($LASTEXITCODE -eq 0) { $range = @("$($previous.tag_name)..HEAD") }
  }
  $Notes = (git log --no-merges --pretty=format:'- %s' @range) -join "`n"
  if (-not $Notes) { $Notes = '- Improvements and fixes' }
}

Write-Host "Releasing My Store $label from $repo@$($head.Substring(0, 8)) to $ReleasesRepo as $login"
Write-Host "Update type: $kind"
if ($MinSupportedVersion) { Write-Host "Minimum supported version: $MinSupportedVersion" }

# ── Checks ────────────────────────────────────────────────────────────────────
if (-not $SkipTests) {
  Step 'flutter analyze'
  & $flutter analyze; Assert-Exit 'flutter analyze'
  Step 'flutter test'
  & $flutter test; Assert-Exit 'flutter test'
}

# ── Build ─────────────────────────────────────────────────────────────────────
$dist = "build/release/$label"
$symbols = "build/symbols/android/$label"
if (Test-Path $dist) { Remove-Item -Recurse -Force $dist }
New-Item -ItemType Directory -Force $dist | Out-Null
$common = @('--release', '--dart-define-from-file=env/prod.json', '--obfuscate', "--split-debug-info=$symbols")

Step 'Building per-ABI APKs'
& $flutter build apk --split-per-abi @common; Assert-Exit 'Split APK build'
$assets = @()
foreach ($abi in $Abis) {
  $target = "$dist/my-store-$label-$abi.apk"
  Copy-Item "build/app/outputs/flutter-apk/app-$abi-release.apk" $target
  $assets += $target
}

Step 'Building the universal APK'
& $flutter build apk @common; Assert-Exit 'Universal APK build'
$universal = "$dist/my-store-$label-universal.apk"
Copy-Item 'build/app/outputs/flutter-apk/app-release.apk' $universal
$assets += $universal

$symbolsZip = "$dist/my-store-$label-symbols.zip"
Compress-Archive -Path "$symbols/*" -DestinationPath $symbolsZip

# ── Verify ────────────────────────────────────────────────────────────────────
Step 'Verifying signatures and version codes'
foreach ($apk in $assets) {
  $certs = & $apksigner verify --print-certs $apk; Assert-Exit "apksigner verify ($apk)"
  $digest = ($certs | Select-String 'Signer #1 certificate SHA-256 digest:\s*([0-9a-f]+)').Matches[0].Groups[1].Value
  if ($digest -ne $ExpectedCertSha256) { Fail "$apk is signed with an unexpected key ($digest)" }
  $badging = & $aapt dump badging $apk; Assert-Exit "aapt ($apk)"
  $code = ($badging | Select-String "versionCode='(\d+)'").Matches[0].Groups[1].Value
  if ([int]$code -ne $build) { Fail "$apk has versionCode $code, expected $build" }
  $size = [math]::Round((Get-Item $apk).Length / 1MB, 1)
  Write-Host "  ok  $(Split-Path -Leaf $apk)  ($size MB)"
}

if ($DryRun) {
  Write-Host "`nDry run: nothing published. Files are in $dist" -ForegroundColor Yellow
  exit 0
}

# ── Publish ───────────────────────────────────────────────────────────────────
$minJson = 'null'
if ($MinSupportedVersion) { $minJson = '"' + $MinSupportedVersion + '"' }
$body = "$($Notes.Trim())`n`n<!-- app-release: {`"version`":`"$version`",`"buildNumber`":$build,`"minSupportedVersion`":$minJson} -->`n"
$notesPath = "$dist/notes.md"
Write-Utf8 $notesPath $body

Step "Uploading draft release $tag to $ReleasesRepo"
# No --target: $head only exists in this (private) source repo, so GitHub tags
# the releases repo's default branch. The source commit is tagged further down.
gh release create $tag --repo $ReleasesRepo --title "My Store $version" --notes-file $notesPath --draft @assets $symbolsZip
Assert-Exit 'gh release create'

# GitHub must hold every APK, fully uploaded, before the release goes live.
$uploaded = (gh release view $tag --repo $ReleasesRepo --json assets | ConvertFrom-Json).assets
foreach ($apk in $assets) {
  $name = Split-Path -Leaf $apk
  $asset = $uploaded | Where-Object { $_.name -eq $name }
  if (-not $asset -or $asset.size -ne (Get-Item $apk).Length) {
    Fail "$name is missing or incomplete on GitHub; the draft release $tag was left unpublished"
  }
}

Step 'Publishing'
gh release edit $tag --repo $ReleasesRepo --draft=false --latest
Assert-Exit 'gh release edit'
$live = gh api "repos/$ReleasesRepo/releases/latest" --jq .tag_name
if ($live -ne $tag) { Fail "GitHub's latest release is $live, not $tag" }

# The release lives in another repo, so nothing here would record which commit
# it was built from. Tag it: the next release reads $tag..HEAD for its notes.
Step "Tagging $($head.Substring(0, 8)) as $tag in $repo"
git tag $tag $head
Assert-Exit 'git tag'
git push origin "refs/tags/$tag"
Assert-Exit 'git push'

Write-Host "`nPublished My Store $label." -ForegroundColor Green
Write-Host "Live now on the web download page and in Check for updates; the Home update card follows within a minute."
Write-Host "Keep $symbols (also attached to the release) to decode crash stack traces."
