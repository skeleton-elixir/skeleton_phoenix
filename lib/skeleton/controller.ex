defmodule Skeleton.Phoenix.Controller do
  @moduledoc """
  Chainable authentication for Phoenix controllers (or any code that works with
  `Plug.Conn`).

  The library works in two layers:

  1. a module in **your application** implements the behaviour of this module,
     answering who is authenticated (`c:is_authenticated/1`) and what to do when
     the request is blocked (`c:fallback/1`);
  2. each controller calls `use` on that module and gets the functions
     `ensure_authenticated/1`, `ensure_not_authenticated/1` and `resolve/2`.

  ## Configuration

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
        def fallback(conn) do
          Plug.Conn.send_resp(conn, conn.status, "")
        end
      end

  The `:controller` option is required: without it, compilation fails with
  `"Controller required"`.

  ## Usage in a controller

      defmodule MyAppWeb.UserController do
        use Phoenix.Controller, formats: [:json]
        use MyAppWeb.SkeletonController

        def update(conn, params) do
          conn
          |> ensure_authenticated()
          |> resolve(fn conn ->
            json(conn, params)
          end)
        end
      end

  ## Functions injected by `use`

    * `ensure_authenticated(conn)` - keeps the `conn` if there is authentication;
      otherwise sets status `403` and halts the `conn`.
    * `ensure_not_authenticated(conn)` - keeps the `conn` if there is **no**
      authentication; otherwise sets status `401` and halts the `conn`.
    * `resolve(conn, callback)` - runs `callback.(conn)` if the `conn` was not
      halted; otherwise calls `c:fallback/1`.

  Both `ensure_*` functions return an already halted `conn` unchanged, so they can
  be chained: the result of the first failure wins.

  ## Warning

  The `ensure_*` functions only mark the `conn` as halted and set the status; they
  do not send a response or stop the code that follows from running. Always put the
  protected logic **inside** `resolve/2`, and send the response in `c:fallback/1`.
  """

  import Plug.Conn

  @doc """
  Tells whether the request is authenticated.

  Any value other than `false` and `nil` is considered authenticated, so you can
  return the user itself:

      def is_authenticated(conn), do: conn.private[:current_user]

  Called by `ensure_authenticated/1` and `ensure_not_authenticated/1`.
  """
  @callback is_authenticated(Plug.Conn.t()) :: as_boolean(term())

  @doc """
  Handles a halted request.

  Called by `resolve/2` when the `conn` has `halted: true`, whether because of an
  `ensure_*` function or for any other reason. Since its return value becomes the
  action's return value, you normally send the response here:

      def fallback(conn), do: Plug.Conn.send_resp(conn, conn.status, "")

  The example above assumes the status has already been set, as the `ensure_*`
  functions do.
  """
  @callback fallback(Plug.Conn.t()) :: Plug.Conn.t()

  @doc """
  Injects `ensure_authenticated/1`, `ensure_not_authenticated/1` and `resolve/2`
  into the module that calls `use`.

  ## Options

    * `:controller` - (required) module that implements the callbacks of this
      behaviour.
  """
  defmacro __using__(opts) do
    alias Skeleton.Phoenix.Controller

    quote do
      # Application module that implements the behaviour callbacks.
      @controller unquote(opts[:controller]) || raise("Controller required")

      # The first clause preserves an earlier failure: an already halted conn passes
      # straight through, without calling `is_authenticated/1` or changing the status.
      def ensure_authenticated(%{halted: true} = conn), do: conn
      def ensure_authenticated(conn), do: Controller.do_ensure_authenticated(@controller, conn)

      def ensure_not_authenticated(%{halted: true} = conn), do: conn

      def ensure_not_authenticated(conn),
        do: Controller.do_ensure_not_authenticated(@controller, conn)

      # Only runs the callback if no check halted the conn.
      def resolve(%{halted: true} = conn, _), do: @controller.fallback(conn)
      def resolve(conn, callback), do: callback.(conn)
    end
  end

  # Do ensure authenticated

  @doc """
  Implementation of `ensure_authenticated/1`.

  Returns the `conn` itself when `controller.is_authenticated(conn)` is truthy;
  otherwise, the result of `forbidden/1`.
  """
  @spec do_ensure_authenticated(module(), Plug.Conn.t()) :: Plug.Conn.t()
  def do_ensure_authenticated(controller, conn) do
    if controller.is_authenticated(conn) do
      conn
    else
      forbidden(conn)
    end
  end

  # Do ensure not authenticated

  @doc """
  Implementation of `ensure_not_authenticated/1`.

  Returns the result of `unauthorized/1` when `controller.is_authenticated(conn)`
  is truthy; otherwise, the `conn` itself.
  """
  @spec do_ensure_not_authenticated(module(), Plug.Conn.t()) :: Plug.Conn.t()
  def do_ensure_not_authenticated(controller, conn) do
    if controller.is_authenticated(conn) do
      unauthorized(conn)
    else
      conn
    end
  end

  # Return unauthorized

  @doc """
  Sets status `401 Unauthorized` and halts the `conn`, without sending a response.

      iex> conn = Skeleton.Phoenix.Controller.unauthorized(%Plug.Conn{})
      iex> {conn.status, conn.halted}
      {401, true}
  """
  @spec unauthorized(Plug.Conn.t()) :: Plug.Conn.t()
  def unauthorized(conn) do
    conn |> put_status(:unauthorized) |> halt()
  end

  @doc """
  Sets status `403 Forbidden` and halts the `conn`, without sending a response.

      iex> conn = Skeleton.Phoenix.Controller.forbidden(%Plug.Conn{})
      iex> {conn.status, conn.halted}
      {403, true}
  """
  @spec forbidden(Plug.Conn.t()) :: Plug.Conn.t()
  def forbidden(conn) do
    conn |> put_status(:forbidden) |> halt()
  end
end
