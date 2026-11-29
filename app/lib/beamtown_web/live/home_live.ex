defmodule BeamtownWeb.HomeLive do
  use BeamtownWeb, :live_view

  alias Beamtown.Vals

  def mount(_params, _session, socket) do
    {:ok, assign(socket, vals: Vals.list_recent(), page_title: "beamtown")}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_handle={@current_handle}>
      <div class="max-w-3xl">
        <p class="text-sm text-ink-muted mb-6">Recent vals</p>
        <ol :if={@vals != []} class="border-t border-ink">
          <li :for={{val, index} <- Enum.with_index(@vals, 1)} class="border-b border-rule">
            <.link
              navigate={"/@#{val.handle.name}/#{val.name}"}
              class="grid grid-cols-[3ch_1fr_auto] items-baseline gap-4 py-3 group"
            >
              <span class="text-gutter text-sm">{String.pad_leading(to_string(index), 2, "0")}</span>
              <span>
                <span class="font-serif text-2xl group-hover:text-vermilion">{val.name}</span>
                <span class="text-sm text-ink-muted ml-2">@{val.handle.name}</span>
              </span>
              <span class="text-sm text-ink-muted">v{val.current_version} · {relative(val.updated_at)}</span>
            </.link>
          </li>
        </ol>
        <div :if={@vals == []} class="border-t border-ink pt-6">
          <p class="font-serif text-3xl mb-2">Write the first val</p>
          <p class="text-ink-muted mb-6">A val is one Elixir file that runs in your browser.</p>
          <.link navigate={~p"/new"} class="bg-vermilion text-paper px-3 py-1 text-sm">New val</.link>
        </div>
      </div>
    </Layouts.app>
    """
  end

  defp relative(datetime) do
    seconds = DateTime.diff(DateTime.utc_now(), datetime)

    cond do
      seconds < 60 -> "just now"
      seconds < 3600 -> "#{div(seconds, 60)}m ago"
      seconds < 86_400 -> "#{div(seconds, 3600)}h ago"
      true -> "#{div(seconds, 86_400)}d ago"
    end
  end
end
