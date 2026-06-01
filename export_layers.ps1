# Exports each crop overlay as a 1920x1080 transparent PNG into ./layers/.
# - Per-crop PNG: 60% black mask outside the crop area + colored border + colored label tag.
# - all_overlays.png: every crop frame + label, no mask (for compositing as a single layer).

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing

$SrcW = 1920
$SrcH = 1080

# Crop definitions match generate_guide.ps1
$crops = @(
    [PSCustomObject]@{ Name='Cinemascope';       Ratio=2.39;   Colour='#E8B547'; RatioStr='2.39x1'; SafeName='01_cinemascope_2.39x1';    Label='Cinemascope (2.39:1)' }
    [PSCustomObject]@{ Name='9:16 Vertical';     Ratio=(9/16); Colour='#FF3B5C'; RatioStr='9x16';   SafeName='02_vertical_9x16';         Label='9:16 Vertical (9:16)' }
    [PSCustomObject]@{ Name='IG Feed Square';    Ratio=1.0;    Colour='#9B59B6'; RatioStr='1x1';    SafeName='03_ig_square_1x1';         Label='IG Feed Square (1:1)' }
    [PSCustomObject]@{ Name='IG Feed Portrait';  Ratio=(4/5);  Colour='#E91E63'; RatioStr='4x5';    SafeName='04_ig_portrait_4x5';       Label='IG Feed Portrait (4:5)' }
    [PSCustomObject]@{ Name='IG Feed Landscape'; Ratio=1.91;   Colour='#3897F0'; RatioStr='1.91x1'; SafeName='05_ig_landscape_1.91x1';   Label='IG Feed Landscape (1.91:1)' }
) | ForEach-Object {
    $srcRatio = $SrcW / $SrcH
    if ($_.Ratio -ge $srcRatio) { $w = $SrcW; $h = [Math]::Round($SrcW / $_.Ratio, 0) }
    else                        { $h = $SrcH; $w = [Math]::Round($SrcH * $_.Ratio, 0) }
    $x = [Math]::Round(($SrcW - $w) / 2, 0)
    $y = [Math]::Round(($SrcH - $h) / 2, 0)
    [PSCustomObject]@{
        Name=$_.Name; RatioStr=$_.RatioStr; Colour=$_.Colour; SafeName=$_.SafeName; Label=$_.Label
        X=[int]$x; Y=[int]$y; W=[int]$w; H=[int]$h
    }
}

function ConvertFrom-Hex([string]$hex) {
    $h = $hex.TrimStart('#')
    [System.Drawing.Color]::FromArgb(
        [Convert]::ToInt32($h.Substring(0,2),16),
        [Convert]::ToInt32($h.Substring(2,2),16),
        [Convert]::ToInt32($h.Substring(4,2),16)
    )
}

$outDir = Join-Path $PSScriptRoot 'layers'
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }

$borderPx  = 4
$labelW    = 260
$labelH    = 32
$labelPad  = 8
$font      = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$whiteBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::White)
$maskBrush  = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(153, 0, 0, 0))  # ~60% black

function Draw-CropOverlay {
    param(
        [System.Drawing.Graphics]$g,
        $crop,
        [bool]$withMask
    )
    $colour     = ConvertFrom-Hex $crop.Colour
    $borderPen  = New-Object System.Drawing.Pen ($colour, $borderPx)
    $labelBrush = New-Object System.Drawing.SolidBrush ($colour)

    if ($withMask) {
        # Fill entire canvas with mask, then clear the crop rect to transparent.
        $g.FillRectangle($maskBrush, 0, 0, $SrcW, $SrcH)
        $prevMode = $g.CompositingMode
        $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
        $clearBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::Transparent)
        $g.FillRectangle($clearBrush, $crop.X, $crop.Y, $crop.W, $crop.H)
        $clearBrush.Dispose()
        $g.CompositingMode = $prevMode
    }

    # Border: drawn centered on the crop edge; offset by half the stroke so it stays visible
    # even when the crop touches the canvas edge.
    $half = [int][Math]::Floor($borderPx / 2)
    $rx = $crop.X + $half
    $ry = $crop.Y + $half
    $rw = [Math]::Max(1, $crop.W - $borderPx)
    $rh = [Math]::Max(1, $crop.H - $borderPx)
    $g.DrawRectangle($borderPen, $rx, $ry, $rw, $rh)

    # Label tag at inner top-left of the crop rect
    $lx = $crop.X + $borderPx
    $ly = $crop.Y + $borderPx
    # If the crop sits at y=0 (vertical crops) the label might be cut by the canvas top;
    # clamp into the canvas to keep it visible.
    if ($ly + $labelH -gt $SrcH) { $ly = $SrcH - $labelH - 4 }
    $g.FillRectangle($labelBrush, $lx, $ly, $labelW, $labelH)
    $textRect = New-Object System.Drawing.RectangleF (
        [single]($lx + $labelPad),
        [single]($ly + 6),
        [single]($labelW - $labelPad * 2),
        [single]($labelH - 6)
    )
    $sf = New-Object System.Drawing.StringFormat
    $sf.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
    $g.DrawString($crop.Label, $font, $whiteBrush, $textRect, $sf)

    $borderPen.Dispose()
    $labelBrush.Dispose()
    $sf.Dispose()
}

function New-Canvas {
    $bmp = New-Object System.Drawing.Bitmap ($SrcW, $SrcH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.SmoothingMode    = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    return @{ Bitmap = $bmp; Graphics = $g }
}

# 1) Per-crop PNGs with mask
foreach ($c in $crops) {
    $canvas = New-Canvas
    try {
        Draw-CropOverlay -g $canvas.Graphics -crop $c -withMask $true
        $path = Join-Path $outDir ("{0}.png" -f $c.SafeName)
        $canvas.Bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
        Write-Host ("Wrote {0}  ({1}x{2})" -f $path, $SrcW, $SrcH)
    } finally {
        $canvas.Graphics.Dispose()
        $canvas.Bitmap.Dispose()
    }
}

# 2) all_overlays.png — every frame + label, no mask
$canvas = New-Canvas
try {
    foreach ($c in $crops) {
        Draw-CropOverlay -g $canvas.Graphics -crop $c -withMask $false
    }
    $path = Join-Path $outDir 'all_overlays.png'
    $canvas.Bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    Write-Host ("Wrote {0}  ({1}x{2})" -f $path, $SrcW, $SrcH)
} finally {
    $canvas.Graphics.Dispose()
    $canvas.Bitmap.Dispose()
}

$font.Dispose()
$whiteBrush.Dispose()
$maskBrush.Dispose()

Write-Host ""
Write-Host ("Done. {0} PNG files in {1}" -f ((Get-ChildItem $outDir -Filter *.png).Count), $outDir)
