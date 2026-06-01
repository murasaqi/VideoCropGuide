# Generates video_crop_guide.pen — a Penpot v2.11 wireframe guide
# showing how a 16:9 source is cropped for Cinemascope / 9:16 verticals /
# Instagram (1:1, 4:5, 1.91:1).
#
# Outputs deterministic JSON. Re-run any time to regenerate.

$ErrorActionPreference = 'Stop'

$SrcW = 1920
$SrcH = 1080
$CenterX = $SrcW / 2
$CenterY = $SrcH / 2

# Compute centered crop placement for each target ratio on a 1920x1080 source.
function New-Crop($name, $ratio, $colour, $platforms) {
    $srcRatio = $SrcW / $SrcH  # 1.7778
    if ($ratio -ge $srcRatio) {
        # Wider-or-equal aspect → full width, crop top/bottom
        $w = $SrcW
        $h = [Math]::Round($SrcW / $ratio, 0)
    } else {
        # Narrower aspect → full height, crop left/right
        $h = $SrcH
        $w = [Math]::Round($SrcH * $ratio, 0)
    }
    $x = [Math]::Round(($SrcW - $w) / 2, 0)
    $y = [Math]::Round(($SrcH - $h) / 2, 0)
    $retain = [Math]::Round(($w * $h) / ($SrcW * $SrcH) * 100, 1)
    return [PSCustomObject]@{
        Name      = $name
        Ratio     = $ratio
        RatioStr  = if ($ratio -ge 1) { ('{0:N2}:1' -f $ratio) } else { ('1:{0:N2}' -f (1/$ratio)) }
        Colour    = $colour
        Platforms = $platforms
        X         = $x
        Y         = $y
        W         = $w
        H         = $h
        Retain    = $retain
    }
}

# Hard-coded per-format ratio labels so display matches the convention designers know.
$crops = @(
    [PSCustomObject]@{ Name='Cinemascope';      Ratio=2.39;     Colour='#E8B547'; Platforms='Theatrical / Netflix scope';      RatioStr='2.39:1' }
    [PSCustomObject]@{ Name='9:16 Vertical';    Ratio=(9/16);   Colour='#FF3B5C'; Platforms='TikTok / YouTube Shorts / IG Reels'; RatioStr='9:16'   }
    [PSCustomObject]@{ Name='IG Feed Square';   Ratio=1.0;      Colour='#9B59B6'; Platforms='Instagram Feed (square)';         RatioStr='1:1'    }
    [PSCustomObject]@{ Name='IG Feed Portrait'; Ratio=(4/5);    Colour='#E91E63'; Platforms='Instagram Feed (portrait)';       RatioStr='4:5'    }
    [PSCustomObject]@{ Name='IG Feed Landscape';Ratio=1.91;     Colour='#3897F0'; Platforms='Instagram Feed (landscape)';      RatioStr='1.91:1' }
) | ForEach-Object {
    $srcRatio = $SrcW / $SrcH
    if ($_.Ratio -ge $srcRatio) { $w = $SrcW; $h = [Math]::Round($SrcW / $_.Ratio, 0) }
    else                        { $h = $SrcH; $w = [Math]::Round($SrcH * $_.Ratio, 0) }
    $x = [Math]::Round(($SrcW - $w) / 2, 0)
    $y = [Math]::Round(($SrcH - $h) / 2, 0)
    [PSCustomObject]@{
        Name=$_.Name; RatioStr=$_.RatioStr; Colour=$_.Colour; Platforms=$_.Platforms;
        X=$x; Y=$y; W=$w; H=$h
        Retain=[Math]::Round(($w * $h) / ($SrcW * $SrcH) * 100, 1)
    }
}

# Print computed table for sanity-check
Write-Host "Computed crop table (source 1920x1080, centered):"
$crops | Format-Table Name, RatioStr, X, Y, W, H, Retain -AutoSize

# ID generator
$global:idCounter = 0
function New-Id($prefix) { $global:idCounter++; "$prefix$global:idCounter" }

# Shape factories
function Frame($id, $name, $x, $y, $w, $h, $fill, $children) {
    [ordered]@{
        type='frame'; id=$id; name=$name
        x=$x; y=$y; width=$w; height=$h
        clip=$true; fill=$fill; layout='none'
        children=$children
    }
}
function Rect($id, $name, $x, $y, $w, $h, $fill, $stroke=$null, $strokeWidth=0, $strokeStyle=$null, $opacity=1) {
    $o = [ordered]@{
        type='rect'; id=$id; name=$name
        x=$x; y=$y; width=$w; height=$h
        fill=$fill; opacity=$opacity
    }
    if ($stroke) {
        $o.stroke = $stroke
        $o.strokeWidth = $strokeWidth
        if ($strokeStyle) { $o.strokeStyle = $strokeStyle }
    }
    return $o
}
function Text($id, $name, $x, $y, $w, $h, $content, $fontSize=14, $fill='#222222', $fontWeight=400) {
    [ordered]@{
        type='text'; id=$id; name=$name
        x=$x; y=$y; width=$w; height=$h
        content=$content
        fontSize=$fontSize; fontFamily='Inter, sans-serif'; fontWeight=$fontWeight
        fill=$fill
    }
}

# -------------------- ① Master Overlay (1920x1080) --------------------

$masterChildren = New-Object System.Collections.ArrayList
$null = $masterChildren.Add( (Rect (New-Id 'm') 'source-bg' 0 0 1920 1080 '#FAFAFA' '#999999' 1 'dashed' 1) )
$null = $masterChildren.Add( (Rect (New-Id 'm') 'center-h' 0 539 1920 2 '#E0E0E0') )
$null = $masterChildren.Add( (Rect (New-Id 'm') 'center-v' 959 0 2 1080 '#E0E0E0') )

# Per-crop label vertical staggering: when multiple crops share y=0, stack labels downward
# so they don't overlap. Index = order in $crops list of crops with $c.Y == 0.
$stackIdx = 0
foreach ($c in $crops) {
    $rectId = New-Id 'crop'
    $null = $masterChildren.Add( (Rect $rectId "crop-$($c.RatioStr)" $c.X $c.Y $c.W $c.H 'none' $c.Colour 4 'solid' 1) )
    $lblW = 200; $lblH = 30
    if ($c.Y -eq 0) {
        # vertical crop — stagger labels downward to avoid overlap
        $lblX = $c.X + 8
        $lblY = 8 + ($stackIdx * 36)
        $stackIdx++
    } else {
        # horizontal letterbox — label sits at the inner-top edge of the crop band
        $lblX = $c.X + 8
        $lblY = $c.Y + 8
    }
    $null = $masterChildren.Add( (Rect (New-Id 'lbl-bg') "lblbg-$($c.RatioStr)" $lblX $lblY $lblW $lblH $c.Colour) )
    $null = $masterChildren.Add( (Text (New-Id 'lbl-tx') "lbl-$($c.RatioStr)" ($lblX+8) ($lblY+6) ($lblW-16) ($lblH-8) "$($c.Name) $($c.RatioStr)" 13 '#FFFFFF' 600) )
}

$masterFrame = Frame 'master' '① Master Overlay — All Crops Stacked' 0 60 1920 1080 '#FAFAFA' $masterChildren

# Title sits ABOVE the master frame as a top-level sibling (positive y, no clipping concerns)
$titleShape = Text 't-master' 'master-title' 0 8 1920 40 '16:9 → マルチアスペクト・クロップガイド  (Source: 1920×1080, center-anchored)' 24 '#222222' 700

# -------------------- Legend (360x460) --------------------

$legendChildren = New-Object System.Collections.ArrayList
$null = $legendChildren.Add( (Rect (New-Id 'lg') 'legend-bg' 0 0 360 460 '#FFFFFF' '#CCCCCC' 1 'solid' 1) )
$null = $legendChildren.Add( (Text (New-Id 'lg') 'legend-title' 16 16 320 28 'Legend / 凡例' 18 '#222222' 700) )

$rowY = 56
$swW = 20; $swH = 20
foreach ($c in $crops) {
    $null = $legendChildren.Add( (Rect (New-Id 'lg-sw') "sw-$($c.RatioStr)" 16 $rowY $swW $swH $c.Colour) )
    $line1 = "{0}  ({1})" -f $c.Name, $c.RatioStr
    $line2 = "{0}×{1}px  ·  残存 {2}%" -f $c.W, $c.H, $c.Retain
    $line3 = $c.Platforms
    $null = $legendChildren.Add( (Text (New-Id 'lg-tx1') "name-$($c.RatioStr)" 48 $rowY 300 18 $line1 13 '#222222' 600) )
    $null = $legendChildren.Add( (Text (New-Id 'lg-tx2') "dim-$($c.RatioStr)"  48 ($rowY+18) 300 16 $line2 11 '#555555') )
    $null = $legendChildren.Add( (Text (New-Id 'lg-tx3') "plat-$($c.RatioStr)" 48 ($rowY+34) 300 16 $line3 10 '#888888') )
    $rowY += 60
}

# Footer note
$null = $legendChildren.Add( (Text (New-Id 'lg-note') 'note' 16 ($rowY+10) 320 60 '※ 全クロップは中央寄せ前提。実書き出し時はクリエイティブ判断で位置調整可。' 10 '#888888') )

$legendFrame = Frame 'legend' 'Legend — 色凡例' 1960 60 360 460 '#FFFFFF' $legendChildren

# -------------------- Detail Frames (480×360 each, 1/4 scale of source) --------------------

$detailFrames = New-Object System.Collections.ArrayList
$detailW = 480; $detailH = 360
$scale = $detailW / $SrcW   # 0.25
$srcAreaH = [int]($SrcH * $scale)   # 270
$labelY = $srcAreaH + 10

$detailX = 0
$detailY = 1180
$gap = 20

foreach ($c in $crops) {
    $dChildren = New-Object System.Collections.ArrayList
    # Frame BG
    $null = $dChildren.Add( (Rect (New-Id 'd') "detail-bg" 0 0 $detailW $detailH '#FFFFFF' '#CCCCCC' 1 'solid' 1) )
    # Source 16:9 area (faded)
    $null = $dChildren.Add( (Rect (New-Id 'd') "src-faded" 0 0 $detailW $srcAreaH '#F2F2F2' '#BBBBBB' 1 'dashed' 1) )
    # Highlighted crop (scaled)
    $cx = [Math]::Round($c.X * $scale, 0)
    $cy = [Math]::Round($c.Y * $scale, 0)
    $cw = [Math]::Round($c.W * $scale, 0)
    $ch = [Math]::Round($c.H * $scale, 0)
    # Subtle highlight fill (8-char hex: colour + 1A alpha = ~10%)
    $hlFill = $c.Colour + '1A'
    $null = $dChildren.Add( (Rect (New-Id 'd') "crop-area" $cx $cy $cw $ch $hlFill $c.Colour 3 'solid' 1) )
    # Title
    $title = "$($c.Name)  ($($c.RatioStr))"
    $null = $dChildren.Add( (Text (New-Id 'd') "title" 8 ($labelY) 460 22 $title 16 '#222222' 700) )
    # Spec line
    $spec = "{0}×{1}px  ·  残存 {2}%  ·  {3}" -f $c.W, $c.H, $c.Retain, $c.Platforms
    $null = $dChildren.Add( (Text (New-Id 'd') "spec" 8 ($labelY+24) 460 18 $spec 11 '#555555') )
    # Cut-area description
    $cutDesc = if ($c.W -lt $SrcW) {
        $leftCut = [Math]::Round(($SrcW - $c.W)/2, 0)
        "左右を各 {0}px カット" -f $leftCut
    } else {
        $topCut = [Math]::Round(($SrcH - $c.H)/2, 0)
        "上下を各 {0}px カット" -f $topCut
    }
    $null = $dChildren.Add( (Text (New-Id 'd') "cut" 8 ($labelY+44) 460 18 $cutDesc 11 '#777777') )

    $frame = Frame "detail-$($c.RatioStr)" "② $($c.Name) ($($c.RatioStr))" $detailX $detailY $detailW $detailH '#FFFFFF' $dChildren
    $null = $detailFrames.Add($frame)

    $detailX += $detailW + $gap
}

# -------------------- Assemble document --------------------

$doc = [ordered]@{
    version = '2.11'
    children = @($titleShape, $masterFrame, $legendFrame) + $detailFrames.ToArray()
}

$json = $doc | ConvertTo-Json -Depth 50

$outPath = Join-Path $PSScriptRoot 'video_crop_guide.pen'
Set-Content -LiteralPath $outPath -Value $json -Encoding UTF8 -NoNewline

# Summary
$bytes = (Get-Item -LiteralPath $outPath).Length
Write-Host ""
Write-Host "Wrote $outPath ($bytes bytes)"
Write-Host "Top-level frames: $($doc.children.Count)"
