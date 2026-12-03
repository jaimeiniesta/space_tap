defmodule SpaceTAP.MixProject do
  use Mix.Project

  @version "0.4.1"
  @source_url "https://github.com/jaimeiniesta/space_tap"

  def project do
    [
      app: :space_tap,
      name: "SpaceTAP",
      version: @version,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description:
        "IVOA Table Access Protocol (TAP) client: run ADQL queries against astronomical archives.",
      package: package(),
      source_url: @source_url,
      docs: docs(),
      dialyzer: dialyzer(),
      aliases: aliases()
    ]
  end

  # Dialyzer runs in the test environment, as it does in CI, so that it
  # checks the modules in test/support too, which only compile there.
  def cli do
    [preferred_envs: [dialyzer: :test, "test.release": :test, "test.services": :test]]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger]
    ]
  end

  #####################
  # Private functions #
  #####################

  # The services and parity tests share the modules in test/support.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_env), do: ["lib"]

  defp aliases do
    [
      "test.release": ["test --include integration --include pyvo --include pyvo_fixtures"],
      "test.services": ["test --only services"]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:req, "~> 0.7.5"},
      {:nimble_csv, "~> 1.3"},
      {:saxy, "~> 1.7"},
      {:explorer, "~> 0.13", optional: true},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.40", only: [:dev, :test], runtime: false},
      {:plug, "~> 1.0", only: :test}
    ]
  end

  # The core PLTs (OTP and Elixir) go in _build with the project PLT, so the
  # CI cache of _build keeps them all. SpaceTAP.PyVO, in test/support, imports
  # ExUnit.Assertions. :extra_return and :missing_return check every @spec
  # against what the function returns.
  defp dialyzer do
    [
      plt_core_path: "_build/#{Mix.env()}",
      plt_add_apps: [:ex_unit],
      flags: [:unmatched_returns, :extra_return, :missing_return]
    ]
  end

  # The sidebar and favicon use the icon alone; the README loads the full logo
  # from GitHub, since hex.pm renders the README from the package, which
  # doesn't hold assets/. ExDoc publishes each livebook next to its page, and
  # the page's "Run in Livebook" button opens that copy.
  defp docs do
    [
      main: "readme",
      extras: ["README.md": [title: "Overview"], "CHANGELOG.md": []] ++ livebooks(),
      groups_for_extras: [Livebooks: livebooks()],
      logo: "assets/space_tap_icon.svg",
      favicon: "assets/space_tap_icon.svg",
      source_ref: "v#{@version}"
    ]
  end

  # In the order of livebooks/README.md.
  defp livebooks do
    Enum.map(
      ~w(getting_started gaia_pleiades gaia_hr_diagram m13_globular_cluster gaia_dr4 gavo nasa_exoplanet_archive tap_services_tour pyvo_parity),
      &"livebooks/#{&1}.livemd"
    )
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "Changelog" => "#{@source_url}/blob/main/CHANGELOG.md"
      }
    ]
  end
end
