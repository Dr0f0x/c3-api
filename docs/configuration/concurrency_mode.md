# Concurrency Mode

Incoming connections are dispatched to worker threads according to
`config.concurrency`. Choose the dispatcher with `config.concurrency.mode`
and tune the worker pool under `config.concurrency.thread_pool`. See
[Configuration overview](overview.md) for loading and ownership.

## Modes

| Mode | JSON value | Behavior |
| --- | --- | --- |
| `THREAD_POOL` | `"THREAD_POOL"` | Process connections with a bounded worker pool. |
| `THREAD_PER_REQUEST` | `"THREAD_PER_REQUEST"` | Create a detached thread per connection. |

`THREAD_POOL` is the default. The mode is read when `server.run()` initializes
the dispatcher. In JSON, the value is the uppercase enum name, an invalid
value logs a warning and falls back to `THREAD_POOL`.

`THREAD_POOL` keeps thread usage bounded and applies backpressure when the
queue is full, which suits normal request/response workloads. The pool grows
on demand up to `max_threads` as connections arrive.

`THREAD_PER_REQUEST` creates one detached thread for every accepted
connection, with no pool limit or queue. This avoids queueing wait time but
uses more threads and memory under load, and each connection requires a new
thread even when it is idle. `thread_pool` settings are ignored in this mode.

## Thread pool settings

These options are used only when `mode` is `THREAD_POOL`:

| Option | Default | Purpose |
| --- | --- | --- |
| `max_threads` | `32` | Maximum number of worker threads alive at once. |
| `queue_capacity` | `10000` | Maximum accepted connections waiting for a worker. |
| `keep_alive_ms` | `30000` | Milliseconds an idle worker waits before exiting. |

`max_threads` must be at least `1` and less than `65536`. Threads are spawned
lazily as work arrives, up to this limit.

`queue_capacity` bounds the queue of accepted connections waiting for a free
worker. When the queue is full, dispatch blocks until space becomes available
rather than dropping the connection. Set it to `0` for an unbounded queue.

`keep_alive_ms` controls how long an idle worker thread stays alive before
exiting. `0` means idle workers wait indefinitely and only exit during server
shutdown. `idle_timeout_ms` under `http.keep_alive` is separate: that timeout
applies to waiting for request data on a connection.

These options live in `config.concurrency.thread_pool` with the same names as
the JSON keys. `keep_alive_ms` is a `Duration` in the C3 struct and a number of
milliseconds in JSON.

```json
{
  "concurrency": {
    "mode": "THREAD_POOL",
    "thread_pool": {
      "max_threads": 64,
      "queue_capacity": 2048,
      "keep_alive_ms": 60000
    }
  }
}
```

To switch modes in code, import `c3api::concurrency` and set the enum:

```c3
import c3api::concurrency;

config.concurrency.mode = ConcurrencyMode.THREAD_POOL;
config.concurrency.thread_pool.max_threads = 64;
```

## See also

- [Configuration overview](overview.md) — loading and ownership.
- [Server](../server.md#running-the-server) — startup and dispatcher lifecycle.
- [Server & HTTP](server_http.md) — connection limits, keep-alive, and timeouts.
