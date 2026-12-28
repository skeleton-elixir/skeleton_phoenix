defmodule SkeletonPhoenix.MixProject do
  use Mix.Project

  @version "2.0.1"
  @source_url "https://github.com/skeleton-elixir/skeleton_phoenix"
  @maintainers [
    "Diego Nogueira",
    "Jhonathas Matos"
  ]

  def project do
    [
      name: "SkeletonPhoenix",
      app: :skeleton_phoenix,
      version: @version,
      elixir: "~> 1.8",
      elixirc_paths: elixirc_paths(Mix.env()),
      package: package(),
      source_url: @source_url,
      description: description(),
      maintainers: @maintainers,
      docs: docs(),
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:ex_doc, ">= 0.0.0", only: :dev, runtime: false},
      {:plug_cowboy, "~> 2.0"}
    ]
  end

  # `mix docs` configuration.
  defp docs do
    [
      main: "readme",
      extras: [
        "README.md",
        "CHANGELOG.md",
        "README.pt-BR.md": [title: "Skeleton Phoenix (pt-BR)"],
        "CHANGELOG.pt-BR.md": [title: "Changelog (pt-BR)"],
        LICENSE: []
      ],
      source_ref: "master"
    ]
  end

  defp description() do
    "Skeleton Phoenix is a helper for building controllers in your application, keeping actions lean and self-explanatory."
  end

  defp elixirc_paths(:test), do: ["lib", "test/app", "test/app_web"]
  defp elixirc_paths(_), do: ["lib"]

  defp package do
    [
      maintainers: @maintainers,
      licenses: ["MIT"],
      files:
        ~w(lib skills CHANGELOG.md CHANGELOG.pt-BR.md LICENSE mix.exs README.md README.pt-BR.md),
      links: %{
        "GitHub" => @source_url,
        "Changelog" => "#{@source_url}/blob/master/CHANGELOG.md"
      }
    ]
  end
end
