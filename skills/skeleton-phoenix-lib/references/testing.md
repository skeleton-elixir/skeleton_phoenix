[English](testing.md) | [Português (Brasil)](testing.pt-BR.md)

# Testing controllers with skeleton_phoenix

Test both sides of every protected action: who gets through and who is blocked
(status **and** absence of the effect). The example calls the actions from section
4 of `SKILL.md` directly, without the router:

```elixir
defmodule MyAppWeb.ProfileControllerTest do
  use ExUnit.Case, async: true

  import Plug.Conn

  alias MyAppWeb.ProfileController

  defp anonymous_conn, do: Plug.Test.conn(:get, "/")

  defp authenticated_conn do
    put_private(anonymous_conn(), :current_user, %{id: 1, admin: false})
  end

  test "show/2 blocks requests that are not authenticated" do
    conn = ProfileController.show(anonymous_conn(), %{})

    assert conn.halted
    assert conn.status == 403
    assert conn.state == :sent
  end

  test "show/2 responds to authenticated requests" do
    conn = ProfileController.show(authenticated_conn(), %{})

    refute conn.halted
    assert conn.status == 200
  end

  test "new/2 blocks requests that are already authenticated" do
    conn = ProfileController.new(authenticated_conn(), %{})

    assert conn.halted
    assert conn.status == 401
  end
end
```

With `ConnCase` (going through the router), authenticate the same way a real user
does, for example by writing the session with `Plug.Test.init_test_session/2`. A
`put_private(conn, :current_user, user)` done in the test is overwritten if the
authentication plug is in the pipeline.

To test only the `is_authenticated/1` rule, call your module directly:

```elixir
assert MyAppWeb.SkeletonController.is_authenticated(conn)
```
