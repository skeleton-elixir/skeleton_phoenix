---
name: skeleton-phoenix-lib
description: >-
  Como instalar, configurar, usar e testar a biblioteca skeleton_phoenix
  (Skeleton.Phoenix.Controller) em controllers Phoenix. Use quando o projeto
  tiver :skeleton_phoenix nas dependências ou o código citar
  Skeleton.Phoenix.Controller, ensure_authenticated, ensure_not_authenticated,
  resolve/2, is_authenticated/1 ou fallback/1 em controllers; quando o usuário
  pedir para instalar o skeleton phoenix, proteger uma action por autenticação
  ou depurar respostas 401/403, Plug.Conn.NotSentError ou AlreadySentError
  nesses controllers. Não serve para LiveView (skeleton_phoenix_live_view).
---

[English](SKILL.md) | [Português (Brasil)](SKILL.pt-BR.md)

# skeleton_phoenix

A biblioteca tem um único módulo, `Skeleton.Phoenix.Controller`, que adiciona a um
controller três funções encadeáveis sobre `Plug.Conn` para exigir (ou proibir)
autenticação.

Ela **não** autentica usuários, não lê sessão nem token, não faz autorização por
papel ou recurso, não envia respostas e não tem configuração em `config/`.

## 1. Instalação

```elixir
# mix.exs
defp deps do
  [
    # branch padrão do repositório
    {:skeleton_phoenix, github: "skeleton-elixir/skeleton_phoenix"}
    # ou a versão do Hex: {:skeleton_phoenix, "~> 2.0"}
  ]
end
```

```sh
mix deps.get
```

Restrições declaradas: `elixir: "~> 1.8"` e `plug_cowboy: "~> 2.0"`. O Phoenix não
é dependência da biblioteca; ele vem da sua aplicação.

## 2. Configuração

### 2.1. Módulo da aplicação

Crie um módulo que implemente os dois callbacks e que injete as funções:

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

### 2.2. Gravar o usuário na conn

A biblioteca só pergunta `is_authenticated/1`. Quem preenche a informação é a
aplicação, normalmente com um plug no router:

```elixir
# lib/my_app_web/plugs/fetch_current_user.ex
defmodule MyAppWeb.Plugs.FetchCurrentUser do
  @behaviour Plug

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    # MyApp.Accounts é um exemplo: use a busca de usuário da sua aplicação.
    user_id = Plug.Conn.get_session(conn, :user_id)
    user = user_id && MyApp.Accounts.get_user(user_id)
    Plug.Conn.put_private(conn, :current_user, user)
  end
end
```

```elixir
# no router, depois de :fetch_session
plug MyAppWeb.Plugs.FetchCurrentUser
```

Se a aplicação já usa `conn.assigns.current_user`, basta implementar
`def is_authenticated(conn), do: conn.assigns[:current_user]`.

### 2.3. Incluir nos controllers

```elixir
# lib/my_app_web.ex
def controller do
  quote do
    use Phoenix.Controller, formats: [:html, :json]
    use MyAppWeb.SkeletonController
    # ... o restante que a aplicação já tem
  end
end
```

Para aplicar em apenas um controller, coloque `use MyAppWeb.SkeletonController`
direto nele.

## 3. API completa

### Macro

`use Skeleton.Phoenix.Controller, controller: Modulo`

* `:controller` é obrigatória. Sem ela a compilação falha com
  `Controller required`.
* Define, no módulo que faz o `use`, o atributo `@controller` e as três funções
  abaixo. Elas são públicas (`def`).

### Callbacks (implementados pela aplicação)

| Callback | Contrato |
| --- | --- |
| `is_authenticated(conn)` | `false` e `nil` significam não autenticado; qualquer outro valor, autenticado. |
| `fallback(conn)` | Recebe a `conn` interrompida e deve devolver uma `Plug.Conn`, normalmente já com a resposta enviada. |

### Funções injetadas

| Função | `conn` já interrompida | Autenticado | Não autenticado |
| --- | --- | --- | --- |
| `ensure_authenticated(conn)` | devolve sem mudar | devolve sem mudar | status `403` + `halt` |
| `ensure_not_authenticated(conn)` | devolve sem mudar | status `401` + `halt` | devolve sem mudar |

| Função | `conn` interrompida | `conn` normal |
| --- | --- | --- |
| `resolve(conn, callback)` | `fallback(conn)`; o callback não roda | devolve `callback.(conn)` |

`resolve/2` devolve exatamente o que o callback ou o `fallback/1` devolverem.

### Funções públicas do módulo

Usadas por dentro das funções injetadas. Raramente há motivo para chamá-las direto.

| Função | Efeito |
| --- | --- |
| `do_ensure_authenticated(modulo, conn)` | devolve `conn` se `modulo.is_authenticated(conn)`; senão `forbidden(conn)` |
| `do_ensure_not_authenticated(modulo, conn)` | devolve `unauthorized(conn)` se autenticado; senão `conn` |
| `unauthorized(conn)` | status `401` + `halt` |
| `forbidden(conn)` | status `403` + `halt` |

As funções `do_*` não verificam `halted`: essa proteção está só nas injetadas.

## 4. Usando nos controllers

```elixir
# lib/my_app_web/controllers/profile_controller.ex
defmodule MyAppWeb.ProfileController do
  use MyAppWeb, :controller

  # Somente autenticados
  def show(conn, _params) do
    conn
    |> ensure_authenticated()
    |> resolve(fn conn ->
      json(conn, %{id: conn.private.current_user.id})
    end)
  end

  # Somente visitantes
  def new(conn, _params) do
    conn
    |> ensure_not_authenticated()
    |> resolve(fn conn ->
      json(conn, %{form: "cadastro"})
    end)
  end
end
```

### Regras próprias (permissões, donos de recurso)

A biblioteca **não tem integração com `skeleton_permission`** nem com outra
biblioteca de autorização. O ponto de extensão é a própria `conn`: qualquer função
sua que interrompa a `conn` faz o `resolve/2` chamar o `fallback/1`.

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

  # Preserve uma falha anterior, como as funções da biblioteca fazem.
  defp ensure_admin(%{halted: true} = conn), do: conn

  defp ensure_admin(conn) do
    # Aqui entra a sua regra, ou a chamada à sua lib de permissão.
    if conn.private.current_user.admin do
      conn
    else
      conn |> put_status(:forbidden) |> halt()
    end
  end
end
```

Sempre defina o status antes do `halt`: o `fallback/1` costuma depender dele.

### `fallback/1` com JSON ou redirecionamento

```elixir
# API: json/2 preserva o status já definido (401 ou 403)
def fallback(conn), do: Phoenix.Controller.json(conn, %{error: "acesso negado"})
```

```elixir
# HTML: redirect/2 também preserva o status, então é preciso trocá-lo para 302.
# Sem isso a resposta sai como 403 com Location, e o navegador não redireciona.
def fallback(conn) do
  conn
  |> Plug.Conn.put_status(302)
  |> Phoenix.Controller.redirect(to: "/login")
end
```

O `fallback/1` é um só por módulo. Para API e HTML, crie dois módulos (cada um com
seu `__using__`) ou decida dentro do `fallback/1` pelo formato da requisição.
Note que ele é chamado para `401` (visitante exigido) e para `403`
(autenticação exigida): trate os dois se o destino for diferente.

### Retornando erros para o `action_fallback` do Phoenix

Como `resolve/2` devolve o retorno do callback, um `{:error, motivo}` sai da
action e é tratado pelo `action_fallback` normalmente. Não confunda com o
`fallback/1` da biblioteca, que só trata `conn` interrompida.

## 5. Erros comuns

| Sintoma | Causa | Correção |
| --- | --- | --- |
| `Controller required` na compilação | `use Skeleton.Phoenix.Controller` sem `:controller` | use o seu módulo (seção 2.1) |
| Código protegido executa para anônimos | lógica fora do `resolve/2`: `ensure_*` só marca a `conn` | mova a lógica para dentro do callback |
| `Plug.Conn.NotSentError` | `fallback/1` devolve a `conn` sem enviar resposta | envie resposta no `fallback/1` |
| `Plug.Conn.AlreadySentError` no `fallback/1` | uma etapa sua já respondeu e depois chamou `halt` | tenha a cláusula `state: :sent` |
| `Plug.Conn.AlreadySentError` em `ensure_*` | a resposta foi enviada antes da verificação | verifique antes de responder |
| Redirect não acontece | `redirect/2` manteve o status `403` | `put_status(302)` antes |
| Todos aparecem como anônimos | ninguém preencheu o que `is_authenticated/1` lê | confira o plug e a chave usada |
| `undefined function ensure_authenticated/1` | faltou o `use` do seu módulo | seção 2.3 |

## 6. Limitações

* Os status são fixos: `403` quando falta autenticação (o usual em HTTP seria
  `401`) e `401` quando já há autenticação.
* Só autenticação; não há papéis, permissões nem recursos.
* `fallback/1` não recebe o motivo da interrupção, apenas a `conn`.
* `resolve/2` só é útil para halts que acontecem **dentro** da action: se um plug
  anterior já interrompeu a `conn`, o Phoenix nem chama a action.
* Os nomes `ensure_authenticated`, `ensure_not_authenticated` e `resolve` ficam
  ocupados no controller.
* Não cobre LiveView nem sockets.

## 7. Testes

Veja [references/testing.pt-BR.md](references/testing.pt-BR.md).
