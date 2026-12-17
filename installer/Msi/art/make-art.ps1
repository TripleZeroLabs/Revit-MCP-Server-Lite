<#
.SYNOPSIS
    Draws the installer's Triple Zero Labs branding, replacing WiX's default (the red CD):
      banner.bmp   493 x 58   strip at the top of the inner wizard pages
      dialog.bmp   493 x 312  background of the welcome and finish pages (art on the left 164 px)
      product.ico  16-256 px  icon in Settings > Apps and on the Start menu shortcut

.DESCRIPTION
    The logo (triplezerolabs-logo.png: three white dots on black) is redrawn as vectors from its
    measured geometry, so it stays sharp at every size. Edit and rerun; the outputs are committed so
    builds don't need this script.

.EXAMPLE
    powershell -NoProfile -File installer\Msi\art\make-art.ps1
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$black  = [System.Drawing.Color]::Black
$white  = [System.Drawing.Color]::White
$grey   = [System.Drawing.ColorTranslator]::FromHtml('#9AA0A6')
$border = [System.Drawing.ColorTranslator]::FromHtml('#D6DBE1')
$here = $PSScriptRoot

# Logo geometry, from triplezerolabs-logo.png (2000 px): dots 77 px across, centred at
# (1000, 841), (813, 1158) and (1185, 1158). Expressed as fractions of the mark's width (449 px),
# relative to the centre of its bounding box.
$DotRadius = 0.0857
$Dots = @(@(0.0, -0.353), @(-0.414, 0.353), @(0.414, 0.353))

function Draw-Logo($g, [float]$CenterX, [float]$CenterY, [float]$Width, $Color, [float]$MinRadius = 0) {
    $brush = New-Object System.Drawing.SolidBrush($Color)
    $r = [Math]::Max($DotRadius * $Width, $MinRadius)
    foreach ($d in $Dots) {
        $x = $CenterX + $d[0] * $Width
        $y = $CenterY + $d[1] * $Width
        $g.FillEllipse($brush, ($x - $r), ($y - $r), (2 * $r), (2 * $r))
    }
    $brush.Dispose()
}

function New-Canvas([int]$Width, [int]$Height, $PixelFormat, $Background) {
    $bmp = New-Object System.Drawing.Bitmap($Width, $Height, $PixelFormat)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear($Background)
    return $bmp, $g
}

function New-RoundedRect([float]$X, [float]$Y, [float]$W, [float]$H, [float]$R) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = 2 * $R
    $path.AddArc($X, $Y, $d, $d, 180, 90)
    $path.AddArc($X + $W - $d, $Y, $d, $d, 270, 90)
    $path.AddArc($X + $W - $d, $Y + $H - $d, $d, $d, 0, 90)
    $path.AddArc($X, $Y + $H - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

# The app tile: black rounded square with the white dots.
function Draw-Tile($g, [float]$X, [float]$Y, [float]$Size) {
    $tile = New-RoundedRect $X $Y $Size $Size ([Math]::Max(2, $Size * 0.2))
    $g.FillPath((New-Object System.Drawing.SolidBrush($black)), $tile)
    # Exact logo proportions from 48 px up; slightly bolder dots below that so they stay visible.
    $minRadius = if ($Size -le 40) { [Math]::Max(1.4, $Size * 0.07) } else { 0 }
    Draw-Logo $g ($X + $Size / 2) ($Y + $Size / 2) ($Size * 0.68) $white $minRadius
}

$rgb = [System.Drawing.Imaging.PixelFormat]::Format24bppRgb
$argb = [System.Drawing.Imaging.PixelFormat]::Format32bppArgb

# --- banner.bmp: white, the tile on the right, thin border line at the bottom -------------------
$bmp, $g = New-Canvas 493 58 $rgb $white
Draw-Tile $g 441 11 36
$g.FillRectangle((New-Object System.Drawing.SolidBrush($border)), 0, 57, 493, 1)
$g.Dispose()
$bmp.Save((Join-Path $here 'banner.bmp'), [System.Drawing.Imaging.ImageFormat]::Bmp)
$bmp.Dispose()

# --- dialog.bmp: black panel on the left with the logo, product and company name --------------
$bmp, $g = New-Canvas 493 312 $rgb $white
$g.FillRectangle((New-Object System.Drawing.SolidBrush($black)), 0, 0, 164, 312)
Draw-Logo $g 82 112 64 $white

$format = New-Object System.Drawing.StringFormat
$format.Alignment = [System.Drawing.StringAlignment]::Center
$titleFont = New-Object System.Drawing.Font('Segoe UI Semibold', 19, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$subFont = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$g.DrawString('Revit MCP Lite', $titleFont, (New-Object System.Drawing.SolidBrush($white)), (New-Object System.Drawing.RectangleF(0, 162, 164, 30)), $format)
$g.DrawString('Triple Zero Labs', $subFont, (New-Object System.Drawing.SolidBrush($grey)), (New-Object System.Drawing.RectangleF(0, 192, 164, 20)), $format)
$g.Dispose()
$bmp.Save((Join-Path $here 'dialog.bmp'), [System.Drawing.Imaging.ImageFormat]::Bmp)
$bmp.Dispose()

# --- product.ico: the tile at each standard size ------------------------------------------------
# 256 px is stored as PNG; smaller sizes as classic 32-bit bitmaps, which every Windows icon
# reader understands.
function ConvertTo-IconDib($bmp) {
    $size = $bmp.Width
    $stream = New-Object System.IO.MemoryStream
    $w = New-Object System.IO.BinaryWriter($stream)
    # BITMAPINFOHEADER; the height counts the colour rows and the AND-mask rows.
    $w.Write([UInt32]40); $w.Write([Int32]$size); $w.Write([Int32](2 * $size))
    $w.Write([UInt16]1); $w.Write([UInt16]32); $w.Write([UInt32]0)
    $w.Write([UInt32]0); $w.Write([Int32]0); $w.Write([Int32]0); $w.Write([UInt32]0); $w.Write([UInt32]0)
    for ($y = $size - 1; $y -ge 0; $y--) {
        for ($x = 0; $x -lt $size; $x++) {
            $p = $bmp.GetPixel($x, $y)
            $w.Write([byte]$p.B); $w.Write([byte]$p.G); $w.Write([byte]$p.R); $w.Write([byte]$p.A)
        }
    }
    # AND mask: all zero (transparency comes from the alpha channel), rows padded to 4 bytes.
    $maskRow = [int]([Math]::Ceiling($size / 32.0) * 4)
    $w.Write((New-Object byte[] ($maskRow * $size)))
    $w.Flush()
    return , $stream.ToArray()
}

$sizes = @(16, 20, 24, 32, 40, 48, 64, 256)
$images = foreach ($size in $sizes) {
    $bmp, $g = New-Canvas $size $size $argb ([System.Drawing.Color]::Transparent)
    Draw-Tile $g 0 0 $size
    $g.Dispose()
    if ($size -ge 256) {
        $stream = New-Object System.IO.MemoryStream
        $bmp.Save($stream, [System.Drawing.Imaging.ImageFormat]::Png)
        $data = $stream.ToArray()
    } else {
        $data = ConvertTo-IconDib $bmp
    }
    $bmp.Dispose()
    , $data
}
$out = New-Object System.IO.MemoryStream
$w = New-Object System.IO.BinaryWriter($out)
$w.Write([UInt16]0); $w.Write([UInt16]1); $w.Write([UInt16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $dim = if ($sizes[$i] -ge 256) { 0 } else { $sizes[$i] }
    $w.Write([byte]$dim); $w.Write([byte]$dim); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([UInt16]1); $w.Write([UInt16]32)
    $w.Write([UInt32]$images[$i].Length); $w.Write([UInt32]$offset)
    $offset += $images[$i].Length
}
foreach ($img in $images) { $w.Write($img) }
$w.Flush()
[System.IO.File]::WriteAllBytes((Join-Path $here 'product.ico'), $out.ToArray())

Write-Host "Wrote banner.bmp, dialog.bmp and product.ico to $here"
