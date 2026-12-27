defmodule Skeleton.Phoenix.Controller do
  @moduledoc """
  Autenticação encadeável para controllers Phoenix (ou qualquer código que
  trabalhe com `Plug.Conn`).

  A biblioteca trabalha em duas camadas:

  1. um módulo da **sua aplicação** implementa o behaviour deste módulo,
     respondendo quem está autenticado (`c:is_authenticated/1`) e o que fazer
     quando a requisição é barrada (`c:fallback/1`);
  2. cada controller faz `use` desse módulo e passa a ter as funções
     `ensure_authenticated/1`, `ensure_not_authenticated/1` e `resolve/2`.

  ## Configuração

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

  A opção `:controller` é obrigatória: sem ela, a compilação falha com
  `"Controller required"`.

  ## Uso no controller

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

  ## Funções injetadas pelo `use`

    * `ensure_authenticated(conn)` - mantém a `conn` se houver autenticação;
      caso contrário, define o status `403` e interrompe (`halt`) a `conn`.
    * `ensure_not_authenticated(conn)` - mantém a `conn` se **não** houver
      autenticação; caso contrário, define o status `401` e interrompe a `conn`.
    * `resolve(conn, callback)` - executa `callback.(conn)` se a `conn` não foi
      interrompida; caso contrário, chama `c:fallback/1`.

  As duas funções `ensure_*` devolvem sem alterações uma `conn` que já esteja
  interrompida, então podem ser encadeadas: vale o resultado da primeira falha.

  ## Atenção

  As funções `ensure_*` apenas marcam a `conn` como interrompida e definem o
  status; elas não enviam resposta nem impedem o código seguinte de executar.
  Coloque sempre a lógica protegida **dentro** de `resolve/2`, e envie a
  resposta em `c:fallback/1`.
  """

  import Plug.Conn

  @doc """
  Informa se a requisição está autenticada.

  Qualquer valor diferente de `false` e `nil` é considerado autenticado, então é
  possível devolver o próprio usuário:

      def is_authenticated(conn), do: conn.private[:current_user]

  É chamado por `ensure_authenticated/1` e `ensure_not_authenticated/1`.
  """
  @callback is_authenticated(Plug.Conn.t()) :: as_boolean(term())

  @doc """
  Trata uma requisição interrompida.

  É chamado por `resolve/2` quando a `conn` está com `halted: true`, seja por
  uma função `ensure_*` ou por qualquer outro motivo. Como o retorno passa a ser
  o retorno da action, o normal é enviar a resposta aqui:

      def fallback(conn), do: Plug.Conn.send_resp(conn, conn.status, "")

  O exemplo acima supõe que o status já foi definido, como fazem as funções
  `ensure_*`.
  """
  @callback fallback(Plug.Conn.t()) :: Plug.Conn.t()

  @doc """
  Injeta `ensure_authenticated/1`, `ensure_not_authenticated/1` e `resolve/2` no
  módulo que faz o `use`.

  ## Opções

    * `:controller` - (obrigatória) módulo que implementa os callbacks deste
      behaviour.
  """
  defmacro __using__(opts) do
    alias Skeleton.Phoenix.Controller

    quote do
      # Módulo da aplicação que implementa os callbacks do behaviour.
      @controller unquote(opts[:controller]) || raise("Controller required")

      # A primeira cláusula preserva uma falha anterior: uma conn já interrompida
      # passa direto, sem consultar `is_authenticated/1` nem trocar o status.
      def ensure_authenticated(%{halted: true} = conn), do: conn
      def ensure_authenticated(conn), do: Controller.do_ensure_authenticated(@controller, conn)

      def ensure_not_authenticated(%{halted: true} = conn), do: conn

      def ensure_not_authenticated(conn),
        do: Controller.do_ensure_not_authenticated(@controller, conn)

      # Só executa o callback se nenhuma verificação interrompeu a conn.
      def resolve(%{halted: true} = conn, _), do: @controller.fallback(conn)
      def resolve(conn, callback), do: callback.(conn)
    end
  end

  # Do ensure authenticated

  @doc """
  Implementação de `ensure_authenticated/1`.

  Devolve a própria `conn` quando `controller.is_authenticated(conn)` é
  verdadeiro; caso contrário, o resultado de `forbidden/1`.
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
  Implementação de `ensure_not_authenticated/1`.

  Devolve o resultado de `unauthorized/1` quando
  `controller.is_authenticated(conn)` é verdadeiro; caso contrário, a própria
  `conn`.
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
  Define o status `401 Unauthorized` e interrompe a `conn`, sem enviar resposta.

      iex> conn = Skeleton.Phoenix.Controller.unauthorized(%Plug.Conn{})
      iex> {conn.status, conn.halted}
      {401, true}
  """
  @spec unauthorized(Plug.Conn.t()) :: Plug.Conn.t()
  def unauthorized(conn) do
    conn |> put_status(:unauthorized) |> halt()
  end

  @doc """
  Define o status `403 Forbidden` e interrompe a `conn`, sem enviar resposta.

      iex> conn = Skeleton.Phoenix.Controller.forbidden(%Plug.Conn{})
      iex> {conn.status, conn.halted}
      {403, true}
  """
  @spec forbidden(Plug.Conn.t()) :: Plug.Conn.t()
  def forbidden(conn) do
    conn |> put_status(:forbidden) |> halt()
  end
end
