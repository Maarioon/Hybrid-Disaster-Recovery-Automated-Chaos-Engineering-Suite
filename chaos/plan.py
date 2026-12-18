"""Experiment plan validation: no chaos without a safety net."""
from __future__ import annotations

ALLOWED = {"stop-tasks", "terminate-instances", "cpu-stress", "network-latency", "az-blackhole"}


def validate(plan: dict) -> list[str]:
    errs = []
    if plan.get("action") not in ALLOWED:
        errs.append(f"unknown action {plan.get('action')!r}")
    if not plan.get("stop_condition_alarm"):
        errs.append("stop_condition_alarm is required")
    pct = plan.get("target_percent", 100)
    if not 0 < pct <= 50:
        errs.append("target_percent must be in (0, 50]")
    if plan.get("environment") == "prod" and not plan.get("approved_by"):
        errs.append("production experiments need approved_by")
    return errs
