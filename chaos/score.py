"""Score an experiment from canary samples [(t, ok)] and replication lag samples."""
from __future__ import annotations


def score(fault_at: float, samples: list[tuple[float, bool]], lag_s: list[float],
          rto_target_s: float = 60, rpo_target_s: float = 1.0) -> dict:
    after = sorted((t, ok) for t, ok in samples if t >= fault_at)
    failures = [t for t, ok in after if not ok]
    if not failures:
        rto = 0.0
    else:
        last_fail = failures[-1]
        rec = next((t for t, ok in after if t > last_fail and ok), None)
        if rec is None:
            return {"rto_s": None, "rpo_s": max(lag_s, default=0.0), "passed": False, "reason": "no recovery observed"}
        rto = rec - failures[0]
    rpo = max(lag_s, default=0.0)
    return {"rto_s": rto, "rpo_s": rpo, "passed": rto <= rto_target_s and rpo <= rpo_target_s, "reason": "ok"}
