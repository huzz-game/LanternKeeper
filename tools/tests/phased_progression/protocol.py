"""Offline-testable lifecycle watchdog; does not validate or award progression."""
from __future__ import annotations

from dataclasses import dataclass
import json
import math
import re

PROTOCOL = "lantern_phased_watchdog_v1"
PHASE_PREFIX = "LK_PHASE "
RESULT_PREFIX = "PROGRESSION_RESULT "
GAMEPLAY_USEC = 140_000_000


class ProtocolError(RuntimeError):
    pass


@dataclass(frozen=True)
class Limits:
    startup: float = 60.0
    delivery_grace: float = 1.0
    shutdown: float = 30.0

    def __post_init__(self) -> None:
        for value in (self.startup, self.delivery_grace, self.shutdown):
            if isinstance(value, bool) or not math.isfinite(value) or value <= 0:
                raise ValueError("Phase limits must be finite and positive")


def _integer(value: object) -> int:
    if type(value) is not int or value < 0:
        raise ProtocolError("Expected a nonnegative integer engine timestamp")
    return value


def _strict_json(text: str) -> dict:
    def pairs(items: list[tuple[str, object]]) -> dict:
        result = {}
        for key, value in items:
            if key in result:
                raise ProtocolError("Duplicate JSON key")
            result[key] = value
        return result

    def constant(_: str) -> None:
        raise ProtocolError("Non-finite JSON constant")

    try:
        value = json.loads(text, object_pairs_hook=pairs, parse_constant=constant)
    except (ValueError, RecursionError) as exc:
        raise ProtocolError("Malformed protocol JSON") from exc
    if not isinstance(value, dict):
        raise ProtocolError("Protocol record must be an object")
    return value


class Watchdog:
    """Caller supplies monotonically increasing *receipt* times in seconds.

    Deadlines are exclusive: arriving exactly at a host deadline is too late.
    Engine gameplay duration may equal 140 seconds, but may never exceed it.
    Receipt time cannot establish precise cross-process clock synchronization.
    """

    def __init__(self, attempt_id: str, started: float, limits: Limits = Limits()):
        if not re.fullmatch(r"[A-Za-z0-9_-]{1,80}", attempt_id):
            raise ValueError("Unsafe or empty attempt ID")
        if not math.isfinite(started):
            raise ValueError("Invalid host start time")
        self.attempt_id = attempt_id
        self.limits = limits
        self.phase = "startup"
        self.started = self.last_time = started
        self.deadline = started + limits.startup
        self.game_started_usec: int | None = None
        self.ready_usec: int | None = None
        self.finished: dict | None = None
        self.report: dict | None = None
        self.failure: str | None = None
        self.exit_code: int | None = None
        self.timeline: list[dict] = []
        self.gameplay_budget_ok: bool | None = None

    def fail(self, reason: str) -> None:
        if self.phase != "done":
            self.failure = self.failure or reason
            self.phase = "failed"

    def tick(self, now: float) -> None:
        if not math.isfinite(now) or now < self.last_time:
            self.fail("host_clock_invalid")
            return
        self.last_time = now
        if self.phase not in ("done", "failed") and now >= self.deadline:
            self.fail(self.phase + "_timeout")

    def line(self, line: str, now: float) -> None:
        self.tick(now)
        if self.phase in ("failed", "done"):
            return
        try:
            if line.startswith(PHASE_PREFIX):
                self._phase_record(_strict_json(line[len(PHASE_PREFIX):]), now)
            elif line.startswith(RESULT_PREFIX):
                record = _strict_json(line[len(RESULT_PREFIX):])
                if self.phase != "shutdown" or self.report is not None:
                    raise ProtocolError("Unexpected or duplicate result")
                if (record.get("reason") != self.finished["reason"]
                        or type(record.get("completed")) is not bool
                        or record["completed"] != self.finished["completed"]
                        or type(record.get("victory")) is not bool
                        or record["victory"] != (record["reason"] == "victory")):
                    raise ProtocolError("Result disagrees with finish marker")
                self.report = record
                self.timeline.append({"event": "result", "received": now})
            elif line.startswith("LK_PHASE") or line.startswith("PROGRESSION_RESULT"):
                raise ProtocolError("Malformed marker prefix")
        except ProtocolError as exc:
            self.fail("protocol_error: " + str(exc))

    def _phase_record(self, record: dict, now: float) -> None:
        if (record.get("protocol") != PROTOCOL
                or record.get("attempt_id") != self.attempt_id):
            raise ProtocolError("Wrong protocol or attempt ID")
        engine_usec = _integer(record.get("engine_usec"))
        event = record.get("event")
        if event == "ready":
            if self.phase != "startup":
                raise ProtocolError("Unexpected or duplicate ready")
            start = _integer(record.get("game_started_usec"))
            limit = _integer(record.get("gameplay_limit_usec"))
            if limit != GAMEPLAY_USEC or engine_usec < start:
                raise ProtocolError("Invalid gameplay clock or budget")
            elapsed = engine_usec - start
            if elapsed >= GAMEPLAY_USEC:
                raise ProtocolError("Ready arrived after gameplay budget was consumed")
            self.game_started_usec, self.ready_usec = start, engine_usec
            self.phase = "gameplay"
            self.deadline = now + (GAMEPLAY_USEC - elapsed) / 1e6 \
                + self.limits.delivery_grace
        elif event == "finished":
            if self.phase != "gameplay" or engine_usec < self.ready_usec:
                raise ProtocolError("Unexpected finish or reversed engine clock")
            reason, completed = record.get("reason"), record.get("completed")
            if not isinstance(reason, str) or not reason or type(completed) is not bool:
                raise ProtocolError("Invalid finish outcome")
            if completed != (reason in ("victory", "defeat")):
                raise ProtocolError("Completed flag disagrees with natural outcome")
            self.gameplay_budget_ok = engine_usec - self.game_started_usec <= GAMEPLAY_USEC
            self.finished = record
            self.phase = "shutdown"
            self.deadline = now + self.limits.shutdown
        else:
            raise ProtocolError("Unknown phase event")
        self.timeline.append({"event": event, "received": now,
                              "deadline": self.deadline, "record": record})

    def exited(self, code: int, now: float) -> None:
        self.tick(now)
        self.exit_code = code
        if self.phase in ("failed", "done"):
            return
        if code != 0:
            self.fail("nonzero_exit")
        elif self.phase != "shutdown" or self.report is None:
            self.fail("exit_without_complete_protocol")
        elif not self.gameplay_budget_ok:
            self.fail("gameplay_budget_exceeded")
        elif not self.finished["completed"]:
            self.fail("driver_failure: " + self.finished["reason"])
        else:
            self.phase = "done"
        self.timeline.append({"event": "exit", "received": now, "code": code})

    def summary(self) -> dict:
        return {"protocol": PROTOCOL, "attempt_id": self.attempt_id,
                "phase": self.phase, "failure": self.failure, "exit_code": self.exit_code,
                "technical_ok": self.phase == "done", "gameplay_budget_ok": self.gameplay_budget_ok,
                "application_result": self.report, "timeline": self.timeline,
                "progression_validated": False}


class LineStream:
    """Incremental bounded UTF-8 line framing; final partial lines are rejected."""

    def __init__(self, watchdog: Watchdog, max_line: int = 4 * 1024 * 1024):
        self.watchdog = watchdog
        self.max_line = max_line
        self.pending = b""

    def feed(self, chunk: bytes, now: float) -> None:
        self.pending += chunk
        while b"\n" in self.pending:
            raw, self.pending = self.pending.split(b"\n", 1)
            if len(raw) > self.max_line:
                self.watchdog.fail("output_line_too_large")
                return
            try:
                self.watchdog.line(raw.decode("utf-8").rstrip("\r"), now)
            except UnicodeDecodeError:
                self.watchdog.fail("invalid_output_utf8")
                return
        if len(self.pending) > self.max_line:
            self.watchdog.fail("output_line_too_large")

    def end(self) -> None:
        if self.pending:
            self.watchdog.fail("unterminated_output_line")
