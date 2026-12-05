defmodule Beamtown.MixProject do
  use Mix.Project

  def project do
    [
      app: :beamtown,
      version: "0.1.0",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      compilers: [:phoenix_live_view] ++ Mix.compilers(),
      listeners: [Phoenix.CodeReloader]
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {Beamtown.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:phoenix, "~> 1.8.9"},
      {:phoenix_ecto, "~> 4.5"},
      {:ecto_sql, "~> 3.13"},
      {:postgrex, ">= 0.0.0"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_view, "~> 1.2.0"},
      {:lazy_html, ">= 0.1.0", only: :test},
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.5", runtime: Mix.env() == :dev},
      {:heroicons,
       github: "tailwindlabs/heroicons",
       tag: "v2.2.0",
       sparse: "optimized",
       app: false,
       compile: false,
       depth: 1},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:jason, "~> 1.2"},
      {:dns_cluster, "~> 0.2.0"},
      {:bandit, "~> 1.5"}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "ecto.setup", "assets.setup", "assets.build", "sandbox.build"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "sandbox.build": &build_sandbox/1,
      "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      "assets.build": ["compile", "tailwind beamtown", "esbuild beamtown"],
      "assets.deploy": [
        "tailwind beamtown --minify",
        "esbuild beamtown --minify",
        "phx.digest"
      ],
      precommit: ["compile --warnings-as-errors", "deps.unlock --unused", "format", "test"]
    ]
  end

  defp build_sandbox(_args) do
    runtime = Path.expand("../runtime", __DIR__)
    out = Path.expand("priv/sandbox", __DIR__)
    tmp = Path.expand("priv/sandbox.tmp", __DIR__)
    env = [{"MIX_ENV", "prod"}]

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)

    run_step!("deps.get", ["deps.get"], runtime, env)

    run_step!(
      "popcorn.cook",
      ["popcorn.cook", "--out-dir", Path.join(tmp, "popcorn")],
      runtime,
      env
    )

    docs = Path.expand("priv/static/docs/elixir-#{System.version()}.json", __DIR__)
    File.rm_rf!(Path.dirname(docs))
    run_step!("beamtown.docs_index", ["beamtown.docs_index", "--out", docs], runtime, env)

    File.cp_r!(Path.join(runtime, "web"), tmp)

    File.rm_rf!(out)
    File.rename!(tmp, out)
  end

  defp run_step!(name, args, cd, env) do
    case System.cmd("mix", args, cd: cd, env: env, into: IO.stream()) do
      {_, 0} -> :ok
      {_, code} -> Mix.raise("sandbox.build: #{name} exited with status #{code}")
    end
  end
end
