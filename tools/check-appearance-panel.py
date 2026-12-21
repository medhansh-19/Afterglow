#!/usr/bin/env python3
"""Check native Appearance presentation without requesting audio permissions."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="afterglow-appearance-checks-") as scratch:
    executable = Path(scratch) / "checks"
    subprocess.run([
        "swiftc", "-swift-version", "6", "-parse-as-library",
        str(root / "Sources/Afterglow/DesktopMode.swift"),
        str(root / "Sources/Afterglow/AppearancePanel.swift"),
        str(root / "tools/check-appearance-panel.swift"),
        "-o", str(executable),
    ], cwd=root, check=True)
    subprocess.run([str(executable)], cwd=root, check=True)
