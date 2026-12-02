defmodule BeamtownWeb.EditorLive do
  use BeamtownWeb, :live_view

  alias Beamtown.Vals

  def mount(%{"at" => "@" <> handle_name, "val" => val_name} = params, _session, socket) do
    val = Vals.get_val(handle_name, val_name) || raise BeamtownWeb.NotFound
    version = load_version(val, params["n"]) || raise BeamtownWeb.NotFound
    handle = socket.assigns.current_handle
    owner? = not is_nil(handle) and handle.id == val.handle_id
    latest? = version.version == val.current_version

    {:ok,
     assign(socket,
       val: val,
       version: version,
       owner?: owner?,
       read_only?: not (owner? and latest?),
       page_title: "#{val.name} · @#{handle_name}",
       runtime_client: Application.fetch_env!(:beamtown, :runtime_client),
       sandbox_url: Application.fetch_env!(:beamtown, :sandbox_url)
     )}
  end

  def mount(_params, _session, _socket), do: raise(BeamtownWeb.NotFound)

  def handle_event("save", %{"source" => source}, socket) do
    %{val: val, read_only?: read_only?} = socket.assigns

    cond do
      read_only? ->
        {:reply, %{ok: false, error: "This val is read-only for you."}, socket}

      true ->
        case Vals.save_version(val, source) do
          {:ok, version} ->
            val = %{val | current_version: version.version}

            {:reply, %{ok: true, version: version.version},
             assign(socket, val: val, version: version)}

          {:error, changeset} ->
            {:reply, %{ok: false, error: error_text(changeset)}, socket}
        end
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.bare flash={@flash}>
      <div id="editor-page" data-editor-page class="h-screen grid grid-rows-[auto_1fr_auto] bg-paper">
        <header class="flex items-baseline gap-4 px-5 pt-4 pb-3 border-b border-ink">
          <.link navigate={~p"/"} class="font-serif text-xl text-ink-muted hover:text-ink">beamtown</.link>
          <h1 class="font-serif text-3xl leading-none">{@val.name}</h1>
          <span class="text-sm text-ink-muted">
            by @{@val.handle.name} · version {@version.version}
            <span :if={@version.version != @val.current_version}>of {@val.current_version}</span>
          </span>
          <span class="ml-auto flex gap-2">
            <button
              :if={not @read_only?}
              data-action="save"
              class="border border-ink px-3 py-1 text-sm hover:bg-ink hover:text-paper"
            >save</button>
            <button data-action="run" class="bg-vermilion text-paper px-3 py-1 text-sm hover:bg-ink">run</button>
            <button
              data-action="stop"
              class="border border-ink px-3 py-1 text-sm hover:bg-ink hover:text-paper"
            >stop</button>
          </span>
        </header>

        <div
          id="workbench"
          phx-hook="ValEditor"
          phx-update="ignore"
          data-source={@version.source}
          data-key={Vals.key(@val)}
          data-read-only={to_string(@read_only?)}
          data-runtime={@runtime_client}
          data-sandbox-url={@sandbox_url}
          class="min-h-0 grid grid-cols-[var(--editor-width,60%)_6px_1fr]"
        >
          <div id="editor" class="min-h-0 overflow-hidden bg-paper-raised"></div>
          <div id="split-x" class="cursor-col-resize bg-rule hover:bg-vermilion"></div>
          <div class="min-h-0 grid grid-rows-[var(--preview-height,50%)_6px_1fr]">
            <section id="preview-pane" tabindex="-1" class="min-h-0 flex flex-col">
              <h2 class="font-serif text-lg px-3 pt-2">Preview</h2>
              <div
                id="preview-slot"
                class="flex-1 min-h-0 m-3 mt-1 border border-rule bg-paper-raised"
              >
                <iframe
                  :if={@runtime_client == "popcorn"}
                  id="sandbox"
                  title="Val preview"
                  sandbox="allow-scripts allow-same-origin"
                  allow="cross-origin-isolated"
                  class="w-full h-full block"
                ></iframe>
              </div>
            </section>
            <div id="split-y" class="cursor-row-resize bg-rule hover:bg-vermilion"></div>
            <section class="min-h-0 flex flex-col">
              <div class="flex items-baseline justify-between px-3 pt-2">
                <h2 class="font-serif text-lg">Console</h2>
                <button
                  type="button"
                  data-action="clear"
                  class="text-xs text-ink-muted underline underline-offset-2 hover:text-ink"
                >
                  clear
                </button>
              </div>
              <div id="console" tabindex="-1" class="flex-1 min-h-0 overflow-auto px-3 pb-3 text-sm">
              </div>
            </section>
          </div>
        </div>

        <footer
          id="status-line"
          phx-update="ignore"
          class="flex gap-4 px-5 py-1 border-t border-ink text-xs text-ink-muted"
        >
        </footer>
      </div>
    </Layouts.bare>
    """
  end

  defp load_version(val, nil), do: Vals.latest_version(val)

  defp load_version(val, n) do
    case Integer.parse(n) do
      {int, ""} when int in 1..2_147_483_647 -> Vals.get_version(val, int)
      _ -> nil
    end
  end

  defp error_text(changeset) do
    changeset
    |> Ecto.Changeset.traverse_errors(fn {msg, _opts} -> msg end)
    |> Enum.map_join(", ", fn {field, msgs} -> "#{field} #{Enum.join(msgs, ", ")}" end)
  end
end
