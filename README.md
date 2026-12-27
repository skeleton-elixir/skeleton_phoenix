[English](README.md) | [Português (Brasil)](README.pt-BR.md)

# Skeleton Phoenix

Skeleton Phoenix is a helper for building controllers in your application, keeping actions lean and self-explanatory.

It offers three chainable functions over `Plug.Conn`:

| Function | What it does |
| --- | --- |
| `ensure_authenticated/1` | Halts with status `403` if there is **no** authentication |
| `ensure_not_authenticated/1` | Halts with status `401` if there **is** authentication |
| `resolve/2` | Runs the callback, or calls `fallback/1` if the `conn` was halted |

## Installation

From Hex:

```elixir
# mix.exs
def deps do
  [
    {:skeleton_phoenix, "~> 2.0"}
  ]
end
```

Or straight from the repository's default branch:

```elixir
{:skeleton_phoenix, github: "skeleton-elixir/skeleton_phoenix"}
```

## Configuration

Create a module that implements the `Skeleton.Phoenix.Controller` behaviour:

```elixir
# lib/app_web/skeleton_controller.ex
defmodule AppWeb.SkeletonController do
  @behaviour Skeleton.Phoenix.Controller

  defmacro __using__(_) do
    quote do
      use Skeleton.Phoenix.Controller, controller: AppWeb.SkeletonController
    end
  end

  # Any value other than false and nil counts as authenticated.
  @impl Skeleton.Phoenix.Controller
  def is_authenticated(conn), do: conn.private[:current_user]

  # Called by resolve/2 when the conn was halted.
  @impl Skeleton.Phoenix.Controller
  def fallback(conn) do
    Plug.Conn.send_resp(conn, conn.status, "")
  end
end
```

The library does not authenticate anyone: in this example, a plug in your application has to store the user in the `conn` beforehand, with `Plug.Conn.put_private(conn, :current_user, user)`.

Then include the module in your application's controller definition:

```elixir
# lib/app_web.ex
def controller do
  quote do
    use Phoenix.Controller, formats: [:html, :json]
    use AppWeb.SkeletonController
    # ...
  end
end
```

## Writing controllers

```elixir
# lib/app_web/controllers/user_controller.ex
defmodule AppWeb.UserController do
  use AppWeb, :controller

  # Guests only
  def new(conn, _params) do
    conn
    |> ensure_not_authenticated()
    |> resolve(fn conn ->
      render(conn, :new)
    end)
  end

  # Authenticated users only
  def update(conn, params) do
    conn
    |> ensure_authenticated()
    |> resolve(fn conn ->
      json(conn, params)
    end)
  end
end
```

> **Warning:** the `ensure_*` functions only mark the `conn` as halted. Always put the protected logic inside `resolve/2`, because code outside it runs even when the check fails. And send a response in `fallback/1`: returning the `conn` without a response raises `Plug.Conn.NotSentError`.

The library only deals with authentication. Authorization rules (permissions) are up to the application.

## Claude skill

The library ships a [skill](https://github.com/skeleton-elixir/skeleton_phoenix/blob/master/skills/skeleton-phoenix-lib/SKILL.md) that teaches Claude to install, configure, use and test Skeleton Phoenix. To enable it in your application, run this at the project root, after `mix deps.get`:

```sh
mkdir -p .claude/skills

# symbolic link: follows dependency updates
ln -s ../../deps/skeleton_phoenix/skills/skeleton-phoenix-lib .claude/skills/skeleton-phoenix-lib

# or a copy
cp -R deps/skeleton_phoenix/skills/skeleton-phoenix-lib .claude/skills/
```

The `skills` folder is present in the dependency installed from GitHub. Version 2.0.1 on Hex does not include it yet.

## Development

```sh
mix deps.get
mix test
mix docs
```

The Elixir and Erlang versions used for development are in `.tool-versions`.

## License

MIT. See the [LICENSE](LICENSE) file.
