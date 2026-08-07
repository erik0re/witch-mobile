# Import short-body wand_wave skins + shared wand props into customization_v3.
# Forward pack → front + back. Right pack → se; horizontal flip → sw.

$ErrorActionPreference = "Stop"
$fwdRoot = "C:\Users\erika\Downloads\forwardcastspell"
$rightRoot = "C:\Users\erika\Downloads\rightfacingwandmotion"
$dstRoot = "C:\Users\erika\OneDrive\Documents\witch-mobile\assets\characters\customization_v3"

function Ensure-Dir([string]$path) {
	if (-not (Test-Path -LiteralPath $path)) {
		New-Item -ItemType Directory -Force -Path $path | Out-Null
	}
}

function Copy-Png([string]$src, [string]$dest) {
	Ensure-Dir (Split-Path -Parent $dest)
	Copy-Item -LiteralPath $src -Destination $dest -Force
	Write-Host "  $dest"
}

function Copy-FlippedPng([string]$src, [string]$dest) {
	Ensure-Dir (Split-Path -Parent $dest)
	Add-Type -AssemblyName System.Drawing
	$img = [System.Drawing.Bitmap]::FromFile($src)
	$img.RotateFlip([System.Drawing.RotateFlipType]::RotateNoneFlipX)
	$img.Save($dest, [System.Drawing.Imaging.ImageFormat]::Png)
	$img.Dispose()
	Write-Host "  $dest (flipped)"
}

# Forward / back: frame → light, med, dark Character-N
$forwardFrames = @(
	@{ n = 1; light = 10; med = 2; dark = 8 },
	@{ n = 2; light = 10; med = 4; dark = 8 },
	@{ n = 3; light = 10; med = 6; dark = 8 },
	@{ n = 4; light = 10; med = 9; dark = 8 }
)

Write-Host "=== front + back wand_wave ==="
foreach ($side in @("front", "back")) {
	foreach ($f in $forwardFrames) {
		$frameDir = Join-Path $dstRoot "$side\wand_wave\frame_$($f.n)"
		Copy-Png (Join-Path $fwdRoot "Character-$($f.light).png") (Join-Path $frameDir "skin_light.png")
		Copy-Png (Join-Path $fwdRoot "Character-$($f.med).png") (Join-Path $frameDir "skin_medium.png")
		Copy-Png (Join-Path $fwdRoot "Character-$($f.dark).png") (Join-Path $frameDir "skin_dark.png")
	}
}

# Right: dark, med, light
$rightFrames = @(
	@{ n = 1; dark = 2; med = 3; light = 4 },
	@{ n = 2; dark = 6; med = 7; light = 8 },
	@{ n = 3; dark = 10; med = 11; light = 12 },
	@{ n = 4; dark = 14; med = 15; light = 16 }
)

Write-Host "=== se wand_wave ==="
foreach ($f in $rightFrames) {
	$frameDir = Join-Path $dstRoot "se\wand_wave\frame_$($f.n)"
	Copy-Png (Join-Path $rightRoot "Character-$($f.light).png") (Join-Path $frameDir "skin_light.png")
	Copy-Png (Join-Path $rightRoot "Character-$($f.med).png") (Join-Path $frameDir "skin_medium.png")
	Copy-Png (Join-Path $rightRoot "Character-$($f.dark).png") (Join-Path $frameDir "skin_dark.png")
}

Write-Host "=== sw wand_wave (flip of se) ==="
foreach ($f in $rightFrames) {
	$srcDir = Join-Path $dstRoot "se\wand_wave\frame_$($f.n)"
	$frameDir = Join-Path $dstRoot "sw\wand_wave\frame_$($f.n)"
	foreach ($name in @("skin_light.png", "skin_medium.png", "skin_dark.png")) {
		Copy-FlippedPng (Join-Path $srcDir $name) (Join-Path $frameDir $name)
	}
}

Write-Host "=== shared wand props ==="
$wandDir = Join-Path $dstRoot "props\wand"
# Character-12 = darker shaft column, Character-11 = lighter column
Copy-Png (Join-Path $fwdRoot "Character-12.png") (Join-Path $wandDir "wand_dark.png")
Copy-Png (Join-Path $fwdRoot "Character-11.png") (Join-Path $wandDir "wand_light.png")

Write-Host "Done."
