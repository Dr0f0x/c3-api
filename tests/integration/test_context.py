from __future__ import annotations

import socket
from urllib.parse import urlsplit


def _read_response(stream) -> tuple[int, dict[str, list[str]], bytes]:
    status_line = stream.readline()
    assert status_line.startswith(b"HTTP/1.1 "), status_line
    status = int(status_line.split(b" ")[1])

    headers: dict[str, list[str]] = {}
    while True:
        line = stream.readline()
        assert line, "connection closed while reading response headers"
        if line in (b"\r\n", b"\n"):
            break
        name, _, value = line.partition(b":")
        headers.setdefault(name.decode("latin-1").lower(), []).append(
            value.decode("latin-1").strip()
        )

    length = int(headers.get("content-length", ["0"])[0])
    return status, headers, stream.read(length)


def test_context_is_reset_between_keep_alive_requests(server_url: str) -> None:
    parts = urlsplit(server_url)
    host = parts.hostname or "127.0.0.1"
    port = parts.port or 80

    with socket.create_connection((host, port), timeout=5) as sock:
        sock.settimeout(5)
        stream = sock.makefile("rb")

        sock.sendall(
            b"GET /context-scope HTTP/1.1\r\n"
            b"Host: 127.0.0.1\r\n"
            b"connection: keep-alive\r\n"
            b"\r\n"
        )
        first_status, _, first_body = _read_response(stream)
        assert first_status == 200
        assert first_body == b"clean"

        sock.sendall(
            b"GET /context-scope HTTP/1.1\r\n"
            b"Host: 127.0.0.1\r\n"
            b"connection: close\r\n"
            b"\r\n"
        )
        second_status, _, second_body = _read_response(stream)
        assert second_status == 200
        assert second_body == b"clean"
