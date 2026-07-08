# Character Creation Asset Manifest (Base Set 1)

Source folder: `character_creation_base1_png`  
Files: `Character_Creation_Base-1.png` … `Character_Creation_Base-79.png`

## Layer types

Most parts use **outline + fill** pairs for runtime recoloring (skin, hair, eyes, clothing).

Walk frames: **1** = step, **2** = neutral, **3** = step (other side).

**Hair rule:** Every hair layer (base, tops, bottoms — front and back) is shared across **all** body positions (1, 2, 3). Only base body, shoes, tops, and bottoms vary per position.

---

## 1–12 — Back-facing base body

| File | Role |
|------|------|
| 1 | Base hair color fill (back, shared across frames 1–3) |
| 2 | Shoes fill — back / front frame 1 |
| 3 | Body outline — back frame 1 |
| 4 | Skin fill — back frame 1 |
| 5 | Shoes fill — back / front frame 2 (neutral) |
| 6 | Skin fill — back frame 2 (neutral) |
| 7 | Base hair fill — back frame 2 (neutral) |
| 8 | Body outline — back frame 2 (neutral) |
| 9 | Skin fill — back frame 3 |
| 10 | Body outline — back frame 3 |
| 11 | Shoes fill — back frame 3 |
| 12 | Base hair fill — back frame 3 |

## 13–18 — Back-facing hair tops (3 styles)

| Files | Role |
|-------|------|
| 13–14 | Hair top 1 — outline + fill (all back frames) |
| 15–16 | Hair top 2 — fill + outline (reversed pair order) |
| 17–18 | Hair top 3 — fill + outline (reversed pair order) |

## 19–26 — Back-facing hair bottoms (4 styles)

Odd file = fill blob, even file = outline lines (shared across all back body positions).

| Files | Role |
|-------|------|
| 19–20 | Hair bottom 1 — fill + outline |
| 21–22 | Hair bottom 2 — fill + outline |
| 23–24 | Hair bottom 3 — fill + outline |
| 25–26 | Hair bottom 4 — fill + outline |

## 27–31 — Front frame 1 base + shared hair

| File | Role |
|------|------|
| 27 | Front frame 1 — body outline → `base/front/frame_1/body_outline.png` |
| 28 | Unknown (skip for now) |
| 29 | Eye color recolor fill → `base/shared/eyes_color_fill.png` |
| 30 | Front frame 1 — skin fill → `base/front/frame_1/skin_fill.png` |
| 31 | Base hair color fill (front, all positions) |

**Shoes rule:** Front frame N uses the matching back shoe asset — frame 1 → file **2**, frame 2 (neutral) → file **5**, frame 3 → file **11**.

## Front frames 2 & 3 — split export

Source folder: `character_creation_base1_png (1)`

| File | Role | Project path |
|------|------|--------------|
| 1 | Front frame 2 — body outline | `base/front/frame_2/body_outline.png` |
| 2 | ~~Front frame 2 shoes~~ — use shared shoes (file 2) | `base/front/frame_2/shoes_fill.png` |
| 3 | Front frame 2 — skin fill | `base/front/frame_2/skin_fill.png` |
| 4 | ~~Front frame 3 shoes~~ — use shared shoes (file 2) | `base/front/frame_3/shoes_fill.png` |
| 5 | Front frame 3 — skin fill | `base/front/frame_3/skin_fill.png` |
| 6 | Front frame 3 — body outline | `base/front/frame_3/body_outline.png` |

Original composites **32** and **33** are superseded by the split files above.

## 34–39 — Front-facing hair tops (3 styles)

Outline + fill each; shared across front frames 1–3.

| Files | Role |
|-------|------|
| 34–35 | Hair top 1 |
| 36–37 | Hair top 2 |
| 38–39 | Hair top 3 |

## 40–47 — Front-facing hair bottoms (4 styles)

| Files | Role |
|-------|------|
| 40–41 | Hair bottom 1 — outline + fill |
| 42–43 | Hair bottom 2 |
| 44–45 | Hair bottom 3 |
| 46–47 | Hair bottom 4 |

## 48–55 — Bottoms / pants (2 styles)

Each walk frame uses **outline + fill** pairs. Style 2 uses one pair for all frames.

| Files | Role |
|-------|------|
| 48–49 | Bottoms 1, frame 1 — outline + fill |
| 50–51 | Bottoms 1, frame 2 |
| 52–53 | Bottoms 1, frame 3 |
| 54–55 | Bottoms 2 — outline + fill (all frames) |

## 56–79 — Tops (4 styles)

Each style = **6 files**: 3 walk frames × (outline + fill).

Main pack physical order:

| Files | Shirt | Frame |
|-------|-------|-------|
| 56–61 | Long tunic (long torso, short sleeve) | 1–3 |
| 62–67 | Long sleeve (regular torso) | 1–3 |
| 68–73 | T-shirt (short sleeve, regular torso) | 1–3 |
| 74–79 | Crop top (short sleeve, short torso) | 1–3 |

User style folders (`tops/style_1` … `style_4`) map to: **tunic, crop, t-shirt, long sleeve**.  
Front/back imports remap physical packs 1,4,3,2 into those folders. Side imports already use 1–4 in user order.

Target naming: `tops/style_N/frame_F_outline.png` / `tops/style_N/frame_F_fill.png`

---

## Base Set 2 — Left & right walk (files 1–130)

Source folder: `character_creation_base1_png (2)`  
Import script: `tools/import_character_side_assets.ps1`

Walk frames: **1** = step, **2** = neutral, **3** = step (other side).  
Side views use **per-frame** base hair, eyes, shoes, skin, and outline (unlike front/back shared base hair).

### Left (1–65)

| Files | Role |
|-------|------|
| 1–5 | Frame 1 — outline, eyes, shoes, base hair, skin |
| 6–10 | Frame 2 — outline, shoes, eyes, base hair, skin |
| 11–15 | Frame 3 — outline, base hair, eyes, shoes, skin |
| 16–21 | Hair tops 1–3 (outline + fill) |
| 22–29 | Hair bottoms 1–4 (outline + fill) |
| 30–35 | Long pants / bottoms 1 (3 frames × outline + fill) |
| 36–41 | Short pants / bottoms 2 |
| 42–47 | Top 1 — long tunic |
| 48–53 | Top 2 — crop top |
| 54–59 | Top 3 — t-shirt |
| 60–65 | Top 4 — long sleeve |

### Right (66–130)

| Files | Role |
|-------|------|
| 66–70 | Frame 1 — outline, eyes, shoes, base hair, skin |
| 71–75 | Frame 2 |
| 76–80 | Frame 3 |
| 81–86 | Hair tops 1–3 |
| 87–94 | Hair bottoms 1–4 |
| 95–106 | Bottoms 1–2 (per frame) |
| 107–130 | Tops 1–4 (per frame) |

Project paths: `base/left|right/frame_N/…`, `hair/left|right/…`, `tops/style_N/left|right/frame_F_…`, `bottoms/style_N/left|right/frame_F_…`

---

## Open questions

1. **File 28** — unknown; skip until identified.
2. **File 1 vs 7/12** — is back base hair (file 1) shared across all back positions, or only frame 1?
3. **Eye static layer** — non-recolor eye parts (may be baked into body outlines?).
