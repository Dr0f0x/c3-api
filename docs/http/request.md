# Request

Every middleware and handler receives the parsed request as an
`HttpRequest*` containing the request line, headers, and body.

## Fields

| Field | Type | Description |
| --- | --- | --- |
| `method` | `HttpVerb` | Parsed request method, such as `HttpVerb.GET` or `HttpVerb.POST`. |
| `uri` | `String` | Request path with the query string removed. |
| `headers` | `HttpHeaders` | Request headers. See [Headers](headers.md). |
| `query` | `HttpQueryParams` | Query parameters parsed from the URI. |
| `params` | `HttpPathParams` | Path parameters captured by the matched route. |
| `body` | `char[]` | Request body bytes. Chunked bodies are decoded first. |
| `bytes` | `List{char}` | Underlying read buffer. Intended for protocol internals and diagnostics. |

`req.uri` is stored as received: it is not normalized or percent-decoded but does not contain the query. For example when accessing `GET /search?q=c3`, `req.uri` is only `/search`. The value of `q` is available
through `req.query["q"]` instead.

## Method and URI

`req.method` is an `HttpVerb` value. The router selects handlers by method and
path, so a handler normally runs for only the methods it was registered for.
The single exception are `HEAD` requests which can also reach a matching `GET` handler; see
[HTTP methods](../routing/http_methods.md#head-requests). Check `req.method`
when one handler serves several methods or explicitly needs to distinguish `HEAD` from
`GET`.

## Request body

`req.body` contains the message body exactly as received, after HTTP transfer
decoding. A `Content-Length` body and a `Transfer-Encoding: chunked` body both
arrive in `req.body` as the decoded byte sequence. The server does not
decompress content encodings or interpret the body according to its
`Content-Type` automatically.

`req.body` is a view into the raw buffer `req.bytes`; the server does not copy
it. It is valid until request processing completes. Treat both as read-only,
and copy the bytes to a longer-lived allocator if they need to outlive the
handler.

!!! info "Prefer `req.body` over `req.bytes`"
    In most cases, you should rarely need to access `req.bytes` directly, as doing so bypasses the convenience and abstractions provided by c3-api.

```c3
String text = (String)req.body;
```

Casting `req.body` to `String` creates a string view over the received bytes without validating that they contain valid UTF-8 or text. For binary data, work with `req.body` directly. If the body contains JSON, XML, or form data, use the struct binding helpers instead. See [Struct binding](encoding/binding.md) for available functions and field attributes.

## Query and path parameters

Query parameters are parsed from the URI when the request is read, and path
parameters are captured when the router matches a route. Both are exposed
through `req.query` and `req.params`, which are essentially string-to-string
maps with `String?` values. Consequently, both lookups return `String?`.

```c3
String? q = req.query["q"];
String id = req.params["id"]!!;
```

See [Path & query parameters](../routing/parameters.md) for parsing rules,
when it is safe to unwrap a value with `!!`, and percent-decoding behavior.

## Headers and cookies

Request headers are exposed through `req.headers`, and request cookies through
`req.get_cookie(...)`. See [Headers](headers.md) for the lookup API and
[Cookies](cookies.md) for the `Cookie` header helpers.

## Request parsing

The server currently only accepts HTTP/1.1 requests. The parser:

- reads the request line and header section up to the first `\r\n\r\n`;
- requires a method, URI, and HTTP version;
- resolves the body from `Transfer-Encoding: chunked` when present, otherwise
  from `Content-Length`;
- rejects malformed requests, unknown method tokens, and unsupported protocol
  versions before a handler runs.

A malformed request receives `400 Bad Request` and an invalid method receives
`405 Method Not Allowed` when a response can still be written. Requests that
exceed the configured read limit are rejected. See
[Server & HTTP configuration](../configuration/server_http.md) for
`max_read_size` and keep-alive settings.

!!! info "Request size limits"

    The limit is applied while reading the request. It includes the request
    line, headers, and body, so large headers reduce the space available for a
    body.

!!! note "Request data lifetime"
    The server reuses request objects between keep-alive requests on the same connection. Do not retain references to request data after the handler returns. For allocator and `tmem` lifetimes, see [Handlers](../routing/handlers.md#handler-parameters).

## See also

- [Response](response.md) — build status lines, headers, and bodies.
- [Headers](headers.md) — read and write header values.
- [Path & query parameters](../routing/parameters.md) — route matching and
  parameter rules.
- [Struct binding](encoding/binding.md) — bind requests and serialize responses with C3 structs.
- [Cookies](cookies.md) — read and set HTTP cookies.
