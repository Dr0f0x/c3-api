# Server & HTTP

These settings control the listener and HTTP/1.1 connection behavior. Binding
options live directly on `config::Config`, while request and keep-alive
settings live under `config.http`. See [Configuration overview](overview.md)
for how to load and own a `Config`.

## Binding and listen backlog

| Option | Default | Purpose |
| --- | --- | --- |
| `address` | `"127.0.0.1"` | IPv4 address to bind. |
| `port` | `8080` | TCP port to listen on. |
| `tcp_backlog` | `10000` | Pending connection queue passed to `listen`. |

These top-level JSON keys map to `config.address`, `config.port`, and
`config.tcp_backlog`. `address` defaults to loopback, so the server is
reachable only from the same machine. Set it to `"0.0.0.0"` to accept
connections on all IPv4 interfaces, such as when running in a container.

```json
{
  "address": "0.0.0.0",
  "port": 9000,
  "tcp_backlog": 2048
}
```

If binding fails, `server.run()` logs the error and returns without entering
the accept loop. These values are read when `server.run()` starts.

## Request size limit

`http.max_read_size` maps to `config.http.max_read_size` and defaults to
`5242880` bytes (5 MiB). It caps the number of bytes buffered for one request.
The limit covers the request line, headers, and body together, not just the
body. A request that reaches the limit is rejected before a handler runs.
Increase the limit if clients may send larger payloads:

```json
{
  "http": {
    "max_read_size": 10485760
  }
}
```

## Keep-alive

`config.http.keep_alive` controls persistent HTTP/1.1 connections:

| Option | Default | Purpose |
| --- | --- | --- |
| `enabled` | `true` | Reuse a connection for multiple requests. |
| `max_requests_per_connection` | `500` | Requests served on one connection before closing. |
| `idle_timeout_ms` | `10000` | Timeout while waiting for request data. |

These JSON keys map to fields on `config.http.keep_alive`. When keep-alive is
enabled, each accepted connection can process sequential requests until the
request limit is reached, the client sends `Connection: close`, a response
requires closing the connection, the idle timeout expires, or an error occurs.
Each request gets a fresh request context seeded from the server's initial
context, so request-local context values do not leak into the next request on
the same connection. With `enabled` set to `false`, the server processes one
request per accepted connection and closes it afterward.

`idle_timeout_ms` is stored as a `Duration` in `config.http.keep_alive`, but is
written as a number of milliseconds in JSON. The timeout limits how long the
server waits for request data before closing the connection.

```json
{
  "http": {
    "keep_alive": {
      "enabled": true,
      "max_requests_per_connection": 100,
      "idle_timeout_ms": 5000
    }
  }
}
```

In code, toggle keep-alive directly or assign a duration:

```c3
import std::time;

config.http.keep_alive.enabled = true;
config.http.keep_alive.max_requests_per_connection = 100;
config.http.keep_alive.idle_timeout_ms = (Duration)(5000 * time::MS);
```

## TRACE requests

`http.trace_enabled` maps to `config.http.trace_enabled` and defaults to
`false`. It controls the HTTP `TRACE` method. It is not related to the `TRACE`
log level or debug logging. The server handles `TRACE` itself before route
matching:

- When `false`, `TRACE` requests receive `405 Method Not Allowed` and the
  connection is closed.
- When `true`, `TRACE` requests receive `200 OK` with a body that echoes the
  request line, headers, and body. No route handler is called.

```json
{
  "http": {
    "trace_enabled": true
  }
}
```

!!! warning "`TRACE` can expose sensitive request data"

    A `TRACE` response echoes headers such as `Cookie` and `Authorization`
    back to the client. Enable it only for controlled debugging on trusted
    networks, and disable it again when finished. See
    [TRACE requests](../routing/http_methods.md#trace-requests) for details.

## See also

- [Configuration overview](overview.md) — loading, defaults, and ownership.
- [Concurrency mode](concurrency_mode.md) — connection dispatch.
- [Request](../http/request.md) — request fields and parsing behavior.
- [HTTP methods](../routing/http_methods.md) — HEAD, OPTIONS, and TRACE handling.
