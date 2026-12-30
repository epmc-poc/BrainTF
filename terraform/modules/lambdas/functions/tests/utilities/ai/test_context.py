from copy import deepcopy

import pytest

PROMPT = "str  " * 35
EVENT = {"metadata": {"commit_short_sha": "78"}}

def test_cutoff_large_text(patched_environment):
    from utilities.ai.context import cutoff_large_text
    cutoff_text = cutoff_large_text(PROMPT, 25)
    assert cutoff_text == "str\n\n--- cutoff ---\n\nr  "

def test_cutoff_large_text_available_length(patched_environment):
    from utilities.ai.context import cutoff_large_text
    cutoff_text = cutoff_large_text("str")
    assert cutoff_text == "str"

def test_create_context_memory_window(patched_environment, test_messages, monkeypatch):
    from utilities.ai.context import create_context_memory_window
    messages = []
    monkeypatch.setattr("utilities.ai.context.put_messages_to_db", lambda table_name, messages_to_db: messages.extend(messages_to_db))
    create_context_memory_window(EVENT)
    assert len(messages) == 2
    assert messages[0]["pk"] == "78"
    assert messages[0]["sk"] == 1
    assert messages[0]["role"] == "user"
    assert messages[0]["brief_content"] == ""
    assert messages[1]["pk"] == "78"
    assert messages[1]["sk"] == 2
    assert messages[1]["role"] == "assistant"
    assert messages[1]["brief_content"] == ""

def test_create_context_memory_window_messages_from_db_condition(patched_environment, test_messages, monkeypatch):
    from utilities.ai.context import create_context_memory_window
    messages = []
    monkeypatch.setattr("utilities.ai.context.get_messages_from_db", lambda table_name, commit_short_sha: [])
    monkeypatch.setattr("utilities.ai.context.put_messages_to_db", lambda table_name, messages_to_db: messages.extend(messages_to_db))
    create_context_memory_window(EVENT)
    assert messages[0]["sk"] == 0
    assert messages[1]["sk"] == 1

def test_create_context_memory_window_commit_short_sha_condition(patched_environment, test_messages, monkeypatch, caplog):
    from utilities.ai.context import create_context_memory_window
    event=deepcopy(EVENT)
    event["metadata"].pop("commit_short_sha")
    with pytest.raises(ValueError, match="Missing commit_short_sha in event.metadata"):create_context_memory_window(event)
@pytest.mark.parametrize("message", ["TransactionCanceledException",
                                     "ConditionalCheckFailedException",
                                     "ProvisionedThroughputExceededException"])
def test_create_context_memory_window_error(patched_environment, test_messages, monkeypatch, message, caplog,
                                                exception):
    from utilities.ai.context import create_context_memory_window
    test_exception=exception(message)
    monkeypatch.setattr("utilities.ai.context.get_messages_from_db", lambda table_name, commit_short_sha: test_exception.raise_exception())

    with pytest.raises(Exception):create_context_memory_window(EVENT)# noqa:B017
    assert "waiting 2" in caplog.text
    assert "waiting 4" in caplog.text
def test_create_context_memory_window_exception(patched_environment, test_messages, monkeypatch, caplog,
                                                exception):
    from utilities.ai.context import create_context_memory_window
    test_exception=exception("")
    monkeypatch.setattr("utilities.ai.context.get_messages_from_db", lambda table_name, commit_short_sha: test_exception.raise_exception())

    with pytest.raises(Exception):create_context_memory_window(EVENT)# noqa:B017
def test_get_context_memory_window(patched_environment, test_messages, monkeypatch):
    from utilities.ai.context import get_context_memory_window
    monkeypatch.setattr("utilities.ai.context.zlib.decompress", lambda value: b"")
    messages = get_context_memory_window(EVENT)
    assert len(messages) ==1
    assert "content" in messages[0]
    assert "role" in messages[0]

def test_get_context_memory_window_commit_short_sha_condition(patched_environment, test_messages, monkeypatch, caplog):
    from utilities.ai.context import get_context_memory_window
    event=deepcopy(EVENT)
    event["metadata"].pop("commit_short_sha")
    with pytest.raises(ValueError, match="Missing commit_short_sha in event.metadata"):get_context_memory_window(event)

def test_get_context_memory_window_attempt_condition(patched_environment, test_messages):
    from utilities.ai.context import get_context_memory_window
    assert get_context_memory_window(EVENT,-1)==[]
def test_get_context_memory_window_exception(patched_environment, test_messages, monkeypatch, caplog,
                                                exception):
    from utilities.ai.context import get_context_memory_window
    test_exception=exception("message")
    monkeypatch.setattr("utilities.ai.context.get_messages_from_db", lambda table_name, commit_short_sha: test_exception.raise_exception())
    with pytest.raises(Exception):get_context_memory_window(EVENT)# noqa:B017
    assert "waiting 2" in caplog.text
    assert "waiting 4" in caplog.text
