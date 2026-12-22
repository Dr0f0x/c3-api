# Context

The context is shared state for the current request. Middleware and handlers
receive a restricted view of the same underlying `Context`, so values written
by one stage are visible to later stages.

## Context views

| View | Received by | Pipeline control |
| --- | --- | --- |
| `ServerContext` | `server.get_context()` | None; seeds request contexts |
| `MiddlewareContext` | Middleware | `next(allocator, req, res)` |
| `HandlerContext` | Handlers | None |

All three views expose `set`, `get`, `register`, and `resolve`. Only
`MiddlewareContext` adds `next()`, so handlers cannot advance the pipeline and
the server view cannot participate in one.

## Value scope

`set` and `get` use a string key. `register` and `resolve` use a type as the
key. Both APIs store pointers only; the context never copies the values they
point to.

When called on `MiddlewareContext` or `HandlerContext`, all four operate on the
current request context. Values are visible to later middleware and the handler
in the same request and are discarded before the next request, including the
next request on the same keep-alive connection.

When called on `ServerContext`, they modify the initial context instead. Its
entries are copied into every request context before middleware runs and must
remain valid for the lifetime of the server. See
[Server](../server.md#initial-context) for registration and ownership rules.

## String-keyed values

Use `set` and `get` for request-local data that does not need a dedicated type:

```c3
fn void count_requests(
    void* self = null,
    Allocator allocator,
    MiddlewareContext* ctx,
    HttpRequest* req,
    HttpResponse* res,
)
{
    int* count = alloc::new(allocator, int, 1);
    ctx.set("count", count);

    ctx.next(allocator, req, res);
}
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
    int fallback = 0;
    int* count   = ctx.get("count") ?? &fallback;

    res.status = HttpStatus.OK;
    res.body = string::format(allocator, "count: %d", *count);
}
```

`set` returns `true` when it replaced a value in the current context. `get`
returns `void*?`; a missing key produces a fault. Cast the result, or rely on
C3's implicit conversion to the target pointer type as in the example above.

## Type-keyed values

Use `register` and `resolve` when the value's type identifies it:

```c3
struct Greeter
{
    String prefix;
}

fn void register_greeter(
    void* self = null,
    Allocator allocator,
    MiddlewareContext* ctx,
    HttpRequest* req,
    HttpResponse* res,
)
{
    Greeter* greeter = alloc::new(allocator, Greeter, { .prefix = "Hello" });
    ctx.register(Greeter, greeter);

    ctx.next(allocator, req, res);
}

fn void hello(
    void* self = null,
    Allocator allocator,
    HandlerContext* ctx,
    HttpRequest* req,
    HttpResponse* res,
)
{
    Greeter* greeter = ctx.resolve(Greeter)!!;

    res.status = HttpStatus.OK;
    res.body = string::format(
        allocator,
        "%s %s!",
        greeter.prefix,
        req.params["name"]!!
    );
}
```

`resolve` returns `Type*?`. The `!!` operator unwraps it and faults when the
type is not registered. Use `if (try ...)` when the value is optional:

```c3
if (try greeter = ctx.resolve(Greeter))
{
    // Context could resolve Greeter*.
}
```

## See also

- [Middleware](../routing/middleware.md) — pipeline ordering and
  short-circuiting.
- [Handlers](../routing/handlers.md) — handler signatures and parameters.
- [Server](../server.md) — the server context, registration, and lifecycle.
- [Logger](../logging/logger.md) — register and resolve a logger.
