from chaos.plan import validate
from chaos.score import score


def test_plan_requires_safety_net():
    assert validate({"action": "stop-tasks", "stop_condition_alarm": "a", "target_percent": 25}) == []
    errs = validate({"action": "rm-rf", "target_percent": 90})
    assert len(errs) == 3
    assert validate({"action": "cpu-stress", "stop_condition_alarm": "a", "environment": "prod"}) != []


def test_score_pass_and_fail():
    s = [(0, True), (10, True), (11, False), (20, False), (40, True), (50, True)]
    r = score(10, s, [0.2, 0.5])
    assert r["rto_s"] == 29 and r["passed"]
    assert not score(10, s, [2.0])["passed"]                  # RPO over target
    assert not score(10, s, [0.1], rto_target_s=10)["passed"]  # RTO over target


def test_no_recovery_and_no_failure():
    assert score(0, [(1, False), (2, False)], [0])["reason"] == "no recovery observed"
    assert score(0, [(1, True)], [0])["rto_s"] == 0.0
