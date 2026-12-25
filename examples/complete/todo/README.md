# Todo Web App Example

An in-memory Todo application built with c3-api. It combines cookie sessions,
type-method route handlers and middleware, nested route groups, group
middleware, JSON request binding and response serialization, mutex-protected
stores, and a static vanilla HTML/CSS/JS frontend.

- Users, sessions, and todos live only in memory and reset when the server stops.
- Sessions use an `HttpOnly`, `SameSite=Lax` `todo_session` cookie.
- Seeded demo accounts:
    - `alice` / `password123` (Alice Rivera)
    - `bob` / `password123` (Bob Chen)
- Each user sees and modifies only their own todos.
- The `/api` routes add `Cache-Control: no-store`.

## Files

- `main.c3` - Creates and seeds the `AuthStorage` and `TodoStorage` stores,
  defines shared error responses and no-store middleware, and registers routes
  and static files.
- `auth/` - Authentication module:
    - `storage.c3` - `AuthStorage` users and sessions with authentication methods.
    - `middleware.c3` - `AuthStorage.auth_middleware` resolves session cookies
      into the current user.
    - `handlers.c3` - `AuthStorage.login_handler`, `logout_handler`, and
      `session_handler`, plus auth DTOs.
- `todo/` - Todo module:
    - `storage.c3` - `TodoStorage` methods for owner-scoped todo storage.
    - `handlers.c3` - `TodoStorage` CRUD handlers, DTOs, and validation.
- `public/index.html` - Entry router that checks the session and redirects to the login or app page.
- `public/login.html` - Login page with demo account shortcuts.
- `public/app.html` - Todo application page.
- `public/scripts/` - Vanilla ES modules split by concern:
    - `api.js` - JSON fetch wrapper for the API.
    - `navigation.js` - Login and app page redirects.
    - `theme.js` - Light/dark theme persistence.
    - `ui.js` - Shared alert helper.
    - `index.js` - Entry page session routing.
    - `login.js` - Login page behavior.
    - `todos.js` - Todo page state and API actions.
    - `todo-create-modal.js` - New todo modal dialog behavior.
    - `todo-view.js` - Todo list, filters, and item rendering.
    - `todo-edit-form.js` - Inline edit form.
    - `todo-validation.js` - Shared todo input validation.
- `public/styles/` - Split styling:
    - `tokens.css` - Light/dark theme variables.
    - `base.css` - Shared layout, headers, forms, buttons, and alerts.
    - `index.css` - Entry routing page styles.
    - `login.css` - Login page styles.
    - `app.css` - Todo page styles.
- `public/favicon.svg` - Site icon.

## Backend

- `main.c3` composes the `auth` and `todo` modules instead of using a shared
  application-state object.
- `AuthStorage` and `TodoStorage` are focused in-memory stores. Their methods
  lock a mutex around shared state and return caller-owned copies.
- Route handlers and middleware are C3 type methods on those stores, such as
  `AuthStorage.login_handler` and `TodoStorage.create_todo_handler`. They are
  registered with typed group helpers and the store instance, so the router
  supplies `self`:

  ```c3
  group::post{AuthStorage}(
      api_group,
      "/auth/login",
      &AuthStorage.login_handler,
      &auth_storage
  );
  ```

- `main::respond_error` writes the shared `{"error": "..."}` JSON response, and
  `no_store_middleware` adds `Cache-Control: no-store` to all `/api` routes.
- Todo storage and handlers scope every query, update, and delete to the
  authenticated user; todos owned by another user are treated as not found.

## Frontend

The frontend is a multi-page vanilla app:

- `http://127.0.0.1:8080/` serves `index.html`, which checks the session and
  routes to `/login.html` when signed out or `/app.html` when signed in.
- `/login.html` signs in and navigates to `/app.html`.
- `/app.html` checks the session, loads the signed-in user's todos, and redirects
  to `/login.html?reason=expired` with a notice if the session expires.
- New todos are created from a modal dialog; filter buttons show the total,
  active, and completed counts.
- Theme preference is shared between pages through `localStorage`.

## Run

From the project root:

```bash
c3c run todo-demo
```

Then open `http://127.0.0.1:8080/` and sign in with one of the demo accounts.

## API

API responses with a body are JSON; errors use `{"error": "..."}`. Todo routes
and `/api/auth/session` require a valid `todo_session` cookie and return `401`
otherwise.

| Method | Route | Description |
| --- | --- | --- |
| `POST` | `/api/auth/login` | Sign in with `{"username", "password"}` and set the session cookie. |
| `POST` | `/api/auth/logout` | Remove the session and clear the cookie (`204 No Content`). |
| `GET` | `/api/auth/session` | Return the signed-in `{"username", "displayName"}`. |
| `GET` | `/api/todos` | List the current user's todos as `{"todos": [...]}`. |
| `POST` | `/api/todos` | Create a todo from `{"title", "description", "completed"}`. |
| `PUT` | `/api/todos/{id}` | Replace a todo's title, description, and completed state. |
| `PATCH` | `/api/todos/{id}` | Update `completed` from `{"completed": bool}`. |
| `DELETE` | `/api/todos/{id}` | Delete a todo (`204 No Content`). |

Titles are trimmed and limited to 120 characters; descriptions are trimmed and
limited to 1000 characters. Malformed JSON and missing required fields return
`400`, and unknown todos or todos owned by another user return `404`.

## Example requests

Login and keep the session cookie in `cookies.txt`:

```bash
curl -i -c cookies.txt -H 'Content-Type: application/json' \
    -d '{"username":"alice","password":"password123"}' \
    http://127.0.0.1:8080/api/auth/login
```

List todos:

```bash
curl -b cookies.txt http://127.0.0.1:8080/api/todos
```

Create, toggle, and delete a todo:

```bash
curl -b cookies.txt -H 'Content-Type: application/json' \
    -d '{"title":"Try the API","description":"Created with curl"}' \
    http://127.0.0.1:8080/api/todos

curl -b cookies.txt -X PATCH -H 'Content-Type: application/json' \
    -d '{"completed":true}' http://127.0.0.1:8080/api/todos/todo-1

curl -b cookies.txt -X DELETE http://127.0.0.1:8080/api/todos/todo-1
```
