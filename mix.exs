defmodule Drafter.MixProject do
  use Mix.Project

  @version "0.6.3"
  @source_url "https://github.com/jaman/drafter"

  def project do
    [
      app: :drafter,
      version: @version,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: [:elixir_make | Mix.compilers()],
      make_targets: ["all"],
      make_clean: ["clean"],
      start_permanent: Mix.env() == :prod,
      elixirc_options: [warnings_as_errors: true],
      deps: deps(),
      description: "An Elixir Terminal User Interface framework",
      package: package(),
      source_url: @source_url,
      homepage_url: @source_url,
      plumb: [readme: :exact],
      docs: [
        main: "Drafter",
        source_ref: "v#{@version}",
        source_url_pattern: "#{@source_url}/blob/v#{@version}/%{path}#L%{line}",
        extras: [
          "README.md",
          "CHANGELOG.md",
          "guides/remote_tui.md": [title: "Remote TUI"],
          "guides/prompts.md": [title: "Command-Line Prompts"],
          "guides/writing_widgets.md": [title: "Writing Widgets & Libraries"],
          "guides/large_text.md": [title: "Large Text"],
          "guides/memory.md": [title: "Memory"],
          "guides/performance.md": [title: "Performance"],
          "guides/design_notes.md": [title: "Design Notes"]
        ],
        groups_for_modules: [
          "Remote Servers": [
            Drafter.Server,
            Drafter.Transport.SSH.Daemon,
            Drafter.Transport.TCP,
            Drafter.Transport.GenTCP
          ],
          Core: [
            Drafter,
            Drafter.App,
            Drafter.Widget,
            Drafter.Widget.Trait,
            Drafter.WidgetLibrary,
            Drafter.Screen,
            Drafter.Layout
          ],
          "Command-Line Prompts": [
            Drafter.Prompt,
            Drafter.Prompt.Choice,
            Drafter.Prompt.Completion,
            Drafter.Prompt.Script,
            Drafter.Prompt.Style,
            Drafter.Prompt.Stopped,
            Drafter.Prompt.Component,
            Drafter.Prompt.Frame,
            Drafter.Prompt.Editor,
            Drafter.Prompt.Text,
            Drafter.Prompt.Confirm,
            Drafter.Prompt.Select,
            Drafter.Prompt.Region,
            Drafter.Prompt.Terminal,
            Drafter.Prompt.Terminal.Local,
            Drafter.Prompt.Terminal.Piped,
            Drafter.Prompt.Terminal.Scripted
          ],
          Events: [
            Drafter.Event,
            Drafter.Event.Object
          ],
          Theming: [
            Drafter.Theme,
            Drafter.ThemeManager,
            Drafter.Color,
            Drafter.Style,
            Drafter.SkinManager,
            Drafter.CharacterSet
          ],
          Terminal: [
            Drafter.Clipboard,
            Drafter.CharacterWidth,
            Drafter.Terminal.Probe,
            Drafter.Terminal.Stdin,
            Drafter.Terminal.RawMode,
            Drafter.Pty
          ],
          Sessions: [Drafter.Session.Context, Drafter.CellSession],
          Utilities: [Drafter.Format, Drafter.Validation, Drafter.Text, Drafter.ScrollMath],
          Drawing: [Drafter.Draw.Segment, Drafter.Draw.Strip, Drafter.Draw.Canvas],
          "Display Widgets": [
            Drafter.Widget.Label,
            Drafter.Widget.Markdown,
            Drafter.Widget.CodeView,
            Drafter.Widget.Digits,
            Drafter.Widget.Digits.Font,
            Drafter.Widget.Digits.Figlet,
            Drafter.Widget.ProgressBar,
            Drafter.Widget.LoadingIndicator,
            Drafter.Widget.Sparkline,
            Drafter.Widget.Pretty,
            Drafter.Widget.Log,
            Drafter.Widget.RichLog,
            Drafter.Widget.Rule,
            Drafter.Widget.Placeholder,
            Drafter.Widget.Gauge,
            Drafter.Widget.Meter,
            Drafter.Widget.Breadcrumb
          ],
          "Input Widgets": [
            Drafter.Widget.Button,
            Drafter.Widget.TextInput,
            Drafter.Widget.TextArea,
            Drafter.Widget.Checkbox,
            Drafter.Widget.Switch,
            Drafter.Widget.Slider,
            Drafter.Widget.RadioSet,
            Drafter.Widget.SelectionList,
            Drafter.Widget.MaskedInput,
            Drafter.Widget.OptionList,
            Drafter.Widget.Link,
            Drafter.Widget.Calendar,
            Drafter.Widget.FilePicker
          ],
          "Data Widgets": [
            Drafter.Widget.DataTable,
            Drafter.Widget.Tree,
            Drafter.Widget.DirectoryTree,
            Drafter.Widget.Chart,
            Drafter.Widget.PieChart
          ],
          "Layout Widgets": [
            Drafter.Widget.Container,
            Drafter.Widget.ScrollableContainer,
            Drafter.Widget.Grid,
            Drafter.Widget.Box,
            Drafter.Widget.Card,
            Drafter.Widget.Header,
            Drafter.Widget.Footer,
            Drafter.Widget.Collapsible,
            Drafter.Widget.TabbedContent,
            Drafter.Widget.SplitPaneDivider
          ],
          Testing: [Drafter.Test, Drafter.Test.Harness, Drafter.WidgetHierarchy],
          Animation: [Drafter.Animation]
        ]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :ssh],
      mod: {Drafter.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:elixir_make, "~> 0.9", runtime: false},
      family(:french_curve, "~> 0.3.0", "../french_curve"),
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:plumb, "~> 0.1", only: :dev, runtime: false},
      {:phoenix_pubsub, "~> 2.1"},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end

  defp family(app, requirement, path) do
    if System.get_env("PLUMB_HEX") == nil and File.dir?(Path.expand(path, __DIR__)),
      do: {app, path: path},
      else: {app, requirement}
  end

  defp package do
    [
      maintainers: ["Jarius Jenkins"],
      files:
        ~w(lib c_src guides priv/fonts Makefile Makefile.win mix.exs .formatter.exs README.md CHANGELOG.md LICENSE),
      licenses: ["MIT"],
      links: %{"GitHub" => "https://github.com/jaman/drafter"}
    ]
  end
end
