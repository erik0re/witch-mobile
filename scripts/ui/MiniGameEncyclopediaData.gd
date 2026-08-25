class_name MiniGameEncyclopediaData
extends RefCounted


static func entries_for_theme(theme_id: String) -> Array[Dictionary]:
	match theme_id:
		"spell":
			return [
				{
					"title": "Casting spells",
					"body": (
						"Link adjacent tiles (including diagonals) in chains of three or more. "
						+ "Each level follows its own step pattern — check the hint if you forget."
					),
				},
				{
					"title": "Gold tiles",
					"body": (
						"Gold tiles multiply the score of a chain when they are included. "
						+ "More gold in one cast means a bigger multiplier."
					),
				},
				{
					"title": "Cursed tiles",
					"body": (
						"Cursed tiles (*) spread to the tile below after each cast. "
						+ "In endless mode, survive as long as you can before the curse reaches the bottom."
					),
				},
			]
		"lava":
			return [
				{
					"title": "Matching gems",
					"body": (
						"Swap adjacent gems to make lines of three or more. "
						+ "Matches open a drain so lava can escape."
					),
				},
				{
					"title": "Lava and drains",
					"body": (
						"Each move pours more lava into the pit. "
						+ "Clear a column to drain it, then descend to the next chamber."
					),
				},
				{
					"title": "Endless descent",
					"body": (
						"In endless mode there is no final floor — keep draining and dropping "
						+ "deeper for the best run you can manage."
					),
				},
			]
		"wolf":
			return [
				{
					"title": "Marching forward",
					"body": (
						"Match signs to march right along the path. "
						+ "Each tile you cross adds distance and score."
					),
				},
				{
					"title": "Walk forward / Punch",
					"body": (
						"When the path ahead is clear, Walk forward ends your turn and you march. "
						+ "If you're blocked, the button flips to Punch so you can break a gem instead."
					),
				},
				{
					"title": "The wolf",
					"body": (
						"A wolf enters the chase after several turns and closes the gap each round. "
						+ "Keep matching to stay ahead — if it catches you, the run ends."
					),
				},
				{
					"title": "Potions",
					"body": (
						"Clear a 4+/5-in-a-row, a T, or a cascade multiplier to leave a potion "
						+ "on a popped tile. Tap a potion to spend your turn and clear its pattern. "
						+ "2x awards 1 potion, 3x awards 2, and so on."
					),
				},
				{
					"title": "Potion colors",
					"body": (
						"Purple: clears the potion and the 8 tiles around it.\n"
						+ "Blue: clears the potion and 5 tiles to its right.\n"
						+ "Tea: clears 5 tiles in its column (2 up and 2 down).\n"
						+ "Black: clears 2 tiles up, down, left, and right (a plus).\n"
						+ "Pink: clears 2 tiles on each diagonal (an X)."
					),
				},
			]
		"potion_pipes":
			return [
				{
					"title": "Turning pipes",
					"body": (
						"Tap a fitting to rotate it clockwise. "
						+ "You only need an open path from a vat to a bottle — leaks are fine."
					),
				},
				{
					"title": "Mixing colors",
					"body": (
						"Red, yellow, and blue vats sit along the top. "
						+ "Connected fittings take that vat’s color. Mix two primaries for orange, "
						+ "purple, or green; mix all three for pink. Vats themselves never change."
					),
				},
				{
					"title": "Scoring",
					"body": (
						"Each pipe in a pour is +1, or +2 if the juice matches the bottle. "
						+ "Berries are +10, gold fruit +25, apple cores −10. "
						+ "Using every fitting on the board adds a +50 bonus."
					),
				},
				{
					"title": "Levels",
					"body": (
						"Feed one bottle to advance. Early rounds ask for a single primary. "
						+ "Two-color mixes start at round 6, a second bottle at 11, pink at 16, "
						+ "and three bottles from 21 on."
					),
				},
			]
		"broom":
			return [
				{
					"title": "Flying",
					"body": (
						"Tap to flap and rise. Release to glide down. "
						+ "Thread between obstacles without touching them."
					),
				},
				{
					"title": "Delivery runs",
					"body": (
						"Goal mode: pass enough obstacles to reach the cottage door at the end of the route."
					),
				},
				{
					"title": "Endless flight",
					"body": (
						"Endless mode keeps spawning obstacles ahead. "
						+ "Fly as far as you can and chase a new best distance."
					),
				},
			]
		_:
			return [
				{
					"title": "Mini games",
					"body": "Pick a challenge from the world map to learn its rules in play.",
				},
			]
