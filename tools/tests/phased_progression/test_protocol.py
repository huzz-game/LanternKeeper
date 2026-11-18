"""Offline boundary and hostile-stream tests; no Godot and no real saves."""
import json
import math
import unittest

from protocol import GAMEPLAY_USEC, Limits, LineStream, PHASE_PREFIX, PROTOCOL, Watchdog


def phase(event: str, **extra) -> str:
    return PHASE_PREFIX + json.dumps(dict(protocol=PROTOCOL, attempt_id="attempt_1",
                                          event=event, engine_usec=1_000_000, **extra))


def ready(watchdog: Watchdog, now: float = 10.0, elapsed: int = 0) -> None:
    watchdog.line(phase("ready", game_started_usec=1_000_000 - elapsed,
                        gameplay_limit_usec=GAMEPLAY_USEC), now)


def finish(watchdog: Watchdog, now: float = 100.0, duration: int = 90_000_000,
           reason: str = "victory", completed: bool = True) -> None:
    record = dict(protocol=PROTOCOL, attempt_id="attempt_1", event="finished",
                  engine_usec=watchdog.game_started_usec + duration,
                  reason=reason, completed=completed)
    watchdog.line(PHASE_PREFIX + json.dumps(record), now)


def result(watchdog: Watchdog, now: float = 101.0, reason: str = "victory",
           completed: bool = True) -> None:
    watchdog.line("PROGRESSION_RESULT " + json.dumps(dict(reason=reason, completed=completed,
                                                         victory=reason == "victory")), now)


class ProtocolTests(unittest.TestCase):
    def setUp(self):
        self.w = Watchdog("attempt_1", 0.0)

    def test_three_clocks_start_independently(self):
        ready(self.w, 59.0)
        self.assertEqual(self.w.deadline, 200.0)
        finish(self.w, 198.0, GAMEPLAY_USEC)
        self.assertEqual(self.w.deadline, 228.0)
        result(self.w, 200.0)
        self.w.exited(0, 227.9)
        self.assertTrue(self.w.summary()["technical_ok"])
        self.assertFalse(self.w.summary()["progression_validated"])

    def test_startup_exact_boundary_rejected(self):
        ready(self.w, 60.0)
        self.assertEqual(self.w.failure, "startup_timeout")

    def test_ready_subtracts_already_consumed_game_time(self):
        ready(self.w, elapsed=500_000)
        self.assertEqual(self.w.deadline, 150.5)

    def test_gameplay_exact_host_boundary_rejected(self):
        ready(self.w)
        finish(self.w, 151.0)
        self.assertEqual(self.w.failure, "gameplay_timeout")

    def test_shutdown_boundary_rejected(self):
        ready(self.w)
        finish(self.w)
        result(self.w)
        self.w.exited(0, 130.0)
        self.assertEqual(self.w.failure, "shutdown_timeout")

    def test_engine_exact_140_is_allowed(self):
        ready(self.w)
        finish(self.w, 150.0, GAMEPLAY_USEC)
        result(self.w, 150.1)
        self.w.exited(0, 150.2)
        self.assertTrue(self.w.summary()["technical_ok"])

    def test_delivery_grace_cannot_extend_gameplay(self):
        ready(self.w)
        finish(self.w, 150.5, GAMEPLAY_USEC + 1)
        result(self.w, 150.6)
        self.w.exited(0, 150.7)
        self.assertEqual(self.w.failure, "gameplay_budget_exceeded")
        self.assertTrue(self.w.report["victory"])

    def test_natural_defeat_is_technical_success_not_victory(self):
        ready(self.w)
        finish(self.w, reason="defeat")
        result(self.w, reason="defeat")
        self.w.exited(0, 102.0)
        self.assertTrue(self.w.summary()["technical_ok"])
        self.assertFalse(self.w.report["victory"])

    def test_driver_failure_is_not_a_completed_run(self):
        ready(self.w)
        finish(self.w, reason="simulation_limit", completed=False)
        result(self.w, reason="simulation_limit", completed=False)
        self.w.exited(0, 102.0)
        self.assertEqual(self.w.failure, "driver_failure: simulation_limit")

    def test_no_heartbeat_can_extend_deadline(self):
        ready(self.w)
        self.w.line('NIGHT_PLAYTEST_EVENT {"event":"progress"}', 150.9)
        self.w.tick(151.0)
        self.assertEqual(self.w.failure, "gameplay_timeout")

    def test_ready_cannot_reset_clock(self):
        ready(self.w)
        ready(self.w, 11.0)
        self.assertIn("duplicate ready", self.w.failure)

    def test_out_of_order_finish(self):
        self.w.line(phase("finished", reason="victory", completed=True), 1.0)
        self.assertIn("Unexpected finish", self.w.failure)

    def test_result_before_finish(self):
        ready(self.w)
        result(self.w)
        self.assertIn("Unexpected or duplicate result", self.w.failure)

    def test_duplicate_result(self):
        ready(self.w)
        finish(self.w)
        result(self.w)
        result(self.w, 102.0)
        self.assertIn("duplicate result", self.w.failure)

    def test_mismatching_result(self):
        ready(self.w)
        finish(self.w)
        result(self.w, reason="defeat")
        self.assertIn("disagrees", self.w.failure)

    def test_exit_without_result(self):
        ready(self.w)
        finish(self.w)
        self.w.exited(0, 101.0)
        self.assertEqual(self.w.failure, "exit_without_complete_protocol")

    def test_nonzero_exit(self):
        ready(self.w)
        finish(self.w)
        result(self.w)
        self.w.exited(3, 102.0)
        self.assertEqual(self.w.failure, "nonzero_exit")

    def test_shutdown_hang_even_after_result(self):
        ready(self.w)
        finish(self.w)
        result(self.w)
        self.w.tick(130.0)
        self.assertEqual(self.w.failure, "shutdown_timeout")

    def test_foreign_attempt(self):
        line = phase("ready", game_started_usec=1, gameplay_limit_usec=GAMEPLAY_USEC)
        self.w.line(line.replace("attempt_1", "attempt_2"), 1.0)
        self.assertIn("attempt ID", self.w.failure)

    def test_malformed_records(self):
        for wire in ('[]', '{', '{"event":NaN}', '{"event":1,"event":2}'):
            with self.subTest(wire=wire):
                w = Watchdog("attempt_1", 0)
                w.line(PHASE_PREFIX + wire, 1)
                self.assertTrue(w.failure.startswith("protocol_error:"))

    def test_bool_or_float_timestamp_is_rejected(self):
        for value in (True, 1.0, -1, None):
            with self.subTest(value=value):
                w = Watchdog("attempt_1", 0)
                record = dict(protocol=PROTOCOL, attempt_id="attempt_1", event="ready",
                              engine_usec=value, game_started_usec=0,
                              gameplay_limit_usec=GAMEPLAY_USEC)
                w.line(PHASE_PREFIX + json.dumps(record), 1)
                self.assertIn("integer", w.failure)

    def test_reversed_engine_clock(self):
        ready(self.w)
        finish(self.w, duration=-1)
        self.assertIn("reversed engine clock", self.w.failure)

    def test_clock_and_limits_validation(self):
        for value in (float("nan"), float("inf"), 0, -1, True):
            with self.subTest(value=value), self.assertRaises(ValueError):
                Limits(startup=value)
        for now in (float("nan"), -1.0):
            w = Watchdog("attempt_1", 0)
            w.tick(now)
            self.assertEqual(w.failure, "host_clock_invalid")

    def test_failed_attempt_is_terminal(self):
        self.w.tick(60)
        ready(self.w, 61)
        self.w.exited(0, 62)
        self.assertEqual(self.w.failure, "startup_timeout")

    def test_partial_utf8_lines_are_reassembled(self):
        stream = LineStream(self.w)
        data = ("引擎输出\n" + phase("ready", game_started_usec=1_000_000,
                                  gameplay_limit_usec=GAMEPLAY_USEC) + "\r\n").encode()
        for byte in data:
            stream.feed(bytes([byte]), 1)
        stream.end()
        self.assertEqual(self.w.phase, "gameplay")

    def test_final_partial_record_is_failure(self):
        stream = LineStream(self.w)
        stream.feed(b'LK_PHASE {', 1)
        stream.end()
        self.assertEqual(self.w.failure, "unterminated_output_line")

    def test_long_line_is_bounded(self):
        stream = LineStream(self.w, max_line=10)
        stream.feed(b"01234567890", 1)
        self.assertEqual(self.w.failure, "output_line_too_large")

    def test_invalid_utf8_is_failure(self):
        LineStream(self.w).feed(b"\xff\n", 1)
        self.assertEqual(self.w.failure, "invalid_output_utf8")


if __name__ == "__main__":
    unittest.main()
