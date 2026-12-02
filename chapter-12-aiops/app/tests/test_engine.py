from aiops.engine import analyze_trend, assess, detect_anomaly

FLAT = [45, 46, 44, 45, 47, 46, 45, 44, 46, 45]
CLIMB = [45, 47, 48, 52, 60, 72, 85, 91, 95, 98]


def test_flat_numbers_have_no_anomalies_and_no_trend():
    assert detect_anomaly(FLAT) == []
    assert abs(analyze_trend(FLAT)) < 0.5


def test_a_spike_is_found_with_its_position():
    spike = FLAT[:-1] + [97]
    found = detect_anomaly(spike)
    assert [a.index for a in found] == [9]
    assert found[0].zscore > 2


def test_identical_values_do_not_divide_by_zero():
    assert detect_anomaly([50, 50, 50, 50]) == []


def test_too_few_readings_are_never_alarming():
    assert detect_anomaly([1, 100]) == []
    assert analyze_trend([1, 100]) == 0.0
    assert assess([1, 100], [1, 100]).status == "STABLE"


def test_climbing_numbers_warn():
    result = assess(CLIMB, FLAT)
    assert result.warning
    assert any("trend up" in w for w in result.warnings)


def test_quiet_night_is_stable():
    assert assess(FLAT, FLAT).status == "STABLE"


def test_an_old_spike_that_already_passed_is_ignored():
    old_spike = [45, 97, 45, 46, 44, 45, 47, 46, 45, 44, 46, 45]
    assert assess(old_spike, FLAT).status == "STABLE"


def test_signal_names_appear_in_warnings():
    result = assess(CLIMB, FLAT, names=("Requests/s", "p95 latency ms"))
    assert result.warnings[0].startswith("Requests/s")
