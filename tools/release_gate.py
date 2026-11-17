"""Validate a frozen source snapshot and export it without developer save data.

Run with GODOT_BIN set. Reports are evidence of technical checks, not art approval.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIRS = {".agents", "addons", "autoloads", "core", "components", "entities",
               "weapons", "upgrades", "stages", "game", "ui", "assets",
               "localization", "tests", "docs", "tools"}
ROOT_FILES = {"project.godot", "export_presets.cfg", "default_bus_layout.tres",
              "README.md", "AGENTS.md", ".gitignore", "icon.svg", "icon.svg.import"}
ROOT_RESOURCE_SUFFIXES = {".gd", ".uid", ".tscn", ".tres", ".scn", ".res", ".gdshader",
                          ".gdextension", ".png", ".jpg", ".jpeg", ".webp", ".svg",
                          ".ico", ".wav", ".ogg", ".mp3", ".ttf", ".otf", ".import",
                          ".csv", ".translation"}
DENIED_PARTS = {".git", ".godot", "__pycache__", "node_modules", ".venv", "venv",
                "_source", "reviews", ".pytest_cache", "build", "builds", "dist",
                "export", "exports", ".cache", ".mypy_cache", ".ruff_cache"}
DENIED_SUFFIXES = {".pyc", ".pck", ".exe", ".zip", ".keystore", ".jks", ".pfx", ".pem",
                   ".key", ".p12", ".p8", ".mobileprovision", ".apk", ".aab", ".ipa"}


def is_secret(name: str) -> bool:
    name = name.casefold()
    return (name.startswith((".env", ".pixellab"))
            or name in {"export_credentials.cfg", "id_rsa", "id_ed25519"}
            or (Path(name).suffix in {".json", ".cfg", ".ini", ".toml", ".txt", ".yaml", ".yml"}
                and re.match(r"^(?:credentials?|secrets?|tokens?|api[_-]?keys?)(?:[._-]|$)", name)
                is not None))


def fingerprint(path: Path) -> dict:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return {"bytes": path.stat().st_size, "sha256": digest.hexdigest()}


def source_files(root: Path) -> list[Path]:
    files = []
    for current, directories, names in os.walk(root):
        base = Path(current)
        rel = base.relative_to(root)
        directories[:] = sorted(d for d in directories if (
                                    d.casefold() not in DENIED_PARTS
                                    or (rel.as_posix() == ".agents/skills/godot/scripts"
                                        and d == "export"))
                                and not (base / d).is_symlink()
                                and (rel.parts or d in SOURCE_DIRS))
        for name in sorted(names):
            path = base / name
            if not rel.parts and name not in ROOT_FILES and path.suffix.lower() not in ROOT_RESOURCE_SUFFIXES:
                continue
            if path.is_symlink() or path.suffix.lower() in DENIED_SUFFIXES:
                continue
            if is_secret(name):
                continue
            files.append(path)
    return sorted(files)


def make_snapshot(root: Path, destination: Path) -> dict:
    """Copy inputs once, then reject a changing source tree rather than mixing revisions."""
    root, destination = root.resolve(), destination.resolve()
    if destination == root or root in destination.parents:
        raise ValueError("Snapshot must be outside the live source tree")
    if destination.exists() and any(destination.iterdir()):
        raise ValueError("Snapshot destination must be empty")
    manifest = {}
    initial = source_files(root)
    for path in initial:
        relative = path.relative_to(root)
        target = destination / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        before = path.stat()
        data = path.read_bytes()
        after = path.stat()
        if path.is_symlink() or (before.st_size, before.st_mtime_ns, before.st_ino) != (
                after.st_size, after.st_mtime_ns, after.st_ino):
            raise RuntimeError(f"Source changed during snapshot: {relative}")
        target.write_bytes(data)
        manifest[relative.as_posix()] = {"bytes": len(data),
                                       "sha256": hashlib.sha256(data).hexdigest()}
    if initial != source_files(root) or tree_manifest(root) != manifest:
        raise RuntimeError("Source changed during snapshot; retry after writers finish")
    return manifest


def tree_manifest(root: Path) -> dict:
    return {path.relative_to(root).as_posix(): fingerprint(path) for path in source_files(root)}


def import_changes(original: dict, final: dict) -> dict:
    """Only import metadata can change between frozen inputs and the shipped source."""
    removed = sorted(original.keys() - final.keys())
    added = sorted(final.keys() - original.keys())
    changed = sorted(name for name in original.keys() & final.keys()
                     if original[name] != final[name])
    invalid = removed + [name for name in added if not name.endswith((".uid", ".import"))]
    invalid += [name for name in changed if not name.endswith(".import")]
    if invalid:
        raise RuntimeError("Frozen source mutated outside import metadata: " + ", ".join(invalid))
    return {"added": added, "changed": changed, "removed": removed}


def materialize_source(snapshot: Path, destination: Path, manifest: dict) -> None:
    for relative, expected in manifest.items():
        source = snapshot / relative
        if source.is_symlink() or fingerprint(source) != expected:
            raise RuntimeError(f"Snapshot differs from release manifest: {relative}")
        target = destination / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
        if fingerprint(target) != expected:
            raise RuntimeError(f"Source package copy changed: {relative}")


def project_version(root: Path) -> str:
    match = re.search(r'^config/version="([0-9]+\.[0-9]+\.[0-9]+(?:[-+][A-Za-z0-9.-]+)?)"$',
                      (root / "project.godot").read_text(encoding="utf-8"), re.M)
    if not match:
        raise ValueError("Missing safe project version")
    return match[1]


def result_json(output: str) -> dict:
    # The skill wrappers print a JSON report; raw engine runs deliberately do not.
    reports = []
    position = 0
    decoder = json.JSONDecoder()
    while position < len(output):
        match = re.search(r"(?m)^\s*\{", output[position:])
        if not match:
            break
        start = position + match.end() - 1
        try:
            value, length = decoder.raw_decode(output[start:])
        except json.JSONDecodeError:
            position = start + 1
            continue
        position = start + length
        if isinstance(value, dict) and "ok" in value:
            reports.append(value)
    if len(reports) != 1:
        raise ValueError("Expected exactly one structured check report")
    return reports[0]


def verify_output(output: str, code: int, structured: bool) -> dict:
    output = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", output)
    if code != 0:
        raise RuntimeError(f"Process exited {code}")
    if re.search(r"^\s*(?:SCRIPT ERROR:|SHADER ERROR:|ERROR:|WARNING:|Parse Error:"
                 r"|Resource still in use:|Leaked instance:|ObjectDB instances leaked)",
                 output, re.M):
        raise RuntimeError("Engine error despite successful exit")
    if not structured:
        return {"ok": True}
    report = result_json(output)
    if report.get("ok") is not True:
        raise RuntimeError("Structured report did not pass")
    counts = report.get("counts", {})
    if not isinstance(counts, dict):
        raise RuntimeError("Malformed diagnostic counts")
    for key in ("errors", "parse_errors", "warnings", "failed", "failures", "risky",
                "timed_out", "non_test_failures", "pending", "skipped"):
        if counts.get(key, 0):
            raise RuntimeError(f"Unresolved {key}: {counts[key]}")
    for diagnostic in report.get("diagnostics", []):
        if isinstance(diagnostic, dict) and diagnostic.get("category") == "exit_leak":
            raise RuntimeError("Engine shutdown leak remains, even if classified as info")
    return report


class WindowsJob:
    """Kill-on-close job, attached before resuming a suspended wrapper process."""

    def __init__(self) -> None:
        import ctypes
        from ctypes import wintypes

        class BasicLimits(ctypes.Structure):
            _fields_ = [("PerProcessUserTimeLimit", ctypes.c_longlong),
                        ("PerJobUserTimeLimit", ctypes.c_longlong),
                        ("LimitFlags", wintypes.DWORD),
                        ("MinimumWorkingSetSize", ctypes.c_size_t),
                        ("MaximumWorkingSetSize", ctypes.c_size_t),
                        ("ActiveProcessLimit", wintypes.DWORD),
                        ("Affinity", ctypes.c_size_t),
                        ("PriorityClass", wintypes.DWORD),
                        ("SchedulingClass", wintypes.DWORD)]

        class IoCounters(ctypes.Structure):
            _fields_ = [(name, ctypes.c_ulonglong) for name in (
                "ReadOperationCount", "WriteOperationCount", "OtherOperationCount",
                "ReadTransferCount", "WriteTransferCount", "OtherTransferCount")]

        class ExtendedLimits(ctypes.Structure):
            _fields_ = [("BasicLimitInformation", BasicLimits), ("IoInfo", IoCounters),
                        ("ProcessMemoryLimit", ctypes.c_size_t),
                        ("JobMemoryLimit", ctypes.c_size_t),
                        ("PeakProcessMemoryUsed", ctypes.c_size_t),
                        ("PeakJobMemoryUsed", ctypes.c_size_t)]

        self.ctypes = ctypes
        self.kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        self.kernel.CreateJobObjectW.argtypes = [ctypes.c_void_p, wintypes.LPCWSTR]
        self.kernel.CreateJobObjectW.restype = wintypes.HANDLE
        self.kernel.SetInformationJobObject.argtypes = [
            wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.DWORD]
        self.kernel.SetInformationJobObject.restype = wintypes.BOOL
        self.kernel.AssignProcessToJobObject.argtypes = [wintypes.HANDLE, wintypes.HANDLE]
        self.kernel.AssignProcessToJobObject.restype = wintypes.BOOL
        self.kernel.CloseHandle.argtypes = [wintypes.HANDLE]
        self.kernel.CloseHandle.restype = wintypes.BOOL
        self.handle = self.kernel.CreateJobObjectW(None, None)
        if not self.handle:
            raise ctypes.WinError(ctypes.get_last_error())
        limits = ExtendedLimits()
        limits.BasicLimitInformation.LimitFlags = 0x2000  # JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
        if not self.kernel.SetInformationJobObject(
                self.handle, 9, ctypes.byref(limits), ctypes.sizeof(limits)):
            error = ctypes.get_last_error()
            self.close()
            raise ctypes.WinError(error)

    def attach_and_resume(self, process: subprocess.Popen) -> None:
        # Popen closes the initial thread handle. NtResumeProcess resumes that suspended
        # process only after its job is assigned, so even its earliest descendants are owned.
        ctypes = self.ctypes
        handle = ctypes.c_void_p(int(process._handle))
        if not self.kernel.AssignProcessToJobObject(self.handle, handle):
            raise ctypes.WinError(ctypes.get_last_error())
        resume = ctypes.WinDLL("ntdll").NtResumeProcess
        resume.argtypes = [ctypes.c_void_p]
        resume.restype = ctypes.c_long
        status = resume(handle)
        if status != 0:
            raise OSError(f"NtResumeProcess failed: {status:#x}")

    def close(self) -> None:
        if self.handle:
            self.kernel.CloseHandle(self.handle)
            self.handle = None


def stop_process_tree(process: subprocess.Popen, job: WindowsJob | None) -> None:
    if job is not None:
        job.close()
        if process.poll() is None:
            process.kill()
    else:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
    process.wait(timeout=10)


def packaged_window_ready(log: str) -> bool:
    return ("Compatibility - Using Device:" in log
            and "Completed load for: 'res://game/night/lantern_keeper.tscn'" in log)


def close_packaged_window(process: subprocess.Popen,
                          stopped: threading.Event, result: dict) -> None:
    """Send one ordinary close request to this child, exercising production shutdown."""
    try:
        if os.name != "nt":
            raise RuntimeError("Packaged-window close verification requires Windows")
        import ctypes
        from ctypes import wintypes
        user = ctypes.WinDLL("user32", use_last_error=True)
        callback_type = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
        user.EnumWindows.argtypes = [callback_type, wintypes.LPARAM]
        user.EnumWindows.restype = wintypes.BOOL
        user.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
        user.GetWindowThreadProcessId.restype = wintypes.DWORD
        user.IsWindowVisible.argtypes = [wintypes.HWND]
        user.IsWindowVisible.restype = wintypes.BOOL
        user.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
        user.PostMessageW.restype = wintypes.BOOL
        ready_since = None
        while not stopped.wait(0.05) and process.poll() is None:
            windows = []
            @callback_type
            def collect(window, _parameter):
                pid = wintypes.DWORD()
                user.GetWindowThreadProcessId(window, ctypes.byref(pid))
                if pid.value == process.pid and user.IsWindowVisible(window):
                    windows.append(window)
                return True
            if not user.EnumWindows(collect, 0):
                raise ctypes.WinError(ctypes.get_last_error())
            if not windows:
                ready_since = None
                continue
            if ready_since is None:
                ready_since = time.monotonic()
            if time.monotonic() - ready_since < 1.0:
                continue
            if not user.PostMessageW(windows[0], 0x0010, 0, 0):  # WM_CLOSE, never WM_QUIT.
                raise ctypes.WinError(ctypes.get_last_error())
            result.update({"sent": True, "method": "WM_CLOSE", "pid": process.pid,
                           "visible_window": True})
            return
        result["error"] = "Executable ended before an ordinary window close could be verified"
    except Exception as error:
        result["error"] = f"{type(error).__name__}: {error}"


def run_check(name: str, args: list[str], env: dict, cwd: Path, reports: Path,
              timeout: int = 150, structured: bool = True,
              close_window_log: Path | None = None) -> dict:
    start = time.monotonic()
    reports.mkdir(parents=True, exist_ok=True)
    job = WindowsJob() if os.name == "nt" else None
    process = None
    close_result = {}
    close_stopped = threading.Event()
    close_thread = None
    try:
        process = subprocess.Popen(
            args, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            encoding="utf-8", errors="replace", start_new_session=os.name != "nt",
            creationflags=0x00000004 if job is not None else 0)  # CREATE_SUSPENDED
        if job is not None:
            job.attach_and_resume(process)
        if close_window_log is not None:
            close_thread = threading.Thread(target=close_packaged_window,
                args=(process, close_stopped, close_result), daemon=True)
            close_thread.start()
        stdout, stderr = process.communicate(timeout=timeout)
        output = stdout + "\n" + stderr
        (reports / f"{name}.log").write_text(output, encoding="utf-8")
        report = verify_output(output, process.returncode, structured)
        if close_window_log is not None and not close_result.get("sent"):
            raise RuntimeError(close_result.get("error", "Normal window close was not verified"))
        if close_window_log is not None:
            # Release builds buffer their file log. Verify after graceful exit,
            # rather than deadlocking while waiting for an unflushed ready line.
            if not packaged_window_ready(output):
                raise RuntimeError("Window closed before graphics and main-scene startup were verified")
            close_result.update({"main_scene_loaded": True, "graphics_device_reported": True})
            report["normal_window_close"] = close_result
    except subprocess.TimeoutExpired as exc:
        stop_process_tree(process, job)
        stdout, stderr = process.communicate(timeout=10)
        (reports / f"{name}.log").write_text(
            stdout + "\n" + stderr + f"\nTIMEOUT after {timeout}s; process tree terminated\n",
            encoding="utf-8")
        raise RuntimeError(f"{name} timed out") from exc
    finally:
        close_stopped.set()
        if close_thread is not None:
            close_thread.join(timeout=1.0)
            (reports / f"{name}_close.json").write_text(
                json.dumps(close_result, indent=2), encoding="utf-8")
        if process is not None:
            stop_process_tree(process, job)
        elif job is not None:
            job.close()
    print(f"PASS {name}", flush=True)
    return {"name": name, "seconds": round(time.monotonic() - start, 3),
            "command": args, "cwd": str(cwd), "report": report}


def archive_tree(source: Path, archive: Path, expected: dict | None = None) -> dict:
    """Atomically publish a ZIP only after checking every member against its manifest."""
    manifest = {path.relative_to(source).as_posix(): fingerprint(path)
                for path in sorted(source.rglob("*")) if path.is_file()
                and ".godot" not in path.relative_to(source).parts}
    if expected is not None and manifest != expected:
        raise RuntimeError("Archive input does not match release manifest")
    temporary = archive.with_suffix(".zip.tmp")
    with zipfile.ZipFile(temporary, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for relative in manifest:
            path = source / relative
            if path.is_symlink():
                raise RuntimeError(f"Refusing archive symlink: {relative}")
            bundle.write(path, "LanternKeeper/" + relative)
    with zipfile.ZipFile(temporary) as bundle:
        if sorted(bundle.namelist()) != sorted("LanternKeeper/" + name for name in manifest):
            raise RuntimeError("Archive members differ from manifest")
        for relative, expected_hash in manifest.items():
            data = bundle.read("LanternKeeper/" + relative)
            actual = {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
            if actual != expected_hash:
                raise RuntimeError(f"Archive content differs from manifest: {relative}")
    temporary.replace(archive)
    return manifest


def isolated_environment(workspace: Path, godot: Path) -> dict:
    userdata = workspace / "userdata"
    userdata.mkdir(parents=True, exist_ok=True)
    temporary = workspace / "tmp"
    temporary.mkdir(parents=True, exist_ok=True)
    return dict(os.environ, GODOT_BIN=str(godot.resolve()), PYTHONUTF8="1",
                TEMP=str(temporary), TMP=str(temporary), TMPDIR=str(temporary),
                APPDATA=str(userdata), LOCALAPPDATA=str(userdata / "local"),
                XDG_DATA_HOME=str(userdata), XDG_CONFIG_HOME=str(userdata / "config"),
                XDG_CACHE_HOME=str(userdata / "cache"))


def copy_windows_templates(godot: Path, version_output: str, env: dict) -> list[str]:
    """Keep saves isolated without hiding the installed export templates from Godot."""
    match = re.search(r"\b(\d+\.\d+(?:\.\d+)?\.[a-zA-Z0-9]+)\b", version_output)
    if match is None:
        raise RuntimeError("Cannot identify Godot export-template version")
    version = match[1]
    candidates = [godot.parent / "editor_data/export_templates" / version]
    if os.environ.get("APPDATA"):
        candidates.append(Path(os.environ["APPDATA"]) / "Godot/export_templates" / version)
    if os.environ.get("XDG_DATA_HOME"):
        candidates.append(Path(os.environ["XDG_DATA_HOME"]) / "godot/export_templates" / version)
    candidates.extend([Path.home() / ".local/share/godot/export_templates" / version,
                       Path.home() / "Library/Application Support/Godot/export_templates" / version])
    required = "windows_release_x86_64.exe"
    source = next((path for path in candidates if (path / required).is_file()), None)
    if source is None:
        raise RuntimeError(f"Missing official {version} Windows x86_64 export template")
    base = Path(env["APPDATA"]) / "Godot" if os.name == "nt" else Path(env["XDG_DATA_HOME"]) / "godot"
    destination = base / "export_templates" / version
    destination.mkdir(parents=True, exist_ok=True)
    copied = []
    for name in [required, "windows_debug_x86_64.exe", "version.txt"]:
        if (source / name).is_file():
            shutil.copyfile(source / name, destination / name)
            copied.append(name)
    return copied


def copy_font_licenses(snapshot: Path, binary: Path) -> dict:
    """Ship readable font notices beside the EXE, including modified subsets."""
    entries = (
        ("assets/fonts/noto_sans_sc/noto_sans_sc.ttf", (
            ("assets/fonts/noto_sans_sc/ofl.txt", "noto_sans_sc_ofl.txt"),)),
        ("ui/run_end/reference_result/fonts/result_title_serif.ttf", (
            ("ui/run_end/reference_result/fonts/ofl.txt", "lantern_result_serif_ofl.txt"),
            ("ui/run_end/reference_result/fonts/sources.json", "lantern_result_serif_sources.json"),
            ("ui/run_end/reference_result/fonts/README.md", "lantern_result_serif_readme.md"))),
    )
    destination = binary / "licenses"
    destination.mkdir(parents=True, exist_ok=True)
    copied = {}
    for font, notices in entries:
        if not (snapshot / font).is_file():
            continue
        for source, name in notices:
            if not (snapshot / source).is_file():
                raise RuntimeError(f"Missing font notice for {font}: {source}")
            target = destination / name
            shutil.copyfile(snapshot / source, target)
            copied[name] = fingerprint(target)
            if copied[name] != fingerprint(snapshot / source):
                raise RuntimeError(f"Font notice changed during copying: {name}")
    return copied


def standalone_workdir(workspace: Path) -> Path:
    directory = workspace / "standalone_cwd"
    directory.mkdir()
    if any((path / "project.godot").exists() for path in [directory, *directory.parents]):
        raise RuntimeError("Standalone working directory can discover a source project")
    return directory


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-only", action="store_true", help="Validate source, skip EXE export")
    args = parser.parse_args()
    if sys.platform == "darwin" or (os.name != "nt" and not args.source_only):
        raise RuntimeError("Windows builds require Windows; isolated source-only checks support Windows/Linux")
    godot = os.environ.get("GODOT_BIN") or shutil.which("godot")
    if not godot or not Path(godot).is_file():
        raise RuntimeError("Set GODOT_BIN to an existing Godot executable")
    godot = str(Path(godot).resolve())
    if any((Path(godot).parent / flag).exists() for flag in ("_sc_", "._sc_")):
        raise RuntimeError("Self-contained Godot ignores isolated user paths; use a non-portable engine")
    tag = time.strftime("%Y%m%d_%H%M%S") + f"_{os.getpid()}"
    reports = ROOT / "build/release_reports" / tag
    reports.mkdir(parents=True)
    summary = {"version": None, "ok": False, "visual_approval": "pending",
               "checks": [], "artifacts": {}, "artifact_checksums": {}}
    with tempfile.TemporaryDirectory(prefix="lantern_release_") as temp:
        workspace = Path(temp)
        snapshot = workspace / "source"
        env = isolated_environment(workspace, Path(godot))
        skill = snapshot / ".agents/skills/godot/scripts"
        def check(name: str, commands: list[str], **kwargs) -> dict:
            cwd = kwargs.pop("cwd", snapshot)
            result = run_check(name, commands, env, cwd, reports, **kwargs)
            summary["checks"].append(result)
            return result["report"]
        try:
            manifest = make_snapshot(ROOT, snapshot)
            version = project_version(snapshot)
            summary["version"] = version
            (reports / "input_manifest.json").write_text(
                json.dumps(manifest, indent=2), encoding="utf-8")
            check("engine_version", [godot, "--version"], structured=False, timeout=20)
            summary["engine_version"] = (reports / "engine_version.log").read_text(encoding="utf-8").strip()
            if not args.source_only:
                summary["isolated_templates"] = copy_windows_templates(
                    Path(godot), summary["engine_version"], env)
            check("lint", [sys.executable, str(skill / "debug/lint_project.py"), str(snapshot)])
            check("clean_import", [godot, "--headless", "--path", str(snapshot), "--import"],
                  structured=False)
            check("validate", [sys.executable, str(skill / "debug/validate_project.py"),
                               str(snapshot), "--warnings-as-errors"])
            tests = check("tests", [sys.executable, str(skill / "test/run_tests.py"),
                                    str(snapshot), "--strict"])
            if tests.get("counts", {}).get("tests", 0) <= 0:
                raise RuntimeError("No tests executed")
            for name, directory in (
                ("menu_tests", "ui/menus/reference_main_menu"),
                ("prepare_tests", "ui/menus/reference_prepare/checks"),
                ("upgrade_tests", "ui/level_up/reference_upgrade"),
                ("equipment_tests", "ui/common/equipment_slot/checks"),
                ("options_tests", "ui/menus/reference_options/checks"),
                ("result_tests", "ui/run_end/reference_result"),
                ("touch_tests", "ui/touch_controls/night_touch_controls/tests"),
            ):
                ui_tests = check(name, [sys.executable, str(skill / "test/run_tests.py"),
                                       str(snapshot), "--tests-dir", directory, "--strict"])
                if ui_tests.get("counts", {}).get("tests", 0) <= 0:
                    raise RuntimeError(f"No tests executed for {name}")
            check("smoke", [sys.executable, str(skill / "debug/smoke_scenes.py"), str(snapshot),
                            "--seconds", "2", "--jobs", "4", "--fuzz"], timeout=300)
            check("main", [sys.executable, str(skill / "debug/run_project.py"), str(snapshot),
                           "--quit-after", "300", "--timeout", "90"])
            if not args.source_only:
                binary = workspace / "windows"
                binary.mkdir()
                exe = binary / "LanternKeeper.exe"
                check("export", [sys.executable, str(skill / "export/export_project.py"),
                                 str(snapshot), "Windows Desktop (Steam)", str(exe)],
                      structured=False)
                if not exe.is_file() or exe.stat().st_size == 0:
                    raise RuntimeError("Export did not produce a nonempty Windows executable")
                shutil.copyfile(snapshot / "docs/asset_licenses.md", binary / "ASSET_SOURCES.md")
                shutil.copytree(snapshot / "docs/licenses", binary / "licenses")
                summary["font_licenses"] = copy_font_licenses(snapshot, binary)
                (binary / "README.txt").write_text(
                    f"Lantern Keeper {version}\nExtract the complete folder, then run LanternKeeper.exe.\n"
                    "No Godot installation is required.\nTechnical verification does not imply art approval.\n",
                    encoding="utf-8")
                binary_zip = reports / f"LanternKeeper-v{version}-windows.zip"
                binary_manifest = archive_tree(binary, binary_zip)
                (reports / "windows_manifest.json").write_text(
                    json.dumps(binary_manifest, indent=2), encoding="utf-8")
                # Launch the actual delivered ZIP after extraction, never the editor source.
                installed = workspace / "installed"
                with zipfile.ZipFile(binary_zip) as bundle:
                    bundle.extractall(installed)
                launched_exe = installed / "LanternKeeper/LanternKeeper.exe"
                check("standalone", [str(launched_exe), "--headless", "--quit-after", "90",
                                     "--log-file", str(reports / "standalone_engine.log")],
                      structured=False, timeout=60, cwd=standalone_workdir(workspace))
                # Exercise the packaged project's own driver setting, without a CLI override.
                # Dummy audio makes this a graphics startup check, not audio certification.
                check("standalone_rendered", [str(launched_exe), "--audio-driver", "Dummy",
                                             "--verbose", "--log-file",
                                             str(reports / "standalone_rendered_engine.log")],
                      structured=False, timeout=60, cwd=workspace / "standalone_cwd",
                      close_window_log=reports / "standalone_rendered_engine.log")
                rendered_log = (reports / "standalone_rendered_engine.log").read_text(
                    encoding="utf-8", errors="replace")
                if "Compatibility - Using Device:" not in rendered_log:
                    raise RuntimeError("Packaged executable did not report an active graphics device")
                summary["standalone_rendered"] = {
                    "driver_argument": None, "audio_driver": "Dummy",
                    "close_method": "WM_CLOSE through production shutdown",
                    "evidence": "standalone_rendered_engine.log",
                    "scope": "Packaged executable graphics startup; not a frame-rate or audio pass",
                }
                summary["artifacts"]["windows"] = str(binary_zip)
                summary["artifact_checksums"]["windows"] = fingerprint(binary_zip)
            final_manifest = tree_manifest(snapshot)
            summary["import_changes"] = import_changes(manifest, final_manifest)
            (reports / "source_manifest.json").write_text(
                json.dumps(final_manifest, indent=2), encoding="utf-8")
            source_zip = reports / f"LanternKeeper-v{version}-source.zip"
            packaged_source = workspace / "packaged_source"
            materialize_source(snapshot, packaged_source, final_manifest)
            archive_tree(packaged_source, source_zip, final_manifest)
            summary["artifacts"]["source"] = str(source_zip)
            summary["artifact_checksums"]["source"] = fingerprint(source_zip)
            summary["ok"] = True
        except Exception as exc:
            summary["error"] = f"{type(exc).__name__}: {exc}"
            raise
        finally:
            (reports / "release.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2),
                                                  encoding="utf-8")
    print(json.dumps({"report": str(reports / "release.json"), "ok": summary["ok"]}))


if __name__ == "__main__":
    main()
