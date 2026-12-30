# Compare selected panel edges without copying or publishing the reference images.
param(
    [string]$ReferenceDirectory = (Join-Path $PSScriptRoot '../build/hx-onboard-check'),
    [string]$PreviewDirectory = (Join-Path $PSScriptRoot '../build/operations-preview'),
    [int]$Tolerance = 1,
    # Leave unset to report text differences without failing on host fonts.
    [int]$TextTolerance = -1
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function Get-PanelEdges([string]$Directory, [string]$Page, [int]$X, [int]$From, [int]$To) {
    $path = (Resolve-Path -LiteralPath (Join-Path $Directory "$Page.png")).Path
    $bitmap = [System.Drawing.Bitmap]::FromFile($path)
    try {
        if ($bitmap.Width -ne 1080 -or $bitmap.Height -ne 2340) {
            throw "Expected a 1080 x 2340 screenshot at $path"
        }
        $start = -1
        for ($y = $From; $y -le $To; $y++) {
            $pixel = $bitmap.GetPixel($X, $y)
            $inside = switch ($Page) {
                { $_ -in 'mine', 'mine-bottom', 'mine-top-checked', 'mine-checked' } {
                    $pixel.R -eq 46 -and $pixel.G -eq 12 -and $pixel.B -eq 71
                }
                'wallet' { $pixel.R -gt 50 -and $pixel.B -gt 75 }
                'spending' { $pixel.R -eq 41 -and $pixel.B -eq 63 }
                'center' { if ($X -eq 206) { $pixel.R -gt 120 } else { $pixel.R -gt 38 } }
                default { $pixel.R -eq 40 -and $pixel.B -eq 62 }
            }
            if ($inside -and $start -lt 0) { $start = $y }
            if (!$inside -and $start -ge 0) {
                if ($y - $start -ge 80) {
                    $start
                    $y - 1
                }
                $start = -1
            }
        }
    } finally {
        $bitmap.Dispose()
    }
}

$checks = @(
    @('mine',1000,460,2090,3,'mine-top-checked'),
    @('mine-bottom',1000,310,2195,4,'mine-checked'),
    @('config',26,0,2250,7),
    @('spending',48,200,1500,4),
    @('diamonds',65,786,1800,2),
    @('wallet',65,454,812,1),
    @('center',65,206,1626,3),
    @('center',206,1626,1780,1)
)
$failed = $false
foreach ($check in $checks) {
    $page, $x, $from, $to, $count, $referencePage = $check
    if (!$referencePage) { $referencePage = $page }
    $expected = @(Get-PanelEdges $ReferenceDirectory $referencePage $x $from $to)
    $actual = @(Get-PanelEdges $PreviewDirectory $page $x $from $to)
    if ($expected.Count -ne 2 * $count -or $actual.Count -ne $expected.Count) {
        throw "$page at x=$x requires $count panels. Reference [$expected], preview [$actual]"
    }
    $diff = for ($i = 0; $i -lt $expected.Count; $i++) {
        [Math]::Abs($expected[$i] - $actual[$i])
    }
    $worst = ($diff | Measure-Object -Maximum).Maximum
    if ($worst -gt $Tolerance) { $failed = $true }
    Write-Output "$page x=$x  reference=[$expected]  Flutter=[$actual]  maxDifference=$worst px"
}
if ($failed) { throw "A measured edge exceeds the $Tolerance px tolerance." }

# Measure painted text, excluding its padding. This threshold separates the
# light title from the panel independently of Flutter and Android text metrics.
function Get-InkBounds([Drawing.Bitmap]$image,[int]$cx,[int]$cy){
    $left=1080
    $top=2340
    $right=0
    $bottom=0
    for ($y=$cy-27; $y -le $cy+27; $y++){
        for ($x=$cx-106; $x -le $cx+106; $x++){
            if ($image.GetPixel($x,$y).R -le 95) { continue }
            if ($x -lt $left) { $left=$x }
            if ($x -gt $right) { $right=$x }
            if ($y -lt $top) { $top=$y }
            if ($y -gt $bottom) { $bottom=$y }
        }
    }
    if ($left -gt $right) { throw "Missing menu label near $cx,$cy" }
    return @($left,$top,$right,$bottom)
}
function Test-MenuArtwork {
    $ref = [Drawing.Bitmap]::FromFile((Resolve-Path (Join-Path $ReferenceDirectory 'mine-top-checked.png')).Path)
    $app = [Drawing.Bitmap]::FromFile((Resolve-Path (Join-Path $PreviewDirectory 'mine.png')).Path)
    $labelMax = 0
    $different = 0
    $total = 0
    $cells = 0
    try {
        foreach ($top in 529,768,1067,1306,1545,1844) {
            foreach ($left in 112,359,606,853) {
                if ($top -eq 1545 -and $left -eq 853) { continue }
                $cells++
                $originalInk=Get-InkBounds $ref ($left+58) ($top+159)
                $currentInk=Get-InkBounds $app ($left+58) ($top+159)
                for ($i = 0; $i -lt 4; $i++) {
                    $delta=[Math]::Abs($originalInk[$i]-$currentInk[$i])
                    if($delta -gt $labelMax){ $labelMax = $delta }
                }
                $hasTip = ($top -eq 768 -and $left -eq 112) -or ($top -eq 1545 -and $left -eq 606)
                for ($y = $top; $y -lt $top+115; $y++) {
                    # The top-right 40 x 45 px contain a separate, live text badge.
                    $width = if ($hasTip -and $y -lt $top+45) { 75 } else { 115 }
                    for ($x = $left; $x -lt $left+$width; $x++) {
                        $total++
                        if ($ref.GetPixel($x,$y).ToArgb() -ne $app.GetPixel($x,$y).ToArgb()) {
                            $different++
                        }
                    }
                }
            }
        }
        Write-Output "$cells menu icons (excluding tip overlays): $different / $total pixels differ"
        Write-Output "$cells menu labels: max ink bounding-box difference $labelMax px"
        if ($different -gt 0) { throw 'At least one menu icon has changed.' }
        if ($TextTolerance -ge 0 -and $labelMax -gt $TextTolerance) {
            throw "A label edge exceeds the $TextTolerance px text tolerance."
        }
    } finally {
        $ref.Dispose()
        $app.Dispose()
    }
}
Test-MenuArtwork
