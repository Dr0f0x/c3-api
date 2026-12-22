from __future__ import annotations

import socket
from urllib.parse import urlsplit


def _send_raw(
    server_url: str,
    request: bytes,
    timeout: float = 5.0,
) -> tuple[int, dict[str, list[str]], bytes]:
    parts = urlsplit(server_url)
    host = parts.hostname or "127.0.0.1"
    port = parts.port or 80

    chunks: list[bytes] = []
    with socket.create_connection((host, port), timeout=timeout) as sock:
        sock.settimeout(timeout)
        sock.sendall(request)
        while True:
            try:
                chunk = sock.recv(4096)
            except TimeoutError:
                break
            if not chunk:
                break
            chunks.append(chunk)

    raw = b"".join(chunks)
    head, separator, body = raw.partition(b"\r\n\r\n")
    assert separator, f"malformed HTTP response: {raw!r}"

    lines = head.split(b"\r\n")
    status = int(lines[0].split(b" ")[1])
    headers: dict[str, list[str]] = {}
    for line in lines[1:]:
        name, _, value = line.partition(b":")
        headers.setdefault(name.decode("latin-1").lower(), []).append(
            value.decode("latin-1").strip()
        )
    return status, headers, body


def test_lowercase_content_length_is_parsed(server_url: str) -> None:
    request = (
        b"POST /echo-body HTTP/1.1\r\n"
        b"Host: 127.0.0.1\r\n"
        b"content-length: 5\r\n"
        b"connection: close\r\n"
        b"\r\n"
        b"hello"
    )
    status, headers, body = _send_raw(server_url, request)

    assert status == 200
    assert body == b"hello"
    assert headers["content-length"] == ["5"]


def test_lowercase_transfer_encoding_is_parsed(server_url: str) -> None:
    request = (
        b"POST /echo-body HTTP/1.1\r\n"
        b"Host: 127.0.0.1\r\n"
        b"transfer-encoding: chunked\r\n"
        b"connection: close\r\n"
        b"\r\n"
        b"5\r\nhello\r\n"
        b"0\r\n\r\n"
    )
    status, headers, body = _send_raw(server_url, request)

    assert status == 200
    assert body == b"hello"
    assert headers["content-length"] == ["5"]


def test_lowercase_cookie_header_is_parsed(server_url: str) -> None:
    request = (
        b"GET /cookie HTTP/1.1\r\n"
        b"Host: 127.0.0.1\r\n"
        b"cookie: session=abc\r\n"
        b"connection: close\r\n"
        b"\r\n"
    )
    status, headers, body = _send_raw(server_url, request)

    assert status == 200
    assert body == b"abc"


def test_lowercase_set_cookie_header_is_emitted_per_value(server_url: str) -> None:
    request = (
        b"GET /set-cookie HTTP/1.1\r\n"
        b"Host: 127.0.0.1\r\n"
        b"connection: close\r\n"
        b"\r\n"
    )
    status, headers, body = _send_raw(server_url, request)

    assert status == 200
    assert body == b"ok"
    assert headers["set-cookie"] == ["a=1", "b=2"]
