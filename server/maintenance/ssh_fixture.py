#!/usr/bin/env python3
"""Task-owned loopback SSHD. Generated memory-only key, synthetic old checkout.

Transport and real production-runner refusal proof only. It does NOT pretend
this macOS host has Linux systemd or fabricate native gateway lifecycle status.
Requires paramiko in an isolated test environment, not an app dependency.
"""

import base64
import hashlib
import json
from pathlib import Path
import re
import socket
import subprocess
import sys
import threading

import paramiko

from test_runner import MaintenanceFilesTest


class Server(paramiko.ServerInterface):
    def __init__(self):
        self.command = None
        self.event = threading.Event()

    def check_auth_password(self, username, password):
        return (
            paramiko.AUTH_SUCCESSFUL
            if (username, password) == ("fixture", "ares-synthetic-test-only")
            else paramiko.AUTH_FAILED
        )

    def get_allowed_auths(self, username):
        return "password"

    def check_channel_request(self, kind, chanid):
        return (
            paramiko.OPEN_SUCCEEDED
            if kind == "session"
            else paramiko.OPEN_FAILED_ADMINISTRATIVELY_PROHIBITED
        )

    def check_channel_exec_request(self, channel, command):
        try:
            command = command.decode("ascii")
        except UnicodeDecodeError:
            return False
        match = re.fullmatch(
            r"PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin python3 - (stage|apply|activate|rollback|receipt) ([0-9a-f-]{36})",
            command,
        )
        if match is None:
            return False
        self.command = match.groups()
        self.event.set()
        return True


def main():
    MaintenanceFilesTest.setUpClass()
    fixture = MaintenanceFilesTest("test_payload_hash_and_path_allowlist")
    fixture.setUp()
    key = paramiko.RSAKey.generate(2048)
    pin = "SHA256:" + base64.b64encode(
        hashlib.sha256(key.asbytes()).digest()
    ).decode().rstrip("=")
    listener = socket.socket()
    listener.bind(("127.0.0.1", 0))
    listener.listen(8)
    listener.settimeout(0.2)
    stop = threading.Event()
    workers = []
    trusted = (
        Path(__file__).resolve().parents[2] / "server/maintenance/embedded-runner.py"
    ).read_bytes()

    def handle(connection):
        transport = paramiko.Transport(connection)
        transport.add_server_key(key)
        try:
            server = Server()
            transport.start_server(server=server)
            channel = transport.accept(timeout=10)
            if channel is None or not server.event.wait(10):
                return
            body = bytearray()
            while True:
                chunk = channel.recv(32768)
                if not chunk:
                    break
                body.extend(chunk)
                if len(body) > 2 * 1024 * 1024:
                    return
            if bytes(body) != trusted:
                return
            # Preserve inherited delegated markers. Only the owned HOME changes;
            # never remove a marker or run a live/native gateway for this probe.
            import os

            env = dict(
                os.environ, HOME=str(fixture.directory), PYTHONDONTWRITEBYTECODE="1"
            )
            result = subprocess.run(
                [sys.executable, "-B", "-", *server.command],
                input=bytes(body),
                env=env,
                capture_output=True,
                timeout=30,
            )
            channel.sendall(result.stdout)
            channel.send_exit_status(result.returncode)
            channel.shutdown_write()
        except (EOFError, OSError, paramiko.SSHException):
            pass  # Wrong-pin refusal intentionally terminates the handshake.
        finally:
            transport.close()

    def accept():
        while not stop.is_set():
            try:
                connection, _ = listener.accept()
            except socket.timeout:
                continue
            except OSError:
                return
            thread = threading.Thread(target=handle, args=(connection,), daemon=True)
            workers.append(thread)
            thread.start()

    thread = threading.Thread(target=accept, daemon=True)
    thread.start()
    print(
        json.dumps(
            {
                "host": "127.0.0.1",
                "port": listener.getsockname()[1],
                "pin": pin,
                "proof": "real_ssh_production_runner_refusal_not_native_lifecycle",
            }
        ),
        flush=True,
    )
    try:
        sys.stdin.readline()
    finally:
        stop.set()
        listener.close()
        thread.join(timeout=2)
        for worker in workers:
            worker.join(timeout=35)
        fixture.tearDown()
        MaintenanceFilesTest.tearDownClass()


if __name__ == "__main__":
    main()
