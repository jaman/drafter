{:ok, _fakes} = Supervisor.start_link([Drafter.TestSupport.FakeTCP], strategy: :one_for_one)
Application.put_env(:drafter, :clipboard, local: false)

ExUnit.start()
