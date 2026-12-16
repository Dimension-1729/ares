"""Fixed iOS application policy, installed before importing the bundled agent.

This is not a general Python sandbox. Untrusted code is never accepted: the
agent can call only the reviewed data/network tools below, cannot load plugins,
MCP servers or subprocesses, and writable files cannot become Python modules.
Apple's application sandbox supplies the outer filesystem/network boundary.
"""
from __future__ import annotations

import json
import os
from pathlib import Path
import sys

ALLOWED_TOOLS = frozenset({"web_search", "web_extract", "memory", "todo", "clarify"})
ALLOWED_RPC_METHODS = frozenset({
    "ping", "runtime.describe", "config.get", "config.set",
    "session.create", "session.resume", "session.list", "session.activate",
    "session.events.since", "session.control.read", "session.control",
    "session.mutate", "session.interrupt", "session.steer", "session.stats",
    "prompt.submit", "approval.respond", "approval.pending", "approval.received",
    "clarify.respond", "clarify.lock",
})
BLOCKED_HTTP_PREFIXES = (
    "/api/plugins", "/api/dashboard/agent-plugins", "/api/dashboard/plugins",
    "/api/skills", "/api/mcp", "/api/terminal", "/api/pty", "/api/console",
    "/api/host-terminal", "/api/files", "/api/upload", "/api/git",
    "/api/local-models", "/api/ops", "/api/transfer", "/api/cron",
)
_installed = False


def blocked_http_path(path: str) -> bool:
    # ASGI path is already URL decoded; collapse separators rather than permit
    # an alternate spelling to reach a desktop mutation route.
    normalized = "/" + "/".join(p for p in path.split("/") if p)
    allowed = (
        "/api/health", "/api/status", "/api/local-runtime", "/api/auth",
        "/api/sessions", "/api/config", "/api/env", "/api/model",
        "/api/providers", "/api/profiles/sessions",
    )
    return not any(normalized == p or normalized.startswith(p + "/") for p in allowed)


def install(home: Path, source: Path) -> None:
    global _installed
    if _installed:
        return
    sys.dont_write_bytecode = True
    # Never discover executable user/project/pip plugins, even if a restored
    # config requests them. The iOS profile deliberately excludes ares_phone.
    import hermes_cli.plugins as plugins
    plugins.discover_plugins = lambda *a, **kw: None
    import tools.registry as registry_module
    registry_module._TOOL_MODULES = (
        "tools.clarify_tool", "tools.memory_tool", "tools.todo_tool", "tools.web_tools",
    )
    registry = registry_module.registry
    original_entry = registry.get_entry

    def safe_entry(name, *a, **kw):
        return original_entry(name, *a, **kw) if name in ALLOWED_TOOLS else None

    registry.get_entry = safe_entry
    original_definitions = registry.get_definitions
    registry.get_definitions = lambda names, *a, **kw: original_definitions(set(names) & ALLOWED_TOOLS, *a, **kw)
    original_dispatch = registry.dispatch

    def safe_dispatch(name, args, **kw):
        if name not in ALLOWED_TOOLS:
            return json.dumps({"error": "Tool disabled by bundled iOS policy", "error_type": "ios_policy"})
        return original_dispatch(name, args, **kw)

    registry.dispatch = safe_dispatch
    # No platform/config setting can re-enable process execution. Imports from
    # mutable app data are refused independently of plugin discovery/config.
    home = home.resolve()
    source = source.resolve()

    def audit(event, args):
        if event in {"subprocess.Popen", "os.system", "os.posix_spawn", "os.fork", "os.exec", "pty.spawn"}:
            raise PermissionError("Process execution disabled by bundled iOS policy")
        if event == "exec":
            filename = getattr(args[0], "co_filename", "")
            if filename and filename.startswith(str(home.parent)):
                path = Path(filename).resolve()
                if not path.is_relative_to(source):
                    raise PermissionError("Executable app data disabled by bundled iOS policy")

    sys.addaudithook(audit)
    _installed = True
