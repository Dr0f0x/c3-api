# Logger

The logging module (`c3api::log`) is designed to support both normal,
human-readable logging and structured logging from the same call site. A log
call creates a `LogEntry` containing a formatted text template, a separate
structured message, typed fields, a severity level, and a timestamp. Each sink
uses an encoder to turn that entry into plain text, colored terminal output, or
a JSON record.

Normal logging is convenient when a person reads a console or log file.
Structured logging keeps named values available for filtering, searching, and
machine processing. Because one entry carries both representations, a single
call can write readable text to the console and a structured record to a file
at the same time.

## Components

| Type | Role |
| --- | --- |
| `Logger` | Interface implemented by loggers. |
| `C3ApiLogger` | Default `Logger` implementation that stores sink registrations. |
| `LogLevel` | Severity enum from `TRACE` to `FATAL`. |
| `Field` | Named structured value attached to an entry. See [Fields](fields.md). |
| `LogEntry` | Snapshot created for each call and handed to matching sinks. |
| `LogSink` | Destination for encoded entries. See [Sinks & Encoders](sinks.md). |
| `EncoderFunc` | Callback that turns a `LogEntry` into a `String`. |
| `EnablerFunc` | Callback that decides whether a sink receives an entry. |

When a log method is called, the logger creates a `LogEntry` with
`datetime::now()` and visits every registered sink in registration order. For
each registration it calls the enabler. When the enabler returns `true`, the
sink encodes the entry and writes it. The logger has no global minimum level and
no background queue: filtering is per sink, and each call dispatches
synchronously.

## Logger interface

```c3
interface Logger
{
    fn void trace(String message, Field ...fields);
    fn void debug(String message, Field ...fields);
    fn void info(String message, Field ...fields);
    fn void warn(String message, Field ...fields);
    fn void error(String message, Field ...fields);
    fn void fatal(String message, Field ...fields);

    fn void tracef(String format_msg, String strct_msg, Field ...fields);
    fn void debugf(String format_msg, String strct_msg, Field ...fields);
    fn void infof(String format_msg, String strct_msg, Field ...fields);
    fn void warnf(String format_msg, String strct_msg, Field ...fields);
    fn void errorf(String format_msg, String strct_msg, Field ...fields);
    fn void fatalf(String format_msg, String strct_msg, Field ...fields);

    fn void add_sink(LogSink sink, EnablerFunc enabler);
}
```

`C3ApiLogger` is the default implementation. It stores each sink together with
its enabler, and `add_sink` appends a new registration. The six base methods and
their `*f` variants produce the same entry structure, they differ only in how
the text and structured messages are supplied.

## Normal and structured messages

Each `LogEntry` stores two message strings in addition to the attached fields:

| Entry field | `plain_encode` | `json_encode` |
| --- | --- | --- |
| `timestamp` | `UNIXDATE` format with `GMT` | `RFC3339` format with `Z` |
| `level` | `level.name_upper` (`INFO`) | `level.name` (`Info`) |
| `fmt_msg` | Formatted with field values | Ignored |
| `strct_msg` | Ignored | Written as the `msg` property |
| `fields` | Interpolation arguments for `fmt_msg` | Written as named properties |

The base methods use one message for both `fmt_msg` and `strct_msg`. The `*f`
variants take a format template for text output and a separate structured
message:

```c3
String user = "ada";

logger.info("server started");
logger.infof(
    "user %s logged in",
    "user logged in",
    log::_string("user", &user)
);
```

A text encoder such as `plain_encode` produces:

```text
[Tue Dec 22 13:01:47 GMT 2026] [INFO] server started
[Tue Dec 22 13:01:47 GMT 2026] [INFO] user ada logged in
```

A structured encoder such as `json_encode` produces:

```json
{"timestamp":"2026-12-22T13:01:47Z","level":"Info","msg":"server started"}
{"timestamp":"2026-12-22T13:01:47Z","level":"Info","msg":"user logged in","user":"ada"}
```

Builtin Text encoders pass `fmt_msg` through `string::format` and consume field values
as its arguments in order. Use `%%` for a literal percent sign, keep
placeholders aligned with fields, and expect markers such as `<MISSING>` when
an argument is absent. `json_encode` uses `strct_msg` and writes fields as
named properties. See [Fields](fields.md) for field creation and
[Sinks & Encoders](sinks.md#built-in-encoders) for more detailed encoder behavior.

## Log levels

`LogLevel` is ordered from least to most severe:

| Level | Typical use |
| --- | --- |
| `LogLevel.TRACE` | Fine-grained tracing. |
| `LogLevel.DEBUG` | Diagnostic details for development. |
| `LogLevel.INFO` | Normal operational events. |
| `LogLevel.WARN` | Recoverable or unexpected conditions. |
| `LogLevel.ERROR` | Failed operations. |
| `LogLevel.FATAL` | Severe failures that terminate the process. |

Level comparisons use the enum order, so
`entry.level >= LogLevel.WARN` works directly. Each enum value carries `name`
(`"Info"`) and `name_upper` (`"INFO"`) strings, and `to_constant_string()`
returns the uppercase name.

`min_level_enabler(level)` builds the standard threshold filter used by sinks.
Filtering happens per sink registration, so different destinations can receive
different levels. See [Sinks & Encoders](sinks.md#enablers) for custom filters.

!!! warning "`fatal` terminates the process"

    `logger.fatal(...)` and `logger.fatalf(...)` write a `FATAL` entry, flush
    every registered sink, and call `os::exit(1)`. Calling `log` or `logf` with
    `LogLevel.FATAL` has the same effect. Code after the call and deferred
    cleanup do not run. Use `error` when the process should continue.

## Writing logs

Create a `C3ApiLogger`, attach at least one sink, then call any interface
method:

```c3
import c3api::log;

fn int main(String[] args)
{
    log::C3ApiLogger logger;
    logger.init(tmem);
    defer logger.free();

    log::ConsoleSink console;
    console.init(&log::plain_encode)!!;
    defer console.free();
    logger.add_sink(&console, log::min_level_enabler(log::LogLevel.INFO));

    String user = "ada";
    logger.info("server started");
    logger.infof(
        "user %s logged in",
        "user logged in",
        log::_string("user", &user)
    );

    return 0;
}
```

`C3ApiLogger` also provides `log(level, message, fields...)` and
`logf(level, format_msg, strct_msg, fields...)` for choosing the level at
runtime. See [Sinks & Encoders](sinks.md) for file output and custom
destinations.

## Server integration

`server.init(allocator, config, logger)` accepts a custom `Logger`
implementation. When the argument is `null`, the server creates a default
`C3ApiLogger` and configures its sinks from `config.logging`:

| Setting | Default | Effect |
| --- | --- | --- |
| `logging.console.enabled` | `true` | Adds a `ConsoleSink` with the plain encoder. |
| `logging.console.min_level` | `"INFO"` | Minimum level for the console sink. |
| `logging.file.enabled` | `false` | Adds a `FileSink` for `c3api.log` in the working directory. |
| `logging.file.min_level` | `"INFO"` | Minimum level for the file sink. |

The default file sink uses `json_encode`, so enabling it gives a server both
normal console output and structured file output. Levels in `c3api.conf.json`
are written as uppercase names such as `"WARN"`. The server owns its default
logger and sinks and calls their `free()` methods in `server.free()`. A logger
passed by the caller is used but is not freed by the server.

`server.get_logger()` returns the active logger. The server's built-in request
middleware logs one `INFO` entry per request after the pipeline finishes,
including `method`, `uri`, `user_agent`, `content_type`, `content_length`, and
`elapsed_ms` fields. Disable that middleware with
`server.use_builtin_logging_middleware(false)`.

To use the logger in handlers or middleware, register it in the initial context
and resolve it per request:

```c3
server.get_context().register(log::Logger, server.get_logger());
```

```c3
fn void handler(
    void* self = null,
    Allocator allocator,
    HandlerContext* ctx,
    HttpRequest* req,
    HttpResponse* res,
)
{
    log::Logger* log = ctx.resolve(log::Logger)!!;
    String id = req.params["id"]!!;

    log.infof(
        "handling request for %s",
        "handling request",
        log::_string("id", &id)
    );

    res.status = HttpStatus.OK;
    res.body = "ok";
}
```

## Errors and lifetime

Logger methods and `add_sink` return `void`, so the logger does not report sink
write or encoding failures. The built-in `FileSink` aborts on file write
failures instead. See [Sinks & Encoders](sinks.md#errors-and-lifecycle).

- `add_sink` appends a registration every time it is called. Adding the same
  sink twice writes each matching entry twice.
- The logger's sink list is not internally synchronized. Register sinks before
  logging concurrently as each built-in sink protects its own output with a
  mutex.
- Field helpers store references to values rather than copies. Keep those
  values alive and unchanged for the duration of the synchronous log call.
- `C3ApiLogger.free()` releases the sink registration list only. It does not
  free the sinks themselves; free each sink after it is no longer receiving
  entries.

## See also

- [Fields](fields.md) — typed structured values and field helpers.
- [Sinks & Encoders](sinks.md) — destinations, built-in encoders, and filtering.
- [Server](../server.md) — server-owned logger and lifecycle.
- [Context](../http/context.md) — register and resolve a logger.
- [Logger example](https://github.com/Dr0f0x/c3-api/tree/main/examples/basic/logger)
  — console and rotating file sinks.
