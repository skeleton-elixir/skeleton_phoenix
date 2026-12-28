[English](testing.md) | [Português (Brasil)](testing.pt-BR.md)

# Testando controllers com skeleton_phoenix

Teste os dois lados de cada action protegida: quem passa e quem é barrado (status
**e** ausência do efeito). O exemplo chama as actions da seção 4 do `SKILL.pt-BR.md`
direto, sem router:

```elixir
defmodule MyAppWeb.ProfileControllerTest do
  use ExUnit.Case, async: true

  import Plug.Conn

  alias MyAppWeb.ProfileController

  defp conn_anonima, do: Plug.Test.conn(:get, "/")

  defp conn_autenticada do
    put_private(conn_anonima(), :current_user, %{id: 1, admin: false})
  end

  test "show/2 barra quem não está autenticado" do
    conn = ProfileController.show(conn_anonima(), %{})

    assert conn.halted
    assert conn.status == 403
    assert conn.state == :sent
  end

  test "show/2 responde para quem está autenticado" do
    conn = ProfileController.show(conn_autenticada(), %{})

    refute conn.halted
    assert conn.status == 200
  end

  test "new/2 barra quem já está autenticado" do
    conn = ProfileController.new(conn_autenticada(), %{})

    assert conn.halted
    assert conn.status == 401
  end
end
```

Com `ConnCase` (passando pelo router), autentique do mesmo jeito que o usuário
real, por exemplo gravando a sessão com `Plug.Test.init_test_session/2`. Um
`put_private(conn, :current_user, user)` feito no teste é sobrescrito se o plug de
autenticação estiver no pipeline.

Para testar só a regra de `is_authenticated/1`, chame o seu módulo diretamente:

```elixir
assert MyAppWeb.SkeletonController.is_authenticated(conn)
```
