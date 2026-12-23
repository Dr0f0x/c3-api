# Configuration Overview

c3-api is configured through `config::Config` from the `c3api::config`
module. A `Config` value holds the network binding settings at the top level
and nested configuration structs for HTTP behavior, CORS, concurrency, and
logging. The same fields are used whether the configuration is loaded from a
JSON file or built in C3 code.

## How the server receives configuration

`Server.init()` accepts an optional configuration pointer:

| Approach | Call | Ownership |
| --- | --- | --- |
| Automatic file loading | `server.init(tmem)` | Server loads and owns the config. |
| Caller-supplied config | `server.init(tmem, &config)` | Caller keeps ownership. |

When no configuration is passed, `Server.init()` loads `c3api.conf.json`
from the current working directory. If the file does not exist, it is created
with the default settings. The server frees this configuration in
`server.free()`.

When a configuration pointer is passed, the server stores that pointer instead
of copying the configuration. Keep it alive until `server.free()` has run, and
free it afterwards:

```c3
import c3api;
import c3api::config;

fn int main(String[] args)
{
    config::Config config;
    config.from_file(tmem);
    defer config.free(tmem);

    c3api::Server server;
    server.init(tmem, &config)!!;
    defer server.free();

    server.run()!!;
    return 0;
}
```

`defer` runs in reverse order, so `server.free()` runs before `config.free()`.
The same rule applies when a custom logger or other server dependencies are
supplied directly.

`server.get_config()` returns a pointer to the active configuration. Treat it
as read-only after initialization. `Server.init()` reads the CORS and logging
settings to set up middleware and the default logger, while `Server.run()`
reads the binding, HTTP, and concurrency settings when it starts. Change
relevant settings before calling `server.init()`.

## Loading from a file

```c3
fn void Config.from_file(
    &self,
    Allocator allocator,
    Path file = DEFAULT_CONF_PATH,
    bool create_if_missing = true
)
```

| Parameter | Default | Purpose |
| --- | --- | --- |
| `allocator` | — | Allocator for copied strings. Pass the same allocator to `free`. |
| `file` | `config::DEFAULT_CONF_PATH` | JSON config path, `"c3api.conf.json"` by default. |
| `create_if_missing` | `true` | Write the default file when the path does not exist. |

`Config.from_file()` is the helper used by `Server.init()` when no
configuration is supplied. Its behavior is:

- A relative path is resolved from the current working directory.
- When the file is missing and `create_if_missing` is `true`, the default
  configuration is written to that path and the same defaults are loaded.
- When the file is missing and `create_if_missing` is `false`, an error is
  printed and the in-memory defaults are used without creating a file.
- When JSON parsing fails, an error is printed and the in-memory defaults are
  used. The existing file is not overwritten.
- Missing or invalid individual values fall back to their defaults with a
  warning. Unknown JSON keys are also reported with a warning and ignored.

Use `Config.parse_from_file(allocator, path)` when the caller needs to handle
errors as an optional result instead of falling back to defaults. On success it
populates the configuration from the file, on failure it faults. Use
`config::write_to_file(&config, path)` to serialize the current configuration
to JSON. It creates missing parent directories.

```c3
import std::io::path;

config::Config config;
config.from_file(tmem, path::tnew("config/app.json")!!, false);
defer config.free(tmem);

c3api::Server server;
server.init(tmem, &config)!!;
defer server.free();
```

## Building configuration in code

`Config.from_default(allocator)` fills a configuration from the compiled-in
defaults without touching the filesystem. Modify the fields you need, then
pass the configuration to `Server.init()`:

```c3
import c3api;
import c3api::config;
import c3api::concurrency;

fn int main(String[] args)
{
    config::Config config;
    config.from_default(tmem);
    defer config.free(tmem);

    config.port = 9000;
    config.http.keep_alive.enabled = false;
    config.cors.enabled = true;
    config.concurrency.mode = ConcurrencyMode.THREAD_POOL;
    config.logging.file.enabled = true;

    c3api::Server server;
    server.init(tmem, &config)!!;
    defer server.free();

    server.run()!!;
    return 0;
}
```

Owned string and array fields are released by `config.free(allocator)`. When
loading from a file or from defaults, the supplied allocator owns those
allocations. If you replace a string or array field in code, allocate the
replacement with the same allocator so it can be freed safely. The old value
is not freed automatically by the assignment.

## Configuration file format

The default `c3api.conf.json` contains:

```json
{
  "address": "127.0.0.1",
  "port": 8080,
  "tcp_backlog": 10000,
  "http": {
    "trace_enabled": false,
    "max_read_size": 5242880,
    "keep_alive": {
      "enabled": true,
      "max_requests_per_connection": 500,
      "idle_timeout_ms": 10000
    }
  },
  "cors": {
    "enabled": false,
    "allow_methods": ["GET", "POST", "OPTIONS"],
    "allow_headers": ["Content-Type"],
    "allow_origin": "*",
    "allow_credentials": false,
    "max_age": 0
  },
  "concurrency": {
    "mode": "THREAD_POOL",
    "thread_pool": {
      "max_threads": 32,
      "queue_capacity": 10000,
      "keep_alive_ms": 30000
    }
  },
  "logging": {
    "console": {
      "enabled": true,
      "min_level": "INFO"
    },
    "file": {
      "enabled": false,
      "min_level": "INFO"
    }
  }
}
```

| JSON key | `Config` field | Guide |
| --- | --- | --- |
| `address`, `port`, `tcp_backlog` | top-level fields | [Server & HTTP](server_http.md) |
| `http` | `config.http` | [Server & HTTP](server_http.md) |
| `cors` | `config.cors` | [CORS](cors.md) |
| `concurrency` | `config.concurrency` | [Concurrency mode](concurrency_mode.md) |
| `logging` | `config.logging` | [Logging](logging.md) |

Enum-valued options (`concurrency.mode` and logging `min_level`) use uppercase
strings matching their C3 enum names. CORS list options use JSON arrays:
`cors.allow_methods` contains HTTP method names parsed into `HttpVerb` values,
and `cors.allow_headers` contains header name strings. `cors.max_age` is a
non-negative integer in seconds.

## See also

- [Server & HTTP](server_http.md) — binding, keep-alive, request limits, TRACE.
- [CORS](cors.md) — cross-origin response headers.
- [Concurrency mode](concurrency_mode.md) — thread pool and per-request modes.
- [Logging](logging.md) — default console and file sinks.
- [Server](../server.md) — initialization, ownership, and lifecycle.
- [Logger](../logging/logger.md) — logging API and sink configuration.
