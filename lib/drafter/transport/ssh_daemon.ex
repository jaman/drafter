defmodule Drafter.Transport.SSH.Daemon do
  @moduledoc """
  The calls `Drafter.Server.start_ssh/2` and `Drafter.Server.stop_ssh/2` make on the
  module that runs an SSH daemon, chosen by `start_ssh/2`'s `:daemon` option.

  `:ssh` has all four functions and is the default. Another module serves the same
  daemon options in its own way, such as one that runs sessions without listening
  on a port:

      Drafter.Server.start_ssh(MyApp, daemon: MyDaemon)

  `daemon/2` receives the options `:ssh.daemon/2` takes. Among them, `:shell` is a
  function of the username (a charlist) and the peer's `{address, port}` that starts
  the session process and returns its pid; call it in a process whose group leader
  is the client's terminal, as `:ssh` does. `:ifaddr`, `:inet` and `:ipv6_v6only`
  say which addresses to listen on, and `:pwdfun` or `:user_passwords` how to check
  a password.
  """

  @typedoc "A started daemon."
  @type daemon :: pid()

  @doc "Start a daemon listening on `port` with `:ssh.daemon/2`'s `options`."
  @callback daemon(port :: :inet.port_number(), options :: keyword()) ::
              {:ok, daemon()} | {:error, term()}

  @doc """
  The `keys` of what `daemon` listens on, as `:ssh.daemon_info/2` gives them: `[port:
  port]` for `[:port]` while it listens, and `[]` once its listener has stopped or it
  has ended.
  """
  @callback daemon_info(daemon(), keys :: [atom()]) :: keyword()

  @doc """
  Stop `daemon` listening, leaving its connected sessions running. A daemon whose
  listener has stopped ends by itself when its last connection ends.
  """
  @callback stop_listener(daemon()) :: :ok

  @doc """
  Stop `daemon` and every connection it has. Exits, as `:ssh.stop_daemon/1` does,
  when `daemon` has already ended.
  """
  @callback stop_daemon(daemon()) :: :ok
end
