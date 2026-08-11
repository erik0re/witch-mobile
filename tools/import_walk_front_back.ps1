# Import 14-frame front walk skins from Downloads/newnewcharacterwalkingforwards.
# Frame N tones: dark/med/light = Character-(4N-2)/-(4N-1)/-(4N). Composites 1,5,9… skipped.
# Back walk uses the same art with frames reversed on disk (dest frame 1 = source 14, …, 14 = 1)
# so runtime 1→14 playback walks backward visually.
# Source is 32x44; padded to 32x64 with +6 Y so feet match existing v3 bodies.
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$srcRoot = "C:\Users\erika\Downloads\newnewcharacterwalkingforwards"
$dstRoot = Join-Path $PSScriptRoot "..\assets\characters\customization_v3" | Resolve-Path
$canvasW = 32
$canvasH = 64
$yPad = 6
$frameCount = 14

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

foreach ($side in @("front", "back")) {
	$walk = Join-Path $dstRoot "$side\walk"
	if (Test-Path $walk) {
		Remove-Item $walk -Recurse -Force
	}
	New-Item -ItemType Directory -Force -Path $walk | Out-Null
}

for ($srcFrame = 1; $srcFrame -le $frameCount; $srcFrame++) {
	$base = ($srcFrame * 4) - 2  # 2,6,10,...,54
	$map = @{
		dark   = $base
		medium = $base + 1
		light  = $base + 2
	}
	$backFrame = ($frameCount + 1) - $srcFrame  # 14,13,...,1
	foreach ($tone in @("dark", "medium", "light")) {
		$num = $map[$tone]
		$src = Join-Path $srcRoot "Character-$num.png"
		if (-not (Test-Path $src)) { throw "Missing $src" }
		$frontDest = Join-Path $dstRoot "front\walk\frame_$srcFrame\skin_$tone.png"
		Save-PaddedPng $src $frontDest
		Write-Host "OK front/walk/frame_$srcFrame/skin_$tone.png <- Character-$num.png"

		$backDest = Join-Path $dstRoot "back\walk\frame_$backFrame\skin_$tone.png"
		Save-PaddedPng $src $backDest
		Write-Host "OK back/walk/frame_$backFrame/skin_$tone.png <- Character-$num.png (src frame $srcFrame)"
	}
}

Write-Host "Done. Front walk 1-$frameCount; back walk 1-$frameCount (reversed). 32x64 y+$yPad."
