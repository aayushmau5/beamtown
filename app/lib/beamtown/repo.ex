defmodule Beamtown.Repo do
  use Ecto.Repo,
    otp_app: :beamtown,
    adapter: Ecto.Adapters.Postgres
end
