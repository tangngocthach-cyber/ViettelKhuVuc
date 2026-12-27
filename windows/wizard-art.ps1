# Deterministic, DPI-independent artwork for the standard Inno wizard.
# Uses the project's existing icon; no network downloads or additional dependencies.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$folder = Join-Path $PSScriptRoot 'wizard'
[IO.Directory]::CreateDirectory($folder) | Out-Null
$iconPath = Join-Path $PSScriptRoot 'runner\resources\app_icon.ico'
$icon = [System.Drawing.Icon]::new($iconPath, 256, 256)
$logo = $icon.ToBitmap()

function Draw-Brand([int]$width, [int]$height, [string]$file, [bool]$small) {
    $bitmap = [System.Drawing.Bitmap]::new($width, $height, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($bitmap)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $bounds = [System.Drawing.Rectangle]::new(0, 0, $width, $height)
    $bg = [System.Drawing.Drawing2D.LinearGradientBrush]::new($bounds,
        [System.Drawing.Color]::FromArgb(89, 7, 32),
        [System.Drawing.Color]::FromArgb(220, 0, 48), 65.0)
    $g.FillRectangle($bg, $bounds)
    $bg.Dispose()
    if ($small) {
        $g.DrawImage($logo, 4, 4, $width - 8, $height - 8)
    } else {
        $g.DrawImage($logo, 29, 50, 106, 106)
        $white = [System.Drawing.Brushes]::White
        $font = [System.Drawing.Font]::new('Segoe UI', 13, [System.Drawing.FontStyle]::Bold)
        $body = [System.Drawing.Font]::new('Segoe UI', 10)
        $g.DrawString("VIETTEL", $font, $white, 26, 180)
        $g.DrawString("KHU VỰC", $font, $white, 26, 203)
        $g.DrawString('Windows', $body, $white, 27, 234)
        $font.Dispose(); $body.Dispose()
    }
    $bitmap.Save((Join-Path $folder $file), [System.Drawing.Imaging.ImageFormat]::Bmp)
    $g.Dispose(); $bitmap.Dispose()
}
try {
    Draw-Brand 164 314 'welcome.bmp' $false
    Draw-Brand 55 58 'header.bmp' $true
} finally {
    $logo.Dispose(); $icon.Dispose()
}
