class_name BoardModel
extends RefCounted

const COLS := 10
const ROWS := 16
const TARGET := 10

var grid: Array = []    # grid[y][x]，0 表示已消掉的空格
var _ps: Array = []     # 二维前缀和：数字之和
var _pe: Array = []     # 二维前缀和：空格个数

# 前缀和让框选时的求和变成 O(1)，不然手指每拖动一格都要重扫整个矩形


func new_game() -> void:
	grid.clear()
	for y in ROWS:
		var row: Array = []
		for x in COLS:
			row.append(randi_range(1, 9))
		grid.append(row)
	_rebuild_prefix()


func value_at(x: int, y: int) -> int:
	return int(grid[y][x])


func rect_sum(x: int, y: int, w: int, h: int) -> int:
	return int(_ps[y + h][x + w]) - int(_ps[y][x + w]) - int(_ps[y + h][x]) + int(_ps[y][x])


func rect_empties(x: int, y: int, w: int, h: int) -> int:
	return int(_pe[y + h][x + w]) - int(_pe[y][x + w]) - int(_pe[y + h][x]) + int(_pe[y][x])


# 返回 {sum: 框内数字和, real: 实有数字个数, ok: 能否消除}
func rect_info(rect: Rect2i) -> Dictionary:
	var x := rect.position.x
	var y := rect.position.y
	var s := rect_sum(x, y, rect.size.x, rect.size.y)
	var empties := rect_empties(x, y, rect.size.x, rect.size.y)
	var real := rect.size.x * rect.size.y - empties
	return {"sum": s, "real": real, "ok": s == TARGET and real > 0}


# 消掉矩形里的数字，返回消掉的个数；空格不动
func clear_rect(rect: Rect2i) -> int:
	var n := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if int(grid[y][x]) > 0:
				grid[y][x] = 0
				n += 1
	if n > 0:
		_rebuild_prefix()
	return n


# 只重排剩下的数字，空格保持为空
func shuffle_remaining() -> void:
	for y in ROWS:
		for x in COLS:
			if int(grid[y][x]) > 0:
				grid[y][x] = randi_range(1, 9)
	_rebuild_prefix()


# 找面积最小的解，按面积从小到大枚举，找到就返回；无解返回空矩形
func find_solution() -> Rect2i:
	for area in range(2, COLS * ROWS + 1):
		for w in range(1, COLS + 1):
			if area % w != 0:
				continue
			var h := area / w
			if h < 1 or h > ROWS:
				continue
			for y in range(0, ROWS - h + 1):
				for x in range(0, COLS - w + 1):
					if rect_sum(x, y, w, h) == TARGET:
						return Rect2i(x, y, w, h)
	return Rect2i(0, 0, 0, 0)



func _rebuild_prefix() -> void:
	_ps = []
	_pe = []
	for y in ROWS + 1:
		var row_sum: Array = []
		var row_empty: Array = []
		for x in COLS + 1:
			row_sum.append(0)
			row_empty.append(0)
		_ps.append(row_sum)
		_pe.append(row_empty)
	for y in ROWS:
		for x in COLS:
			var v := int(grid[y][x])
			var e := 1 if v <= 0 else 0
			_ps[y + 1][x + 1] = int(_ps[y][x + 1]) + int(_ps[y + 1][x]) - int(_ps[y][x]) + v
			_pe[y + 1][x + 1] = int(_pe[y][x + 1]) + int(_pe[y + 1][x]) - int(_pe[y][x]) + e
