defmodule BeamtownWeb.Layouts do
  use BeamtownWeb, :html

  embed_templates "layouts/*"

  attr :flash, :map, required: true
  attr :current_handle, :any, default: nil
  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="flex items-baseline gap-6 px-6 pt-5 pb-3 border-b border-ink">
      <.link navigate={~p"/"} class="font-serif text-2xl leading-none">beamtown</.link>
      <.link navigate={~p"/new"} class="text-sm text-ink-muted hover:text-ink">new val</.link>
      <span class="ml-auto text-sm">
        <%= if @current_handle do %>
          @{@current_handle.name}
        <% else %>
          <.link navigate={~p"/handle"} class="text-vermilion">pick a handle</.link>
        <% end %>
      </span>
    </header>
    <main class="px-6 py-8">
      {render_slot(@inner_block)}
    </main>
    <.paper_flash flash={@flash} />
    """
  end

  attr :flash, :map, required: true
  slot :inner_block, required: true

  def bare(assigns) do
    ~H"""
    {render_slot(@inner_block)}
    <.paper_flash flash={@flash} />
    """
  end
end
