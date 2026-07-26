"""Cut rectangular pale border from cloud hill texture, keep scalloped silhouette."""
from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image

SRC = Path(r"assets/witchy_wings/cloud_hill_texture.png")
DST = Path(r"assets/witchy_wings/cloud_hill_texture_noborder.png")

# Corner/edge pale fill vs cloud body; tune if needed.
COLOR_DIST = 38.0
# Also treat near-white as fill when connected from edges.
NEAR_WHITE = 236
# Soften cut: any remaining 1px white fringe on opaque edge.
FRINGE_LUMA = 245


def luma(r: int, g: int, b: int) -> float:
	return 0.299 * r + 0.587 * g + 0.114 * b


def dist(c1: tuple[int, int, int], c2: tuple[int, int, int]) -> float:
	return ((c1[0] - c2[0]) ** 2 + (c1[1] - c2[1]) ** 2 + (c1[2] - c2[2]) ** 2) ** 0.5


def sample_bg(img: Image.Image) -> tuple[int, int, int]:
	px = img.load()
	w, h = img.size
	samples: list[tuple[int, int, int]] = []
	for x, y in (
		(0, 0),
		(w - 1, 0),
		(0, h - 1),
		(w - 1, h - 1),
		(w // 2, 0),
		(w // 2, h - 1),
		(2, 2),
		(w - 3, 2),
		(2, h - 3),
		(w - 3, h - 3),
	):
		r, g, b, a = px[x, y]
		if a > 10:
			samples.append((r, g, b))
	# Median-ish average
	rs = sorted(s[0] for s in samples)
	gs = sorted(s[1] for s in samples)
	bs = sorted(s[2] for s in samples)
	m = len(samples) // 2
	return rs[m], gs[m], bs[m]


def is_fill(rgb: tuple[int, int, int], bg: tuple[int, int, int]) -> bool:
	r, g, b = rgb
	if r >= NEAR_WHITE and g >= NEAR_WHITE and b >= NEAR_WHITE:
		return True
	if dist(rgb, bg) <= COLOR_DIST:
		return True
	# Pale lavender-grey cushion (high luma, low chroma)
	L = luma(r, g, b)
	if L >= 225 and max(r, g, b) - min(r, g, b) <= 18:
		return True
	return False


def flood_cut(img: Image.Image) -> Image.Image:
	img = img.convert("RGBA")
	w, h = img.size
	px = img.load()
	bg = sample_bg(img)
	print(f"bg sample RGB={bg} size={w}x{h}")

	visited = [[False] * h for _ in range(w)]
	q: deque[tuple[int, int]] = deque()

	def try_enqueue(x: int, y: int) -> None:
		if x < 0 or y < 0 or x >= w or y >= h or visited[x][y]:
			return
		r, g, b, a = px[x, y]
		if a < 8:
			visited[x][y] = True
			px[x, y] = (r, g, b, 0)
			q.append((x, y))
			return
		if is_fill((r, g, b), bg):
			visited[x][y] = True
			px[x, y] = (r, g, b, 0)
			q.append((x, y))

	for x in range(w):
		try_enqueue(x, 0)
		try_enqueue(x, h - 1)
	for y in range(h):
		try_enqueue(0, y)
		try_enqueue(w - 1, y)

	while q:
		x, y = q.popleft()
		for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
			try_enqueue(nx, ny)

	# Remove bright 1px highlight fringe on the silhouette edge.
	for y in range(h):
		for x in range(w):
			r, g, b, a = px[x, y]
			if a < 8:
				continue
			if luma(r, g, b) < FRINGE_LUMA:
				continue
			# Neighbor transparent?
			edge = False
			for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					edge = True
					break
				if px[nx, ny][3] < 8:
					edge = True
					break
			if edge:
				px[x, y] = (r, g, b, 0)

	# Stats
	opaque = sum(1 for y in range(h) for x in range(w) if px[x, y][3] > 20)
	trans = w * h - opaque
	tops: list[int] = []
	for x in range(w):
		for y in range(h):
			if px[x, y][3] > 20:
				tops.append(y)
				break
	print(f"opaque={opaque} transparent={trans}")
	if tops:
		print(f"top edge y min={min(tops)} max={max(tops)} span={max(tops) - min(tops)}")
	return img


def main() -> None:
	src = Image.open(SRC)
	out = flood_cut(src)
	out.save(DST, "PNG")
	print(f"wrote {DST}")


if __name__ == "__main__":
	main()
