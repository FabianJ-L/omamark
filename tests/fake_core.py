"""Stands in for the omamark script: the same output, without measuring anything."""
import json
import os
import sys
import time

command = sys.argv[1]
log = os.environ["FAKE_LOG"]
with open(log, "a") as f:
    f.write(" ".join(sys.argv[1:]) + "\n")


def result(name, value, score):
    return {"id": name, "date": "2026-03-04T10:00:00", "model": "Example Laptop", "cpu": "Example CPU", "ram": 16,
            "gpus": ["Example GPU"], "kernel": "7.0", "imported": False, "problems": [], "comparable": True,
            "profiles": {"coding": {"score": score, "device": None, "software": "gcc", "notes": ["CPU up to 80 °C"],
                                    "skipped": [], "curve": []}},
            "metrics": {"compile": {"value": value, "spread": 0.01}}}


if command == "status":
    done = "run" in open(log).read()
    results = ([result("new", 150, 150)] if done else []) + [result("old", 100, 100)]
    print(json.dumps({
        "version": "1", "home": "/tmp", "problems": [], "reference": None, "results": results,
        "machine": {"model": "Example Laptop", "cpu": "Example CPU", "ram_gb": 16, "gpus": [{"name": "Example GPU"}]},
        "profiles": [{"key": "coding", "title": "Programming", "missing": None, "onRequest": False, "download": 0},
                     {"key": "training", "title": "AI training", "missing": "PyTorch", "onRequest": False, "download": 6},
                     {"key": "battery", "title": "On battery", "missing": None, "onRequest": True, "download": 0}],
        "metrics": [{"key": "compile", "profile": "coding", "label": "Compiling", "unit": "files/s"}]}))
elif command == "run":
    print(json.dumps({"event": "profile", "profile": "coding", "title": "Programming"}), flush=True)
    print(json.dumps({"event": "progress", "percent": 40}), flush=True)
    time.sleep(float(os.environ.get("FAKE_SECONDS", "0.3")))
    print(json.dumps({"event": "saved", "id": "new"}), flush=True)
elif command == "setup":
    sys.exit("No room for this")
