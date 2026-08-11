# Import 19-frame right-facing walk skins from Downloads/newnewcharacterlolrightfacingwalk
# into se/walk, then write horizontally flipped copies into sw/walk.
# Frames 1-17 tones: dark/med/light = Character-(4N-2)/-(4N-1)/-(4N).
# Frames 18-19 break the composite gap pattern (see $toneOverrides).
# Source pack had a duplicate (72-74); skipped so dest frame 19 = 76-78.
# Source is 32x44; padded to 32x64 with +6 Y so feet match existing v3 bodies.
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$srcRoot = "C:\Users\erika\Downloads\newnewcharacterlolrightfacingwalk"
$dstRoot = Join-Path $PSScriptRoot "..\assets\characters\customization_v3" | Resolve-Path
$canvasW = 32
$canvasH = 64
$yPad = 6
$frameCount = 19

# frame -> @(dark, medium, light)
$toneOverrides = @{
	18 = @(69, 70, 71)
	19 = @(76, 77, 78)
}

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

function Get-ToneNums([int]$frame) {
	# Leading comma keeps the int[] as one return value (PS otherwise unwraps).
	if ($toneOverrides.ContainsKey($frame)) {
		return ,[int[]]$toneOverrides[$frame]
	}
	$base = ($frame * 4) - 2
	return ,[int[]]($base, ($base + 1), ($base + 2))
}

# Preserve side eyes before wiping walk folders.
$eyesTmp = Join-Path $env:TEMP "witch_walk_side_eyes_preserve"
New-Item -ItemType Directory -Force -Path $eyesTmp | Out-Null
foreach ($side in @("se", "sw")) {
	$sideEyes = Join-Path $eyesTmp $side
	New-Item -ItemType Directory -Force -Path $sideEyes | Out-Null
	foreach ($eye in @("eyes_rest.png", "iris.png")) {
		$candidates = @(
			(Join-Path $dstRoot "$side\walk\frame_1\$eye"),
			(Join-Path $dstRoot "$side\idle\frame_1\$eye")
		)
		foreach ($from in $candidates) {
			if (Test-Path $from) {
				Copy-Item $from (Join-Path $sideEyes $eye) -Force
				break
			}
		}
	}
}

foreach ($side in @("se", "sw")) {
	$walk = Join-Path $dstRoot "$side\walk"
	if (Test-Path $walk) {
		Remove-Item $walk -Recurse -Force
	}
	New-Item -ItemType Directory -Force -Path $walk | Out-Null
}

$tones = @("dark", "medium", "light")
for ($frame = 1; $frame -le $frameCount; $frame++) {
	$nums = Get-ToneNums $frame
	for ($i = 0; $i -lt 3; $i++) {
		$tone = $tones[$i]
		$num = $nums[$i]
		$src = Join-Path $srcRoot "Character-$num.png"
		if (-not (Test-Path $src)) { throw "Missing $src (frame $frame $tone)" }
		$seDest = Join-Path $dstRoot "se\walk\frame_$frame\skin_$tone.png"
		Save-PaddedPng $src $seDest $false
		Write-Host "OK se/walk/frame_$frame/skin_$tone.png <- Character-$num.png"

		$swDest = Join-Path $dstRoot "sw\walk\frame_$frame\skin_$tone.png"
		Save-PaddedPng $src $swDest $true
		Write-Host "OK sw/walk/frame_$frame/skin_$tone.png <- flip(Character-$num.png)"
	}

	foreach ($eye in @("eyes_rest.png", "iris.png")) {
		$seEye = Join-Path $eyesTmp "se\$eye"
		$swEye = Join-Path $eyesTmp "sw\$eye"
		if (Test-Path $seEye) {
			Copy-Item $seEye (Join-Path $dstRoot "se\walk\frame_$frame\$eye") -Force
		}
		if (Test-Path $swEye) {
			Copy-Item $swEye (Join-Path $dstRoot "sw\walk\frame_$frame\$eye") -Force
		} elseif (Test-Path $seEye) {
			Save-FlippedPng $seEye (Join-Path $dstRoot "sw\walk\frame_$frame\$eye")
		}
	}
}

Write-Host "Done. SE+SW walk frames 1-$frameCount (32x64, y+$yPad). Run Godot --import + bake anchors."
