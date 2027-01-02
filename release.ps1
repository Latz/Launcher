# Testet, baut und veroeffentlicht ein Programm als GitHub-Release: .\release.ps1 LaunchOne
# Ein Tag je Programm ohne Version, damit der Download-Link immer gleich bleibt.
param(
  [Parameter(Mandatory)]
  [ValidateSet('LaunchOne', 'LaunchGrid', 'LaunchDaisy', 'LaunchWheel', 'LaunchGate', 'LaunchStack', 'LaunchPulse', 'LaunchGridMini',
               'LaunchRibbon', 'LaunchFlora', 'LaunchHint', 'LaunchLeader', 'LaunchSplit')]
  [string]$Program,
  [switch]$BuildOnly   # testen und bauen (Exe und Installer nach build\release), ohne Git-Pruefung und ohne Veroeffentlichung
)
$ErrorActionPreference = 'Stop'
function Assert-Ok([string]$what) { if ($LASTEXITCODE) { throw "$what fehlgeschlagen (Exitcode $LASTEXITCODE)" } }

$repo = 'Latz/Launcher'
$name = $Program.ToLower()
$outDir = Join-Path $PSScriptRoot 'build\release'
$exe = Join-Path $outDir "$name.exe"
$setup = Join-Path $outDir "$name-setup.exe"
# Einzelinstanz-Mutex je Programm (fuer den Installer); wird unten gegen den Quellcode geprueft.
# Autostart: LaunchGrid steuert ihn selbst ueber seine Config, dort kein Haekchen im Installer.
$mutex = @{ LaunchOne = 'Local\LaunchOne.KineticLauncher'; LaunchGrid = 'LaunchGridSingleton'; LaunchDaisy = 'LaunchDaisy.SingleInstance'
            LaunchWheel = 'LaunchWheel.SingleInstance'; LaunchGate = 'LaunchGate.Single'; LaunchStack = 'LaunchStack.SingleInstance'
            LaunchPulse = 'LaunchPulse.SingleInstance'; LaunchGridMini = 'LaunchGridMini.SingleInstance'
            LaunchRibbon = 'LaunchRibbon.SingleInstance'; LaunchFlora = 'LaunchFlora.SingleInstance'; LaunchHint = 'LaunchHint.SingleInstance'
            LaunchLeader = 'LaunchLeader.SingleInstance'; LaunchSplit = 'LaunchSplit.SingleInstance' }[$Program]
$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 fehlt: winget install JRSoftware.InnoSetup' }

Push-Location $PSScriptRoot
try {
  # Nur veroeffentlichter Code wird released
  if (-not $BuildOnly) {
    $dirty = git status --porcelain -- . ':!docs'; Assert-Ok 'git status'
    if ($dirty) { throw "Nicht committete Aenderungen:`n$($dirty -join "`n")" }
    git fetch --quiet origin main; Assert-Ok 'git fetch'
    $sha = git rev-parse HEAD; Assert-Ok 'git rev-parse'
    $remote = git rev-parse origin/main; Assert-Ok 'git rev-parse'
    if ($sha -ne $remote) { throw 'HEAD ist nicht origin/main: erst pushen (oder pullen).' }
  }

  New-Item -ItemType Directory -Force $outDir | Out-Null
  Set-Location $Program
  if ($Program -eq 'LaunchGate') {
    $version = (Get-Content VERSION -TotalCount 1).Trim()
    & .\test.bat; Assert-Ok 'Tests'
    & .\build.bat; Assert-Ok 'Build'
    Copy-Item LaunchGate.exe $exe -Force
  } else {
    $version = [regex]::Match((Get-Content "$name.nimble" -Raw), '(?m)^version\s*=\s*"([^"]+)"').Groups[1].Value
    foreach ($t in Get-ChildItem tests\t*.nim) { nim r --hints:off "tests/$($t.Name)"; Assert-Ok $t.Name }
    nim c --hints:off "-o:$exe" "src/$name.nim"; Assert-Ok 'Build'
  }
  if (-not $version) { throw 'Keine Version gefunden.' }
  Set-Location $PSScriptRoot
  $inExe = (Get-Item $exe).VersionInfo.ProductVersion
  if ($inExe -ne $version) { throw "Version in der Exe ($inExe) passt nicht zu $version" }
  git grep -qF ($mutex -replace '^Local\\') -- "$Program/src"; Assert-Ok "Mutex $mutex im Quellcode"
  & $iscc /Q "/DProgram=$Program" "/DVersion=$version" "/DMutex=$mutex" "/DAutostart=$(if ($Program -eq 'LaunchGrid') { 0 } else { 1 })" installer.iss; Assert-Ok 'Inno Setup'

  if ($BuildOnly) { "$Program $version gebaut: $exe, $setup"; return }
  $title = "$Program $version"
  $hash = (Get-FileHash $exe -Algorithm SHA256).Hash.ToLower()
  $setupHash = (Get-FileHash $setup -Algorithm SHA256).Hash.ToLower()
  $notes = Join-Path $outDir "$name.md"
  Set-Content $notes -Encoding ascii -Value @(
    'Windows 10/11, 64 Bit. Nicht signiert: SmartScreen kann beim ersten Start warnen.', '',
    "$name.exe (portabel), SHA-256: ``$hash``", '', "$name-setup.exe (Installer, ohne Administratorrechte), SHA-256: ``$setupHash``", '', "Commit: $sha")

  $tags = gh release list -R $repo --limit 100 --json tagName --jq '.[].tagName'; Assert-Ok 'gh release list'
  if ($tags -contains $name) {
    git push --quiet --force origin "${sha}:refs/tags/$name"; Assert-Ok 'Tag verschieben'
    gh release upload $name $exe $setup -R $repo --clobber; Assert-Ok 'Upload'
    gh release edit $name -R $repo --title $title --notes-file $notes; Assert-Ok 'gh release edit'
  } else {
    gh release create $name $exe $setup -R $repo --target $sha --title $title --notes-file $notes; Assert-Ok 'gh release create'
  }
  "$title -> https://github.com/$repo/releases/download/$name/$name.exe und $name-setup.exe"
} finally { Pop-Location }
