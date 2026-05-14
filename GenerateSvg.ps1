Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$srcDialog = New-Object System.Windows.Forms.OpenFileDialog
$srcDialog.Title = "Select C++ Source File"
$srcDialog.Filter = "C++ Files (*.cpp;*.hpp;*.h;*.c;*.cc;*.cxx)|*.cpp;*.hpp;*.h;*.c;*.cc;*.cxx|All Files (*.*)|*.*"
if ($srcDialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { exit }
$srcFile = $srcDialog.FileName

$themeDialog = New-Object System.Windows.Forms.OpenFileDialog
$themeDialog.Title = "Select VS Code Theme JSON"
$themeDialog.Filter = "JSON Files (*.json)|*.json|All Files (*.*)|*.*"
if ($themeDialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { exit }
$themeJson = $themeDialog.FileName

$fontDialog = New-Object System.Windows.Forms.OpenFileDialog
$fontDialog.Title = "Select Font File (TTF/TTC)"
$fontDialog.Filter = "Font Files (*.ttf;*.ttc)|*.ttf;*.ttc|All Files (*.*)|*.*"
if ($fontDialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { exit }
$fontFile = $fontDialog.FileName

$pfc = New-Object System.Drawing.Text.PrivateFontCollection
$pfc.AddFontFile($fontFile)
$families = $pfc.Families

if ($families.Count -gt 1) {
    Write-Host "Multiple fonts found in TTC:"
    for ($i = 0; $i -lt $families.Count; $i++) {
        Write-Host "  [$i] $($families[$i].Name)"
    }
    $sel = Read-Host "Select font index"
    $fontName = $families[[int]$sel].Name
} else {
    $fontName = $families[0].Name
}
Write-Host "Selected font: $fontName"

$fontSizeInput = Read-Host "Font size (default 14)"
$fontSize = if ($fontSizeInput) { $fontSizeInput } else { "14" }

$fontWeightInput = Read-Host "Font weight (default 400)"
$fontWeight = if ($fontWeightInput) { $fontWeightInput } else { "400" }

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$tempB64 = Join-Path $env:TEMP "font_$(Get-Random).b64"
$outputSvg = Join-Path $scriptDir "output.svg"

Write-Host "Running font subsetting..."
$pythonResult = & python "$scriptDir\subset_font.py" $srcFile $fontFile $fontName 2>$null
if ($LASTEXITCODE -ne 0) {
    $errOutput = & python "$scriptDir\subset_font.py" $srcFile $fontFile $fontName 2>&1
    Write-Host "Python error: $errOutput"
    exit 1
}
[System.IO.File]::WriteAllText($tempB64, $pythonResult, [System.Text.Encoding]::UTF8)

Write-Host "Running SVG rendering..."
& node "$scriptDir\render.js" $srcFile $themeJson $fontSize $fontWeight $tempB64 $outputSvg
if ($LASTEXITCODE -ne 0) {
    Write-Host "Node.js error"
    Remove-Item $tempB64 -ErrorAction SilentlyContinue
    exit 1
}

Remove-Item $tempB64 -ErrorAction SilentlyContinue
Write-Host "Done! SVG saved to: $outputSvg"
