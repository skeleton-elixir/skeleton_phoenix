[English](README.md) | [Português (Brasil)](README.pt-BR.md)

# Skeleton Phoenix

O Skeleton Phoenix é um facilitador para criação de controllers na sua aplicação, permitindo que as actions fiquem enxutas e autoexplicativas.

Ele oferece três funções encadeáveis sobre o `Plug.Conn`:

| Função | O que faz |
| --- | --- |
| `ensure_authenticated/1` | Interrompe com status `403` se **não** houver autenticação |
| `ensure_not_authenticated/1` | Interrompe com status `401` se **houver** autenticação |
| `resolve/2` | Executa o callback, ou chama `fallback/1` se a `conn` foi interrompida |

## Instalação

Pelo Hex:

```elixir
# mix.exs
def deps do
  [
    {:skeleton_phoenix, "~> 2.0"}
  ]
end
```

Ou direto da branch padrão do repositório:

```elixir
{:skeleton_phoenix, github: "skeleton-elixir/skeleton_phoenix"}
```

## Configuração

Crie um módulo que implemente o behaviour `Skeleton.Phoenix.Controller`:

```elixir
# lib/app_web/skeleton_controller.ex
defmodule AppWeb.SkeletonController do
  @behaviour Skeleton.Phoenix.Controller

  defmacro __using__(_) do
    quote do
      use Skeleton.Phoenix.Controller, controller: AppWeb.SkeletonController
    end
  end

  # Qualquer valor diferente de false e nil conta como autenticado.
  @impl Skeleton.Phoenix.Controller
  def is_authenticated(conn), do: conn.private[:current_user]

  # Chamado por resolve/2 quando a conn foi interrompida.
  @impl Skeleton.Phoenix.Controller
  def fallback(conn) do
    Plug.Conn.send_resp(conn, conn.status, "")
  end
end
```

A biblioteca não autentica ninguém: neste exemplo, um plug da sua aplicação precisa gravar o usuário na `conn` antes, com `Plug.Conn.put_private(conn, :current_user, user)`.

Depois, inclua o módulo na definição de controller da aplicação:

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

## Criando os controllers

```elixir
# lib/app_web/controllers/user_controller.ex
defmodule AppWeb.UserController do
  use AppWeb, :controller

  # Apenas para visitantes
  def new(conn, _params) do
    conn
    |> ensure_not_authenticated()
    |> resolve(fn conn ->
      render(conn, :new)
    end)
  end

  # Apenas para usuários autenticados
  def update(conn, params) do
    conn
    |> ensure_authenticated()
    |> resolve(fn conn ->
      json(conn, params)
    end)
  end
end
```

> **Atenção:** as funções `ensure_*` apenas marcam a `conn` como interrompida. Coloque sempre a lógica protegida dentro de `resolve/2`, pois o código fora dele é executado mesmo quando a verificação falha. E envie uma resposta no `fallback/1`: devolver a `conn` sem resposta gera `Plug.Conn.NotSentError`.

A biblioteca trata apenas de autenticação. Regras de autorização (permissões) ficam por conta da aplicação.

## Skill para o Claude

A biblioteca traz uma [skill](https://github.com/skeleton-elixir/skeleton_phoenix/blob/master/skills/skeleton-phoenix-lib/SKILL.pt-BR.md) que ensina o Claude a instalar, configurar, usar e testar o Skeleton Phoenix. Para ativá-la na sua aplicação, rode na raiz do projeto, depois de `mix deps.get`:

```sh
mkdir -p .claude/skills

# link simbólico: acompanha as atualizações da dependência
ln -s ../../deps/skeleton_phoenix/skills/skeleton-phoenix-lib .claude/skills/skeleton-phoenix-lib

# ou cópia
cp -R deps/skeleton_phoenix/skills/skeleton-phoenix-lib .claude/skills/
```

A pasta `skills` existe na dependência instalada pelo GitHub. A versão 2.0.1 do Hex ainda não a inclui.

## Desenvolvimento

```sh
mix deps.get
mix test
mix docs
```

As versões de Elixir e Erlang usadas no desenvolvimento estão no `.tool-versions`.

## Licença

MIT. Veja o arquivo [LICENSE](LICENSE).
