# Testet, baut und veroeffentlicht ein Programm als GitHub-Release: .\release.ps1 LaunchOne
# Ein Tag je Programm ohne Version, damit der Download-Link immer gleich bleibt.
param(
  [Parameter(Mandatory)]
  [ValidateSet('LaunchOne', 'LaunchGrid', 'LaunchDaisy', 'LaunchWheel', 'LaunchGate')]
  [string]$Program
)
$ErrorActionPreference = 'Stop'
function Assert-Ok([string]$what) { if ($LASTEXITCODE) { throw "$what fehlgeschlagen (Exitcode $LASTEXITCODE)" } }

$repo = 'Latz/Launcher'
$name = $Program.ToLower()
$outDir = Join-Path $PSScriptRoot 'build\release'
$exe = Join-Path $outDir "$name.exe"

Push-Location $PSScriptRoot
try {
  # Nur veroeffentlichter Code wird released
  $dirty = git status --porcelain -- . ':!docs'; Assert-Ok 'git status'
  if ($dirty) { throw "Nicht committete Aenderungen:`n$($dirty -join "`n")" }
  git fetch --quiet origin main; Assert-Ok 'git fetch'
  $sha = git rev-parse HEAD; Assert-Ok 'git rev-parse'
  $remote = git rev-parse origin/main; Assert-Ok 'git rev-parse'
  if ($sha -ne $remote) { throw 'HEAD ist nicht origin/main: erst pushen (oder pullen).' }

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

  $title = "$Program $version"
  $hash = (Get-FileHash $exe -Algorithm SHA256).Hash.ToLower()
  $notes = Join-Path $outDir "$name.md"
  Set-Content $notes -Encoding ascii -Value @(
    'Windows 10/11, 64 Bit, ohne Installation. Nicht signiert: SmartScreen kann beim ersten Start warnen.', '',
    "SHA-256: ``$hash``", '', "Commit: $sha")

  $tags = gh release list -R $repo --limit 100 --json tagName --jq '.[].tagName'; Assert-Ok 'gh release list'
  if ($tags -contains $name) {
    git push --quiet --force origin "${sha}:refs/tags/$name"; Assert-Ok 'Tag verschieben'
    gh release upload $name $exe -R $repo --clobber; Assert-Ok 'Upload'
    gh release edit $name -R $repo --title $title --notes-file $notes; Assert-Ok 'gh release edit'
  } else {
    gh release create $name $exe -R $repo --target $sha --title $title --notes-file $notes; Assert-Ok 'gh release create'
  }
  "$title -> https://github.com/$repo/releases/download/$name/$name.exe"
} finally { Pop-Location }
