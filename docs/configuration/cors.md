# CORS

Cross-Origin Resource Sharing (CORS) lets a browser make cross-origin requests
when the server allows them. CORS settings live in `config.cors` and map to
the top-level `cors` section of `c3api.conf.json`. CORS support is disabled by
default.

## Options

Each option is a field on `config.cors` with the same name as the JSON key:

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `enabled` | `bool` | `false` | Enables the built-in CORS middleware. |
| `allow_origin` | `String` | `"*"` | Allowed origin, or `"*"` for any origin. |
| `allow_credentials` | `bool` | `false` | Sends `Access-Control-Allow-Credentials`. |
| `allow_methods` | `HttpVerb[]` | `GET`, `POST`, `OPTIONS` | Methods sent on preflight. |
| `allow_headers` | `String[]` | `Content-Type` | Headers sent on preflight. |
| `max_age` | `int` | `0` | Preflight cache lifetime in seconds. |

`allow_methods` is a JSON array of HTTP method names, parsed into `HttpVerb`
values. Supported names are `HEAD`, `GET`, `PATCH`, `POST`, `PUT`, `DELETE`,
`OPTIONS`, `TRACE`, and `CONNECT`. `allow_headers` is a JSON array of header
name strings. If an array option is missing, is not an array, or contains an
invalid entry, a warning is logged and the default list is used.

`allow_origin` is compared against the request's `Origin` header. `"*"` allows
any origin; a value such as `"https://app.example.com"` only allows requests
whose `Origin` matches exactly. Requests with a missing or disallowed `Origin`
still run normally, but receive no `Access-Control-Allow-*` headers.

`allow_credentials` adds `Access-Control-Allow-Credentials: true` to allowed
responses. Because CORS forbids `Access-Control-Allow-Origin: *` on
credentialed responses, combining `"*"` with `allow_credentials = true` makes
the middleware echo the request's `Origin` instead of `"*"` and add
`Vary: Origin`. This allows any origin to make credentialed requests; prefer a
specific `allow_origin` for credentialed production use.

`max_age` is a non-negative integer number of seconds sent as
`Access-Control-Max-Age` on allowed preflight responses. A missing, invalid,
or negative value logs a warning and falls back to `0`.

```json
{
  "cors": {
    "enabled": true,
    "allow_origin": "https://app.example.com",
    "allow_credentials": true,
    "allow_methods": ["GET", "POST", "OPTIONS"],
    "allow_headers": ["Content-Type", "Authorization"],
    "max_age": 600
  }
}
```

Or configure it in code before passing the configuration to `Server.init()`:

```c3
import c3api::http;

config.cors.enabled = true;
config.cors.allow_origin = "https://app.example.com".copy(tmem);
config.cors.allow_credentials = true;
config.cors.max_age = 600;
config.cors.allow_methods = alloc::new_array(tmem, HttpVerb, 3);
config.cors.allow_methods[0] = HttpVerb.GET;
config.cors.allow_methods[1] = HttpVerb.POST;
config.cors.allow_methods[2] = HttpVerb.OPTIONS;
config.cors.allow_headers = alloc::new_array(tmem, String, 2);
config.cors.allow_headers[0] = "Content-Type".copy(tmem);
config.cors.allow_headers[1] = "Authorization".copy(tmem);
```

## Request behavior

When `cors.enabled` is `true`, `Server.init()` registers the built-in CORS
middleware on the root path. For each routed request the middleware checks the
request's `Origin` header:

- When the origin is allowed, the response includes
  `Access-Control-Allow-Origin`, set to the configured origin or to `"*"` for
  a non-credentialed wildcard. When `allow_credentials` is `true`, the
  response also includes `Access-Control-Allow-Credentials: true`.
- When the origin is missing or not allowed, no `Access-Control-Allow-*`
  headers are added. The request still continues through the normal pipeline.
- When an allowed request uses `OPTIONS`, the response also includes
  `Access-Control-Allow-Methods`, `Access-Control-Allow-Headers`, and
  `Access-Control-Max-Age`. These preflight headers are not added to regular
  method responses.

When the response headers depend on the request origin — when `allow_origin`
is a specific origin or when a wildcard is combined with credentials — the
middleware adds `Vary: Origin`, preserving any existing `Vary` values. A
non-credentialed wildcard sends `Access-Control-Allow-Origin: *` to all routed
responses and does not need `Vary: Origin`.

For `OPTIONS` requests the middleware then continues the pipeline. The
server's normal `OPTIONS` handling still runs: a path with registered routes
returns `204 No Content` with an `Allow` header, and an unknown path returns
the standard 404 response. The configured CORS headers remain on that response.
CORS is enforced by browsers; non-browser clients can still call routes even
when their `Origin` is not allowed.

## See also

- [Configuration overview](overview.md) — loading, defaults, and ownership.
- [Middleware](../routing/middleware.md) — custom middleware and built-ins.
- [HTTP methods](../routing/http_methods.md#options-requests) — OPTIONS handling.
- [Headers](../http/headers.md) — response header helpers.
