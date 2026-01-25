defmodule Mangle.MixProject do
  use Mix.Project

  def project do
    [
      app: :mangle,
      version: "1.1.0",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      escript: escript(),
      releases: releases()
    ]
  end

  defp escript do
    [
      main_module: Mangle.CLI
    ]
  end

  defp releases do
    [
      mangle: [
        steps: [:assemble, &Burrito.wrap/1],
        burrito: [
          targets: [
            macos: [os: :darwin, cpu: :x86_64],
            macos_silicon: [os: :darwin, cpu: :aarch64],
            linux: [os: :linux, cpu: :x86_64],
            windows: [os: :windows, cpu: :x86_64]
          ]
        ]
      ]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      # mod: {Mangle.CLI, []},
      extra_applications: [:logger, :runtime_tools, :tools]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:ergo, "~> 1.0"},
      {:burrito, "~> 1.5.0"},
      {:propcheck, "~> 1.4", only: [:test, :dev]}
    ]
  end
end
