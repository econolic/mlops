"""Compare the same picture locally and in both offline containers."""

import json
import math
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOLERANCE = 1e-5


def run(command: list[str]) -> list[dict]:
    print("+", subprocess.list2cmdline(command), flush=True)
    output = subprocess.check_output(command, cwd=ROOT, text=True)
    rows = json.loads(output)
    if len(rows) != 3 or len({row["class_id"] for row in rows}) != 3:
        raise ValueError("Expected three distinct classes")
    scores = [row["confidence"] for row in rows]
    if not all(0 <= p <= 1 for p in scores) or scores != sorted(scores, reverse=True):
        raise ValueError(f"Invalid confidence values: {scores}")
    print(output.strip())
    return rows


def main() -> None:
    local = run([sys.executable, "app/inference.py", "example.jpg"])
    mount = f"type=bind,src={ROOT / 'example.jpg'},dst=/data/example.jpg,readonly"
    for variant in ("fat", "slim"):
        rows = run([
            "docker", "run", "--rm", "--network", "none", "--mount", mount,
            f"ml-infer-{variant}:1.0", "/data/example.jpg",
        ])
        errors = []
        for ref, row in zip(local, rows):
            if (row["class_id"], row["label"]) != (ref["class_id"], ref["label"]):
                raise ValueError(f"{variant}: different top-3 classes or order")
            delta = abs(row["confidence"] - ref["confidence"])
            if not math.isfinite(delta) or delta > TOLERANCE:
                raise ValueError(f"{variant}: confidence difference {delta}")
            errors.append(delta)
        print(f"{variant}: PASS, max absolute difference = {max(errors):.8f}")


if __name__ == "__main__":
    main()
