# Import curly hair (style 1) from Downloads/curlyhairredone into customization_v3.
# Front: bottom 2/3/4 + top 6/7/8. SE/back: single-piece tops 10-12 / 14-16.
$ErrorActionPreference = "Stop"
$srcRoot = "C:\Users\erika\Downloads\curlyhairredone"
$dstRoot = Join-Path $PSScriptRoot "..\assets\characters\customization_v3\hair\1" | Resolve-Path -ErrorAction SilentlyContinue
if (-not $dstRoot) {
	$dstRoot = Join-Path $PSScriptRoot "..\assets\characters\customization_v3\hair\1"
}

function Copy-Hair([int]$num, [string]$destRelative) {
	$src = Join-Path $srcRoot "Untitled_Artwork-$num.png"
	if (-not (Test-Path $src)) {
		throw "Missing source: $src"
	}
	$dest = Join-Path $dstRoot $destRelative
	New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
	Copy-Item $src $dest -Force
	Write-Host "  $num -> hair/1/$destRelative"
}

Write-Host "Importing curly hair -> $dstRoot"
if (Test-Path $dstRoot) {
	Remove-Item $dstRoot -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $dstRoot | Out-Null

# Front: layered bottom (behind body) + top
Copy-Hair 2 "front/bottom_dark.png"
Copy-Hair 3 "front/bottom_medium.png"
Copy-Hair 4 "front/bottom_light.png"
Copy-Hair 6 "front/top_dark.png"
Copy-Hair 7 "front/top_medium.png"
Copy-Hair 8 "front/top_light.png"

# Right (SE): single piece as top_* (SW mirrors SE at runtime)
Copy-Hair 10 "se/top_dark.png"
Copy-Hair 11 "se/top_medium.png"
Copy-Hair 12 "se/top_light.png"

# Back: single piece as top_*
Copy-Hair 14 "back/top_dark.png"
Copy-Hair 15 "back/top_medium.png"
Copy-Hair 16 "back/top_light.png"

Write-Host "Done. Run Godot --import then bake_character_anchors_cli.gd"
