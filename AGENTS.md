# AGENTS.md

Working guide for AI coding agents in the **c3-api** repository. It connects the
project scope, source modules, documentation, examples, tests, and tooling so
changes land in all the right places. Documentation, the README, examples,
tests, and this guide must stay in sync with every change or addition to the
source.

## Project scope

c3-api is a lightweight HTTP web framework for C3, inspired by Go's Gin and
Node.js Express. It is an independent rewrite of an earlier fork and is MIT
licensed (`LICENSE`). The library package name is `c3api` (version `0.1.0`).

What the framework implements today:

- HTTP/1.1 over TCP sockets: request parsing, response writing, keep-alive,
  request size limits, HEAD fallback to GET, OPTIONS/TRACE handling, and a
  built-in JSON 404 response.
- Trie-based routing with static and `{param}` segments, path and query
  parameters, route groups (including nested groups), path-scoped middleware,
  and typed registration macros for type-method handlers/middleware.
- Request-scoped `Context` with `HandlerContext`, `MiddlewareContext`, and
  `ServerContext` views, plus string-keyed and type-keyed values.
- Request binding and response serialization for JSON, XML, and form data using
  `@Json`, `@Xml`, and `@Form` field attributes.
- Cookies (options, durations, `HttpOnly`, `Secure`, `SameSite`, expiry),
  CORS middleware, and static file serving from directories or single files.
- Structured logging with a `Logger` interface, `C3ApiLogger`, console/file
  sinks, encoders, and per-sink level enablers.
- Configuration through `c3api.conf.json` or in-code `config::Config`, covering
  server/HTTP, CORS, concurrency, and logging.
- Two concurrency modes: thread pool (default) and thread-per-request.

Not implemented / roadmap (see `README.md` and `docs/index.md`): asynchronous
HTTP backend, HTTP/2, pluggable template rendering, and broader performance and
test coverage. Do not assume these features exist.

C3 toolchain baseline used by this repo: `c3c` 0.8.6+ (`langrev: "1"`,
`source-lib` packaging, and custom registry/fetch support), `c3fmt`,
Python 3.14+ with `uv` for tests/docs/benchmarks tooling.

## Repository layout

| Path                 | Purpose                                                                            |
| -------------------- | ---------------------------------------------------------------------------------- |
| `src/`               | Framework library sources (target `c3api`).                                        |
| `examples/`          | Runnable example apps under `basic/` and `complete/todo/`.                         |
| `tests/`             | C3 unit tests (`tests/unit/`) and Python integration tests (`tests/integration/`). |
| `docs/`              | Zensical documentation site pages and theme overrides.                             |
| `benchmarks/`        | Routing benchmarks and CSV check scripts.                                          |
| `scripts/`           | Docgen/version/license helpers (`.sh` + `.ps1`) and registry generator (`.py`). |
| `tools/pygments_c3/` | Local C3 Pygments lexer used for docs syntax highlighting.                         |
| `.github/workflows/` | CI test, docs publish, and release packaging workflows.                            |
| `project.json`       | Build targets, tests, and source-library (`.c3l`) metadata.                        |

Generated or local-only paths — never edit or commit them directly: `build/`,
`out/`, `site/`, `docs.html`, `log/`, `*.conf.json` (including the local
`c3api.conf.json`), `.venv/`, `__pycache__/`, and `.pytest_cache/`.

## Syncing docs, examples, and metadata with source changes

Source changes are not complete until every affected surface is updated in the
same change:

- **Doc comments / API reference**: public types, methods, macros, and config
  options need C3 doc comments (`<* ... *>`, `@param`, `@return`);
  `scripts/c3_docgen.sh` / `c3c docgen` builds the API reference from `src/`.
- **Docs site**: update the matching Markdown page(s) under `docs/**`, plus
  `docs/index.md` when the landing-page overview, quickstart, or roadmap
  changes. New docs pages must also be added to `zensical.toml` `nav`.
- **READMEs**: update the root `README.md` whenever the public API, feature list,
  installation/quickstart, examples, or roadmap changes. Keep
  `examples/README.md` and each example's `README.md` in sync with their code
  and targets.
- **Examples**: update affected apps under `examples/**`, and update
  `docs/examples/index.md` and the example catalogs whenever examples, targets,
  routes, or behavior change. New examples also need an executable target in
  `project.json`.
- **Tests**: add or update `tests/unit/**` and/or `tests/integration/**` to cover
  new or changed behavior.
- **This guide**: update the maps below (`Source module map`, `Example app
modules`, `Features`, `Examples map`, `Documentation map`, `Testing map`) when
  source files, modules, examples, docs, or tests are added, renamed, or moved.
- **Release/packaging files**: keep `project.json` and `pyproject.toml`
  consistent (versions, targets, and sources); the `.c3l` manifest is generated
  by `c3c` from `project.json`.

If source code and a doc, example, test, or map disagree, treat it as a bug and
fix all of them before finishing.

## Quick commands

Run from the repository root.

| Task                     | Command                                                | Notes                                                                                                                                  |
| ------------------------ | ------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------- |
| Build library            | `c3c build c3api`                                      | Outputs `build/c3api.c3l` (source-lib archive with generated manifest).                                                                |
| C3 unit tests            | `c3c compile-test $(find src tests/unit -name '*.c3')` | `c3c test c3api` is rejected because `c3api` is a `source-lib` target; compiles `src/**` and `tests/unit/**` directly.                 |
| Python integration tests | `uv sync --locked && uv run pytest`                    | `uv run pytest` reads `pytest.ini`; tests live in `tests/integration/`.                                                                |
| Example smoke tests      | `uv run python tests/run_examples.py --quiet`          | Starts every executable target in `project.json` for 5 seconds each. Port 8080 must be free; a running example server causes failures. |
| Run one example          | `c3c run <target>`                                     | Targets are in `project.json`; defaults to `http://127.0.0.1:8080`.                                                                    |
| Format check             | `c3fmt . --check`                                      | `.c3fmt`: tabs, 120 columns, Allman braces, no trailing newline at EOF.                                                                |
| Format fix               | `c3fmt .`                                              | Run after C3 edits.                                                                                                                    |
| Build docs site          | `uv run zensical build`                                | CI publish workflow uses `uv run zensical build --clean --strict`. Use `uv run zensical serve` for preview.                            |
| Generate API reference   | `bash scripts/c3_docgen.sh`                            | Runs `c3c docgen` over `src/**/*.c3` and emits `docs.html` (gitignored).                                                               |
| Version sync check       | `bash scripts/check_version.sh`                        | Ensures `project.json` and `pyproject.toml` versions match.                                                                            |
| Benchmarks               | `c3c benchmark c3api-benchmarks`                       | Writes routing benchmark CSVs under `out/`.                                                                                            |

CI ordering in `.github/workflows/compile-and-test.yml`: version check, `c3fmt`
check, `c3c build c3api`, C3 unit tests (`c3c compile-test` over `src/**` and
`tests/unit/**`), `uv sync --locked`, example smoke run, `uv run pytest`.

## Common failure modes

- **Port 8080 already in use**: `tests/run_examples.py` fails if an example
  server is already listening on 8080. Check for a running example server first
  (don't kill unrelated processes), stop it, or change the port.
- **Local config overrides defaults**: `Server.init()` writes and reads
  `c3api.conf.json` in the working directory, so a stale local config can change
  example/server behavior. Inspect or remove it when debugging defaults; change
  compiled defaults in `src/conf/*` instead.
- **New static file returns 404**: static routes are registered from the
  directory contents at server startup, so restart the server process after
  adding files even though files are read per request.
- **Formatting failures**: CI runs `c3fmt . --check`; run `c3fmt .` after C3
  edits and keep C3 lines within 120 columns.

## Source module map

All framework code is under `src/` (target `c3api`, source library). Module
names are declared inside files and do not always match file paths exactly.

| Module / import path         | Files                                                                                  | Responsibility                                                                                                                                                                    |
| ---------------------------- | -------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `c3api`                      | `src/server.c3`, `src/middleware.c3`, `src/process.c3`                                 | `Server` lifecycle/ownership, built-in CORS/logging middleware, per-connection request processing and keep-alive loop. `process.c3` and `middleware.c3` internals are `@private`. |
| `c3api::context`             | `src/context.c3`                                                                       | `Context`, `HandlerContext`, `MiddlewareContext`, `ServerContext`; value storage; middleware pipeline setup/next.                                                                 |
| `c3api::routing`             | `src/routing/common.c3`, `methods.c3`, `static.c3`                                     | Routing faults, `RouteMethod` conversion, `print_routes`, `StaticFiles`/`StaticFile` and `serve_static*` methods.                                                                 |
| `c3api::routing::router`     | `src/routing/router.c3`                                                                | `Router`, route/middleware registration macros (`get/post/put/patch/delete/head`, generic typed macro variants, `use`, `group`, `add_route`), route lookup.                       |
| `c3api::routing::group`      | `src/routing/group.c3`                                                                 | `Group` wrapper over a route node; relative route/middleware registration, nested groups, static serving.                                                                         |
| `c3api::routing::handler`    | `src/routing/handler.c3`                                                               | `HandleFunc`, `HandleFuncGen`, `RegisteredHandler`, `HandlerCollection`, built-in `e404`.                                                                                         |
| `c3api::routing::middleware` | `src/routing/middleware.c3`                                                            | `MiddlewareFunc`, `MiddlewareFuncGen`, `RegisteredMiddleware`.                                                                                                                    |
| `c3api::routing::internal`   | `src/routing/internal.c3`                                                              | Route insertion/lookup internals, path segment matching, duplicate parameter checks.                                                                                              |
| `c3api::routing::node`       | `src/routing/node.c3`                                                                  | `RouteNode` trie nodes and formatting.                                                                                                                                            |
| `c3api::http`                | `src/http/common.c3`, `status.c3`, `verb.c3`                                           | `HttpStatus`, `HttpVerb`, shared HTTP faults.                                                                                                                                     |
| `c3api::http::request`       | `src/http/request.c3`                                                                  | `HttpRequest` container plus `from_json`, `from_xml`, `from_form` helpers.                                                                                                        |
| `c3api::http::response`      | `src/http/response.c3`                                                                 | `HttpResponse` container plus `as_text`, `as_json`, `as_xml`, `as_form` helpers.                                                                                                  |
| `c3api::http::headers`       | `src/http/headers.c3`                                                                  | Case-insensitive `HttpHeaders` collection.                                                                                                                                        |
| `c3api::http::cookies`       | `src/http/cookies.c3`                                                                  | `HttpRequest.get_cookie`, `HttpResponse.set_cookie`/`delete_cookie`, `CookieOptions`, `SameSite`, durations.                                                                      |
| `c3api::http::args`          | `src/http/path.c3`                                                                     | `HttpPathParams` (`req.params`). Note module name differs from filename.                                                                                                          |
| `c3api::http::params`        | `src/http/query.c3`                                                                    | `HttpQueryParams` (`req.query`). Note module name differs from filename.                                                                                                          |
| `c3api::http::v1`            | `src/http/v1/read.c3`, `src/http/v1/write.c3`                                          | HTTP/1.1 request parsing and response writing.                                                                                                                                    |
| `c3api::encoding`            | `src/encoding/binding.c3`                                                              | Struct binding from JSON/XML/form using field attributes.                                                                                                                         |
| `c3api::encoding::json`      | `src/encoding/json.c3`                                                                 | JSON marshalling for structs/slices/typedefs and indentation.                                                                                                                     |
| `c3api::encoding::xml`       | `src/encoding/xml.c3`                                                                  | XML parsing and marshalling.                                                                                                                                                      |
| `c3api::encoding::form`      | `src/encoding/form.c3`                                                                 | Form/query parsing and form serialization, including nested dotted keys.                                                                                                          |
| `c3api::config`              | `src/conf/config.c3`, `http.c3`, `cors.c3`, `concurrency.c3`, `logging.c3`, `parse.c3` | `Config` and nested config structs, defaults, file load/write, parsing fallbacks.                                                                                                 |
| `c3api::concurrency`         | `src/concurrency/mode.c3`, `pool.c3`, `spawn.c3`, `threadpool.c3`                      | `ConcurrencyMode`, thread-pool dispatcher, per-request dispatcher, private thread pool implementation.                                                                            |
| `c3api::log`                 | `src/log/logger.c3`, `level.c3`, `field.c3`, `encode.c3`, `sink.c3`, `enable.c3`       | `Logger` interface, `C3ApiLogger`, `LogLevel`, structured `Field` helpers, console/file sinks, encoders, enablers.                                                                |

### Request flow (framework internals)

1. `Server.init` loads/sets config, creates the router, initial `Context`, default
   logger, and registers CORS middleware when `config.cors.enabled`.
2. `Server.run` registers logging middleware if enabled, initializes the
   dispatcher for the configured concurrency mode, binds the socket, and accepts
   connections.
3. A worker calls `process` in `src/process.c3`, which creates per-request
   request/response/context objects on `tmem`/pool memory and seeds context
   objects from the server's initial context.
4. `process_single`/`process_keep_alive` read HTTP via `http::v1`, handle TRACE
   directly, resolve routes with `Router.get_route` (which collects middleware),
   and run the pipeline through `Context.setup_handling` and
   `MiddlewareContext.next`.
5. The matched handler fills `HttpResponse`; the response is written back with
   `HttpResponse.write`; keep-alive may loop for another request on the socket.

### Example app modules

Example apps consume the framework through `c3api` imports and define their own
modules under `examples/`. The complete todo example (`examples/complete/todo`)
splits into:

| Module | Files                                                       | Responsibility                                                                                                                                                                                                                                     |
| ------ | ----------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `main` | `main.c3`                                                   | Composes `AuthStorage` and `TodoStorage`, seeds demo users/todos, defines shared `ErrorResponse`/`respond_error` and `no_store_middleware`, registers routes and static files. Do not introduce a monolithic `AppState` or separate `api` package. |
| `auth` | `auth/storage.c3`, `auth/middleware.c3`, `auth/handlers.c3` | Mutex-protected in-memory users/sessions; `AuthStorage.auth_middleware`, login/logout/session handlers as type methods (`&self`).                                                                                                                  |
| `todo` | `todo/storage.c3`, `todo/handlers.c3`                       | Mutex-protected in-memory, owner-scoped todo CRUD handlers as type methods (`&self`) returning caller-owned copies.                                                                                                                                |

## Features: source, docs, examples, tests

| Feature                                      | Source modules                                                                                  | Docs                                                                               | Examples                                                | Tests                                                                               |
| -------------------------------------------- | ----------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------- | ------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| Server lifecycle, request pipeline, config   | `src/server.c3`, `src/process.c3`, `src/conf/*`                                                 | `docs/server.md`, `docs/quickstart.md`, `docs/configuration/*.md`                  | `minimal-demo`, all demos                               | `tests/integration/test_health.py`                                                  |
| Routing, handlers, path/query parameters     | `src/routing/*`, `src/http/path.c3`, `src/http/query.c3`                                        | `docs/routing/http_methods.md`, `handlers.md`, `parameters.md`, `groups.md`        | `handler-demo`, `group-demo`, `path-demo`, `query-demo` | `tests/unit/routing/router.c3`, `lookup.c3`                                         |
| Middleware, context, CORS                    | `src/context.c3`, `src/middleware.c3`, `src/routing/middleware.c3`                              | `docs/routing/middleware.md`, `docs/http/context.md`, `docs/configuration/cors.md` | `middleware-demo`, `group-demo`, `todo-demo`            | `tests/unit/conf/cors.c3`, `tests/integration/test_context.py`, `test_cors.py`      |
| HTTP requests/responses/headers/status/verbs | `src/http/*.c3` (`request`, `response`, `headers`, `status`, `verb`, `common`), `src/http/v1/*` | `docs/http/request.md`, `response.md`, `headers.md`                                | all handler demos                                       | `tests/unit/http/headers.c3`, `tests/integration/test_headers.py`, `test_health.py` |
| Cookies                                      | `src/http/cookies.c3`                                                                           | `docs/http/cookies.md`                                                             | `cookie-demo`, `todo-demo`                              | `tests/unit/http/cookies.c3`                                                        |
| Encoding (JSON/XML/forms)                    | `src/encoding/binding.c3`, `json.c3`, `xml.c3`, `form.c3`                                       | `docs/http/encoding/binding.md`, `json.md`, `xml.md`, `forms.md`                   | `encoding-demo`, `todo-demo`                            | `tests/unit/encoding/json.c3`                                                       |
| Static files                                 | `src/routing/static.c3`                                                                         | `docs/routing/static_files.md`                                                     | `static-demo`, `todo-demo`                              | covered indirectly by example smoke run                                             |
| Logging                                      | `src/log/*.c3`                                                                                  | `docs/logging/logger.md`, `fields.md`, `sinks.md`, `docs/configuration/logging.md` | `logger-demo`; default server logging in all demos      | example smoke run                                                                   |
| Complete example                             | `examples/complete/todo/**`                                                                     | `docs/examples/index.md#todo-application`, `examples/complete/todo/README.md`      | `todo-demo`                                             | example smoke run; manual browser flow                                              |

## Examples map

Every example is an executable target in `project.json`, has a README in its
directory, and is cataloged in `docs/examples/index.md` (linked from
`examples/README.md`).

| Target            | Source                                                   | Primary feature                                                                     |
| ----------------- | -------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| `minimal-demo`    | `examples/basic/minimal/main.c3`                         | Smallest server + router setup                                                      |
| `handler-demo`    | `examples/basic/handlers/main.c3`                        | Free functions vs type-method handlers and generic registration                     |
| `middleware-demo` | `examples/basic/middleware/main.c3`                      | Free-function and type-method middleware, context values                            |
| `group-demo`      | `examples/basic/group/main.c3`                           | Nested route groups and group middleware                                            |
| `path-demo`       | `examples/basic/path/main.c3`                            | Path parameter capture and `req.params`                                             |
| `query-demo`      | `examples/basic/query/main.c3`                           | Query parameters and validation                                                     |
| `cookie-demo`     | `examples/basic/cookies/main.c3`, `timeutil.c3`          | Reading/setting cookies and durations                                               |
| `encoding-demo`   | `examples/basic/encoding/main.c3`                        | JSON/XML/form binding and serialization                                             |
| `static-demo`     | `examples/basic/static/main.c3`, `public/`               | Static directory serving                                                            |
| `logger-demo`     | `examples/basic/logger/main.c3`, `rotating_file_sink.c3` | Custom sink and logger configuration                                                |
| `todo-demo`       | `examples/complete/todo/**`                              | Complete application combining routing, middleware, auth, JSON API, static frontend |

`tests/run_examples.py` discovers executable targets directly from `project.json`
and treats either a 5-second timeout (server still running) or exit code 0 as
success. A server that fails immediately because port 8080 is occupied fails the
smoke run.

### Example layouts

Basic examples are single-file apps (`examples/basic/<name>/main.c3` +
`README.md`, with local assets such as `public/`, `timeutil.c3`, or
`rotating_file_sink.c3` where needed).

The complete example (`examples/complete/todo/`, target `todo-demo`) combines
the backend modules mapped in **Source module map** with a multipage frontend in
`public/` (vanilla HTML/CSS/JS ES modules only, no framework or build step):

- Pages: `index.html` is a routing-only entry page; `login.html` signs in;
  `app.html` is the todo app.
- Scripts (`public/scripts/`): `api.js`, `navigation.js`, `theme.js`, `ui.js`,
  `index.js`, `login.js`, `todos.js`, `todo-create-modal.js`, `todo-view.js`,
  `todo-edit-form.js`, `todo-validation.js`.
- Styles (`public/styles/`): `tokens.css`, `base.css`, `index.css`, `login.css`,
  `app.css`; favicon `favicon.svg`.
- Creating a todo uses a `<dialog>` modal opened by `#open-create-modal`
  (`New todo`), with cancel/close/backdrop/Escape handling, pending-state locks,
  form reset, and focus return. Existing IDs (`#create-form`, `#todo-title`,
  `#todo-description`, `#create-submit`, `#create-error`) are intentionally
  stable.
- There are no top stat cards; counts live in the All/Active/Completed filter
  buttons (`#filter-*-count`). Editing is inline (`todo-edit-form.js`),
  validation is shared in `todo-validation.js`, and rendering uses DOM APIs and
  `textContent` to stay XSS-safe.

Complete example behavior and API (full details in
`examples/complete/todo/README.md`):

- Stores are registered with `group::*{Store}` helpers and store instances in
  `main.c3`. Data is in-memory and resets on restart. Demo accounts:
  `alice`/`password123` (Alice Rivera) and `bob`/`password123` (Bob Chen).
  Every query/update/delete is owner-scoped; other owners' todos return 404.
- Auth API: `POST /api/auth/login`, `POST /api/auth/logout`,
  `GET /api/auth/session`. Session expiry is handled by the frontend redirecting
  to `./login.html?reason=expired` with the message
  `"Your session expired. Please sign in again."`.
- Todo API: `GET/POST /api/todos`, `PUT/PATCH/DELETE /api/todos/{id}`. Responses
  are JSON DTOs (`@Json` field attributes); errors are `{"error": "..."}`;
  `/api` routes set `Cache-Control: no-store`; titles are trimmed/limited to 120
  chars, descriptions to 1000 chars.

The todo example is a demo: demo accounts/passwords, sessions, and todos live
in memory (reset on restart), and its auth is illustrative — not a production
auth/storage pattern to copy as-is.

## Documentation map

- `docs/` holds Zensical Markdown pages; navigation is defined in
  `zensical.toml` under `nav`. Add new pages to both the filesystem and `nav`.
- `docs/index.md` is the docs landing page (`README.md` is the GitHub landing
  page and has a broader overview/quickstart; keep public API changes in sync in
  both where relevant).
- Guides by area: `docs/server.md`, `docs/quickstart.md`,
  `docs/routing/*.md`, `docs/http/*.md`, `docs/http/encoding/*.md`,
  `docs/logging/*.md`, `docs/configuration/*.md`, and
  `docs/examples/index.md`.
- API reference is generated from C3 doc comments (`<* ... *>` with `@param` /
  `@return`) by `scripts/c3_docgen.sh` / `c3c docgen`; keep doc comments on new
  public types, methods, and macros.
- Example READMEs (`examples/basic/*/README.md`, `examples/complete/todo/README.md`)
  are the source of truth for per-example files, routes, payloads, and curl
  snippets; keep them synced with `docs/examples/index.md` and the code.
- Docs styling/theme overrides live in `docs/theme/`; C3 syntax highlighting
  comes from the local Pygments lexer in `tools/pygments_c3` (wired through
  `pyproject.toml` `[tool.uv.sources]`).
- Publish workflow: `.github/workflows/publish-docs.yml` runs docgen, then
  `uv run zensical build --clean --strict`, and deploys to GitHub Pages.

## Testing map

- **C3 unit tests**: `tests/unit/**/*.c3` with `@test` functions; run with
  `c3c test` (`c3c test c3api` is
  rejected for `source-lib` targets). Current coverage: routing
  (`routing/router.c3`, `routing/lookup.c3` including no-allocation lookup),
  headers, cookies, CORS config parsing, JSON marshalling.
- **Python integration tests**: `tests/integration/test_*.py`, run with
  `uv run pytest`. `conftest.py` builds `c3api.c3l` from the `c3api`
  source-lib target with `c3c build c3api --output-dir <temp>`, copies
  `tests/integration/test_app/` into a temp workspace, builds the app against
  that package, picks a free port, and starts it. Tests cover health, context
  reset across keep-alive, case-insensitive headers, and CORS behavior. Fixtures
  include `server_url` and `custom_server`. Each session builds a fresh `.c3l`
  from `src/`, so tests exercise the package snapshot rather than the repo's
  `build/` output. Run one file or selection with e.g.
  `uv run pytest tests/integration/test_cors.py -q` or
  `uv run pytest -k <expr>`.
- **Example smoke tests**: `tests/run_examples.py` exercises every executable
  target, including `todo-demo`; port 8080 must be free. `todo-demo`'s full
  browser flow (login, modal create/close/Escape/backdrop/focus return, inline
  edit, filters, delete, session-expiry redirect) is verified manually.
- **Benchmarks and checks**: `benchmarks/routing/*.c3` (`routing.c3`,
  `router.c3`, `lookup.c3`, `group.c3`) plus `benchmark_csv.c3` back
  `c3c benchmark c3api-benchmarks`, writing CSVs under `out/`.
  `benchmarks/check_benchmark_leaks.py` and
  `benchmarks/check_router_lookup_allocs.py` inspect those CSVs (the latter
  verifies focused route+handler lookup allocations).
- **Manual/legacy**: `tests/stress.py` is a standalone manual load script and is
  not wired into CI.

## C3 conventions and pitfalls

- **Type methods**: write real C3 methods, not free functions that manually take
  the receiver. Use `fn void TodoStorage.create_todo_handler(&self, ...)` and
  reference it as `&TodoStorage.create_todo_handler`; register stateful handlers
  and middleware with the typed macros:
  - `router::get{T}(router, "/path", &T.handler, &instance)`
  - `group::post{T}(group, "/path", &T.handler, &instance)`
  - `router::use{T}(router, "/prefix", &T.middleware, &instance)`
  - `group::use{T}(group, "/prefix", &T.middleware, &instance)`
    Free functions use `void* self = null` as the first handler/middleware
    parameter. The non-generic APIs require a cast for type methods; prefer the
    typed generic helpers. The complete todo example
    (`examples/complete/todo/auth`, `examples/complete/todo/todo`) uses this
    pattern for all `AuthStorage` and `TodoStorage` handlers/middleware.
- **Imports and qualifiers**: once imported, module symbols can be referenced
  unqualified (`AuthStorage`, `CurrentUser`), but the codebase often keeps module
  qualifiers for clarity (`router::Router`, `request::from_json`,
  `response::as_json`, `main::respond_error`). Follow surrounding style.
- **Formatting**: `.c3fmt` enforces tabs, 120-column lines, Allman braces, `else`
  on a new line, no newline at EOF. Run `c3fmt . --check` (or `c3fmt .`) before
  finishing.
- **File headers**: source files in `src/`, `tests/unit/`,
  `tests/integration/test_app/`, `benchmarks/`, and the complete todo example
  start with:
  ```c3
  // SPDX-License-Identifier: MIT
  // Copyright (c) 2026 Dr0f0x
  ```
  Match nearby files when adding or editing.
- **Allocators/lifetimes**: request handlers receive a request-scoped
  `allocator`; `tmem` is a request-scoped pool in the server pipeline. Do not
  store pointers allocated from request allocators in global/server state. Use
  long-lived allocators (e.g. `mem`, server allocator) for persistent stores.
- **Public API docs/comments**: public framework functions/macros generally have
  C3 doc comments with `@param`/`@return`; keep those updated when signatures or
  behavior change.
- **Routes and static files**: static entries are registered at startup from the
  directory contents, so adding a new static file requires restarting the server
  process even though files are read per request.
- **Configuration**: `c3api.conf.json` in the working directory is local,
  gitignored (`*.conf.json`), and created by `Server.init()` when missing. Edit
  the compiled-in defaults in `src/conf/*` when changing defaults, not a local
  config file.

## Repository tooling and packaging

- `project.json` defines `c3api` (source library with `test-sources: tests/**`,
  builds `build/c3api.c3l`), `c3api-benchmarks` (benchmark target, `O2`), and
  all `*-demo` executable targets. Add new example targets here.
- Source-library packaging uses the `source-lib` target type. `c3c build c3api`
  generates `build/c3api.c3l` and its `manifest.json` from `project.json`
  (version, authors, langrev, sources); `test-sources` are skipped from the
  package. Paths under `src/` are preserved in the archive, so keep module
  declarations as the source of truth for namespaces. `c3c test` does not accept
  `source-lib` targets, so unit tests run via `c3c compile-test` over `src/**`
  and `tests/unit/**`.
- `.github/workflows/zip-and-release.yml` installs C3, builds `c3api.c3l` with
  `c3c build c3api --override-project-version <version>`, publishes the immutable
  GitHub release tag `c3api-v<version>` with asset `c3api.c3l`, and updates the
  separate `registry` branch with `index.json` and `info/Dr0f0x/c3api`. The
  workflow clones the `registry` branch when it exists or initializes it when
  missing, and preserves previous version entries. No manual manifest or
  flattening step is needed.
- `scripts/generate_registry.py` reads `manifest.json` from the built `.c3l`
  archive and generates vendor-compatible registry metadata (defaults:
  `build/c3api.c3l` and `registry/`; override with `--c3l` and
  `--registry-dir`). Consumers reference the registry inline in dependencies as
  `https://raw.githubusercontent.com/Dr0f0x/c3-api/refs/heads/registry:Dr0f0x/c3api`,
  or fetch directly with
  `c3c --fetch-url https://raw.githubusercontent.com/Dr0f0x/c3-api/refs/heads/registry fetch Dr0f0x/c3api`.
  Registry and `source-lib` support require `c3c` 0.8.6+.
- `pyproject.toml` pins Python tooling (`zensical`, `pygments-c3`, `pytest`,
  `psutil`) and must keep its `version` synchronized with `project.json`
  (bump only for releases, not every change).
- `scripts/` contains cross-platform PowerShell and Bash helpers for docgen,
  version checking, and license headers, plus the registry metadata generator.
- Node tooling is not used; frontend files are served directly by the
  example server. Do not add a build pipeline unless the task requires it.

## Change checklists

- **Source file/module addition, rename, or move**: update `module`
  declarations, refresh the maps in this guide, and update any docs/examples
  that reference the affected files. The `source-lib` target picks up
  `src/**` automatically.
- **Framework feature/behavior change**: update `src/<area>` (including doc
  comments), relevant `tests/unit/**` and/or `tests/integration/**`, the matching
  `docs/**` page(s), `README.md` (and `docs/index.md` where relevant), and any
  affected example/demo + README. Then run:
  `c3c build c3api`,
  `c3c test`,
  `uv sync --locked && uv run pytest`,
  `uv run python tests/run_examples.py --quiet` (port 8080 free),
  `c3fmt . --check`, and `uv run zensical build`.
- **Example change**: update its C3 sources/assets and `README.md`, keep
  `docs/examples/index.md` synced, and run the affected target. For `todo-demo`,
  also verify the browser flow on a free port before running the example smoke
  tests and formatting checks.
- **New example**: add `examples/basic/<name>/main.c3` + `README.md`, add the
  executable target in `project.json`, list it in `examples/README.md` and
  `docs/examples/index.md`, and run its smoke target.
- **New docs page**: add Markdown under `docs/`, update `nav` in
  `zensical.toml`, cross-link from related pages/examples, and run
  `uv run zensical build`.
- **Version bump / release (only when asked or cutting a release)**: do not bump
  the version for every change. When preparing a release, update the version in
  both `project.json` and `pyproject.toml`, then run
  `bash scripts/check_version.sh`. `.github/workflows/zip-and-release.yml`
  builds `c3api.c3l` from the `c3api` source-lib target using the version from
  `project.json`, publishes `c3api-v<version>` on GitHub Releases, and refreshes
  the `registry` branch.
