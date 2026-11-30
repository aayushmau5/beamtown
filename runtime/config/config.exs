import Config

config :popcorn, extra_apps: [:compiler]

if config_env() == :test do
  config :popcorn, wasm_bridge: Beamtown.Runtime.TestBridge
end
