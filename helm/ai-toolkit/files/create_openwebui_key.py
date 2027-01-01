"""Give Open WebUI its own limited LiteLLM key.

Runs once before Open WebUI starts, in Docker Compose and in the Helm chart.
The key can call models but cannot use LiteLLM's admin API, so the master key
never reaches Open WebUI. Safe to re-run: an existing key is left alone.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

ALIAS = "open-webui-managed"
BASE = os.environ.get("LITELLM_URL", "http://litellm:4000").rstrip("/")
MASTER = os.environ.get("LITELLM_MASTER_KEY", "")
KEY = os.environ.get("OPENWEBUI_API_KEY", "")
WAIT_SECONDS = int(os.environ.get("WAIT_SECONDS", "300"))


def call(method, path, body=None):
    request = urllib.request.Request(
        BASE + path,
        method=method,
        data=None if body is None else json.dumps(body).encode(),
        headers={"Authorization": f"Bearer {MASTER}", "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            return response.status, response.read().decode()
    except urllib.error.HTTPError as error:
        return error.code, error.read().decode(errors="replace")


def wait_until_ready():
    deadline = time.monotonic() + WAIT_SECONDS
    while time.monotonic() < deadline:
        try:
            if call("GET", "/health/readiness")[0] == 200:
                return
        except OSError:
            pass
        time.sleep(3)
    sys.exit(f"LiteLLM was not ready at {BASE} after {WAIT_SECONDS}s.")


def main():
    if not KEY:
        print("OPENWEBUI_API_KEY is not set: add a LiteLLM key in Open WebUI yourself.")
        return
    if not KEY.startswith("sk-"):
        sys.exit("OPENWEBUI_API_KEY must start with 'sk-'.")
    if KEY == MASTER:
        sys.exit("OPENWEBUI_API_KEY must not be the LiteLLM master key.")

    wait_until_ready()

    status, _ = call("GET", "/key/info?key=" + urllib.parse.quote(KEY))
    if status == 200:
        print("Open WebUI already has its LiteLLM key.")
        return
    if status in (401, 403):
        sys.exit("LiteLLM rejected LITELLM_MASTER_KEY.")

    # A key we created earlier with another value was rotated: replace it.
    call("POST", "/key/delete", {"key_aliases": [ALIAS]})
    status, text = call(
        "POST", "/key/generate", {"key": KEY, "key_alias": ALIAS, "key_type": "llm_api"}
    )
    if status != 200:
        sys.exit(f"Could not create the Open WebUI key (HTTP {status}): {text[:300]}")
    print("Created a limited LiteLLM key for Open WebUI.")


if __name__ == "__main__":
    main()
