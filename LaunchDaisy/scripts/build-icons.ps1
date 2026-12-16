# Builds assets/app.ico from the SVGs (other launcher: build-icons.ps1 -Assets LaunchGrid\assets):
#   tray-icon.svg -> 16, 24 px   (simplified shape for the notification area)
#   app-icon.svg  -> 32, 48, 64, 256 px
# Uses ImageMagick (magick), else Inkscape + icotool, else headless Microsoft Edge.
param([string]$Assets = (Join-Path $PSScriptRoot "..\assets"))
$ErrorActionPreference = "Stop"
$assets = (Resolve-Path $Assets).Path
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("ld-icons-" + [guid]::NewGuid())
New-Item -ItemType Directory $tmp | Out-Null

$sizes = @(
  @{ Svg = "tray-icon.svg"; Px = 16 }, @{ Svg = "tray-icon.svg"; Px = 24 },
  @{ Svg = "app-icon.svg"; Px = 32 }, @{ Svg = "app-icon.svg"; Px = 48 },
  @{ Svg = "app-icon.svg"; Px = 64 }, @{ Svg = "app-icon.svg"; Px = 256 })
$out = Join-Path $assets "app.ico"

try {
  $pngs = foreach ($s in $sizes) { Join-Path $tmp ("{0}-{1}.png" -f $s.Svg.Split('.')[0], $s.Px) }
  if (Get-Command magick -ErrorAction SilentlyContinue) {
    for ($i = 0; $i -lt $sizes.Count; $i++) {
      # render at 4x the target, then downscale: crisper edges than rasterising directly
      $svgPx = if ($sizes[$i].Svg -eq "tray-icon.svg") { 32 } else { 256 }
      $density = [int](96 * 4 * $sizes[$i].Px / $svgPx)
      & magick -background none -density $density (Join-Path $assets $sizes[$i].Svg) `
        -resize "$($sizes[$i].Px)x$($sizes[$i].Px)" "PNG32:$($pngs[$i])"
      if ($LASTEXITCODE) { throw "magick failed for $($sizes[$i].Svg) @ $($sizes[$i].Px)" }
    }
    & magick @pngs $out
  }
  elseif ((Get-Command inkscape -ErrorAction SilentlyContinue) -and (Get-Command icotool -ErrorAction SilentlyContinue)) {
    for ($i = 0; $i -lt $sizes.Count; $i++) {
      & inkscape (Join-Path $assets $sizes[$i].Svg) -w $sizes[$i].Px -h $sizes[$i].Px -o $pngs[$i]
      if ($LASTEXITCODE) { throw "inkscape failed for $($sizes[$i].Svg) @ $($sizes[$i].Px)" }
    }
    # 256 px stored as PNG inside the .ico (-r), the small sizes as classic bitmaps
    & icotool -c -o $out $pngs[0..4] -r $pngs[5]
  }
  else {
    # Fallback without extra tools: headless Edge renders every size on one transparent sheet,
    # System.Drawing cuts the frames out, the .ico is packed by hand (PNG entries, Vista+).
    $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
              "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $edge) { throw "Weder ImageMagick (magick), Inkscape + icotool noch Microsoft Edge gefunden." }
    $x = 0
    $cells = foreach ($s in $sizes) { $c = @{ X = $x; Px = $s.Px; Svg = $s.Svg }; $x += $s.Px + 8; $c }
    $imgs = ($cells | ForEach-Object {
      $uri = ([Uri](Join-Path $assets $_.Svg)).AbsoluteUri
      "<img src='$uri' style='position:absolute;left:$($_.X)px;top:0;width:$($_.Px)px;height:$($_.Px)px'>" }) -join ""
    $html = Join-Path $tmp "sheet.html"
    Set-Content -Encoding utf8 $html "<!DOCTYPE html><html><body style='margin:0;background:transparent'>$imgs</body></html>"
    $sheet = Join-Path $tmp "sheet.png"
    # Start-Process: Edge logs to stderr, which Windows PowerShell 5.1 would turn into a terminating error
    Start-Process -FilePath $edge -Wait -WindowStyle Hidden -RedirectStandardError (Join-Path $tmp "edge.log") -ArgumentList @(
      "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
      "--default-background-color=00000000", "--window-size=$x,300", "--screenshot=`"$sheet`"", ([Uri]$html).AbsoluteUri)
    if (-not (Test-Path $sheet)) { throw "Edge hat kein Bild erzeugt." }

    Add-Type -AssemblyName System.Drawing
    $src = [Drawing.Bitmap]::FromFile($sheet)
    try {
      for ($i = 0; $i -lt $cells.Count; $i++) {
        $c = $cells[$i]
        $frame = $src.Clone((New-Object Drawing.Rectangle($c.X, 0, $c.Px, $c.Px)), [Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $frame.Save($pngs[$i], [Drawing.Imaging.ImageFormat]::Png); $frame.Dispose()
      }
    } finally { $src.Dispose() }

    # ICONDIR + ICONDIRENTRY[] + PNG data
    $data = $pngs | ForEach-Object { , [IO.File]::ReadAllBytes($_) }
    $ms = New-Object IO.MemoryStream
    $w = New-Object IO.BinaryWriter($ms)
    $w.Write([UInt16]0); $w.Write([UInt16]1); $w.Write([UInt16]$cells.Count)
    $offset = 6 + 16 * $cells.Count
    for ($i = 0; $i -lt $cells.Count; $i++) {
      $dim = [byte]($cells[$i].Px % 256)                 # 0 means 256
      $w.Write($dim); $w.Write($dim); $w.Write([byte]0); $w.Write([byte]0)
      $w.Write([UInt16]1); $w.Write([UInt16]32); $w.Write([UInt32]$data[$i].Length); $w.Write([UInt32]$offset)
      $offset += $data[$i].Length
    }
    foreach ($d in $data) { $w.Write($d) }
    [IO.File]::WriteAllBytes($out, $ms.ToArray())
    $w.Dispose()
    $global:LASTEXITCODE = 0
  }
  if ($LASTEXITCODE) { throw "Erzeugen von $out fehlgeschlagen." }
  "Erzeugt: $out"
}
finally {
  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}
