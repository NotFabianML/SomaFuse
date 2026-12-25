import sys
from pathlib import Path

VALIDATION_PATH = str(Path(__file__).resolve().parents[2] / "validation")
if VALIDATION_PATH not in sys.path:
    sys.path.append(VALIDATION_PATH)
