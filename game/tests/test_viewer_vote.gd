extends SceneTree
## Проверяет подсчёт голосов: один на автора, считается последний.

var failures := 0


func _init() -> void:
	var vote := ViewerVote.new()
	vote.open(45.0)
	vote.cast("a", 1)
	vote.cast("a", 2)
	_check(vote.count(1) == 0 and vote.count(2) == 1, "Last vote did not replace the first")
	vote.cast("b", 3)
	vote.cast("c", 3)
	_check(vote.winner() == 3, "Most popular choice did not win")
	vote.cast("d", 4)
	_check(vote.total() == 3, "Unknown choice was not ignored")
	_check(not vote.step(44.0), "Vote did not stay open")
	_check(vote.step(2.0), "Vote did not close on time")
	vote.cast("e", 1)
	_check(vote.count(1) == 0, "Closed vote did not refuse a voice")
	vote.open(45.0)
	_check(vote.winner() == 0, "Empty vote did not have no winner")
	print("Viewer vote failures ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
