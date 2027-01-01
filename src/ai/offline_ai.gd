class_name OfflineChessAI
extends RefCounted
## Fully-offline chess AI.
##
## The search itself lives in search_engine.gd: iterative-deepening negamax
## with alpha-beta/PVS, a transposition table, MVV-LVA capture ordering,
## killer and history heuristics, null-move pruning, late-move reductions,
## quiescence search on captures and promotions, PeSTO middlegame/endgame
## piece-square tables with phase blending, mate-distance scoring and
## repetition / fifty-move awareness. This file picks the budget per difficulty
## and maps the engine's answer back onto a ChessGame.legal_moves() Dictionary.
##
## choose_move() runs on a WorkerThreadPool task, so it must never touch Godot's
## global random helpers (randf/pick_random/shuffle are not thread-safe). Each
## call therefore owns a private RandomNumberGenerator and its own engine.

const ChessGame = preload("res://src/chess/chess_game.gd")
const SearchEngine = preload("res://src/ai/search_engine.gd")
const INF := 1_000_000
const MATE_SCORE := 100_000
const VALUES := {"p": 100, "n": 320, "b": 330, "r": 500, "q": 900, "k": 20_000}

## Time budget (ms) and depth cap per difficulty.
const LEVELS := {
	"medium": {"time_ms": 600, "max_depth": 4},
	"hard": {"time_ms": 1500, "max_depth": 60},
	"professional": {"time_ms": 3000, "max_depth": 60},
}
const HINT_TIME_MS := 1200
## Easy level: chance of a plain blunder (random legal move), and the size of
## the random noise added to each move's shallow score.
const EASY_BLUNDER_CHANCE := 0.12
const EASY_NOISE := 160


## history_fens: optional FENs of the real game's earlier positions (oldest
## first, not including `fen`), so the search can see repetition draws.
static func choose_move(fen: String, difficulty: String, history_fens: Array = []) -> Dictionary:
	var game: ChessGame = ChessGame.new()
	if not game.load_fen(fen) or not game.is_valid_position():
		return {}
	var moves: Array[Dictionary] = game.legal_moves()
	if moves.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if difficulty != "easy":
		var book_move := _opening_book_move(game, moves, rng)
		if not book_move.is_empty():
			return book_move
	if moves.size() == 1:
		return moves[0]
	var engine = SearchEngine.new()
	if not engine.load_fen_with_history(fen, history_fens):
		return moves[0]
	if difficulty == "easy":
		return _easy_move(engine, moves, rng)
	var level: Dictionary = LEVELS.get(difficulty, LEVELS["medium"])
	var result: Dictionary = engine.search(int(level.time_ms), int(level.max_depth))
	var chosen := _to_game_move(int(result.move), moves)
	return chosen if not chosen.is_empty() else moves[0]


## Best move for the side to move at a strong level, for the Hint button.
## Returns {} when the position is invalid or the game is over. history_fens is
## the same optional earlier-positions list as in choose_move().
static func suggest_move(fen: String, history_fens: Array = []) -> Dictionary:
	var game: ChessGame = ChessGame.new()
	if not game.load_fen(fen) or not game.is_valid_position():
		return {}
	var moves: Array[Dictionary] = game.legal_moves()
	if moves.is_empty():
		return {}
	if moves.size() == 1:
		return moves[0]
	var engine = SearchEngine.new()
	if not engine.load_fen_with_history(fen, history_fens):
		return moves[0]
	var result: Dictionary = engine.search(HINT_TIME_MS)
	var chosen := _to_game_move(int(result.move), moves)
	return chosen if not chosen.is_empty() else moves[0]


## Score of the position in centipawns from White's point of view. Forced mates
## are reported as +/-(100000 - plies to mate); a finished game reports the
## mate or draw directly. Returns 0 for an invalid FEN. history_fens is the
## same optional earlier-positions list as in choose_move().
static func evaluate_position(fen: String, time_ms: int = 300, history_fens: Array = []) -> int:
	var game: ChessGame = ChessGame.new()
	if not game.load_fen(fen) or not game.is_valid_position():
		return 0
	var white_sign := 1 if game.turn == ChessGame.WHITE else -1
	if game.legal_moves().is_empty():
		return -MATE_SCORE * white_sign if game.is_in_check(game.turn) else 0
	var engine = SearchEngine.new()
	if not engine.load_fen_with_history(fen, history_fens):
		return 0
	var result: Dictionary = engine.search(maxi(time_ms, 10))
	return int(result.score) * white_sign


static func _to_game_move(engine_move: int, moves: Array[Dictionary]) -> Dictionary:
	if engine_move == 0:
		return {}
	var from := SearchEngine.square_to_vec(SearchEngine.move_from(engine_move))
	var to := SearchEngine.square_to_vec(SearchEngine.move_to(engine_move))
	var promo := SearchEngine.move_promo(engine_move)
	var promo_letter := "" if promo == 0 else " PNBRQK"[promo]
	for move in moves:
		if move.from == from and move.to == to:
			if promo == 0 or str(move.get("promotion", "")).to_upper() == promo_letter:
				return move
	return {}


static func _opening_book_move(game, moves: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	if game.fullmove_number != 1 or game.halfmove_clock != 0:
		return {}
	var candidates: Array[Array] = []
	if game.turn == ChessGame.WHITE:
		candidates = [[Vector2i(4, 6), Vector2i(4, 4)], [Vector2i(3, 6), Vector2i(3, 4)], [Vector2i(6, 7), Vector2i(5, 5)], [Vector2i(2, 6), Vector2i(2, 4)]]
	else:
		candidates = [[Vector2i(4, 1), Vector2i(4, 3)], [Vector2i(2, 1), Vector2i(2, 3)], [Vector2i(6, 0), Vector2i(5, 2)]]
	# Fisher-Yates with the private generator: Array.shuffle() would reach for
	# Godot's global RNG, which is not safe to touch from a worker thread.
	for index in range(candidates.size() - 1, 0, -1):
		var swap := rng.randi_range(0, index)
		var swapped = candidates[index]
		candidates[index] = candidates[swap]
		candidates[swap] = swapped
	for candidate in candidates:
		for move in moves:
			if move.from == candidate[0] and move.to == candidate[1]:
				return move
	return {}


## A weak but not random player: every move gets a one-ply score with a
## capture search, plus noise, and now and then it simply blunders.
static func _easy_move(engine, moves: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() < EASY_BLUNDER_CHANCE:
		return moves[rng.randi_range(0, moves.size() - 1)]
	var scored: Dictionary = engine.root_move_scores(1, 800)
	var engine_moves: PackedInt32Array = scored.moves
	var scores: PackedInt32Array = scored.scores
	var best_index := -1
	var best_value := -INF
	for i in engine_moves.size():
		var value := scores[i] + rng.randi_range(0, EASY_NOISE)
		if value > best_value:
			best_value = value
			best_index = i
	if best_index < 0:
		return moves[rng.randi_range(0, moves.size() - 1)]
	var chosen := _to_game_move(engine_moves[best_index], moves)
	return chosen if not chosen.is_empty() else moves[rng.randi_range(0, moves.size() - 1)]
