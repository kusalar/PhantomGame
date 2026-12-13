class_name HackingPuzzleGenerator
extends RefCounted
## Generates randomized, guaranteed-solvable circuit routing puzzles and evaluates live signal paths.

enum Difficulty { EASY, NORMAL, HARD }
enum TileType { EMPTY, STRAIGHT, CORNER, TEE, CROSS }

const UP := 1
const RIGHT := 2
const DOWN := 4
const LEFT := 8

const DIRS := [
	{"bit": UP, "opp": DOWN, "delta": Vector2i(0, -1)},
	{"bit": RIGHT, "opp": LEFT, "delta": Vector2i(1, 0)},
	{"bit": DOWN, "opp": UP, "delta": Vector2i(0, 1)},
	{"bit": LEFT, "opp": RIGHT, "delta": Vector2i(-1, 0)},
]


static func get_grid_size(difficulty: int) -> int:
	match difficulty:
		Difficulty.EASY: return 4
		Difficulty.HARD: return 6
		_: return 5


static func get_time_limit(difficulty: int) -> float:
	match difficulty:
		Difficulty.EASY: return 45.0
		Difficulty.HARD: return 30.0
		_: return 38.0


static func get_base_mask(tile_type: int) -> int:
	match tile_type:
		TileType.STRAIGHT: return UP | DOWN
		TileType.CORNER: return UP | RIGHT
		TileType.TEE: return UP | RIGHT | DOWN
		TileType.CROSS: return UP | RIGHT | DOWN | LEFT
		_: return 0


static func rotate_mask(mask: int, rotation_steps: int) -> int:
	var steps := posmod(rotation_steps, 4)
	var m := mask
	for _i in range(steps):
		var next_m := 0
		if m & UP: next_m |= RIGHT
		if m & RIGHT: next_m |= DOWN
		if m & DOWN: next_m |= LEFT
		if m & LEFT: next_m |= UP
		m = next_m
	return m


static func generate_puzzle(difficulty: int = Difficulty.NORMAL, seed_val: int = -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_val >= 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var size := get_grid_size(difficulty)
	var source := Vector2i(0, rng.randi_range(0, size - 1))
	var dest := Vector2i(size - 1, rng.randi_range(0, size - 1))

	# Carve a guaranteed simple path from source to dest
	var path: Array[Vector2i] = _carve_path(source, dest, size, rng)

	# Build grid of { "type": TileType, "rot": int }
	var grid: Array = []
	for y in range(size):
		var row: Array = []
		for x in range(size):
			row.append({"type": TileType.EMPTY, "rot": 0})
		grid.append(row)

	# Compute required connection mask for each cell on the carved path
	for i in range(path.size()):
		var pos := path[i]
		var req_mask := 0
		if i == 0:
			req_mask |= LEFT # Source external feed
		else:
			req_mask |= _dir_bit(pos, path[i - 1])

		if i == path.size() - 1:
			req_mask |= RIGHT # Destination external output
		else:
			req_mask |= _dir_bit(pos, path[i + 1])

		var chosen := _choose_tile_for_mask(req_mask, rng)
		grid[pos.y][pos.x] = chosen

	# Fill remaining non-path cells with plausible decoy circuits
	var decoy_types := [TileType.STRAIGHT, TileType.CORNER, TileType.TEE]
	for y in range(size):
		for x in range(size):
			if grid[y][x]["type"] == TileType.EMPTY:
				var t: int = decoy_types[rng.randi_range(0, decoy_types.size() - 1)]
				grid[y][x] = {"type": t, "rot": rng.randi_range(0, 3)}

	# Scramble rotations on the path
	for pos in path:
		var cell: Dictionary = grid[pos.y][pos.x]
		if cell["type"] != TileType.CROSS:
			cell["rot"] = rng.randi_range(0, 3)

	# Ensure the puzzle does not start already solved
	var eval := evaluate_connections(grid, size, source, dest)
	if eval["solved"]:
		for pos in path:
			var cell: Dictionary = grid[pos.y][pos.x]
			if cell["type"] != TileType.CROSS:
				cell["rot"] = (int(cell["rot"]) + 1) % 4
				break

	return {
		"size": size,
		"source": source,
		"dest": dest,
		"grid": grid,
		"difficulty": difficulty,
		"time_limit": get_time_limit(difficulty),
	}


static func evaluate_connections(grid: Array, size: int, source: Vector2i, dest: Vector2i) -> Dictionary:
	var powered := {}
	var queue: Array[Vector2i] = []

	var start_mask := get_tile_mask(grid[source.y][source.x])
	if (start_mask & LEFT) != 0:
		powered[source] = true
		queue.append(source)

	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		var cur_mask := get_tile_mask(grid[cur.y][cur.x])
		for d in DIRS:
			if (cur_mask & int(d["bit"])) == 0:
				continue
			var nxt: Vector2i = cur + d["delta"]
			if nxt.x < 0 or nxt.x >= size or nxt.y < 0 or nxt.y >= size:
				continue
			if powered.has(nxt):
				continue
			var nxt_mask := get_tile_mask(grid[nxt.y][nxt.x])
			if (nxt_mask & int(d["opp"])) != 0:
				powered[nxt] = true
				queue.append(nxt)

	var solved := false
	if powered.has(dest):
		var dest_mask := get_tile_mask(grid[dest.y][dest.x])
		if (dest_mask & RIGHT) != 0:
			solved = true

	return {"powered": powered, "solved": solved}


static func get_tile_mask(cell: Dictionary) -> int:
	return rotate_mask(get_base_mask(int(cell["type"])), int(cell["rot"]))


static func _carve_path(source: Vector2i, dest: Vector2i, size: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var visited := {}
	var path: Array[Vector2i] = [source]
	visited[source] = true
	_dfs_path(source, dest, size, visited, path, rng)
	return path


static func _dfs_path(cur: Vector2i, dest: Vector2i, size: int, visited: Dictionary, path: Array[Vector2i], rng: RandomNumberGenerator) -> bool:
	if cur == dest:
		return true

	var dirs := DIRS.duplicate()
	# Shuffle with slight bias toward destination (+X)
	for i in range(dirs.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = dirs[i]
		dirs[i] = dirs[j]
		dirs[j] = tmp

	for d in dirs:
		var nxt: Vector2i = cur + d["delta"]
		if nxt.x < 0 or nxt.x >= size or nxt.y < 0 or nxt.y >= size:
			continue
		if visited.has(nxt):
			continue
		visited[nxt] = true
		path.append(nxt)
		if _dfs_path(nxt, dest, size, visited, path, rng):
			return true
		path.pop_back()
	return false


static func _dir_bit(from_pos: Vector2i, to_pos: Vector2i) -> int:
	var diff := to_pos - from_pos
	for d in DIRS:
		if d["delta"] == diff:
			return int(d["bit"])
	return 0


static func _choose_tile_for_mask(req_mask: int, rng: RandomNumberGenerator) -> Dictionary:
	# Find a TileType + rotation that satisfies req_mask
	var candidates := [TileType.STRAIGHT, TileType.CORNER, TileType.TEE, TileType.CROSS]
	for t in candidates:
		for r in range(4):
			var m := rotate_mask(get_base_mask(t), r)
			if (m & req_mask) == req_mask:
				# Occasionally upgrade STRAIGHT/CORNER to TEE for extra branches
				if (t == TileType.STRAIGHT or t == TileType.CORNER) and rng.randf() < 0.25:
					continue
				return {"type": t, "rot": r}
	return {"type": TileType.CROSS, "rot": 0}
