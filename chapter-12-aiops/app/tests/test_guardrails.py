import pytest

from aiops.guardrails import Policy, decide

ACT = Policy(mode="act", max_replicas=6, step=1, cooldown_seconds=600, approval_above=4)


def test_acts_within_all_limits():
    d = decide(ACT, current=2, ceiling=6, last_action_epoch=None, now_epoch=1000, paused=False)
    assert (d.kind, d.current, d.wanted) == ("act", 2, 3)


def test_report_mode_only_proposes():
    d = decide(Policy(mode="report"), 2, 6, None, 1000, False)
    assert (d.kind, d.wanted) == ("propose", 3)


def test_kill_switch_wins_over_everything():
    d = decide(ACT, 2, 6, None, 1000, paused=True)
    assert d.kind == "skip" and "kill switch" in d.reason


def test_never_above_max_replicas_or_the_hpa_ceiling():
    assert decide(ACT, 6, 10, None, 1000, False).kind == "skip"
    assert decide(ACT, 3, 3, None, 1000, False).kind == "skip"


def test_cooldown_blocks_a_second_action():
    d = decide(ACT, 3, 6, last_action_epoch=900, now_epoch=1000, paused=False)
    assert d.kind == "skip" and "cooling down" in d.reason


def test_cooldown_ends():
    assert decide(ACT, 3, 6, last_action_epoch=0, now_epoch=601, paused=False).kind == "act"


def test_big_changes_need_a_human():
    d = decide(ACT, 4, 6, None, 1000, False)
    assert (d.kind, d.wanted) == ("propose", 5)


@pytest.mark.parametrize("step", [1, 2, 3])
def test_step_is_capped_by_the_limit(step):
    policy = Policy(mode="act", max_replicas=4, step=step, approval_above=10)
    assert decide(policy, 3, None, None, 0, False).wanted == 4
