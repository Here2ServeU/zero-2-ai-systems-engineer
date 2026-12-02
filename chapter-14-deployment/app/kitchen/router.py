"""The laptop's traffic splitter: an nginx config that sends N% of customers to the canary.

In the cloud, Argo Rollouts does this by changing how many pods run each
version. On the laptop, nginx's split_clients does it per request.
"""

from __future__ import annotations

TEMPLATE = """# Written by `make` (kitchen.router). Canary share: {weight}%
events {{}}
http {{
  access_log off;
  upstream stable {{ server stable:8000; }}
  upstream canary {{ server canary:8000; }}
  # Every request gets a random ID; the ID decides which kitchen cooks it.
  split_clients "${{request_id}}" $kitchen {{
{split}
  }}
  server {{
    listen 80;
    location / {{
      proxy_pass http://$kitchen;
      add_header X-Kitchen $kitchen always;
    }}
  }}
}}
"""


def render(canary_weight: int) -> str:
    if not 0 <= canary_weight <= 100:
        raise ValueError("canary_weight must be 0-100")
    if canary_weight == 0:
        split = "    * stable;"
    elif canary_weight == 100:
        split = "    * canary;"
    else:
        split = f"    {canary_weight}% canary;\n    * stable;"
    return TEMPLATE.format(weight=canary_weight, split=split)
