# Sinks & Encoders

Sinks are the destinations that receive log entries. An encoder turns a
`LogEntry` into a string, and a sink writes that string to its destination.
Separating these two steps lets the logger support normal and structured
logging together: the same entry can be written as readable text by one sink
and as JSON by another.

Each sink owns an encoder and is registered with an enabler, so destinations
can use different formats and minimum levels without changing log calls.

## Sink interface

```c3
interface LogSink
{
    fn void write(LogEntry* entry);
    fn void? sync();
    fn void set_encoder(EncoderFunc encoder);
}
```

`write` encodes and writes one entry synchronously. `sync` flushes buffered
output and reports failures as `void?`. `set_encoder` changes the encoder used
for later entries. The logger calls `write` during the log call. The passed `entry`
pointer and its field values are valid only until `write` returns.

Register a sink and its filter with `logger.add_sink(sink, enabler)`. Each call
appends a registration. The same sink can be registered more than once, in
which case every matching registration writes the entry.

## Built-in sinks

### ConsoleSink

`ConsoleSink` writes encoded entries to the standard streams. Its default
encoder is `plain_encode`.

```c3
fn ConsoleSink*? ConsoleSink.init(&self, EncoderFunc encoder = &log::plain_encode)
```

`init` returns `ConsoleSink*?` and can fault when its mutex cannot be
initialized. Each call takes the sink mutex, encodes the entry, and writes one
terminated line. `ERROR` and `FATAL` entries go to stderr; all other levels go
to stdout.

- `sync()` flushes stdout.
- `set_encoder(encoder)` changes the encoder for later entries.
- `free()` flushes stdout and destroys the mutex.

### FileSink

`FileSink` appends encoded entries to a file, one entry per line. Its default
encoder is `json_encode`.

```c3
fn FileSink*? FileSink.init(
    &self,
    Path file,
    bool from_cwd = true,
    bool create_if_missing = true,
    EncoderFunc encoder = &log::json_encode
)
```

| Parameter | Default | Description |
| --- | --- | --- |
| `file` | — | Path of the output file. |
| `from_cwd` | `true` | Resolve relative paths from the working directory. |
| `create_if_missing` | `true` | Allow opening a file that does not exist yet. |
| `encoder` | `&log::json_encode` | Encoder applied to each entry. |

When `from_cwd` is `false`, the supplied path is used as-is.

`FileSink.init` opens the file in append mode (`"a"`), preserves existing
contents, and does not create missing parent directories. When
`create_if_missing` is `false` and the target is not an existing file, `init`
faults with `io::FILE_NOT_FOUND`. File open and mutex initialization errors
propagate through the optional return.

Each `write` locks the sink mutex, encodes the entry with a temporary allocator,
and writes the encoded text followed by a newline. Output may be buffered until
`sync()` is called or the sink is freed.

- `sync()` flushes the file.
- `set_encoder(encoder)` changes the encoder for later entries.
- `free()` flushes the file, closes it, and destroys the mutex.

A complete setup with both sinks:

```c3
import std::io;
import std::io::path;

import c3api::log;

fn int main(String[] args)
{
    log::C3ApiLogger logger;
    logger.init(tmem);
    defer logger.free();

    log::ConsoleSink console;
    if (catch err = console.init(&log::plain_encode))
    {
        io::eprintfn("console sink failed: %s", err);
        return 1;
    }
    defer console.free();

    log::FileSink file_sink;
    if (catch err = file_sink.init(path::tnew("app.log")!!))
    {
        io::eprintfn("file sink failed: %s", err);
        return 1;
    }
    defer file_sink.free();

    logger.add_sink(&console, log::min_level_enabler(log::LogLevel.INFO));
    logger.add_sink(&file_sink, log::min_level_enabler(log::LogLevel.DEBUG));

    String user = "ada";
    logger.debugf("cache hit for %s", "cache hit", log::_string("user", &user));
    logger.info("server ready");

    return 0;
}
```

The console receives only `INFO` and above as plain text, while the file
receives both entries as JSON lines.

## Encoder interface

```c3
alias EncoderFunc = fn String(Allocator allocator, LogEntry* entry);
```

The sink calls the encoder with a temporary allocator and consumes the returned
string immediately. Allocate the result with the supplied allocator.

## Built-in encoders

The built-in encoders cover normal text and structured output:

| Encoder | Output | Default for |
| --- | --- | --- |
| `plain_encode` | Human-readable text: `[timestamp] [LEVEL] message` | `ConsoleSink` |
| `color_encode` | The same layout wrapped in ANSI color for the level | — |
| `json_encode` | A compact JSON object with timestamp, level, message, and fields | `FileSink` |

### plain_encode

`plain_encode` formats the entry as:

```text
[Tue Dec 22 13:01:47 GMT 2026] [INFO] user ada logged in
```

It uses `DateTimeFormat.UNIXDATE` for the timestamp and
`entry.level.name_upper` for the level. The message is built from `fmt_msg`
with field values as arguments. See
[Logger](logger.md#normal-and-structured-messages) for message formatting.

### color_encode

`color_encode` uses the same layout and formatting, wrapped in an ANSI color
and reset sequence:

| Level | Color |
| --- | --- |
| `TRACE` | Black |
| `DEBUG` | Blue |
| `INFO` | Green |
| `WARN` | Yellow |
| `ERROR`, `FATAL` | Red |

### json_encode

`json_encode` writes one compact object per entry:

```json
{"timestamp":"2026-12-22T13:01:47Z","level":"Info","msg":"batch finished","user":"ada","count":3}
```

It always emits `timestamp`, `level`, and `msg` first, followed by fields in
the order they were attached to the call:

- `timestamp` uses `DateTimeFormat.RFC3339` in UTC.
- `level` uses `entry.level.name` (`"Trace"`, `"Debug"`, `"Info"`, `"Warn"`,
  `"Error"`, or `"Fatal"`).
- `msg` uses `entry.strct_msg`, not `entry.fmt_msg`.
- Primitive field values are written as bare JSON values. Arrays are written
  as JSON arrays. Other values, including strings, enums, and faults, are
  written as quoted strings.

See [Fields](fields.md) for field creation.

!!! warning "No string escaping"

    `json_encode` inserts `strct_msg`, field names, and string values directly
    between double quotes. Quotes, backslashes, and control characters can
    produce invalid JSON. Keep untrusted text out of the built-in JSON encoder
    or use a custom encoder that escapes strings.

## Enablers

An enabler decides whether an entry reaches one particular sink:

```c3
alias EnablerFunc = fn bool(LogEntry* entry);
```

The standard filter is created with `min_level_enabler(level)`. It returns
`true` when `entry.level >= level`:

```c3
logger.add_sink(&console, log::min_level_enabler(log::LogLevel.INFO));
logger.add_sink(&file_sink, log::min_level_enabler(log::LogLevel.DEBUG));
```

Because filtering is attached to the sink registration rather than to the
logger, a message is always offered to every registration and each enabler
decides independently. A custom enabler can inspect the whole entry, including
its level, message, fields, and timestamp:

```c3
fn bool has_error_field(log::LogEntry* entry)
{
    foreach (field : entry.fields)
    {
        if (field.name == "error") return true;
    }
    return false;
}

logger.add_sink(&file_sink, &has_error_field);
```

Enablers run in sink registration order. If an enabler returns `false`, that
sink's `write` method is not called.

## Custom encoders

An encoder can use `log::values` and `log::names` to inspect fields directly.
For example, this encoder produces plain text with a level prefix instead of
the default timestamp layout:

```c3
import c3api::log;

fn String level_prefix_encode(Allocator allocator, log::LogEntry* entry)
{
    String message = string::format(
        allocator,
        entry.fmt_msg,
        ...log::values(allocator, entry.fields)
    );
    return string::format(
        allocator,
        "%s | %s",
        entry.level.name_upper,
        message
    );
}
```

Install it at initialization or replace an existing encoder later:

```c3
console.set_encoder(&level_prefix_encode);
```

## Custom sinks

To implement a custom destination, define a struct implementing `LogSink`:

```c3
struct MemorySink (log::LogSink)
{
    // Storage, encoder, and synchronization state.
}
```

Implement `write`, `sync`, and `set_encoder` as dynamic methods. A `free`
method is not part of the interface, but should be provided for cleanup like
the built-in sinks. Encode entries with the stored `EncoderFunc`, synchronize
shared state with a mutex, and do not retain the `LogEntry` pointer after
`write` returns. The repository's
[logger example](https://github.com/Dr0f0x/c3-api/tree/main/examples/basic/logger)
contains a complete `RotatingFileSink` custom sink.

## Errors and lifecycle

- `ConsoleSink.init` and `FileSink.init` return optional pointers and report
  initialization failures. `FileSink.init` specifically returns
  `io::FILE_NOT_FOUND` when `create_if_missing` is `false` and the file does not
  exist.
- `write` returns `void`. `FileSink.write` unwraps file write failures with
  `!!`, so an I/O failure while writing aborts rather than returning an error
  through the logger. Console output failures are not surfaced.
- `sync()` returns `void?` so callers can observe flush errors. `free()` uses
  `!!` when flushing and closing, so failures during cleanup abort.
- The logger stores references to its sinks. Keep each sink alive until the
  logger will no longer write to it, and call the sink's `free()` yourself
  unless it was created by `server.init`. The server calls `free()` on its
  default logger and sinks in `server.free()`.
- A fatal entry calls `sync()` on every registration before terminating the
  process.

## See also

- [Logger](logger.md) — log methods, messages, levels, and server integration.
- [Fields](fields.md) — typed field helpers and field output behavior.
- [Server](../server.md) — default logging configuration and ownership.
- [Logger example](https://github.com/Dr0f0x/c3-api/tree/main/examples/basic/logger)
  — console sink and custom rotating file sink.
