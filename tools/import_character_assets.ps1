$srcRoot = "C:\Users\erika\Downloads\character_creation_base1_png"
$dstRoot = "C:\Users\erika\OneDrive\Documents\witch-mobile\assets\characters\customization"

function Copy-Asset([int]$num, [string]$destRelative) {
    $src = Join-Path $srcRoot "Character_Creation_Base-$num.png"
    $dest = Join-Path $dstRoot $destRelative
    $destDir = Split-Path $dest -Parent
    if (-not (Test-Path $destDir)) {
        New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    }
    if (Test-Path $src) {
        Copy-Item $src $dest -Force
    } else {
        Write-Warning "Missing source file: $src"
    }
}

# Back base body
Copy-Asset 3 "base/back/frame_1/body_outline.png"
Copy-Asset 4 "base/back/frame_1/skin_fill.png"
Copy-Asset 5 "base/back/frame_2/shoes_fill.png"
Copy-Asset 6 "base/back/frame_2/skin_fill.png"
Copy-Asset 7 "hair/back/base_hair_fill.png"
Copy-Asset 8 "base/back/frame_2/body_outline.png"
Copy-Asset 9 "base/back/frame_3/skin_fill.png"
Copy-Asset 10 "base/back/frame_3/body_outline.png"
Copy-Asset 11 "base/back/frame_3/shoes_fill.png"
Copy-Asset 12 "hair/back/base_hair_fill_alt.png"

# Front shoes per walk frame (match back shoe poses)
Copy-Asset 2 "base/front/frame_1/shoes_fill.png"
Copy-Asset 5 "base/front/frame_2/shoes_fill.png"
Copy-Asset 11 "base/front/frame_3/shoes_fill.png"

Copy-Asset 29 "base/shared/eyes_color_fill.png"

# Back hair tops (12-18): style 1 is outline+fill; styles 2-3 are fill+outline in source
$backHairTops = @(
    @{ outline = 13; fill = 14 },
    @{ outline = 16; fill = 15 },
    @{ outline = 18; fill = 17 }
)
for ($i = 0; $i -lt $backHairTops.Count; $i++) {
    $style = $i + 1
    $pair = $backHairTops[$i]
    Copy-Asset $pair.outline "hair/back/top_${style}_outline.png"
    Copy-Asset $pair.fill "hair/back/top_${style}_fill.png"
}

# Back hair bottoms (19-26): odd = outline lines, even = fill blob
for ($i = 0; $i -lt 4; $i++) {
    $style = $i + 1
    $outline = 19 + ($i * 2)
    $fill = $outline + 1
    Copy-Asset $outline "hair/back/bottom_${style}_outline.png"
    Copy-Asset $fill "hair/back/bottom_${style}_fill.png"
}

# Front base frame 1 (outline + skin already partially copied)
Copy-Asset 27 "base/front/frame_1/body_outline.png"
Copy-Asset 30 "base/front/frame_1/skin_fill.png"

# Front hair base
Copy-Asset 31 "hair/front/base_hair_fill.png"

# Front hair tops
for ($i = 0; $i -lt 3; $i++) {
    $style = $i + 1
    $outline = 34 + ($i * 2)
    $fill = $outline + 1
    Copy-Asset $outline "hair/front/top_${style}_outline.png"
    Copy-Asset $fill "hair/front/top_${style}_fill.png"
}

# Front hair bottoms
for ($i = 0; $i -lt 4; $i++) {
    $style = $i + 1
    $outline = 40 + ($i * 2)
    $fill = $outline + 1
    Copy-Asset $outline "hair/front/bottom_${style}_outline.png"
    Copy-Asset $fill "hair/front/bottom_${style}_fill.png"
}

# Bottoms style 1: outline + fill per walk frame
Copy-Asset 48 "bottoms/style_1/frame_1_outline.png"
Copy-Asset 49 "bottoms/style_1/frame_1_fill.png"
Copy-Asset 50 "bottoms/style_1/frame_2_outline.png"
Copy-Asset 51 "bottoms/style_1/frame_2_fill.png"
Copy-Asset 52 "bottoms/style_1/frame_3_outline.png"
Copy-Asset 53 "bottoms/style_1/frame_3_fill.png"

# Bottoms style 2: one outline + fill for all frames
Copy-Asset 54 "bottoms/style_2/outline.png"
Copy-Asset 55 "bottoms/style_2/fill.png"

# Tops: outline + fill per walk frame (4 styles).
# Main pack shirt order: 1=tunic, 2=long sleeve, 3=t-shirt, 4=crop.
# Import into user style folders: 1=tunic, 2=crop, 3=t-shirt, 4=long sleeve.
$mainTopSource = @(1, 4, 3, 2)
for ($userStyle = 0; $userStyle -lt 4; $userStyle++) {
    $styleNum = $userStyle + 1
    $sourceNum = $mainTopSource[$userStyle]
    $base = 56 + (($sourceNum - 1) * 6)
    for ($pos = 0; $pos -lt 3; $pos++) {
        $frame = $pos + 1
        $outline = $base + ($pos * 2)
        $fill = $outline + 1
        Copy-Asset $outline "tops/style_${styleNum}/frame_${frame}_outline.png"
        Copy-Asset $fill "tops/style_${styleNum}/frame_${frame}_fill.png"
    }
}

# Front frames 2-3 from split folder
$splitRoot = "C:\Users\erika\Downloads\character_creation_base1_png (1)"
$splitMap = @{
    "base/front/frame_2/body_outline.png" = "Character_Creation_Base-1.png"
    "base/front/frame_2/skin_fill.png" = "Character_Creation_Base-3.png"
    "base/front/frame_3/skin_fill.png" = "Character_Creation_Base-5.png"
    "base/front/frame_3/body_outline.png" = "Character_Creation_Base-6.png"
}
foreach ($entry in $splitMap.GetEnumerator()) {
    $src = Join-Path $splitRoot $entry.Value
    $dest = Join-Path $dstRoot $entry.Key
    $destDir = Split-Path $dest -Parent
    if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Force -Path $destDir | Out-Null }
    if (Test-Path $src) { Copy-Item $src $dest -Force }
}

Write-Output "Character asset import complete."
