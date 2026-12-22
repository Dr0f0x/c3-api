# Cookies

Cookies are exchanged through the `Cookie` request header and the `Set-Cookie`
response header. While you could set and parse the headers completely manually c3-api
provides helpers for reading request cookies and building response cookies with typed options.

## Reading cookies

`req.get_cookie(name)` returns `String?` and faults with `COOKIE_NOT_SET` when
the cookie is absent:

```c3
String? last_visit = req.get_cookie("lastVisit");

if (try last_visit)
{
    res.body = string::format(allocator, "Last visit: %s", last_visit);
}
else
{
    res.body = "This is your first visit";
}
```

Use `??` to supply a default:

```c3
String theme = req.get_cookie("theme") ?? "light";
```

Cookie names are matched exactly. The parser scans all `Cookie` header values,
splits them on `;`, trims whitespace, and returns the text after the first `=`
in the matching cookie. Values are not URL-decoded.

The first matching cookie wins when the same name appears more than once. Only
the cookie name is trimmed, the returned value is not.

## Setting cookies

Build the attributes with `CookieOptions`, then call `res.set_cookie`:

```c3
import std::time::datetime;

import c3api;
import c3api::http::cookies;
import c3api::http::response;

fn void visit(
    void* self = null,
    Allocator allocator,
    HandlerContext* ctx,
    HttpRequest* req,
    HttpResponse* res,
)
{
    res.status = HttpStatus.OK;
    res.body = "cookie set";

    CookieOptions options = { };
    options
        .with_expires(datetime::now().add_months(1))
        .with_max_age(cookies::DAY)
        .with_path("/")
        .with_secure()
        .with_http_only()
        .with_same_site(SameSite.LAX);

    res.set_cookie(allocator, "lastVisit", "1750000000", options);
}
```

The allocator is used to format the `Expires` value. The response copies the
resulting cookie string into its own header storage.

Calling `set_cookie` again with the same name replaces the existing
`Set-Cookie` entry for that name in the current response. Different names add
additional `Set-Cookie` headers.

Omitting all options creates a session cookie:

```c3
res.set_cookie(allocator, "session", "abc123");
```

No `Expires` or `Max-Age` attribute is emitted, so the client keeps the
cookie only for its current browser session. The server does not need remove it. The client
normally discards it when the browser session ends.

## Cookie options

| Builder | Attribute | Notes |
| --- | --- | --- |
| `with_expires(DateTime)` | `Expires` | Formatted as an RFC 1123 date. |
| `with_max_age(CookieDuration)` | `Max-Age` | Lifetime in seconds. |
| `with_domain(String)` | `Domain` | Cookie domain. |
| `with_path(String)` | `Path` | Cookie path. |
| `with_secure()` | `Secure` | Sent only over HTTPS. |
| `with_http_only()` | `HttpOnly` | Hidden from JavaScript. |
| `with_same_site(SameSite)` | `SameSite` | `DEFAULT`, `STRICT`, `LAX`, or `NONE`. |
| `with_partitioned()` | `Partitioned` | CHIPS partitioned cookie. |

A zero-initialized `CookieOptions` has every attribute disabled. The builder
methods enable only the attribute they set, attributes without a corresponding
option are simply not emitted.

!!! note "SameSite behavior"
    `SameSite.DEFAULT` omits the `SameSite` attribute. `SameSite.NONE` should be combined with `Secure`, as required by modern browsers.

## Durations

`CookieDuration` is a `long` number of seconds. The module provides constants:

| Constant | Duration |
| --- | --- |
| `cookies::SECOND` | 1 second |
| `cookies::MINUTE` | 60 seconds |
| `cookies::HOUR` | 60 minutes |
| `cookies::DAY` | 24 hours |
| `cookies::WEEK` | 7 days |
| `cookies::MONTH` | 30 days |
| `cookies::YEAR` | 365 days |
| `cookies::DURATION_ZERO` | 0 seconds |
| `cookies::FAR_FUTURE` | Maximum `long` value |

Durations can be scaled and converted:

```c3
CookieDuration two_weeks = cookies::WEEK * 2;
long seconds = two_weeks.to_seconds();
long days    = two_weeks.to_days();
```

The helpers `sec`, `min`, `hour`, `day`, `week`, `month`, and `year` create a
duration from a count, for example `cookies::day(7)`.

## Deleting a cookie

Call `res.delete_cookie` to clear the cookie value and expire it immediately:

```c3
res.delete_cookie(allocator, "session");
```

The helper sets `Max-Age=0` and replaces any existing `Set-Cookie` entry for
the same name in the current response. If the original cookie used a `Domain`
or `Path`, pass matching options so the client removes the right cookie:

```c3
CookieOptions options = { };
options.with_path("/app").with_domain("example.com");
res.delete_cookie(allocator, "session", options);
```

To also send a past `Expires` value for older clients, enable it on the
options passed to `delete_cookie`.

## Security

- `set_cookie` does not escape cookie names or values. Avoid `;`, control
  characters, and line breaks in untrusted input, or URL-encode the value
  yourself.
- Use `Secure` for cookies that should only travel over HTTPS.
- Use `HttpOnly` for session cookies that JavaScript does not need.
- Use `SameSite` to reduce cross-site request forgery risk.

## See also

- [Request](request.md) — inspect the incoming request.
- [Response](response.md) — build responses and status codes.
- [Headers](headers.md) — read and write raw header values.
- [Cookies example](https://github.com/Dr0f0x/c3-api/tree/main/examples/basic/cookies)
  — a complete cookie handler.
