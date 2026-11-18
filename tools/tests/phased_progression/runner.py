"""Single-attempt supervisor library. No CLI, ledger mutation, retry or save editing.

The final-freeze chain orchestrator must provide an isolated, imported snapshot and
environment. This library is also exercised with synthetic Python children offline.
"""
from __future__ import annotations

import importlib.util
import os
from pathlib import Path
import subprocess
import time

from protocol import Limits, LineStream, Watchdog

ROOT = Path(__file__).resolve().parents[3]
_spec = importlib.util.spec_from_file_location("phased_release_gate", ROOT / "tools/release_gate.py")
_gate = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_gate)
MAX_OUTPUT = 32 * 1024 * 1024


def run_supervised(command: list[str], cwd: Path, env: dict[str, str], output: Path,
                   attempt_id: str, limits: Limits = Limits()) -> dict:
    """Return technical lifecycle evidence only; never implies an earned chain win.

    A new directory is mandatory. A killed/failed attempt cannot be overwritten.
    stdout/stderr remain distinct original byte streams, including partial output.
    """
    watchdog = Watchdog(attempt_id, time.monotonic(), limits)
    output.mkdir(parents=True, exist_ok=False)
    stream = LineStream(watchdog)
    process = None
    job = None
    cleanup_error = None
    stdout_path, stderr_path = output / "stdout.log", output / "stderr.log"
    child_env = dict(env, LK_PHASE_ATTEMPT_ID=attempt_id)
    try:
        job = _gate.WindowsJob() if os.name == "nt" else None
        with stdout_path.open("wb") as stdout, stderr_path.open("wb") as stderr:
            process = subprocess.Popen(command, cwd=cwd, env=child_env,
                                       stdout=stdout, stderr=stderr,
                                       start_new_session=os.name != "nt",
                                       creationflags=0x00000004 if job is not None else 0)
            if job is not None:
                job.attach_and_resume(process)
            with stdout_path.open("rb") as reader:
                while watchdog.phase not in ("failed", "done"):
                    now = time.monotonic()
                    watchdog.tick(now)
                    if stdout_path.stat().st_size + stderr_path.stat().st_size > MAX_OUTPUT:
                        watchdog.fail("output_limit_exceeded")
                    if watchdog.phase == "failed":
                        break
                    chunk = reader.read(65536)
                    if chunk:
                        stream.feed(chunk, now)
                    code = process.poll()
                    # Drain every remaining complete line before accepting process exit.
                    # Large backlogs remain under the current phase deadline.
                    if code is not None and not chunk:
                        stream.end()
                        try:
                            _gate.verify_output(
                                stdout_path.read_text(encoding="utf-8", errors="strict") + "\n"
                                + stderr_path.read_text(encoding="utf-8", errors="strict"),
                                code, False)
                        except (RuntimeError, UnicodeError) as exc:
                            watchdog.fail("engine_diagnostic: " + str(exc))
                        watchdog.exited(code, time.monotonic())
                        break
                    if not chunk:
                        time.sleep(0.02)
    except Exception as exc:
        watchdog.fail("supervisor_error: " + type(exc).__name__ + ": " + str(exc))
    finally:
        try:
            if process is not None:
                _gate.stop_process_tree(process, job)
            elif job is not None:
                job.close()
        except Exception as exc:
            cleanup_error = type(exc).__name__ + ": " + str(exc)
    result = watchdog.summary()
    result.update({"stdout": str(stdout_path), "stderr": str(stderr_path),
                   "cleanup_error": cleanup_error, "elapsed": time.monotonic() - watchdog.started})
    if cleanup_error:
        result.update(technical_ok=False, failure=result["failure"] or "cleanup_failed")
    return result
