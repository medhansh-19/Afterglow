#!/usr/bin/env python3
"""Compile permission-free native energy policy and capture intent checks."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
subprocess.run(["swift", "build", "--product", "Afterglow"], cwd=root, check=True)
binary_path = Path(subprocess.check_output(["swift", "build", "--show-bin-path"], cwd=root, text=True).strip())
with tempfile.TemporaryDirectory(prefix="afterglow-energy-checks-") as scratch:
    executable = Path(scratch) / "checks"
    sources = [root / "Sources/Afterglow" / name for name in
               ["EnergyMonitor.swift", "BeatCapture.swift", "Player.swift", "AlbumArtwork.swift"]]
    objects = [str(p) for d in ["AfterglowCore.build", "Yams.build", "CYaml.build"]
               for p in (binary_path / d).rglob("*.o")]
    subprocess.run(["swiftc", "-swift-version", "6", "-parse-as-library", "-I", str(binary_path / "Modules"),
                    "-I", str(root / ".build/checkouts/Yams/Sources/CYaml/include"),
                    *map(str, sources), str(root / "tools/check-energy.swift"), *objects,
                    "-o", str(executable)], cwd=root, check=True)
    subprocess.run([str(executable)], cwd=root, check=True)
