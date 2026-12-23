# Fields

Fields are the structured part of a log entry. They attach named, typed values
to a message so one log call can produce readable text for people and
key/value data for machine processing. Every logging method accepts an optional
variadic `Field ...fields` list.

## Field values

A field stores a name and a type-erased value:

```c3
struct Field
{
    String name;
    any value;
}
```

Use the typed helper functions to create fields. Each helper takes the field
name and a pointer to the value, the value is not copied.

```c3
String user = "ada";
int count = 3;
bool active = true;
log::LogLevel threshold = log::LogLevel.WARN;

logger.infof(
    "user %s processed %d items (active=%s, threshold=%s)",
    "batch finished",
    log::_string("user", &user),
    log::_int("count", &count),
    log::_bool("active", &active),
    log::_enum("threshold", &threshold)
);
```

The plain text output is:

```text
[Tue Dec 22 13:01:47 GMT 2026] [INFO] user ada processed 3 items (active=true, threshold=WARN)
```

The JSON output for the same call is (pretty-printed for readability):

```json
{
  "timestamp": "2026-12-22T13:01:47Z",
  "level": "Info",
  "msg": "batch finished",
  "user": "ada",
  "count": 3,
  "active": true,
  "threshold": "WARN"
}
```

Both outputs come from the same call. See
[Logger](logger.md#normal-and-structured-messages) for how `fmt_msg` and
`strct_msg` are selected.

## Typed helpers

All named helpers take the field name followed by a pointer to the value;
`_error` uses the fixed name `"error"` and takes only the pointer.

| Helper | Stored value |
| --- | --- |
| `_string(name, &value)` | `String` |
| `_bool(name, &value)` | `bool` |
| `_char(name, &value)` | `char` |
| `_short(name, &value)` | `short` |
| `_int(name, &value)` | `int` |
| `_long(name, &value)` | `long` |
| `_ushort(name, &value)` | `ushort` |
| `_uint(name, &value)` | `uint` |
| `_ulong(name, &value)` | `ulong` |
| `_usz(name, &value)` | `usz` |
| `_float(name, &value)` | `float` |
| `_double(name, &value)` | `double` |
| `_enum(name, &value)` | Enum value, stored as its enum type |
| `_fault(name, &value)` | `fault` |
| `_error(&value)` | `fault` with the fixed name `"error"` |

`_error(&value)` is shorthand for `_fault("error", &value)`:

```c3
if (catch err = file_sink.init(path))
{
    logger.errorf(
        "could not open log file: %s",
        "could not open log file",
        log::_error(&err)
    );
}
```

Array helpers use the same pattern with an `_arr` suffix. Each takes a pointer
to an array, slice, or vector:

```c3
String[] tags = { "api", "http" };
logger.info("tags", log::_string_arr("tags", &tags));
```

Available array helpers are `_string_arr`, `_bool_arr`, `_char_arr`,
`_short_arr`, `_int_arr`, `_long_arr`, `_ushort_arr`, `_uint_arr`, `_ulong_arr`,
`_usz_arr`, `_float_arr`, and `_double_arr`.

For other element types, use the generic array helper:

```c3
short[] ports = { 8080, 8443 };
logger.info("ports", log::_array("ports", short, &ports));
```

The `_field(name, Type, &value)` macro is the lower-level constructor behind
these helpers. Prefer the typed helpers so the stored type stays explicit.

!!! note "Values are referenced, not copied"

    Field helpers store a pointer to the value in the `any` container. The
    value must stay valid for the duration of the synchronous log call. Do not
    pass a pointer to a value that is freed or changed while sinks are writing
    the entry.

## Output behavior

The builtin Text encoders consume field values as format arguments for `fmt_msg`. Field
names are not printed. Add matching placeholders to the text message when you
want a value to appear:

```c3
logger.infof(
    "cache hit for %s",
    "cache hit",
    log::_string("user", &user)
);
```

Fields without a matching placeholder are ignored by the builtin text encoders. The builtin JSON
encoder ignores `fmt_msg`, writes `strct_msg` as `msg`, and adds each field as
a named property. See [Logger](logger.md#normal-and-structured-messages) for
message selection and [Sinks & Encoders](sinks.md#built-in-encoders) for the
encoders' output formats and caveats.

## Extracting fields

Two utilities expose the contents of a field array for custom encoders:

| Function | Result |
| --- | --- |
| `values(allocator, fields)` | `any[]` containing each field value in order. |
| `names(allocator, fields)` | `String[]` containing each field name in order. |

Both allocate the returned array with the supplied allocator. See
[Sinks & Encoders](sinks.md#custom-encoders) for an example encoder that uses
`values` to format a message.

## See also

- [Logger](logger.md) — log methods, levels, and server integration.
- [Sinks & Encoders](sinks.md) — built-in encoders and custom destinations.
