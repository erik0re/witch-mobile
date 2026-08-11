# Import 9-frame front/back idle breath skins from Downloads/newidlefront.
# Frame N tones: dark/med/light = Character-(4N-2)/-(4N-1)/-(4N). Composites 1,5,9… skipped.
# Source is 32x44; padded to 32x64 with +6 Y so feet match existing v3 bodies.
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$srcRoot = "C:\Users\erika\Downloads\newidlefront"
$dstRoot = Join-Path $PSScriptRoot "..\assets\characters\customization_v3" | Resolve-Path
$canvasW = 32
$canvasH = 64
$yPad = 6

function Save-PaddedPng([string]$srcPath, [string]$destPath) {
	$src = [System.Drawing.Bitmap]::FromFile($srcPath)
	try {
		$dst = New-Object System.Drawing.Bitmap $canvasW, $canvasH, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
		try {
			$g = [System.Drawing.Graphics]::FromImage($dst)
			try {
				$g.Clear([System.Drawing.Color]::Transparent)
				$g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
				$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
				$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
				$g.DrawImage($src, 0, $yPad, $src.Width, $src.Height)
			} finally { $g.Dispose() }
			$dir = Split-Path $destPath
			New-Item -ItemType Directory -Force -Path $dir | Out-Null
			$dst.Save($destPath, [System.Drawing.Imaging.ImageFormat]::Png)
		} finally { $dst.Dispose() }
	} finally { $src.Dispose() }
}

# Preserve front eyes from old frame_1 before wiping idle folders.
$eyesTmp = Join-Path $env:TEMP "witch_idle_eyes_preserve"
New-Item -ItemType Directory -Force -Path $eyesTmp | Out-Null
foreach ($eye in @("eyes_rest.png", "iris.png")) {
	$from = Join-Path $dstRoot "front\idle\frame_1\$eye"
	if (Test-Path $from) {
		Copy-Item $from (Join-Path $eyesTmp $eye) -Force
	}
}

foreach ($side in @("front", "back")) {
	$idle = Join-Path $dstRoot "$side\idle"
	if (Test-Path $idle) {
		Remove-Item $idle -Recurse -Force
	}
	New-Item -ItemType Directory -Force -Path $idle | Out-Null
}

for ($frame = 1; $frame -le 9; $frame++) {
	$base = ($frame * 4) - 2  # 2,6,10,...,34
	$map = @{
		dark   = $base
		medium = $base + 1
		light  = $base + 2
	}
	foreach ($side in @("front", "back")) {
		foreach ($tone in @("dark", "medium", "light")) {
			$num = $map[$tone]
			$src = Join-Path $srcRoot "Character-$num.png"
			if (-not (Test-Path $src)) { throw "Missing $src" }
			$dest = Join-Path $dstRoot "$side\idle\frame_$frame\skin_$tone.png"
			Save-PaddedPng $src $dest
			Write-Host "OK $side/idle/frame_$frame/skin_$tone.png <- Character-$num.png"
		}
	}
	# Front eyes on every breath frame (same art; body frames drive the breath).
	foreach ($eye in @("eyes_rest.png", "iris.png")) {
		$preserved = Join-Path $eyesTmp $eye
		if (Test-Path $preserved) {
			Copy-Item $preserved (Join-Path $dstRoot "front\idle\frame_$frame\$eye") -Force
		}
	}
}

Write-Host "Done. Front+back idle frames 1-9 (32x64, y+$yPad). Run Godot --import + bake anchors."
