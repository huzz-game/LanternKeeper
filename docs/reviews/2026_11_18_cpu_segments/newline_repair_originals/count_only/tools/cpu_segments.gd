extends RefCounted
## Analysis only: elapsed wall time includes scheduling and instrumentation overhead.
static var enabled: bool = false
static var timed: bool = true
static var usec: PackedInt64Array = PackedInt64Array()
static var calls: PackedInt64Array = PackedInt64Array()


static func configure(with_clock: bool) -> void:
	timed = with_clock
	usec.resize(28)
	calls.resize(28)
	reset()
	enabled = true


static func reset() -> void:
	usec.fill(0)
	calls.fill(0)


static func stop() -> void:
	enabled = false


static func begin() -> int:
	return Time.get_ticks_usec() if enabled and timed else 0


static func finish(segment: int, started: int) -> void:
	if enabled:
		if timed:
			usec[segment] += Time.get_ticks_usec() - started
		calls[segment] += 1
