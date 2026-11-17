extends RefCounted
## Diagnostic-only wall spans. No node, autoload, gameplay state, or production claim.

const MODE: String = "timed"
static var enabled: bool = false
static var span_usec: PackedInt64Array = PackedInt64Array()
static var span_calls: PackedInt64Array = PackedInt64Array()
static var counters: PackedInt64Array = PackedInt64Array()
static var radius_calls: PackedInt64Array = PackedInt64Array()


static func configure() -> void:
	span_usec.resize(27)
	span_calls.resize(27)
	counters.resize(21)
	radius_calls.resize(8)
	reset()
	enabled = true


static func reset() -> void:
	span_usec.fill(0)
	span_calls.fill(0)
	counters.fill(0)
	radius_calls.fill(0)


static func stop() -> void:
	enabled = false


static func begin_span() -> int:
	return Time.get_ticks_usec() if enabled else 0


static func end_span(segment: int, actor: int, _started: int) -> void:
	if not enabled:
		return
	var index: int = segment * 3 + actor
	span_usec[index] += Time.get_ticks_usec() - _started
	span_calls[index] += 1


static func count_event(event: int, actor: int, amount: int = 1) -> void:
	if enabled:
		counters[event * 3 + actor] += amount


static func radius_called(source: int) -> void:
	if enabled:
		radius_calls[source] += 1


static func snapshot() -> Dictionary:
	return {"mode": MODE, "span_usec": span_usec.duplicate(),
		"span_calls": span_calls.duplicate(), "counters": counters.duplicate(),
		"radius_calls": radius_calls.duplicate(), "exclusive_wall_spans": true,
		"cpu_busy_time": false, "overhead_subtracted": false}
