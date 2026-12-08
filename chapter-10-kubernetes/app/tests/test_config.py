from fraud_api.config import load_settings


def test_defaults():
    s = load_settings({})
    assert s.app_version == "dev"
    assert s.log_level == "INFO"
    assert s.model_seed == 42


def test_environment_overrides():
    s = load_settings(
        {"APP_VERSION": "v9", "LOG_LEVEL": "debug", "MODEL_SEED": "7", "MAX_AMOUNT": "50"}
    )
    assert (s.app_version, s.log_level, s.model_seed, s.max_amount) == ("v9", "DEBUG", 7, 50.0)
