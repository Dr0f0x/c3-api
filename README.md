<p align="center">
    <img src="docs/c3api_full.svg" alt="c3api-logo" height="160">
</p>

#

<p align="center">
  <img src="https://github.com/Dr0f0x/c3-api/actions/workflows/compile-and-test.yml/badge.svg">
  <img src="https://img.shields.io/badge/license-MIT-blue">
</p>

**c3-api** is a lightweight HTTP web framework for C3, inspired by Go's [Gin](https://github.com/gin-gonic/gin) and Node.js [Express](https://github.com/expressjs/express/). With extensive support for routing, middleware and request handling, c3-api focuses on simplicity, performance, and developer productivity while staying lightweight and easy to use. The framework is highly configurable, allowing fine-grained control over server behavior such as concurrency models, keep-alive settings, timeouts, and other networking options. See the [official documentation](https://dr0f0x.github.io/c3-api/mkdocs/) for guides, configuration reference, and API documentation.

This project originally started as a fork of the original [c3-api](https://github.com/velikoss/c3-api), which is why it retains the same name. However while adding the new features and changing the API to match Gin and Express, I found myself essentially rewriting everything and thus made it an independent project.

### Key Features:

- **Middleware support** - Extensible middleware system for authentication, logging, etc.
- **Route grouping** - Organize related routes and apply common middleware
- **Type-methods for middleware and handlers** - Define middleware or handlers as type methods with access to shared state
- **Request Binding and response Serialization** - Bind and deserialize request bodies directly into C3 types or do the opposite for responses with support for JSON, XML, and form data.
- **Built-in CORS support** - Simple and flexible Cross-Origin Resource Sharing configuration.
- **Highly configurable server** - Configure server behavior through code or a JSON configuration file, with fine-grained control over concurrency modes, keep-alive settings, timeouts, connection limits, and other networking options

## Table of contents

- [Installation](#installation)
- [Quickstart](#quickstart)
- [Overview](#overview)
  - [Route handlers](#route-handlers)
  - [Middleware](#middleware)
  - [Path parameters](#path-parameters)
  - [Query parameters](#query-parameters)
  - [Route groups](#route-groups)
  - [Request & Response Data](#request--response-data)
- [Documentation](#documentation)
- [Configuration](#configuration)
- [Docker](#docker)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)

## Installation

c3-api publishes C3 registry metadata on the [`registry` branch](https://github.com/Dr0f0x/c3-api/tree/registry) and attaches versioned `c3api.c3l` archives to [GitHub Releases](https://github.com/Dr0f0x/c3-api/releases).

### From the C3 registry

Registry fetching requires `c3c` 0.8.6 or newer.

Fetch c3-api directly without editing `project.json` first:

```bash
c3c --fetch-url https://raw.githubusercontent.com/Dr0f0x/c3-api/refs/heads/registry fetch Dr0f0x/c3api
```

Inside a project this installs into the first dependency search path (`lib/`) and adds `c3api` to `dependencies`; outside a project it downloads into `c3api.c3l/` in the current directory. Pin a version with `Dr0f0x/c3api@0.1.0` if needed.

Alternatively, add the c3-api registry entry directly to `project.json`:

```json
{
  "dependencies": [
    "https://raw.githubusercontent.com/Dr0f0x/c3-api/refs/heads/registry:Dr0f0x/c3api"
  ]
}
```

Then fetch it into your project's `lib/` directory:

```bash
c3c project fetch c3api
```

### Manual download

- Download latest `c3api.c3l` from [Releases](https://github.com/Dr0f0x/c3-api/releases)
- Move the file to your projects `lib/` folder
- Add c3api to your dependencies in `project.json`

```json
{
    ...
  "dependencies": ["c3api"],
    ...
}
```

## Quickstart

Here's a minimal example showing how to setup c3-api and a first route handler:

```c3
module main;

import c3api;
import c3api::routing;
import c3api::routing::router;

<*
 Simple route handler.
 Handles requests to: GET /test/{name}

 The value of `{name}` is extracted from the route parameters and
 returned to the client as part of the response body.
*>
fn void handler(void* self = null, Allocator allocator, HandlerContext* ctx, HttpRequest* req, HttpResponse* res)
{
    // Set HTTP status code.
    res.status = HttpStatus.OK;

    @pool()
    {
        // Build the response message.
        DString greeting = dstring::temp();

        // Access the path parameter under "name".
        greeting.appendfn("hello %s, c3-api is running!", req.params["name"]!!);

        // Write the response body.
        res.body = string::format(allocator, greeting.tcopy_str(), req.method, req.uri);
    };
}

fn int main(String[] args)
{
    // Create and initialize the server.
    c3api::Server server;
    server.init(tmem)!!;

    // Get the router instance from the server.
    router::Router* router = server.get_router();

    // Register the route with a path parameter.
    router.get("/test/{name}", &handler);

    // Print all registered routes.
    routing::print_routes(router);

    // Start the HTTP server.
    server.run()!!;

    return 0;
}
```

### Running the application

1. Paste the code above into your applications `main.c3` file
2. Run the the application with

   ```bash
   c3c run <project-name>
   ```

   You should see this

   ```
   test
     {name} - GET
   [Wed Aug  5 15:52:25 GMT 2026] [INFO] listening on <127.0.0.1:8080>
   ```

   being printed to the console.

3. Open you browser and visit http://localhost:8080/test/charlie

4. You should see: `hello charlie, c3-api is running!` and logs similar to

   ```
   [Wed Aug  5 16:10:15 GMT 2026] [INFO] GET /test/charlie | Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:153.0) Gecko/20100101 Firefox/153.0
   ```

   being printed to the console.

### What this example demonstrates

- Creating a c3-api server and router with default middleware
- Defining a simple HTTP endpoint with its handler function
- using dynamic routes and accessing path parameters in the handler
- Starting the server

For other and more complete examples checkout the [examples](examples/) folder.

## Overview

### Route Handlers

Every route in **c3-api** is handled by a function with the following signature:

```c3
fn void handler(void* self = null,
    Allocator allocator,
    HandlerContext* ctx,
    HttpRequest* req,
    HttpResponse* res
)
{
    // ...
}
```

The parameters have the following purpose:

- `self` – Optional instance pointer. This enables using type methods as route handlers. For regular free functions, this parameter is left as `null`.
- `allocator` – A request-scoped allocator that remains valid for the entire lifetime of the request. Any memory allocated using this allocator is automatically released once request processing has completed. Inside handlers the same is true for the builtin `tmem` allocator (if you dont nest `@pool` further)
- `ctx` – A request context shared between middleware and the final route handler. It can be used to store and retrieve arbitrary data throughout the processing pipeline. The server can also be configured to populate the context with initial values for every incoming request.
- `req` – The incoming HTTP request, containing information such as the method, URI, headers, query parameters, route parameters, and request body.
- `res` – The HTTP response that the handler populates by setting the status code, headers, and response body.

Routes are registered on a `Router` instance. The underlying API accepts the HTTP method, URI, handler function, and an optional instance pointer:

```c3
router.add_route(RouteMethod.GET, "/example", &handler);
```

For convenience, the router provides shorthand macros for every HTTP method:

```c3
router.get("/example", &handler);
router.post("/example", &handler);
router.put("/example", &handler);
router.patch("/example", &handler);
router.delete("/example", &handler);
```

While these methods do allow passing an instance pointer, using them directly for type methods requires casting:

```c3
Controller controller;
router.get("/controller", (HandleFunc)&Controller.handle, &controller);
```

The recommended apporach for this would be to use the provided generic and typesafe macros, These ensure the correct handler and instance type and eliminate the need for manual casts:

```c3
Controller controller;
router::get{Controller}(router, "/controller", &Controller.handle, &controller);
```

### Middleware

Every middleware function has the following signature:

```c3
fn void middleware(
    void* self = null,
    Allocator allocator,
    MiddlewareContext* ctx,
    HttpRequest* request,
    HttpResponse* response
)
{
    // Run code before the rest of the pipeline...

    // Continue with the next middleware or the final route handler.
    ctx.next(allocator, request, response);

    // ...and code after the rest of the pipeline has completed.
}
```

The parameters are identical to those of route handlers:

- `self` – Optional instance pointer that enables using type methods as middleware.
- `allocator` – A request-scoped allocator that remains valid for the entire lifetime of the request. Again the same is true for `tmem` if you are not inside a nested `@pool`.
- `ctx` – The shared request context. Middleware can populate the context with data that is later consumed by other middleware or the final route handler.
- `request` – The incoming HTTP request.
- `response` – The HTTP response that middleware may modify before it is sent to the client.

Unlike route handlers, middleware receives a `MiddlewareContext` view whose only extra feature is `ctx.next(allocator, request, response)`. Handlers receive a `HandlerContext` view instead, so they cannot accidentally advance the pipeline. Both views expose the same request-scoped state through `set`/`get` and the type-keyed `register`/`resolve` helpers, while pipeline setup (`setup_handling`) remains internal.

Flow control is entirely up to the middleware:

- Calling `ctx.next(...)` continues with the next middleware or, once the chain is exhausted, the final route handler. Any code placed after the call runs when the rest of the pipeline has finished, giving the familiar "onion" model.
- Skipping `ctx.next(...)` stops the pipeline immediately, so the remaining middleware and the handler never run. This is useful for short-circuiting, for example when authentication fails and the response is already complete.

Middleware is registered on a router using `Router.use()`:

```c3
router.use("/", &logging_middleware);
```

The URI specifies the path prefix for which the middleware should execute. For example, registering middleware on `/api` causes it to run for all routes beginning with `/api`.

Similar to route handlers this in principle also works for type methods but would require a manual cast. The recommended approach is again to use a generic macro, which infers the correct middleware type and avoid them:

```c3
AuthMiddleware auth;
router::use{AuthMiddleware}(router, "/api", &AuthMiddleware.authorize, &auth);
```

### Path parameters

Routes can define path parameters by enclosing a path segment in curly braces. The value matched for that segment is automatically extracted and made available to middleware and route handlers.

For example, the following route defines a single path parameter named name:

```c3
router.get("/{name}", &no_controller);
```

A request such as:

```
GET /Alice
```

matches the route and makes the value `"Alice"` available under the `name` parameter.

Path parameters are accessed through the request's params map:

```c3
fn void no_controller(
  void* self = null,
  Allocator allocator,
  HandlerContext* ctx,
  HttpRequest* req,
  HttpResponse* res
)
{
  String arg = req.params["name"]!!;
}
```

### Query parameters

Query parameters are parsed automatically for every request and require no additional route registration. They are exposed through the request's `query` map and can be accessed by name.

For example, given the following request:

```
GET /search?test=value
```

inside a handler the value of the `test` query parameter can be retrieved as follows:

```c3
fn void no_controller(
  void* self = null,
  Allocator allocator,
  HandlerContext* ctx,
  HttpRequest* req,
  HttpResponse* res
)
{
  String? val = req.query["test"];
}
```

### Route groups

Similar to Gin, **c3-api** provides route groups to organize related endpoints under a common path prefix. Groups allow multiple routes to share the same base URI while keeping registrations concise. Middleware can also be attached to a group, making it easy to apply behavior to an entire section of your API.

A group is created from an existing router:

```c3
Group* example = router.group(tmem, "/v1/example");
```

Once created, routes and middleware registered on the group are automatically relative to the group's base path.

For example:

```c3
@pool() {
  Group* example = router.group(tmem, "/v1/example");
  example.use("/", &group_log_middleware);
  example.use("/{name}", &endpoint_log_middleware);
  example.get("/{name}", &no_controller);
}
```

The example above registers the following middleware and route:

- Group middleware on `/v1/example/`
- Endpoint middleware on `/v1/example/{name}`
- `GET /v1/example/{name}`

All registration methods available on `Router`, including the generic routing macros for type methods, are also available on `Group`.

### Request & Response Data

**c3-api** provides helpers for decoding request bodies directly into C3 types and serializing C3 types into HTTP responses. The same model can be used with multiple supported formats by annotating its fields with the corresponding encoding attributes.

For example, a request body can be decoded into a `Product` using the format-specific request helpers:

```c3
Product*? product = request::from_json{Product}(req, allocator);
Product*? product = request::from_xml{Product}(req, allocator);
Product*? product = request::from_form{Product}(req, allocator);
```

The resulting C3 value can be serialized into the response body using the corresponding response helper:

```c3
response::as_json{ProductResponse}(res, allocator, &response);
response::as_xml{ProductResponse}(res, allocator, &response);
response::as_form{ProductResponse}(res, allocator, &response);
```

Models declare the names and fields used by each format through attributes such as `@Json`, `@Xml`, and `@Form`:

```c3
struct Product
{
    String name @Json("name", true) @Xml("name", true) @Form("name", true);
    float price @Json("price", true) @Xml("price", true) @Form("price", true);
}
```

#

For explanations of additional framework features — such as the built-in logger, serving static files, and more in-depth guides - refer to the full [documentation](https://dr0f0x.github.io/c3-api/mkdocs/).

## Documentation

### API Reference

- [C3 DocGen API Documentation](https://dr0f0x.github.io/c3-api/api-reference/) — Complete API reference generated with the C3 documentation generator.

### Website

- [Zensical Documentation](https://dr0f0x.github.io/c3-api/mkdocs/) — Guides, tutorials, configuration reference, and additional documentation built with Zensical.

## Configuration

`c3api` is configured through a `config::Config` instance that is passed to `Server.init()`. If no configuration is passed, the server automatically loads its configuration from the default file, `c3api.conf.json`, creating it with defaults if it does not exist.

Alternatively, you can create a `config::Config` instance from the defaults yourself, modify only the settings you care about, and pass it to `Server.init()`.

```c3
config::Config config;
config.from_default(mem);
defer config.free(mem);

server.init(tmem, &config);
defer server.free();
```

Another option is to use `Config.from_file()`. This allows you to specify both the configuration file path and whether the file should be created automatically if it is missing. This is the same mechanism that `Server.init()` uses internally when no configuration is supplied.

```c3
config::Config config;
config.from_file(mem);
// with all three parameters
config.from_file(mem, config::DEFAULT_CONF_PATH, true);
defer config.free(mem);

server.init(tmem, &config);
defer server.free();
```

The snippet below shows the configuration structure and the default values.
For a detailed explanation of all available settings, see the
[configuration overview](https://dr0f0x.github.io/c3-api/mkdocs/configuration/overview/).

```json
{
  "address": "127.0.0.1",
  "port": 8080,
  "tcp_backlog": 10000,
  "http": {
    "trace_enabled": false,
    "max_read_size": 5242880,
    "keep_alive": {
      "enabled": true,
      "max_requests_per_connection": 500,
      "idle_timeout_ms": 10000
    }
  },
  "cors": {
    "enabled": false,
    "allow_methods": ["GET", "POST", "OPTIONS"],
    "allow_headers": ["Content-Type"],
    "allow_origin": "*",
    "allow_credentials": false,
    "max_age": 0
  },
  "concurrency": {
    "mode": "THREAD_POOL",
    "thread_pool": {
      "max_threads": 32,
      "queue_capacity": 10000,
      "keep_alive_ms": 30000
    }
  },
  "logging": {
    "console": {
      "enabled": true,
      "min_level": "INFO"
    },
    "file": {
      "enabled": false,
      "min_level": "INFO"
    }
  }
}
```

## Docker

c3-api can obviously be deployed in Docker containers, however when not running in `host` networking mode, configure it to listen on `0.0.0.0`, otherwise your application wont be reachable from the outside.

Simple examples for both `docker` and `docker-compose` are available in the root of this project:

- [Dockerfile](Dockerfile)
- [docker-compose.yml](docker-compose.yml)

## Roadmap

Here are some planned features and improvements for the `c3-api` project:

- [ ] **Testing**: Robust test suite in c3 for unit tests and with python for integration tests.
- [-] **Documentation**: Improve documentation with detailed examples and usage guides (e.g. the Zensical site).
- [ ] **Pipeline**: Pipeline to build and test the library, including performance and memory leak tests
- [ ] **Async Http Backend**: Needed for adequate performance, probably rely on libuv and its [c3 types](https://github.com/velikoss/libuv.c3l) for this
- [ ] **Http 2.0**: Full support for the different encoding, as well as features like multiplexing
- [ ] **Pluggable Template rendering backend**: Similar to the way express does it
- [ ] **Performance Optimizations**: Router lookup is already 0 allocs but more should be possible
- [ ] **Benchmarks**

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository.
2. Create a new branch (`git checkout -b feature-branch`).
3. Commit your changes (`git commit -am 'Add new feature'`).
4. Push to the branch (`git push origin feature-branch`).
5. Create a new Pull Request.

## License

This project is licensed under the MIT License. See the [LICENSE](LICENSE) file for details.
