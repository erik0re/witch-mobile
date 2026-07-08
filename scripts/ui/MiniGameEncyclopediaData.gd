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
					"title": "Skip turn",
					"body": (
						"Use Skip to end your turn without matching when no good move is available. "
						+ "The forest still advances while you run."
					),
				},
				{
					"title": "The wolf",
					"body": (
						"A wolf enters the chase after several turns and closes the gap each round. "
						+ "Keep matching to stay ahead — if it catches you, the run ends."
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
