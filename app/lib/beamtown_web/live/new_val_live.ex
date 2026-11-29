defmodule BeamtownWeb.NewValLive do
  use BeamtownWeb, :live_view

  alias Beamtown.Vals

  def mount(_params, _session, socket) do
    {:ok, assign(socket, form: to_form(Vals.change_val(), as: "val"), page_title: "new val")}
  end

  def handle_event("create", %{"val" => %{"name" => name}}, socket) do
    handle = socket.assigns.current_handle

    case Vals.create_val(handle, name) do
      {:ok, val} -> {:noreply, push_navigate(socket, to: "/@#{handle.name}/#{val.name}")}
      {:error, changeset} -> {:noreply, assign(socket, form: to_form(changeset, as: "val"))}
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_handle={@current_handle}>
      <div class="max-w-md">
        <.form for={@form} phx-submit="create" class="space-y-6">
          <.paper_field
            field={@form[:name]}
            label="Name your val"
            placeholder="weather_bot"
            autofocus
          />
          <p class="text-sm text-ink-muted">
            It'll live at /@{@current_handle.name}/your_name. Use snake_case.
          </p>
          <.paper_button variant="primary" type="submit">Create val</.paper_button>
        </.form>
      </div>
    </Layouts.app>
    """
  end
end
