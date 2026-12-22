# Headers

`HttpHeaders` stores header names mapped to ordered lists of values. The same
structure is used for both request and response headers, exposed through
`req.headers` and `res.headers`, respectively.

```c3
res.headers.set_header_value("Content-Type", "application/json");
res.headers.add_header_value("Vary", "Origin");
res.headers.add_header_value("Vary", "Accept-Encoding");
```

This produces:

```text
Content-Type: application/json
Vary: Origin, Accept-Encoding
```

## Reading headers

`HttpHeaders` provides a single method for retrieving header values, along with
`len()` to inspect the number of unique header names.

| Function | Behavior |
| --- | --- |
| `get_header_values(name)` | Returns the value list, or faults when absent. |
| `len()` | Returns the number of unique header names, counted case-insensitively. |

`get_header_values` returns `List{String}?`. A missing header produces a fault
rather than an empty list:

```c3
if (try values = req.headers.get_header_values("Accept"))
{
    foreach (String value : values)
    {
        // Inspect each Accept value.
    }
}
```

Use only the first value when a header is expected to have one value:

```c3
if (try values = req.headers.get_header_values("Authorization"))
{
    if (values.len() == 1 && values[0] == "Bearer secret")
    {
        // Authorized.
    }
}
```

!!! note "Header names are case-insensitive"

    Lookups match names case-insensitively, so `Content-Type`, `content-type`,
    and `CONTENT-TYPE` all refer to the same header.

## Writing headers

In contrast to the single method for reading headers, the `HttpHeaders` struct provides several ways to set header values.

| Function | Behavior |
| --- | --- |
| `set_header_value(name, value)` | Replaces all existing values with one value. |
| `set_header_values(name, value, ...)` | Replaces all existing values with the supplied values. |
| `add_header_value(name, value)` | Appends one value. |
| `add_header_values(name, value, ...)` | Appends several values. |

`set_header_value` and `set_header_values` replace the entire value list, while
the `add_*` functions append values to the existing list:

```c3
// Existing old values for Cache-Control, if any, are discarded here
res.headers.set_header_values("Cache-Control", "no-store", "no-cache");

res.headers.add_header_value("Warning", "199 Miscellaneous warning");
```

!!! note "Setting headers is case-insensitive"

    `set_header_value`, `set_header_values`, `add_header_value`, and
    `add_header_values` match existing header names case-insensitively.
    Setting or adding a header with different casing updates or appends to the
    existing entry instead of creating another one. The spelling of the first
    inserted name is kept for iteration and output.

## Wire format

When a response is written, each header name is emitted once using its stored
spelling. Multiple values are combined into a single comma-separated line,
except for `Set-Cookie` (detected case-insensitively), which is emitted once
per value.

`Content-Length` is calculated from `res.body` when the response is written;
do not set it manually. When the body is empty, no `Content-Length` header is
added.

!!! note "Empty bodies and keep-alive"

    An empty response without `Content-Length` is delimited by connection
    close, which is ambiguous on a keep-alive connection. Prefer
    `HttpStatus.NO_CONTENT` for empty responses; if you need an empty `200`,
    set `Content-Length: 0` explicitly.

!!! warning "Do not inject untrusted header values"

    The header collection does not validate values for control characters. Do
    not pass user-controlled strings containing `\r` or `\n` into header
    values; doing so can create malformed responses or header injection.

## Header parsing

Incoming header lines are trimmed and split at the first `:`. Empty lines are
ignored. Header names are matched case-insensitively: When the same header
appears on multiple request lines in any casing, the last parsed value replaces
the earlier one and the first spelling is kept.

## See also

- [Request](request.md) — access the parsed request.
- [Response](response.md) — build the response.
- [Cookies](cookies.md) — read and set cookies.
