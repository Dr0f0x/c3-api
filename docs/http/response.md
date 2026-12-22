# Response

Every middleware and handler receives an `HttpResponse*` to fill in. The server
serializes and sends it after the pipeline finishes.

| Field | Type | Description |
| --- | --- | --- |
| `status` | `HttpStatus` | Response status code and reason phrase. |
| `headers` | `HttpHeaders` | Response headers. |
| `body` | `char[]` | Response body bytes. |

Always set `status` before returning. A response starts with
`HttpStatus.UNKNOWN`, which serializes as status code `0`, the server does not
substitute `200 OK` or any other status code automatically.

```c3
res.status = HttpStatus.CREATED;
res.body = "created";
```

## Writing a body

You can directly assign a string, a formatted string, or a byte array to `res.body`:

```c3
res.status = HttpStatus.OK;
res.headers.set_header_value("Content-Type", "text/plain; charset=utf-8");
res.body = string::format(allocator, "Hello %s!", name);
```

The body is sent as raw bytes. Assigning `res.body` does not set a
`Content-Type` header or append a charset. Set the header yourself, as in the
example above. Use the [serialization helpers](#serialization-helpers) below to also set a
complete `Content-Type`, including charset.

The only part is written automatically by the server is `Content-Length`,
you do not need set it manually. See [Headers](headers.md#wire-format) for
how it is calculated and what happens with empty bodies.

## Serialization helpers

The response module provides helpers for common response formats. Each helper
sets the `Content-Type` header and replaces the body. It does not change the
status code.

| Helper | Content-Type | Notes |
| --- | --- | --- |
| `response::as_text(res, allocator, value)` | `text/plain; charset=utf-8` | Formats a `Printable` value as text. |
| `response::as_json{Type}(res, allocator, value)` | `application/json; charset=utf-8` | Marshals a struct as JSON. |
| `response::as_xml{Type}(res, allocator, value)` | `application/xml; charset=utf-8` | Marshals a struct as XML. |
| `response::as_form{Type}(res, allocator, value)` | `application/x-www-form-urlencoded; charset=utf-8` | Marshals a struct as form data. |

```c3
import c3api;
import c3api::http::response;

fn void hello(
    void* self = null,
    Allocator allocator,
    HandlerContext* ctx,
    HttpRequest* req,
    HttpResponse* res,
)
{
    res.status = HttpStatus.OK;
    response::as_text(res, allocator, "Hello from c3-api");
}
```

For more details on JSON, XML, and form serialization, see [JSON](encoding/json.md),
[XML](encoding/xml.md), and [Forms](encoding/forms.md).

## Status codes

`HttpStatus` is an enum of standard HTTP status codes. The enum stores both the
numeric code and the reason phrase, and includes the complete set of standard
1xx–5xx responses.

Some commonly used values:

| Enum value | Code |
| --- | --- |
| `HttpStatus.OK` | 200 |
| `HttpStatus.CREATED` | 201 |
| `HttpStatus.NO_CONTENT` | 204 |
| `HttpStatus.MOVED_PERMANENTLY` | 301 |
| `HttpStatus.FOUND` | 302 |
| `HttpStatus.NOT_MODIFIED` | 304 |
| `HttpStatus.BAD_REQUEST` | 400 |
| `HttpStatus.UNAUTHORIZED` | 401 |
| `HttpStatus.FORBIDDEN` | 403 |
| `HttpStatus.NOT_FOUND` | 404 |
| `HttpStatus.METHOD_NOT_ALLOWED` | 405 |
| `HttpStatus.CONFLICT` | 409 |
| `HttpStatus.PAYLOAD_TOO_LARGE` | 413 |
| `HttpStatus.UNSUPPORTED_MEDIA_TYPE` | 415 |
| `HttpStatus.UNPROCESSABLE_CONTENT` | 422 |
| `HttpStatus.TOO_MANY_REQUESTS` | 429 |
| `HttpStatus.INTERNAL_SERVER_ERROR` | 500 |
| `HttpStatus.NOT_IMPLEMENTED` | 501 |
| `HttpStatus.BAD_GATEWAY` | 502 |
| `HttpStatus.SERVICE_UNAVAILABLE` | 503 |
| `HttpStatus.GATEWAY_TIMEOUT` | 504 |

## Headers and cookies

Set response headers through `res.headers`:

```c3
res.headers.set_header_value("Cache-Control", "no-store");
res.headers.add_header_value("Vary", "Origin");
```

See [Headers](headers.md) for the full header API and [Cookies](cookies.md) for the higher-level `res.set_cookie(...)` convenience API.

## Response sending

After the middleware and handler finish, the server writes:

1. the status line, for example `HTTP/1.1 200 OK`;
2. all response headers;
3. the body, when present.

Header serialization details, including multiple values and `Set-Cookie`, are
covered in [Headers](headers.md#wire-format).

!!! note "Response data lifetime"
    The server resets the response object between keep-alive requests. Do not retain references to response headers or body data after the handler returns.

## See also

- [Request](request.md) — inspect the incoming request.
- [Headers](headers.md) — read and write header values.
- [Cookies](cookies.md) — set cookies and cookie attributes.
- [JSON](encoding/json.md) — JSON binding and serialization.
- [XML](encoding/xml.md) — XML binding and serialization.
- [Forms](encoding/forms.md) — form binding and serialization.
