import pandas as pd

from retrain import data, gates, train

T = gates.Thresholds()


def test_old_model_misses_the_new_fraud_and_a_retrain_catches_it():
    _, base_test = train.split(data.make_transactions("baseline", seed=7))
    base_train, _ = train.split(data.make_transactions("baseline", seed=7))
    old = train.fit(base_train)
    assert train.evaluate(old, base_test)["recall"] > 0.9

    new_train, new_test = train.split(data.make_transactions("shifted", seed=8))
    assert train.evaluate(old, new_test)["recall"] < 0.4  # the world changed
    assert train.evaluate(train.fit(new_train), new_test)["recall"] > 0.8


def test_split_keeps_the_fraud_share():
    df = data.make_transactions(seed=3)
    tr, te = train.split(df)
    assert abs(tr["is_fraud"].mean() - te["is_fraud"].mean()) < 0.01


def test_data_gates_catch_small_broken_or_holey_data():
    good = data.make_transactions(rows=2000)
    assert gates.all_passed(gates.data_gates(good, T))

    small = gates.data_gates(good.head(100), T)
    assert not gates.all_passed(small)

    no_fraud = good.assign(is_fraud=0)
    assert [g.name for g in gates.data_gates(no_fraud, T) if not g.passed] == ["labels_look_sane"]

    holes = good.copy()
    holes.loc[0, "amount"] = None
    assert [g.name for g in gates.data_gates(holes, T) if not g.passed] == ["no_missing_values"]


def test_model_gates():
    strong = {"recall": 0.9, "precision": 0.8, "f1": 0.85}
    weak = {"recall": 0.5, "precision": 0.8, "f1": 0.6}
    assert gates.all_passed(gates.model_gates(strong, None, T))
    assert gates.all_passed(gates.model_gates(strong, weak, T))
    failed = [g.name for g in gates.model_gates(weak, strong, T) if not g.passed]
    assert failed == ["recall_floor", "beats_champion"]
    noisy = {"recall": 0.9, "precision": 0.1, "f1": 0.2}
    assert [g.name for g in gates.model_gates(noisy, None, T) if not g.passed] == [
        "precision_floor"
    ]


def test_gates_serialise_for_the_audit_file():
    out = gates.as_dicts(gates.data_gates(pd.DataFrame(columns=[*data.FEATURES, "is_fraud"]), T))
    assert out[0] == {"name": "enough_rows", "passed": False, "reason": "0 rows (need 1000+)"}
