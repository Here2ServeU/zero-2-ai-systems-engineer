import pandas as pd
import pytest

from retrain import data, drift


def test_same_seed_same_rows_and_fingerprint():
    a = data.make_transactions("baseline", rows=500, seed=1)
    b = data.make_transactions("baseline", rows=500, seed=1)
    pd.testing.assert_frame_equal(a, b)
    assert data.fingerprint(a) == data.fingerprint(b)
    assert data.fingerprint(a) != data.fingerprint(data.make_transactions("baseline", 500, 2))


def test_columns_match_the_fraud_api():
    df = data.make_transactions("shifted", rows=300)
    assert list(df.columns) == [*data.FEATURES, data.LABEL]
    assert set(df["is_late_night"]) <= {0, 1}
    assert (df["is_large_txn"] == (df["amount"] > 500).astype(int)).all()


def test_fraud_is_rare_but_present_in_both_worlds():
    for world in data.WORLDS:
        share = data.make_transactions(world, rows=4000)["is_fraud"].mean()
        assert 0.03 < share < 0.08, world


def test_unknown_world_is_refused():
    with pytest.raises(ValueError, match="world must be one of"):
        data.make_transactions("sunny")


def test_load_reads_a_csv_and_checks_columns(tmp_path):
    good = tmp_path / "good.csv"
    data.make_transactions("baseline", rows=50).to_csv(good, index=False)
    assert len(data.load(str(good))) == 50
    bad = tmp_path / "bad.csv"
    pd.DataFrame({"amount": [1.0]}).to_csv(bad, index=False)
    with pytest.raises(ValueError, match="missing columns"):
        data.load(str(bad))


def test_psi_is_zero_for_identical_data_and_large_for_a_shift():
    s = pd.Series(range(1000), dtype=float)
    assert drift.psi(s, s) == pytest.approx(0.0, abs=1e-9)
    assert drift.psi(s, s + 600) > 1.0


def test_psi_counts_values_never_seen_before():
    ref = pd.Series([0] * 500 + [1] * 500)
    cur = pd.Series([0] * 500 + [2] * 500)  # "2" never happened in the reference
    assert drift.psi(ref, cur) > 0.2


def test_calm_week_is_stable_storm_week_drifts():
    base = data.make_transactions("baseline", seed=7)
    calm = drift.check(base, data.make_transactions("baseline", seed=8), data.FEATURES)
    assert not calm.drifted and calm.drifted_features == []
    storm = drift.check(base, data.make_transactions("shifted", seed=8), data.FEATURES)
    assert storm.drifted
    assert "merch_txn_ct" in storm.drifted_features
    levels = {f.feature: f.level for f in storm.features}
    assert levels["amount"] == "watch"  # prices rose: worth a look, not alarming alone
    assert storm.to_dict()["drifted_features"] == storm.drifted_features


def test_thresholds_must_make_sense():
    df = data.make_transactions(rows=200)
    with pytest.raises(ValueError):
        drift.check(df, df, data.FEATURES, psi_watch=0.3, psi_drift=0.2)
