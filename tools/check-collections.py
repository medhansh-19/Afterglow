#!/usr/bin/env python3
"""Build and run native collection persistence + chorus rendering checks in isolation."""
from pathlib import Path
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
subprocess.run(["swift", "build"], cwd=root, check=True)
binary_path = Path(subprocess.check_output(["swift", "build", "--show-bin-path"], cwd=root, text=True).strip())
with tempfile.TemporaryDirectory(prefix="afterglow-collection-checks-") as scratch:
    scratch = Path(scratch)
    # Keep shared window/delegate helpers, replacing only the app entry point.
    app = scratch / "AfterglowApp.swift"
    app.write_text((root / "Sources/Afterglow/AfterglowApp.swift").read_text().replace("@main\n", "", 1))
    sources = [str(p) for p in (root / "Sources/Afterglow").glob("*.swift") if p.name != "AfterglowApp.swift"]
    objects = [str(p) for d in ["AfterglowCore.build", "Yams.build", "CYaml.build"] for p in (binary_path / d).rglob("*.o")]
    executable = scratch / "checks"
    subprocess.run(["swiftc", "-swift-version", "6", "-parse-as-library", "-I", str(binary_path / "Modules"),
                    "-I", str(root / ".build/checkouts/Yams/Sources/CYaml/include"),
                    "-F", str(binary_path), "-framework", "Sparkle",
                    "-Xlinker", "-rpath", "-Xlinker", str(binary_path),
                    *sources, str(app), str(root / "tools/check-collections.swift"), *objects,
                    "-o", str(executable)], cwd=root, check=True)
    subprocess.run([str(executable), str(Path(sys.argv[1]).resolve()) if len(sys.argv) > 1 else str(root / "output/collections")],
                   cwd=root, check=True)
