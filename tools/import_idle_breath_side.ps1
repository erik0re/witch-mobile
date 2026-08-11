# Import 8-frame right-facing idle breath skins from Downloads/newrightidle into se/idle,
# then write horizontally flipped copies into sw/idle (separate asset folders).
# Frame N tones: dark/med/light = Character-(4N-2)/-(4N-1)/-(4N). Composites 1,5,9… skipped.
# Source is 32x44; padded to 32x64 with +6 Y so feet match existing v3 bodies.
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$srcRoot = "C:\Users\erika\Downloads\newrightidle"
$dstRoot = Join-Path $PSScriptRoot "..\assets\characters\customization_v3" | Resolve-Path
$canvasW = 32
$canvasH = 64
$yPad = 6
$frameCount = 8

function Save-PaddedPng([string]$srcPath, [string]$destPath, [bool]$flipX = $false) {
	$src = [System.Drawing.Bitmap]::FromFile($srcPath)
	try {
		$work = $src
		$flipped = $null
		if ($flipX) {
			$flipped = New-Object System.Drawing.Bitmap $src
			$flipped.RotateFlip([System.Drawing.RotateFlipType]::RotateNoneFlipX)
			$work = $flipped
		}
		try {
			$dst = New-Object System.Drawing.Bitmap $canvasW, $canvasH, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
			try {
				$g = [System.Drawing.Graphics]::FromImage($dst)
				try {
					$g.Clear([System.Drawing.Color]::Transparent)
					$g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
					$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
					$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
					$g.DrawImage($work, 0, $yPad, $work.Width, $work.Height)
				} finally { $g.Dispose() }
				$dir = Split-Path $destPath
				New-Item -ItemType Directory -Force -Path $dir | Out-Null
				$dst.Save($destPath, [System.Drawing.Imaging.ImageFormat]::Png)
			} finally { $dst.Dispose() }
		} finally {
			if ($null -ne $flipped) { $flipped.Dispose() }
		}
	} finally { $src.Dispose() }
}

function Save-FlippedPng([string]$srcPath, [string]$destPath) {
	$src = [System.Drawing.Bitmap]::FromFile($srcPath)
	try {
		$dst = New-Object System.Drawing.Bitmap $src
		try {
			$dst.RotateFlip([System.Drawing.RotateFlipType]::RotateNoneFlipX)
			$dir = Split-Path $destPath
			New-Item -ItemType Directory -Force -Path $dir | Out-Null
			$dst.Save($destPath, [System.Drawing.Imaging.ImageFormat]::Png)
		} finally { $dst.Dispose() }
	} finally { $src.Dispose() }
}

# Preserve side eyes before wiping idle folders.
$eyesTmp = Join-Path $env:TEMP "witch_idle_side_eyes_preserve"
New-Item -ItemType Directory -Force -Path $eyesTmp | Out-Null
foreach ($side in @("se", "sw")) {
	$sideEyes = Join-Path $eyesTmp $side
	New-Item -ItemType Directory -Force -Path $sideEyes | Out-Null
	foreach ($eye in @("eyes_rest.png", "iris.png")) {
		$from = Join-Path $dstRoot "$side\idle\frame_1\$eye"
		if (Test-Path $from) {
			Copy-Item $from (Join-Path $sideEyes $eye) -Force
		}
	}
}

foreach ($side in @("se", "sw")) {
	$idle = Join-Path $dstRoot "$side\idle"
	if (Test-Path $idle) {
		Remove-Item $idle -Recurse -Force
	}
	New-Item -ItemType Directory -Force -Path $idle | Out-Null
}

for ($frame = 1; $frame -le $frameCount; $frame++) {
	$base = ($frame * 4) - 2  # 2,6,10,...,30
	$map = @{
		dark   = $base
		medium = $base + 1
		light  = $base + 2
	}
	foreach ($tone in @("dark", "medium", "light")) {
		$num = $map[$tone]
		$src = Join-Path $srcRoot "Character-$num.png"
		if (-not (Test-Path $src)) { throw "Missing $src" }
		$seDest = Join-Path $dstRoot "se\idle\frame_$frame\skin_$tone.png"
		Save-PaddedPng $src $seDest $false
		Write-Host "OK se/idle/frame_$frame/skin_$tone.png <- Character-$num.png"

		$swDest = Join-Path $dstRoot "sw\idle\frame_$frame\skin_$tone.png"
		Save-PaddedPng $src $swDest $true
		Write-Host "OK sw/idle/frame_$frame/skin_$tone.png <- flip(Character-$num.png)"
	}

	# Eyes on every breath frame. Prefer preserved per-side eyes; else flip SE -> SW.
	foreach ($eye in @("eyes_rest.png", "iris.png")) {
		$seEye = Join-Path $eyesTmp "se\$eye"
		$swEye = Join-Path $eyesTmp "sw\$eye"
		if (Test-Path $seEye) {
			Copy-Item $seEye (Join-Path $dstRoot "se\idle\frame_$frame\$eye") -Force
		}
		if (Test-Path $swEye) {
			Copy-Item $swEye (Join-Path $dstRoot "sw\idle\frame_$frame\$eye") -Force
		} elseif (Test-Path $seEye) {
			Save-FlippedPng $seEye (Join-Path $dstRoot "sw\idle\frame_$frame\$eye")
		}
	}
}

Write-Host "Done. SE+SW idle frames 1-$frameCount (32x64, y+$yPad). Run Godot --import + bake anchors."
