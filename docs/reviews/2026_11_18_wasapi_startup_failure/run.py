"""One bounded original-release launch using the real Windows audio backend."""
from pathlib import Path
import hashlib
import json
import os
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools"))
import release_gate as gate


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else None


def main():
    if sys.argv[1:] != ["--execute"]:
        raise SystemExit("Use --execute only in an assigned engine window")
    reports = OUT / "reports"
    reports.mkdir(exist_ok=False)
    archive = ROOT / "build/release_reports/20261118_033820_18652/LanternKeeper-v0.5.0-windows.zip"
    assert digest(archive) == "226ba45a5cf571030cbcfc37f24910eadfb22790a0cb819df4cf64d02cf84606"
    profile = Path(os.environ["APPDATA"]) / "Godot/app_userdata/Lantern Keeper"
    watched = [profile / "lantern_profile.json", profile / "settings.cfg"]
    before = {str(path): digest(path) for path in watched}
    workspace = Path(tempfile.mkdtemp(prefix="lantern_real_audio_"))
    installed = workspace / "installed"
    with zipfile.ZipFile(archive) as bundle:
        for name in bundle.namelist():
            (installed / name).resolve().relative_to(installed.resolve())
        bundle.extractall(installed)
    binary = installed / "LanternKeeper/LanternKeeper.exe"
    exe_sha = digest(binary)
    assert exe_sha == "455e0b9e4ba403210391c4ecd8d0c931492901c98f6cf9a14175ffae63a6e894"
    cwd = workspace / "outside_project"
    cwd.mkdir()
    log = reports / "engine.log"
    result = {"source_commit": "cca4deefa219392ba9c75681fb4ea1a5775775ee",
              "zip_sha256": digest(archive), "exe_sha256": exe_sha,
              "workspace": str(workspace), "audio_driver_requested": "WASAPI",
              "scope": "Unmodified released ZIP audio-backend startup and normal close, not listening, mixing or device certification",
              "ok": False}
    try:
        result["check"] = gate.run_check("wasapi_startup", [str(binary), "--audio-driver", "WASAPI",
            "--verbose", "--log-file", str(log)], gate.isolated_environment(workspace, binary),
            cwd, reports, timeout=45, structured=False, close_window_log=log)
        text = log.read_text(encoding="utf-8", errors="replace")
        result["audio_evidence"] = [line for line in text.splitlines()
            if any(token in line.lower() for token in ("wasapi", "audio driver", "audio device", "audio buffer"))]
        result["wasapi_log_present"] = "WASAPI" in text
        assert result["wasapi_log_present"], "No affirmative WASAPI startup log"
        assert "dummy" not in "\n".join(result["audio_evidence"]).lower(), "Audio fallback detected"
        result["ok"] = True
    except BaseException as error:
        result["error"] = f"{type(error).__name__}: {error}"
        raise
    finally:
        after = {str(path): digest(path) for path in watched}
        result["real_profile_before"] = before
        result["real_profile_after"] = after
        result["real_profile_unchanged"] = before == after
        result["binary_unchanged"] = digest(binary) == exe_sha
        (reports / "summary.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
        assert before == after and result["binary_unchanged"]
        print(json.dumps({key: result.get(key) for key in ("ok", "error", "audio_evidence",
            "wasapi_log_present", "real_profile_unchanged", "binary_unchanged")}, ensure_ascii=False))


if __name__ == "__main__":
    main()
