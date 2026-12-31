extends RefCounted
## Fast internal search board and alpha-beta engine for the offline AI.
##
## ChessGame (src/chess/chess_game.gd) is the authoritative rules engine, but it
## stores the board as nested String arrays and copies the whole board on every
## push_move(), which limits a search to a few thousand nodes per second. This
## engine keeps its own 10x12 mailbox in PackedInt32Arrays with true incremental
## make/unmake, Zobrist hashing and incrementally updated PeSTO evaluation, so
## the same time budget searches far deeper. The chosen move is always mapped
## back onto a Dictionary from ChessGame.legal_moves() by the caller.
##
## Every instance owns all of its state (tables, transposition table, Zobrist
## keys and their private RandomNumberGenerator), so separate instances can run
## on separate WorkerThreadPool tasks at the same time.

const MATE := 100000
const MATE_BOUND := MATE - 1000
const INF := 1000000
const MAX_PLY := 64
## Deepest the recursion may go. Every GDScript call frame lives on the native
## stack of a worker thread, and Android gives those threads far less stack
## than a desktop: a 60-ply line (deep check extensions plus quiescence)
## overflowed it and killed the app during long hint searches.
const PLY_LIMIT := 30
const STACK_SIZE := 1024

const EMPTY := 0
const OFF := 16
const PAWN := 1
const KNIGHT := 2
const BISHOP := 3
const ROOK := 4
const QUEEN := 5
const KING := 6
const BLACK_BIT := 8

const FLAG_EP := 1
const FLAG_CASTLE := 2
const FLAG_DOUBLE := 4

const TT_BITS := 17
const TT_SIZE := 1 << TT_BITS
const TT_MASK := TT_SIZE - 1
const TT_EXACT := 0
const TT_LOWER := 1
const TT_UPPER := 2

const KNIGHT_DIRS: Array[int] = [-21, -19, -12, -8, 8, 12, 19, 21]
const KING_DIRS: Array[int] = [-11, -10, -9, -1, 1, 9, 10, 11]
const BISHOP_DIRS: Array[int] = [-11, -9, 9, 11]
const ROOK_DIRS: Array[int] = [-10, -1, 1, 10]

const MG_VALUE: Array[int] = [0, 82, 337, 365, 477, 1025, 0]
const EG_VALUE: Array[int] = [0, 94, 281, 297, 512, 936, 0]
const PHASE_INC: Array[int] = [0, 0, 1, 1, 2, 4, 0]
const ORDER_VALUE: Array[int] = [0, 100, 320, 330, 500, 900, 20000]
const PIECE_CHARS := " PNBRQK  pnbrqk"

# PeSTO piece-square tables (Rofchade / CPW), laid out a8..h8 first, i.e. the
# same orientation as ChessGame.board[y][x] for White. Black mirrors vertically.
const MG_PAWN: Array[int] = [
	0, 0, 0, 0, 0, 0, 0, 0,
	98, 134, 61, 95, 68, 126, 34, -11,
	-6, 7, 26, 31, 65, 56, 25, -20,
	-14, 13, 6, 21, 23, 12, 17, -23,
	-27, -2, -5, 12, 17, 6, 10, -25,
	-26, -4, -4, -10, 3, 3, 33, -12,
	-35, -1, -20, -23, -15, 24, 38, -22,
	0, 0, 0, 0, 0, 0, 0, 0]
const EG_PAWN: Array[int] = [
	0, 0, 0, 0, 0, 0, 0, 0,
	178, 173, 158, 134, 147, 132, 165, 187,
	94, 100, 85, 67, 56, 53, 82, 84,
	32, 24, 13, 5, -2, 4, 17, 17,
	13, 9, -3, -7, -7, -8, 3, -1,
	4, 7, -6, 1, 0, -5, -1, -8,
	13, 8, 8, 10, 13, 0, 2, -7,
	0, 0, 0, 0, 0, 0, 0, 0]
const MG_KNIGHT: Array[int] = [
	-167, -89, -34, -49, 61, -97, -15, -107,
	-73, -41, 72, 36, 23, 62, 7, -17,
	-47, 60, 37, 65, 84, 129, 73, 44,
	-9, 17, 19, 53, 37, 69, 18, 22,
	-13, 4, 16, 13, 28, 19, 21, -8,
	-23, -9, 12, 10, 19, 17, 25, -16,
	-29, -53, -12, -3, -1, 18, -14, -19,
	-105, -21, -58, -33, -17, -28, -19, -23]
const EG_KNIGHT: Array[int] = [
	-58, -38, -13, -28, -31, -27, -63, -99,
	-25, -8, -25, -2, -9, -25, -24, -52,
	-24, -20, 10, 9, -1, -9, -19, -41,
	-17, 3, 22, 22, 22, 11, 8, -18,
	-18, -6, 16, 25, 16, 17, 4, -18,
	-23, -3, -1, 15, 10, -3, -20, -22,
	-42, -20, -10, -5, -2, -20, -23, -44,
	-29, -51, -23, -15, -22, -18, -50, -64]
const MG_BISHOP: Array[int] = [
	-29, 4, -82, -37, -25, -42, 7, -8,
	-26, 16, -18, -13, 30, 59, 18, -47,
	-16, 37, 43, 40, 35, 50, 37, -2,
	-4, 5, 19, 50, 37, 37, 7, -2,
	-6, 13, 13, 26, 34, 12, 10, 4,
	0, 15, 15, 15, 14, 27, 18, 10,
	4, 15, 16, 0, 7, 21, 33, 1,
	-33, -3, -14, -21, -13, -12, -39, -21]
const EG_BISHOP: Array[int] = [
	-14, -21, -11, -8, -7, -9, -17, -24,
	-8, -4, 7, -12, -3, -13, -4, -14,
	2, -8, 0, -1, -2, 6, 0, 4,
	-3, 9, 12, 9, 14, 10, 3, 2,
	-6, 3, 13, 19, 7, 10, -3, -9,
	-12, -3, 8, 10, 13, 3, -7, -15,
	-14, -18, -7, -1, 4, -9, -15, -27,
	-23, -9, -23, -5, -9, -16, -5, -17]
const MG_ROOK: Array[int] = [
	32, 42, 32, 51, 63, 9, 31, 43,
	27, 32, 58, 62, 80, 67, 26, 44,
	-5, 19, 26, 36, 17, 45, 61, 16,
	-24, -11, 7, 26, 24, 35, -8, -20,
	-36, -26, -12, -1, 9, -7, 6, -23,
	-45, -25, -16, -17, 3, 0, -5, -33,
	-44, -16, -20, -9, -1, 11, -6, -71,
	-19, -13, 1, 17, 16, 7, -37, -26]
const EG_ROOK: Array[int] = [
	13, 10, 18, 15, 12, 12, 8, 5,
	11, 13, 13, 11, -3, 3, 8, 3,
	7, 7, 7, 5, 4, -3, -5, -3,
	4, 3, 13, 1, 2, 1, -1, 2,
	3, 5, 8, 4, -5, -6, -8, -11,
	-4, 0, -5, -1, -7, -12, -8, -16,
	-6, -6, 0, 2, -9, -9, -11, -3,
	-9, 2, 3, -1, -5, -13, 4, -20]
const MG_QUEEN: Array[int] = [
	-28, 0, 29, 12, 59, 44, 43, 45,
	-24, -39, -5, 1, -16, 57, 28, 54,
	-13, -17, 7, 8, 29, 56, 47, 57,
	-27, -27, -16, -16, -1, 17, -2, 1,
	-9, -26, -9, -10, -2, -4, 3, -3,
	-14, 2, -11, -2, -5, 2, 14, 5,
	-35, -8, 11, 2, 8, 15, -3, 1,
	-1, -18, -9, 10, -15, -25, -31, -50]
const EG_QUEEN: Array[int] = [
	-9, 22, 22, 27, 27, 19, 10, 20,
	-17, 20, 32, 41, 58, 25, 30, 0,
	-20, 6, 9, 49, 47, 35, 19, 9,
	3, 22, 24, 45, 57, 40, 57, 36,
	-18, 28, 19, 47, 31, 34, 39, 23,
	-16, -27, 15, 6, 9, 17, 10, 5,
	-22, -23, -30, -16, -16, -23, -36, -32,
	-33, -28, -22, -43, -5, -32, -20, -41]
const MG_KING: Array[int] = [
	-65, 23, 16, -15, -56, -34, 2, 13,
	29, -1, -20, -7, -8, -4, -38, -29,
	-9, 24, 2, -16, -20, 6, 22, -22,
	-17, -20, -12, -27, -30, -25, -14, -36,
	-49, -1, -27, -39, -46, -44, -33, -51,
	-14, -14, -22, -46, -44, -30, -15, -27,
	1, 7, -8, -64, -43, -16, 9, 8,
	-15, 36, 12, -54, 8, -28, 24, 14]
const EG_KING: Array[int] = [
	-74, -35, -18, -18, -11, 15, 4, -17,
	-12, 17, 14, 17, 17, 38, 23, 11,
	10, 17, 23, 15, 20, 45, 44, 13,
	-8, 22, 24, 27, 26, 33, 26, 3,
	-18, -4, 21, 24, 27, 23, 9, -11,
	-19, -3, 11, 21, 23, 16, 7, -9,
	-27, -11, 4, 13, 14, 4, -5, -17,
	-53, -34, -21, -11, -28, -14, -24, -43]

# --- position state -------------------------------------------------------
var board := PackedInt32Array()
var side := 0
var castle := 0
var ep := 0
var halfmove := 0
var king_sq := PackedInt32Array([0, 0])
var hash := 0
var mg := 0
var eg := 0
var phase := 0
var counts := PackedInt32Array()
var hply := 0

var st_cap := PackedInt32Array()
var st_castle := PackedInt32Array()
var st_ep := PackedInt32Array()
var st_half := PackedInt32Array()
var st_mg := PackedInt32Array()
var st_eg := PackedInt32Array()
var st_phase := PackedInt32Array()
var st_hash := PackedInt64Array()
## Keys of real-game positions before the root (oldest first), limited to the
## root's halfmove-clock window, and the same keys as a set for a quick filter.
var game_keys := PackedInt64Array()
var game_key_set := {}

# --- tables -----------------------------------------------------------------
var pst_mg := PackedInt32Array()
var pst_eg := PackedInt32Array()
var z_piece := PackedInt64Array()
var z_castle := PackedInt64Array()
var z_ep := PackedInt64Array()
var z_side := 0
var castle_mask := PackedInt32Array()

var tt_key := PackedInt64Array()
var tt_move := PackedInt32Array()
var tt_score := PackedInt32Array()
var tt_info := PackedInt32Array()

var killers := PackedInt32Array()
var history := PackedInt32Array()

# --- search control -----------------------------------------------------
var nodes := 0
var stop := false
var deadline_usec := 0
var completed_depth := 0


func _init() -> void:
	board.resize(120)
	counts.resize(16)
	st_cap.resize(STACK_SIZE)
	st_castle.resize(STACK_SIZE)
	st_ep.resize(STACK_SIZE)
	st_half.resize(STACK_SIZE)
	st_mg.resize(STACK_SIZE)
	st_eg.resize(STACK_SIZE)
	st_phase.resize(STACK_SIZE)
	st_hash.resize(STACK_SIZE)
	pst_mg.resize(16 * 120)
	pst_eg.resize(16 * 120)
	z_piece.resize(16 * 120)
	z_castle.resize(16)
	z_ep.resize(120)
	castle_mask.resize(120)
	castle_mask.fill(15)
	castle_mask[91] = 15 & ~2
	castle_mask[98] = 15 & ~1
	castle_mask[95] = 15 & ~3
	castle_mask[21] = 15 & ~8
	castle_mask[28] = 15 & ~4
	castle_mask[25] = 15 & ~12
	tt_key.resize(TT_SIZE)
	tt_move.resize(TT_SIZE)
	tt_score.resize(TT_SIZE)
	tt_info.resize(TT_SIZE)
	killers.resize(MAX_PLY * 2 + 4)
	history.resize(16 * 120)
	_build_tables()


func _build_tables() -> void:
	var mg_tables := [[], MG_PAWN, MG_KNIGHT, MG_BISHOP, MG_ROOK, MG_QUEEN, MG_KING]
	var eg_tables := [[], EG_PAWN, EG_KNIGHT, EG_BISHOP, EG_ROOK, EG_QUEEN, EG_KING]
	for kind in range(1, 7):
		var mg_table: Array = mg_tables[kind]
		var eg_table: Array = eg_tables[kind]
		for y in 8:
			for x in 8:
				var sq := 21 + y * 10 + x
				var white_index := y * 8 + x
				var black_index := (7 - y) * 8 + x
				pst_mg[kind * 120 + sq] = MG_VALUE[kind] + int(mg_table[white_index])
				pst_eg[kind * 120 + sq] = EG_VALUE[kind] + int(eg_table[white_index])
				pst_mg[(kind | BLACK_BIT) * 120 + sq] = -(MG_VALUE[kind] + int(mg_table[black_index]))
				pst_eg[(kind | BLACK_BIT) * 120 + sq] = -(EG_VALUE[kind] + int(eg_table[black_index]))
	# Fixed seed: hashes only have to be consistent inside one instance.
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5EED_C0DE
	for index in z_piece.size():
		z_piece[index] = _rand64(rng)
	for index in z_castle.size():
		z_castle[index] = _rand64(rng)
	for index in z_ep.size():
		z_ep[index] = _rand64(rng)
	z_side = _rand64(rng)


static func _rand64(rng: RandomNumberGenerator) -> int:
	return (int(rng.randi()) << 32) ^ int(rng.randi()) ^ (int(rng.randi()) << 16)


# --- setup ---------------------------------------------------------------

func load_fen(fen: String) -> bool:
	var fields := fen.strip_edges().split(" ", false)
	if fields.size() < 4:
		return false
	board.fill(OFF)
	counts.fill(0)
	mg = 0
	eg = 0
	phase = 0
	var ranks := fields[0].split("/")
	if ranks.size() != 8:
		return false
	for y in 8:
		var x := 0
		for character in ranks[y]:
			if character.is_valid_int():
				for unused in int(character):
					if x < 8:
						board[21 + y * 10 + x] = EMPTY
					x += 1
			else:
				var code := PIECE_CHARS.find(character)
				if code <= 0 or x >= 8:
					return false
				var sq := 21 + y * 10 + x
				board[sq] = code
				counts[code] += 1
				mg += pst_mg[code * 120 + sq]
				eg += pst_eg[code * 120 + sq]
				phase += PHASE_INC[code & 7]
				if code == KING:
					king_sq[0] = sq
				elif code == (KING | BLACK_BIT):
					king_sq[1] = sq
				x += 1
		if x != 8:
			return false
	side = 0 if fields[1] == "w" else 1
	castle = 0
	if fields[2].contains("K"): castle |= 1
	if fields[2].contains("Q"): castle |= 2
	if fields[2].contains("k"): castle |= 4
	if fields[2].contains("q"): castle |= 8
	ep = 0
	if fields[3] != "-" and fields[3].length() == 2:
		var file := "abcdefgh".find(fields[3][0])
		var rank := int(fields[3][1])
		if file >= 0 and rank >= 1 and rank <= 8:
			ep = 21 + (8 - rank) * 10 + file
	halfmove = int(fields[4]) if fields.size() > 4 and fields[4].is_valid_int() else 0
	hply = 0
	hash = _compute_hash()
	st_hash[0] = hash
	game_keys = PackedInt64Array()
	game_key_set = {}
	return counts[KING] == 1 and counts[KING | BLACK_BIT] == 1


## Loads the root position plus the real game's earlier positions (FEN strings,
## oldest first, not including the root) so the search treats returning to any
## of them as a repetition draw. Only the positions inside the root's
## halfmove-clock window are kept: anything before the last capture or pawn
## move can never occur again. Invalid history entries are skipped.
func load_fen_with_history(fen: String, history_fens: Array) -> bool:
	var keys := PackedInt64Array()
	for entry in history_fens:
		if typeof(entry) != TYPE_STRING or not load_fen(str(entry)):
			keys.append(0) # keep ply distances intact; 0 never matches a real key
			continue
		keys.append(hash)
	if not load_fen(fen):
		return false
	var window := mini(halfmove, keys.size())
	var kept := keys.slice(keys.size() - window) if window > 0 else PackedInt64Array()
	var key_set := {}
	for key in kept:
		if key != 0:
			key_set[key] = true
	game_keys = kept
	game_key_set = key_set
	return true


func _compute_hash() -> int:
	var h := 0
	for sq in range(21, 99):
		var piece := board[sq]
		if piece != EMPTY and piece != OFF:
			h ^= z_piece[piece * 120 + sq]
	h ^= z_castle[castle]
	if ep != 0:
		h ^= z_ep[ep]
	if side == 1:
		h ^= z_side
	return h


# --- move helpers ------------------------------------------------------------

static func move_from(move: int) -> int:
	return move & 127


static func move_to(move: int) -> int:
	return (move >> 7) & 127


static func move_promo(move: int) -> int:
	return (move >> 14) & 7


static func square_to_vec(sq: int) -> Vector2i:
	return Vector2i((sq - 21) % 10, (sq - 21) / 10)


func is_attacked(sq: int, by: int) -> bool:
	var b := board
	if by == 0:
		if b[sq + 9] == PAWN or b[sq + 11] == PAWN:
			return true
	else:
		if b[sq - 9] == (PAWN | BLACK_BIT) or b[sq - 11] == (PAWN | BLACK_BIT):
			return true
	var col := by << 3
	var knight := KNIGHT | col
	if b[sq - 21] == knight or b[sq - 19] == knight or b[sq - 12] == knight or b[sq - 8] == knight \
			or b[sq + 8] == knight or b[sq + 12] == knight or b[sq + 19] == knight or b[sq + 21] == knight:
		return true
	var king := KING | col
	if b[sq - 11] == king or b[sq - 10] == king or b[sq - 9] == king or b[sq - 1] == king \
			or b[sq + 1] == king or b[sq + 9] == king or b[sq + 10] == king or b[sq + 11] == king:
		return true
	var bishop := BISHOP | col
	var rook := ROOK | col
	var queen := QUEEN | col
	for d in BISHOP_DIRS:
		var t := sq + d
		var p := b[t]
		while p == EMPTY:
			t += d
			p = b[t]
		if p == bishop or p == queen:
			return true
	for d in ROOK_DIRS:
		var t := sq + d
		var p := b[t]
		while p == EMPTY:
			t += d
			p = b[t]
		if p == rook or p == queen:
			return true
	return false


func in_check() -> bool:
	return is_attacked(king_sq[side], side ^ 1)


## Pseudo-legal moves. captures_only keeps captures and queen promotions.
func generate(captures_only: bool) -> PackedInt32Array:
	var moves := PackedInt32Array()
	var b := board
	var us := side
	for sq in range(21, 99):
		var p := b[sq]
		if p == EMPTY or p == OFF or (p >> 3) != us:
			continue
		var kind := p & 7
		if kind == PAWN:
			var dir := -10 if us == 0 else 10
			var one := sq + dir
			var promo_rank := (one < 29) if us == 0 else (one > 90)
			if b[one] == EMPTY:
				if promo_rank:
					moves.append(sq | (one << 7) | (QUEEN << 14))
					if not captures_only:
						moves.append(sq | (one << 7) | (ROOK << 14))
						moves.append(sq | (one << 7) | (BISHOP << 14))
						moves.append(sq | (one << 7) | (KNIGHT << 14))
				elif not captures_only:
					moves.append(sq | (one << 7))
					var start := (sq > 80) if us == 0 else (sq < 39)
					if start and b[one + dir] == EMPTY:
						moves.append(sq | ((one + dir) << 7) | (FLAG_DOUBLE << 17))
			for cd in [dir - 1, dir + 1]:
				var t: int = sq + cd
				var tp := b[t]
				if tp != EMPTY and tp != OFF and (tp >> 3) != us:
					if promo_rank:
						moves.append(sq | (t << 7) | (QUEEN << 14))
						if not captures_only:
							moves.append(sq | (t << 7) | (ROOK << 14))
							moves.append(sq | (t << 7) | (BISHOP << 14))
							moves.append(sq | (t << 7) | (KNIGHT << 14))
					else:
						moves.append(sq | (t << 7))
				elif tp == EMPTY and t == ep and ep != 0:
					moves.append(sq | (t << 7) | (FLAG_EP << 17))
		elif kind == KNIGHT or kind == KING:
			var dirs: Array[int] = KNIGHT_DIRS if kind == KNIGHT else KING_DIRS
			for d in dirs:
				var t := sq + d
				var tp := b[t]
				if tp == EMPTY:
					if not captures_only:
						moves.append(sq | (t << 7))
				elif tp != OFF and (tp >> 3) != us:
					moves.append(sq | (t << 7))
			if kind == KING and not captures_only:
				_add_castles(moves, sq)
		else:
			var dirs: Array[int] = BISHOP_DIRS if kind == BISHOP else (ROOK_DIRS if kind == ROOK else KING_DIRS)
			for d in dirs:
				var t := sq + d
				var tp := b[t]
				while tp == EMPTY:
					if not captures_only:
						moves.append(sq | (t << 7))
					t += d
					tp = b[t]
				if tp != OFF and (tp >> 3) != us:
					moves.append(sq | (t << 7))
	return moves


func _add_castles(moves: PackedInt32Array, sq: int) -> void:
	var b := board
	if side == 0:
		if sq != 95 or is_attacked(95, 1):
			return
		if (castle & 1) and b[98] == ROOK and b[96] == EMPTY and b[97] == EMPTY \
				and not is_attacked(96, 1) and not is_attacked(97, 1):
			moves.append(95 | (97 << 7) | (FLAG_CASTLE << 17))
		if (castle & 2) and b[91] == ROOK and b[92] == EMPTY and b[93] == EMPTY and b[94] == EMPTY \
				and not is_attacked(94, 1) and not is_attacked(93, 1):
			moves.append(95 | (93 << 7) | (FLAG_CASTLE << 17))
	else:
		if sq != 25 or is_attacked(25, 0):
			return
		if (castle & 4) and b[28] == (ROOK | BLACK_BIT) and b[26] == EMPTY and b[27] == EMPTY \
				and not is_attacked(26, 0) and not is_attacked(27, 0):
			moves.append(25 | (27 << 7) | (FLAG_CASTLE << 17))
		if (castle & 8) and b[21] == (ROOK | BLACK_BIT) and b[22] == EMPTY and b[23] == EMPTY and b[24] == EMPTY \
				and not is_attacked(24, 0) and not is_attacked(23, 0):
			moves.append(25 | (23 << 7) | (FLAG_CASTLE << 17))


## Plays a pseudo-legal move. Returns false (with the move already undone) when
## it would leave the mover's king in check.
func make_move(move: int) -> bool:
	var from := move & 127
	var to := (move >> 7) & 127
	var promo := (move >> 14) & 7
	var flags := move >> 17
	var b := board
	var piece := b[from]
	var cap := b[to]
	st_cap[hply] = cap
	st_castle[hply] = castle
	st_ep[hply] = ep
	st_half[hply] = halfmove
	st_mg[hply] = mg
	st_eg[hply] = eg
	st_phase[hply] = phase
	var h := hash
	h ^= z_piece[piece * 120 + from]
	mg -= pst_mg[piece * 120 + from]
	eg -= pst_eg[piece * 120 + from]
	b[from] = EMPTY
	if cap != EMPTY:
		h ^= z_piece[cap * 120 + to]
		mg -= pst_mg[cap * 120 + to]
		eg -= pst_eg[cap * 120 + to]
		phase -= PHASE_INC[cap & 7]
		counts[cap] -= 1
	if flags & FLAG_EP:
		var cap_sq := to + (10 if side == 0 else -10)
		var pawn := b[cap_sq]
		st_cap[hply] = pawn
		h ^= z_piece[pawn * 120 + cap_sq]
		mg -= pst_mg[pawn * 120 + cap_sq]
		eg -= pst_eg[pawn * 120 + cap_sq]
		counts[pawn] -= 1
		b[cap_sq] = EMPTY
	var placed := piece
	if promo != 0:
		placed = promo | (side << 3)
		counts[piece] -= 1
		counts[placed] += 1
		phase += PHASE_INC[promo]
	b[to] = placed
	h ^= z_piece[placed * 120 + to]
	mg += pst_mg[placed * 120 + to]
	eg += pst_eg[placed * 120 + to]
	if flags & FLAG_CASTLE:
		var rook_from := from + 3 if to > from else from - 4
		var rook_to := from + 1 if to > from else from - 1
		var rook := b[rook_from]
		b[rook_from] = EMPTY
		b[rook_to] = rook
		h ^= z_piece[rook * 120 + rook_from] ^ z_piece[rook * 120 + rook_to]
		mg += pst_mg[rook * 120 + rook_to] - pst_mg[rook * 120 + rook_from]
		eg += pst_eg[rook * 120 + rook_to] - pst_eg[rook * 120 + rook_from]
	if (piece & 7) == KING:
		king_sq[side] = to
	var new_castle := castle & castle_mask[from] & castle_mask[to]
	if new_castle != castle:
		h ^= z_castle[castle] ^ z_castle[new_castle]
		castle = new_castle
	if ep != 0:
		h ^= z_ep[ep]
	ep = 0
	if flags & FLAG_DOUBLE:
		ep = (from + to) >> 1
		h ^= z_ep[ep]
	halfmove = 0 if (piece & 7) == PAWN or cap != EMPTY else halfmove + 1
	side ^= 1
	h ^= z_side
	hash = h
	hply += 1
	st_hash[hply] = h
	if is_attacked(king_sq[side ^ 1], side):
		unmake_move(move)
		return false
	return true


func unmake_move(move: int) -> void:
	hply -= 1
	side ^= 1
	var from := move & 127
	var to := (move >> 7) & 127
	var promo := (move >> 14) & 7
	var flags := move >> 17
	var b := board
	var placed := b[to]
	var piece := placed
	if promo != 0:
		piece = PAWN | (side << 3)
		counts[placed] -= 1
		counts[piece] += 1
	b[from] = piece
	var cap := st_cap[hply]
	if flags & FLAG_EP:
		b[to] = EMPTY
		b[to + (10 if side == 0 else -10)] = cap
		counts[cap] += 1
	else:
		b[to] = cap
		if cap != EMPTY:
			counts[cap] += 1
	if flags & FLAG_CASTLE:
		var rook_from := from + 3 if to > from else from - 4
		var rook_to := from + 1 if to > from else from - 1
		b[rook_from] = b[rook_to]
		b[rook_to] = EMPTY
	if (piece & 7) == KING:
		king_sq[side] = from
	castle = st_castle[hply]
	ep = st_ep[hply]
	halfmove = st_half[hply]
	mg = st_mg[hply]
	eg = st_eg[hply]
	phase = st_phase[hply]
	hash = st_hash[hply]


func make_null() -> void:
	st_ep[hply] = ep
	st_half[hply] = halfmove
	var h := hash
	if ep != 0:
		h ^= z_ep[ep]
	ep = 0
	halfmove = 0 # repetition detection must not look across a null move
	side ^= 1
	h ^= z_side
	hash = h
	hply += 1
	st_hash[hply] = h


func unmake_null() -> void:
	hply -= 1
	side ^= 1
	ep = st_ep[hply]
	halfmove = st_half[hply]
	hash = st_hash[hply]


func legal_moves() -> PackedInt32Array:
	var legal := PackedInt32Array()
	for move in generate(false):
		if make_move(move):
			unmake_move(move)
			legal.append(move)
	return legal


func perft(depth: int) -> int:
	if depth == 0:
		return 1
	var total := 0
	for move in generate(false):
		if make_move(move):
			total += perft(depth - 1)
			unmake_move(move)
	return total


# --- evaluation -----------------------------------------------------------

func _is_insufficient() -> bool:
	if counts[PAWN] != 0 or counts[PAWN | BLACK_BIT] != 0:
		return false
	if counts[ROOK] + counts[QUEEN] + counts[ROOK | BLACK_BIT] + counts[QUEEN | BLACK_BIT] != 0:
		return false
	var white_minors := counts[KNIGHT] + counts[BISHOP]
	var black_minors := counts[KNIGHT | BLACK_BIT] + counts[BISHOP | BLACK_BIT]
	return white_minors <= 1 and black_minors <= 1


func _non_pawn_material(color: int) -> int:
	var c := color << 3
	return counts[KNIGHT | c] * 320 + counts[BISHOP | c] * 330 + counts[ROOK | c] * 500 + counts[QUEEN | c] * 900


static func _center_distance(sq: int) -> int:
	var x := (sq - 21) % 10
	var y := (sq - 21) / 10
	return maxi(3 - x, x - 4) + maxi(3 - y, y - 4)


static func _king_distance(a: int, b: int) -> int:
	var ax := (a - 21) % 10
	var ay := (a - 21) / 10
	var bx := (b - 21) % 10
	var by := (b - 21) / 10
	return absi(ax - bx) + absi(ay - by)


## Static evaluation in centipawns from the side to move's point of view.
func evaluate() -> int:
	if _is_insufficient():
		return 0
	var ph := mini(phase, 24)
	var score := (mg * ph + eg * (24 - ph)) / 24
	if counts[BISHOP] >= 2:
		score += 30
	if counts[BISHOP | BLACK_BIT] >= 2:
		score -= 30
	if ph <= 8 and absi(score) > 250:
		# Mop-up: drive the losing king to the edge and bring ours closer, so
		# won endgames such as K+Q v K actually get converted.
		var winner := 0 if score > 0 else 1
		var loser_king := king_sq[winner ^ 1]
		var bonus := 10 * _center_distance(loser_king) + 4 * (14 - _king_distance(king_sq[0], king_sq[1]))
		score += bonus if winner == 0 else -bonus
	# A side without pawns needs a clear material edge to win.
	var stronger := 0 if score > 0 else 1
	if counts[PAWN | (stronger << 3)] == 0:
		var edge := _non_pawn_material(stronger) - _non_pawn_material(stronger ^ 1)
		if edge < 400:
			score /= 4
	score = score if side == 0 else -score
	return score + 10


# --- search --------------------------------------------------------------

## True when the current node repeats a position since the last irreversible
## move: an earlier node on the search path (root included), or a real-game
## position before the root. One repetition already scores as a draw, the usual
## engine practice; a position that occurred twice in the game is therefore
## covered too. Null moves reset the halfmove clock, so no repetition is ever
## matched across one.
func _is_repetition() -> bool:
	var stop_at := maxi(0, hply - halfmove)
	var i := hply - 2
	while i >= stop_at:
		if st_hash[i] == hash:
			return true
		i -= 2
	# Plies of reversible play reaching back before the root.
	var back := halfmove - hply
	if back <= 0 or game_key_set.is_empty() or not game_key_set.has(hash):
		return false
	var size := game_keys.size()
	# game_keys[size - k] is k plies before the root; the side to move matches
	# only when k + hply is even.
	var k := 2 - (hply & 1)
	var last := mini(back, size)
	while k <= last:
		if game_keys[size - k] == hash:
			return true
		k += 2
	return false


func _check_time() -> void:
	if Time.get_ticks_usec() >= deadline_usec:
		stop = true


func _score_moves(moves: PackedInt32Array, tt_best: int, ply: int) -> PackedInt32Array:
	var scores := PackedInt32Array()
	scores.resize(moves.size())
	var k1 := killers[ply * 2]
	var k2 := killers[ply * 2 + 1]
	var b := board
	for i in moves.size():
		var m := moves[i]
		if m == tt_best:
			scores[i] = 4_000_000
			continue
		var from := m & 127
		var to := (m >> 7) & 127
		var promo := (m >> 14) & 7
		var cap := b[to]
		if (m >> 17) & FLAG_EP:
			cap = PAWN
		if cap != EMPTY or promo == QUEEN:
			scores[i] = 2_000_000 + ORDER_VALUE[cap & 7] * 16 - (b[from] & 7) + (9000 if promo == QUEEN else 0)
		elif promo != 0:
			scores[i] = -1_000_000 # under-promotions last
		elif m == k1:
			scores[i] = 1_500_000
		elif m == k2:
			scores[i] = 1_400_000
		else:
			scores[i] = history[b[from] * 120 + to]
	return scores


static func _pick(moves: PackedInt32Array, scores: PackedInt32Array, start: int) -> void:
	var best := start
	var best_score := scores[start]
	for j in range(start + 1, moves.size()):
		if scores[j] > best_score:
			best_score = scores[j]
			best = j
	if best != start:
		var m := moves[start]
		moves[start] = moves[best]
		moves[best] = m
		var s := scores[start]
		scores[start] = scores[best]
		scores[best] = s


func quiesce(alpha: int, beta: int, ply: int) -> int:
	nodes += 1
	if (nodes & 511) == 0:
		_check_time()
	if stop:
		return 0
	var stand := evaluate()
	if ply >= PLY_LIMIT or stand >= beta:
		return stand
	if stand > alpha:
		alpha = stand
	var moves := generate(true)
	var scores := _score_moves(moves, 0, ply)
	var b := board
	for i in moves.size():
		_pick(moves, scores, i)
		var m := moves[i]
		var to := (m >> 7) & 127
		var promo := (m >> 14) & 7
		if promo == 0:
			var victim := b[to] & 7
			if (m >> 17) & FLAG_EP:
				victim = PAWN
			# Delta pruning: even winning this piece cannot lift alpha.
			if stand + ORDER_VALUE[victim] + 200 < alpha and phase > 6:
				continue
		if not make_move(m):
			continue
		var score := -quiesce(-beta, -alpha, ply + 1)
		unmake_move(m)
		if stop:
			return 0
		if score > alpha:
			if score >= beta:
				return score
			alpha = score
	return alpha


func negamax(depth: int, alpha: int, beta: int, ply: int, can_null: bool) -> int:
	nodes += 1
	if (nodes & 511) == 0:
		_check_time()
	if stop:
		return 0
	if halfmove >= 100 or _is_repetition() or _is_insufficient():
		return 0
	if ply >= PLY_LIMIT:
		return evaluate()
	# Mate distance pruning.
	alpha = maxi(alpha, -MATE + ply)
	beta = mini(beta, MATE - ply - 1)
	if alpha >= beta:
		return alpha
	var checked := in_check()
	if checked:
		depth += 1
	if depth <= 0:
		return quiesce(alpha, beta, ply)
	var pv_node := beta - alpha > 1

	var index := hash & TT_MASK
	var tt_best := 0
	if tt_key[index] == hash:
		tt_best = tt_move[index]
		var info := tt_info[index]
		if not pv_node and (info >> 2) >= depth:
			var tt_val := tt_score[index]
			if tt_val >= MATE_BOUND:
				tt_val -= ply
			elif tt_val <= -MATE_BOUND:
				tt_val += ply
			var flag := info & 3
			if flag == TT_EXACT or (flag == TT_LOWER and tt_val >= beta) or (flag == TT_UPPER and tt_val <= alpha):
				return tt_val

	var static_eval := -INF
	if not checked and not pv_node:
		static_eval = evaluate()
		# Reverse futility pruning.
		if depth <= 3 and static_eval - 120 * depth >= beta and absi(beta) < MATE_BOUND:
			return static_eval
		# Null-move pruning.
		if can_null and depth >= 3 and static_eval >= beta and _non_pawn_material(side) > 0:
			var reduction := 2 + depth / 4
			make_null()
			var null_score := -negamax(depth - 1 - reduction, -beta, -beta + 1, ply + 1, false)
			unmake_null()
			if stop:
				return 0
			if null_score >= beta:
				return beta if null_score >= MATE_BOUND else null_score

	var futile := false
	if not checked and not pv_node and depth <= 2:
		if static_eval == -INF:
			static_eval = evaluate()
		futile = static_eval + 100 + 150 * depth <= alpha

	var moves := generate(false)
	var scores := _score_moves(moves, tt_best, ply)
	var best := -INF
	var best_move := 0
	var legal := 0
	var original_alpha := alpha
	var b := board
	for i in moves.size():
		_pick(moves, scores, i)
		var m := moves[i]
		var to := (m >> 7) & 127
		var is_quiet := b[to] == EMPTY and ((m >> 14) & 7) == 0 and ((m >> 17) & FLAG_EP) == 0
		var mover := b[m & 127]
		if not make_move(m):
			continue
		legal += 1
		if futile and is_quiet and legal > 1 and not is_attacked(king_sq[side], side ^ 1):
			unmake_move(m)
			continue
		var score: int
		if legal == 1:
			score = -negamax(depth - 1, -beta, -alpha, ply + 1, true)
		else:
			var reduction := 0
			if depth >= 3 and legal > 3 and is_quiet and not checked and not is_attacked(king_sq[side], side ^ 1):
				reduction = 1
				if legal > 8 and depth >= 5:
					reduction = 2
				if pv_node:
					reduction -= 1
			score = -negamax(depth - 1 - reduction, -alpha - 1, -alpha, ply + 1, true)
			if score > alpha and reduction > 0:
				score = -negamax(depth - 1, -alpha - 1, -alpha, ply + 1, true)
			if score > alpha and score < beta:
				score = -negamax(depth - 1, -beta, -alpha, ply + 1, true)
		unmake_move(m)
		if stop:
			return 0
		if score > best:
			best = score
			best_move = m
			if score > alpha:
				alpha = score
				if score >= beta:
					if is_quiet:
						if killers[ply * 2] != m:
							killers[ply * 2 + 1] = killers[ply * 2]
							killers[ply * 2] = m
						var hidx := mover * 120 + to
						history[hidx] = mini(history[hidx] + depth * depth, 1_000_000)
					break
	if legal == 0:
		return -MATE + ply if checked else 0

	var flag := TT_EXACT
	if best >= beta:
		flag = TT_LOWER
	elif best <= original_alpha:
		flag = TT_UPPER
	var stored := best
	if stored >= MATE_BOUND:
		stored += ply
	elif stored <= -MATE_BOUND:
		stored -= ply
	tt_key[index] = hash
	tt_move[index] = best_move
	tt_score[index] = stored
	tt_info[index] = (depth << 2) | flag
	return best


## Iterative deepening from the loaded position. Returns
## {"move": int (0 if none), "score": int (side to move), "depth": int, "nodes": int}.
func search(time_ms: int, max_depth: int = 20) -> Dictionary:
	var start := Time.get_ticks_usec()
	deadline_usec = start + time_ms * 1000
	var soft_usec := start + time_ms * 1000 * 45 / 100
	stop = false
	nodes = 0
	completed_depth = 0
	killers.fill(0)
	history.fill(0)
	var root_moves := legal_moves()
	if root_moves.is_empty():
		return {"move": 0, "score": (-MATE if in_check() else 0), "depth": 0, "nodes": 0}
	var root_scores := PackedInt32Array()
	root_scores.resize(root_moves.size())
	# Initial order: captures by MVV-LVA first.
	var initial := _score_moves(root_moves, 0, 0)
	for i in root_moves.size():
		_pick(root_moves, initial, i)
	var best_move := root_moves[0]
	var best_score := -INF
	for depth in range(1, max_depth + 1):
		var alpha := -INF
		var beta := INF
		var iter_best := 0
		var iter_score := -INF
		for i in root_moves.size():
			var m := root_moves[i]
			make_move(m)
			var score: int
			if i == 0:
				score = -negamax(depth - 1, -beta, -alpha, 1, true)
			else:
				score = -negamax(depth - 1, -alpha - 1, -alpha, 1, true)
				if score > alpha and not stop:
					score = -negamax(depth - 1, -beta, -alpha, 1, true)
			unmake_move(m)
			if stop:
				break
			root_scores[i] = score
			if score > iter_score:
				iter_score = score
				iter_best = m
				if score > alpha:
					alpha = score
		if stop:
			# A partial iteration is still usable once the previous best move
			# (searched first) has been fully re-evaluated.
			if iter_best != 0:
				best_move = iter_best
				best_score = iter_score
			break
		best_move = iter_best
		best_score = iter_score
		completed_depth = depth
		# Re-order: best first, the rest by their latest scores.
		var order_scores := root_scores.duplicate()
		for i in root_moves.size():
			if root_moves[i] == best_move:
				order_scores[i] = INF
		for i in root_moves.size():
			_pick(root_moves, order_scores, i)
		root_scores = order_scores
		if root_moves.size() == 1 and depth >= 4:
			break
		if absi(best_score) >= MATE_BOUND and MATE - absi(best_score) <= depth:
			break
		if Time.get_ticks_usec() >= soft_usec:
			break
	return {"move": best_move, "score": best_score, "depth": completed_depth, "nodes": nodes}


## Scores every legal root move with a shallow search (used by the easy level).
func root_move_scores(depth: int, time_ms: int) -> Dictionary:
	deadline_usec = Time.get_ticks_usec() + time_ms * 1000
	stop = false
	nodes = 0
	var moves := legal_moves()
	var scored_moves := PackedInt32Array()
	var scores := PackedInt32Array()
	for m in moves:
		make_move(m)
		var score := -negamax(depth - 1, -INF, INF, 1, false) if depth > 1 else -quiesce(-INF, INF, 1)
		unmake_move(m)
		if stop:
			break # moves past the deadline get no (meaningless) score
		scored_moves.append(m)
		scores.append(score)
	return {"moves": scored_moves, "scores": scores}
