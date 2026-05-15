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
$fontDialog.Title = "Select Font Files (TTF/TTC) - Multi-select OK"
$fontDialog.Filter = "Font Files (*.ttf;*.ttc)|*.ttf;*.ttc|All Files (*.*)|*.*"
$fontDialog.Multiselect = $true
if ($fontDialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { exit }
$fontFiles = $fontDialog.FileNames

$allFonts = @()
$globalIdx = 0
foreach ($ff in $fontFiles) {
    $fileName = [System.IO.Path]::GetFileName($ff)
    $pfc = New-Object System.Drawing.Text.PrivateFontCollection
    $pfc.AddFontFile($ff)
    $families = $pfc.Families
    for ($i = 0; $i -lt $families.Count; $i++) {
        $allFonts += ,@($ff, $families[$i].Name)
        $globalIdx++
    }
}

if ($allFonts.Count -eq 0) {
    Write-Host "Error: No fonts found in selected files."
    exit 1
}

Write-Host "`nAll available fonts:"
for ($i = 0; $i -lt $allFonts.Count; $i++) {
    $fn = [System.IO.Path]::GetFileName($allFonts[$i][0])
    Write-Host "  [$i] $($allFonts[$i][1])  ($fn)"
}

$sel = Read-Host "`nSelect font index (comma-separated, e.g. 10,11,5)"
$indices = $sel -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' }

$fontPairs = @()
foreach ($idxStr in $indices) {
    $idx = [int]$idxStr
    if ($idx -ge 0 -and $idx -lt $allFonts.Count) {
        $fontPairs += ,@($allFonts[$idx][0], $allFonts[$idx][1])
    } else {
        Write-Host "Warning: Index $idx out of range (0..$($allFonts.Count - 1)), skipping."
    }
}

if ($fontPairs.Count -eq 0) {
    Write-Host "Error: No valid fonts selected."
    exit 1
}

Write-Host "`nFont priority order (fallback chain):"
for ($i = 0; $i -lt $fontPairs.Count; $i++) {
    Write-Host "  [$i] $($fontPairs[$i][1])"
}

$fontSizeInput = Read-Host "Font size (default 14)"
$fontSize = if ($fontSizeInput) { $fontSizeInput } else { "14" }

$fontWeightInput = Read-Host "Font weight (default 400)"
$fontWeight = if ($fontWeightInput) { $fontWeightInput } else { "400" }

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$tempB64 = Join-Path $env:TEMP "font_$(Get-Random).b64"
$outputSvg = Join-Path $scriptDir "output.svg"

$pyArgs = @($srcFile)
foreach ($pair in $fontPairs) {
    $pyArgs += $pair[0]
    $pyArgs += $pair[1]
}
$pyArgs += $tempB64

Write-Host "`nRunning font subsetting..."
& python "$scriptDir\subset_font.py" @pyArgs
if ($LASTEXITCODE -ne 0) {
    Write-Host "Python error"
    exit 1
}

Write-Host "Running SVG rendering..."
& node "$scriptDir\render.js" $srcFile $themeJson $fontSize $fontWeight $tempB64 $outputSvg
if ($LASTEXITCODE -ne 0) {
    Write-Host "Node.js error"
    Remove-Item $tempB64 -ErrorAction SilentlyContinue
    exit 1
}

Remove-Item $tempB64 -ErrorAction SilentlyContinue
Write-Host "Done! SVG saved to: $outputSvg"
