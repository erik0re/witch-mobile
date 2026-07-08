$srcRoot = "C:\Users\erika\Downloads\character_creation_base1_png (2)"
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

# --- Left walk base (frames 1-3) ---
Copy-Asset 1 "base/left/frame_1/body_outline.png"
Copy-Asset 2 "base/left/frame_1/eyes_fill.png"
Copy-Asset 3 "base/left/frame_1/shoes_fill.png"
Copy-Asset 4 "base/left/frame_1/base_hair_fill.png"
Copy-Asset 5 "base/left/frame_1/skin_fill.png"
Copy-Asset 6 "base/left/frame_2/body_outline.png"
Copy-Asset 7 "base/left/frame_2/shoes_fill.png"
Copy-Asset 8 "base/left/frame_2/eyes_fill.png"
Copy-Asset 9 "base/left/frame_2/base_hair_fill.png"
Copy-Asset 10 "base/left/frame_2/skin_fill.png"
Copy-Asset 11 "base/left/frame_3/body_outline.png"
Copy-Asset 12 "base/left/frame_3/base_hair_fill.png"
Copy-Asset 13 "base/left/frame_3/eyes_fill.png"
Copy-Asset 14 "base/left/frame_3/shoes_fill.png"
Copy-Asset 15 "base/left/frame_3/skin_fill.png"

# Left hair tops (bangs)
for ($i = 0; $i -lt 3; $i++) {
    $style = $i + 1
    $outline = 16 + ($i * 2)
    $fill = $outline + 1
    Copy-Asset $outline "hair/left/top_${style}_outline.png"
    Copy-Asset $fill "hair/left/top_${style}_fill.png"
}

# Left hair bottoms
for ($i = 0; $i -lt 4; $i++) {
    $style = $i + 1
    $outline = 22 + ($i * 2)
    $fill = $outline + 1
    Copy-Asset $outline "hair/left/bottom_${style}_outline.png"
    Copy-Asset $fill "hair/left/bottom_${style}_fill.png"
}

# Left long pants (bottoms style 1)
for ($frame = 0; $frame -lt 3; $frame++) {
    $f = $frame + 1
    $outline = 30 + ($frame * 2)
    $fill = $outline + 1
    Copy-Asset $outline "bottoms/style_1/left/frame_${f}_outline.png"
    Copy-Asset $fill "bottoms/style_1/left/frame_${f}_fill.png"
}

# Left short pants (bottoms style 2)
for ($frame = 0; $frame -lt 3; $frame++) {
    $f = $frame + 1
    $outline = 36 + ($frame * 2)
    $fill = $outline + 1
    Copy-Asset $outline "bottoms/style_2/left/frame_${f}_outline.png"
    Copy-Asset $fill "bottoms/style_2/left/frame_${f}_fill.png"
}

# Left tops (4 styles) — user order: tunic, crop, t-shirt, long sleeve
for ($style = 0; $style -lt 4; $style++) {
    $styleNum = $style + 1
    $base = 42 + ($style * 6)
    for ($pos = 0; $pos -lt 3; $pos++) {
        $frame = $pos + 1
        $outline = $base + ($pos * 2)
        $fill = $outline + 1
        Copy-Asset $outline "tops/style_${styleNum}/left/frame_${frame}_outline.png"
        Copy-Asset $fill "tops/style_${styleNum}/left/frame_${frame}_fill.png"
    }
}

# --- Right walk base (frames 1-3) ---
Copy-Asset 66 "base/right/frame_1/body_outline.png"
Copy-Asset 67 "base/right/frame_1/eyes_fill.png"
Copy-Asset 68 "base/right/frame_1/shoes_fill.png"
Copy-Asset 69 "base/right/frame_1/base_hair_fill.png"
Copy-Asset 70 "base/right/frame_1/skin_fill.png"
Copy-Asset 71 "base/right/frame_2/body_outline.png"
Copy-Asset 72 "base/right/frame_2/shoes_fill.png"
Copy-Asset 73 "base/right/frame_2/eyes_fill.png"
Copy-Asset 74 "base/right/frame_2/base_hair_fill.png"
Copy-Asset 75 "base/right/frame_2/skin_fill.png"
Copy-Asset 76 "base/right/frame_3/body_outline.png"
Copy-Asset 77 "base/right/frame_3/base_hair_fill.png"
Copy-Asset 78 "base/right/frame_3/eyes_fill.png"
Copy-Asset 79 "base/right/frame_3/shoes_fill.png"
Copy-Asset 80 "base/right/frame_3/skin_fill.png"

# Right hair tops
for ($i = 0; $i -lt 3; $i++) {
    $style = $i + 1
    $outline = 81 + ($i * 2)
    $fill = $outline + 1
    Copy-Asset $outline "hair/right/top_${style}_outline.png"
    Copy-Asset $fill "hair/right/top_${style}_fill.png"
}

# Right hair bottoms
for ($i = 0; $i -lt 4; $i++) {
    $style = $i + 1
    $outline = 87 + ($i * 2)
    $fill = $outline + 1
    Copy-Asset $outline "hair/right/bottom_${style}_outline.png"
    Copy-Asset $fill "hair/right/bottom_${style}_fill.png"
}

# Right long pants
for ($frame = 0; $frame -lt 3; $frame++) {
    $f = $frame + 1
    $outline = 95 + ($frame * 2)
    $fill = $outline + 1
    Copy-Asset $outline "bottoms/style_1/right/frame_${f}_outline.png"
    Copy-Asset $fill "bottoms/style_1/right/frame_${f}_fill.png"
}

# Right short pants
for ($frame = 0; $frame -lt 3; $frame++) {
    $f = $frame + 1
    $outline = 101 + ($frame * 2)
    $fill = $outline + 1
    Copy-Asset $outline "bottoms/style_2/right/frame_${f}_outline.png"
    Copy-Asset $fill "bottoms/style_2/right/frame_${f}_fill.png"
}

# Right tops
for ($style = 0; $style -lt 4; $style++) {
    $styleNum = $style + 1
    $base = 107 + ($style * 6)
    for ($pos = 0; $pos -lt 3; $pos++) {
        $frame = $pos + 1
        $outline = $base + ($pos * 2)
        $fill = $outline + 1
        Copy-Asset $outline "tops/style_${styleNum}/right/frame_${frame}_outline.png"
        Copy-Asset $fill "tops/style_${styleNum}/right/frame_${frame}_fill.png"
    }
}

Write-Output "Side character asset import complete."
