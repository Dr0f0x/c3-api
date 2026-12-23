# Logging Configuration

The `logging` section configures the default logger that `Server.init()`
creates when no custom logger is passed. It controls whether the server adds
a console sink and a file sink and sets a minimum severity level for each. The
logging API, message formats, and sink behavior are covered in the
[Logger](../logging/logger.md) documentation.

## Options

The settings live in `config.logging` with nested `console` and `file`
sections matching the JSON keys:

| Option | Default | Purpose |
| --- | --- | --- |
| `console.enabled` | `true` | Add a console sink to the default logger. |
| `console.min_level` | `"INFO"` | Minimum level written to the console sink. |
| `file.enabled` | `false` | Add a file sink writing to `c3api.log`. |
| `file.min_level` | `"INFO"` | Minimum level written to the file sink. |

Levels are `TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, and `FATAL` in ascending
order. A sink receives entries at its configured minimum level and above. The
two sinks filter independently, so the console can show `INFO` and above while
the file records `DEBUG` and above. Invalid level names log a warning and fall
back to `INFO`.

```json
{
  "logging": {
    "console": {
      "enabled": true,
      "min_level": "INFO"
    },
    "file": {
      "enabled": true,
      "min_level": "DEBUG"
    }
  }
}
```

The console sink uses `plain_encode` and writes `ERROR` and `FATAL` entries to
stderr and other levels to stdout. The file sink appends JSON lines encoded
with `json_encode` to `c3api.log` in the current working directory. See
[Sinks & Encoders](../logging/sinks.md) for encoder details and caveats.

## Default logger vs custom logger

`logging` settings are applied only when `Server.init()` is called without a
`logger` argument. In that case the server creates a `C3ApiLogger`, adds a
`ConsoleSink` when `console.enabled` is true, and adds a `FileSink` when
`file.enabled` is true. The server owns the default logger and its sinks and
frees them in `server.free()`.

If both `console.enabled` and `file.enabled` are `false`, the default logger
has no sinks and discards all entries. If you pass a custom logger to
`Server.init(allocator, &config, &logger)`, the `logging` section is not applied
to it and the caller owns and frees that logger. You can still read
`config.logging` when setting up custom sinks, as the logger example does:

```c3
logger.add_sink(
    &console_sink,
    log::min_level_enabler(config.logging.console.min_level)
);
```

The default logging sink setup happens during `Server.init()`. Change
`config.logging` before calling `init`; editing it afterward does not
reconfigure the default logger.

## See also

- [Configuration overview](overview.md) — loading and ownership.
- [Logger](../logging/logger.md) — log methods, levels, and server defaults.
- [Sinks & Encoders](../logging/sinks.md) — console and file sink behavior.
- [Fields](../logging/fields.md) — structured field helpers.
- [Logger example](https://github.com/Dr0f0x/c3-api/tree/main/examples/basic/logger)
  — custom logger and rotating file sink.
