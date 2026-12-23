from __future__ import annotations

import urllib.error
import urllib.request
from collections.abc import Callable, Mapping
from typing import Any

ALLOWED_ORIGIN = "https://allowed.example"
DISALLOWED_ORIGIN = "https://denied.example"
CORS_HEADERS = {
    "access-control-allow-origin",
    "access-control-allow-credentials",
    "access-control-allow-methods",
    "access-control-allow-headers",
    "access-control-max-age",
}


def _vary_tokens(headers: Mapping[str, Any]) -> set[str]:
    values = headers.get_all("Vary") if hasattr(headers, "get_all") else [headers.get("Vary", "")]
    tokens: set[str] = set()
    for value in values:
        if value:
            tokens.update(token.strip().lower() for token in value.split(","))
    return tokens


def _assert_no_cors_headers(headers: Mapping[str, Any]) -> None:
    for name in CORS_HEADERS:
        assert name not in headers


def test_actual_response_allows_configured_origin_and_credentials(server_url: str) -> None:
    request = urllib.request.Request(
        f"{server_url}/health",
        headers={"Origin": ALLOWED_ORIGIN},
    )

    with urllib.request.urlopen(request, timeout=5) as response:
        assert response.status == 200
        assert response.headers["Access-Control-Allow-Origin"] == ALLOWED_ORIGIN
        assert response.headers["Access-Control-Allow-Credentials"] == "true"
        assert "origin" in _vary_tokens(response.headers)
        assert "Access-Control-Allow-Methods" not in response.headers
        assert "Access-Control-Allow-Headers" not in response.headers
        assert "Access-Control-Max-Age" not in response.headers


def test_actual_response_rejects_disallowed_origin(server_url: str) -> None:
    request = urllib.request.Request(
        f"{server_url}/health",
        headers={"Origin": DISALLOWED_ORIGIN},
    )

    with urllib.request.urlopen(request, timeout=5) as response:
        assert response.status == 200
        _assert_no_cors_headers(response.headers)
        assert "origin" in _vary_tokens(response.headers)


def test_actual_response_without_origin_has_no_cors_headers(server_url: str) -> None:
    with urllib.request.urlopen(f"{server_url}/health", timeout=5) as response:
        assert response.status == 200
        _assert_no_cors_headers(response.headers)
        assert "origin" in _vary_tokens(response.headers)


def test_preflight_response_allows_configured_origin(server_url: str) -> None:
    request = urllib.request.Request(
        f"{server_url}/health",
        method="OPTIONS",
        headers={
            "Origin": ALLOWED_ORIGIN,
            "Access-Control-Request-Method": "GET",
            "Access-Control-Request-Headers": "Content-Type",
        },
    )

    with urllib.request.urlopen(request, timeout=5) as response:
        assert response.status == 204
        assert response.headers["Access-Control-Allow-Origin"] == ALLOWED_ORIGIN
        assert response.headers["Access-Control-Allow-Credentials"] == "true"
        assert (
            response.headers["Access-Control-Allow-Methods"]
            == "GET, PATCH, OPTIONS"
        )
        assert (
            response.headers["Access-Control-Allow-Headers"]
            == "Content-Type, X-Test-Header"
        )
        assert response.headers["Access-Control-Max-Age"] == "600"
        assert "origin" in _vary_tokens(response.headers)
        assert "GET" in response.headers["Allow"]


def test_preflight_response_rejects_disallowed_origin(server_url: str) -> None:
    request = urllib.request.Request(
        f"{server_url}/health",
        method="OPTIONS",
        headers={
            "Origin": DISALLOWED_ORIGIN,
            "Access-Control-Request-Method": "GET",
        },
    )

    with urllib.request.urlopen(request, timeout=5) as response:
        assert response.status == 204
        _assert_no_cors_headers(response.headers)
        assert "origin" in _vary_tokens(response.headers)
        assert "GET" in response.headers["Allow"]


def test_preflight_unknown_path_keeps_cors_headers(server_url: str) -> None:
    request = urllib.request.Request(
        f"{server_url}/does-not-exist",
        method="OPTIONS",
        headers={
            "Origin": ALLOWED_ORIGIN,
            "Access-Control-Request-Method": "GET",
        },
    )

    try:
        urllib.request.urlopen(request, timeout=5)
    except urllib.error.HTTPError as error:
        assert error.code == 404
        assert error.headers["Access-Control-Allow-Origin"] == ALLOWED_ORIGIN
        assert error.headers["Access-Control-Allow-Credentials"] == "true"
        assert (
            error.headers["Access-Control-Allow-Methods"]
            == "GET, PATCH, OPTIONS"
        )
        assert (
            error.headers["Access-Control-Allow-Headers"]
            == "Content-Type, X-Test-Header"
        )
        assert error.headers["Access-Control-Max-Age"] == "600"
        assert "origin" in _vary_tokens(error.headers)
    else:
        raise AssertionError("expected 404 response")


def test_wildcard_origin_without_credentials_is_static(
    custom_server: Callable[[dict[str, Any]], str],
) -> None:
    server_url = custom_server(
        {
            "allow_origin": "*",
            "allow_credentials": False,
            "allow_methods": ["GET", "OPTIONS"],
            "allow_headers": ["Content-Type"],
            "max_age": 30,
        }
    )

    request = urllib.request.Request(
        f"{server_url}/health",
        headers={"Origin": "https://any.example"},
    )
    with urllib.request.urlopen(request, timeout=5) as response:
        assert response.status == 200
        assert response.headers["Access-Control-Allow-Origin"] == "*"
        assert "Access-Control-Allow-Credentials" not in response.headers
        assert "Vary" not in response.headers

    preflight = urllib.request.Request(
        f"{server_url}/health",
        method="OPTIONS",
        headers={
            "Origin": "https://any.example",
            "Access-Control-Request-Method": "GET",
        },
    )
    with urllib.request.urlopen(preflight, timeout=5) as response:
        assert response.status == 204
        assert response.headers["Access-Control-Allow-Origin"] == "*"
        assert response.headers["Access-Control-Allow-Methods"] == "GET, OPTIONS"
        assert response.headers["Access-Control-Allow-Headers"] == "Content-Type"
        assert response.headers["Access-Control-Max-Age"] == "30"
        assert "Access-Control-Allow-Credentials" not in response.headers
        assert "Vary" not in response.headers


def test_wildcard_origin_with_credentials_reflects_request_origin(
    custom_server: Callable[[dict[str, Any]], str],
) -> None:
    server_url = custom_server(
        {
            "allow_origin": "*",
            "allow_credentials": True,
            "allow_methods": ["GET", "OPTIONS"],
            "allow_headers": ["Content-Type"],
            "max_age": 0,
        }
    )
    request_origin = "https://dynamic.example"

    request = urllib.request.Request(
        f"{server_url}/health",
        headers={"Origin": request_origin},
    )
    with urllib.request.urlopen(request, timeout=5) as response:
        assert response.status == 200
        assert response.headers["Access-Control-Allow-Origin"] == request_origin
        assert response.headers["Access-Control-Allow-Credentials"] == "true"
        assert "origin" in _vary_tokens(response.headers)

    preflight = urllib.request.Request(
        f"{server_url}/health",
        method="OPTIONS",
        headers={
            "Origin": request_origin,
            "Access-Control-Request-Method": "GET",
        },
    )
    with urllib.request.urlopen(preflight, timeout=5) as response:
        assert response.status == 204
        assert response.headers["Access-Control-Allow-Origin"] == request_origin
        assert response.headers["Access-Control-Allow-Credentials"] == "true"
        assert response.headers["Access-Control-Max-Age"] == "0"
        assert "origin" in _vary_tokens(response.headers)

    no_origin = urllib.request.Request(f"{server_url}/health")
    with urllib.request.urlopen(no_origin, timeout=5) as response:
        assert response.status == 200
        _assert_no_cors_headers(response.headers)
        assert "origin" in _vary_tokens(response.headers)
