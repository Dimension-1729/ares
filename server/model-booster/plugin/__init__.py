"""Hermes lifecycle entrypoint. The booster runs from launchd (model_booster.cli tick); the plugin
only contributes authenticated dashboard routes (dashboard/plugin_api.py). No hooks, no tools."""


def register(ctx):  # noqa: ARG001 - nothing to register in the agent/gateway processes
    return None
