---
name: skeleton-phoenix-lib
description: >-
  How to install, configure, use and test the skeleton_phoenix library
  (Skeleton.Phoenix.Controller) in Phoenix controllers. Use when the project has
  :skeleton_phoenix in its dependencies or the code mentions
  Skeleton.Phoenix.Controller, ensure_authenticated, ensure_not_authenticated,
  resolve/2, is_authenticated/1 or fallback/1 in controllers; when the user asks
  to install skeleton phoenix, protect an action with authentication or debug
  401/403 responses, Plug.Conn.NotSentError or AlreadySentError in those
  controllers. Not for LiveView (skeleton_phoenix_live_view).
---

[English](SKILL.md) | [Português (Brasil)](SKILL.pt-BR.md)

# skeleton_phoenix

The library has a single module, `Skeleton.Phoenix.Controller`, which adds three
chainable functions over `Plug.Conn` to a controller, to require (or forbid)
authentication.

It does **not** authenticate users, read sessions or tokens, do role or resource
authorization, or send responses, and it has no configuration in `config/`.

## 1. Installation

```elixir
# mix.exs
defp deps do
  [
    # default branch of the repository
    {:skeleton_phoenix, github: "skeleton-elixir/skeleton_phoenix"}
    # or the Hex version: {:skeleton_phoenix, "~> 2.0"}
  ]
end
```

```sh
mix deps.get
```

Declared requirements: `elixir: "~> 1.8"` and `plug_cowboy: "~> 2.0"`. Phoenix is
not a dependency of the library; it comes from your application.

## 2. Configuration

### 2.1. Application module

Create a module that implements both callbacks and injects the functions:

```elixir
# lib/my_app_web/skeleton_controller.ex
defmodule MyAppWeb.SkeletonController do
  @behaviour Skeleton.Phoenix.Controller

  defmacro __using__(_) do
    quote do
      use Skeleton.Phoenix.Controller, controller: MyAppWeb.SkeletonController
    end
  end

  @impl Skeleton.Phoenix.Controller
  def is_authenticated(conn), do: conn.private[:current_user]

  @impl Skeleton.Phoenix.Controller
  def fallback(%Plug.Conn{state: :sent} = conn), do: conn

  def fallback(conn) do
    Plug.Conn.send_resp(conn, conn.status || 403, "")
  end
end
```

### 2.2. Store the user in the conn

The library only asks `is_authenticated/1`. Filling in that information is the
application's job, usually with a plug in the router:

```elixir
# lib/my_app_web/plugs/fetch_current_user.ex
defmodule MyAppWeb.Plugs.FetchCurrentUser do
  @behaviour Plug

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    # MyApp.Accounts is an example: use your application's user lookup.
    user_id = Plug.Conn.get_session(conn, :user_id)
    user = user_id && MyApp.Accounts.get_user(user_id)
    Plug.Conn.put_private(conn, :current_user, user)
  end
end
```

```elixir
# in the router, after :fetch_session
plug MyAppWeb.Plugs.FetchCurrentUser
```

If the application already uses `conn.assigns.current_user`, just implement
`def is_authenticated(conn), do: conn.assigns[:current_user]`.

### 2.3. Include it in the controllers

```elixir
# lib/my_app_web.ex
def controller do
  quote do
    use Phoenix.Controller, formats: [:html, :json]
    use MyAppWeb.SkeletonController
    # ... whatever else the application already has
  end
end
```

To apply it to a single controller, put `use MyAppWeb.SkeletonController`
directly in it.

## 3. Full API

### Macro

`use Skeleton.Phoenix.Controller, controller: MyModule`

* `:controller` is required. Without it, compilation fails with
  `Controller required`.
* In the module that calls `use`, it defines the `@controller` attribute and the
  three functions below. They are public (`def`).

### Callbacks (implemented by the application)

| Callback | Contract |
| --- | --- |
| `is_authenticated(conn)` | `false` and `nil` mean not authenticated; any other value means authenticated. |
| `fallback(conn)` | Receives the halted `conn` and must return a `Plug.Conn`, usually with the response already sent. |

### Injected functions

| Function | `conn` already halted | Authenticated | Not authenticated |
| --- | --- | --- | --- |
| `ensure_authenticated(conn)` | returns it unchanged | returns it unchanged | status `403` + `halt` |
| `ensure_not_authenticated(conn)` | returns it unchanged | status `401` + `halt` | returns it unchanged |

| Function | halted `conn` | normal `conn` |
| --- | --- | --- |
| `resolve(conn, callback)` | `fallback(conn)`; the callback does not run | returns `callback.(conn)` |

`resolve/2` returns exactly what the callback or `fallback/1` returns.

### Public module functions

Used internally by the injected functions. There is rarely a reason to call them
directly.

| Function | Effect |
| --- | --- |
| `do_ensure_authenticated(module, conn)` | returns `conn` if `module.is_authenticated(conn)`; otherwise `forbidden(conn)` |
| `do_ensure_not_authenticated(module, conn)` | returns `unauthorized(conn)` if authenticated; otherwise `conn` |
| `unauthorized(conn)` | status `401` + `halt` |
| `forbidden(conn)` | status `403` + `halt` |

The `do_*` functions do not check `halted`: that protection exists only in the
injected ones.

## 4. Using it in controllers

```elixir
# lib/my_app_web/controllers/profile_controller.ex
defmodule MyAppWeb.ProfileController do
  use MyAppWeb, :controller

  # Authenticated users only
  def show(conn, _params) do
    conn
    |> ensure_authenticated()
    |> resolve(fn conn ->
      json(conn, %{id: conn.private.current_user.id})
    end)
  end

  # Guests only
  def new(conn, _params) do
    conn
    |> ensure_not_authenticated()
    |> resolve(fn conn ->
      json(conn, %{form: "sign_up"})
    end)
  end
end
```

### Your own rules (permissions, resource owners)

The library **has no integration with `skeleton_permission`** or any other
authorization library. The extension point is the `conn` itself: any function of
yours that halts the `conn` makes `resolve/2` call `fallback/1`.

```elixir
defmodule MyAppWeb.ReportController do
  use MyAppWeb, :controller

  def index(conn, _params) do
    conn
    |> ensure_authenticated()
    |> ensure_admin()
    |> resolve(fn conn ->
      json(conn, %{reports: []})
    end)
  end

  # Preserve an earlier failure, as the library functions do.
  defp ensure_admin(%{halted: true} = conn), do: conn

  defp ensure_admin(conn) do
    # Your rule, or the call to your permission library, goes here.
    if conn.private.current_user.admin do
      conn
    else
      conn |> put_status(:forbidden) |> halt()
    end
  end
end
```

Always set the status before `halt`: `fallback/1` usually depends on it.

### `fallback/1` with JSON or a redirect

```elixir
# API: json/2 keeps the status already set (401 or 403)
def fallback(conn), do: Phoenix.Controller.json(conn, %{error: "access denied"})
```

```elixir
# HTML: redirect/2 also keeps the status, so it has to be changed to 302.
# Without this the response goes out as 403 with Location, and the browser does not redirect.
def fallback(conn) do
  conn
  |> Plug.Conn.put_status(302)
  |> Phoenix.Controller.redirect(to: "/login")
end
```

There is only one `fallback/1` per module. For API and HTML, create two modules
(each with its own `__using__`) or decide inside `fallback/1` based on the request
format. Note that it is called for `401` (guest required) and for `403`
(authentication required): handle both if the destination differs.

### Returning errors to Phoenix's `action_fallback`

Since `resolve/2` returns the callback's return value, an `{:error, reason}`
leaves the action and is handled by `action_fallback` as usual. Do not confuse it
with the library's `fallback/1`, which only handles a halted `conn`.

## 5. Common errors

| Symptom | Cause | Fix |
| --- | --- | --- |
| `Controller required` at compile time | `use Skeleton.Phoenix.Controller` without `:controller` | use your module (section 2.1) |
| Protected code runs for anonymous users | logic outside `resolve/2`: `ensure_*` only marks the `conn` | move the logic into the callback |
| `Plug.Conn.NotSentError` | `fallback/1` returns the `conn` without sending a response | send a response in `fallback/1` |
| `Plug.Conn.AlreadySentError` in `fallback/1` | one of your steps already responded and then called `halt` | add the `state: :sent` clause |
| `Plug.Conn.AlreadySentError` in `ensure_*` | the response was sent before the check | check before responding |
| Redirect does not happen | `redirect/2` kept status `403` | `put_status(302)` first |
| Everyone shows up as anonymous | nothing filled in what `is_authenticated/1` reads | check the plug and the key used |
| `undefined function ensure_authenticated/1` | the `use` of your module is missing | section 2.3 |

## 6. Limitations

* The statuses are fixed: `403` when authentication is missing (the usual in HTTP
  would be `401`) and `401` when already authenticated.
* Authentication only; there are no roles, permissions or resources.
* `fallback/1` does not receive the reason for the halt, only the `conn`.
* `resolve/2` is only useful for halts that happen **inside** the action: if an
  earlier plug already halted the `conn`, Phoenix does not even call the action.
* The names `ensure_authenticated`, `ensure_not_authenticated` and `resolve` are
  taken in the controller.
* Does not cover LiveView or sockets.

## 7. Tests

See [references/testing.md](references/testing.md).
