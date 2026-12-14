"""ares_browser_view — Hermes plugin: live view of the host's Camofox browser for the Ares app.

Install on the Hermes host that runs the browser: copy this directory to
``~/.hermes/plugins/ares_browser_view``, add ``ares_browser_view`` to ``plugins.enabled`` and restart
the dashboard (docs/host-browser-view.md in the Ares repository). The work is the dashboard router in
``dashboard/plugin_api.py``; this module registers no tools and no hooks.
"""
from __future__ import annotations

PLUGIN_NAME = "ares_browser_view"


def register(ctx) -> None:  # noqa: ARG001 - nothing to register: the dashboard mounts the router
    return None


__all__ = ["PLUGIN_NAME", "register"]
