defmodule BeamtownWeb.Paper do
  use Phoenix.Component

  attr :variant, :string, default: "secondary", values: ~w(primary secondary)
  attr :rest, :global, include: ~w(type disabled form name value)
  slot :inner_block, required: true

  def paper_button(assigns) do
    ~H"""
    <button
      class={[
        "px-3 py-1 text-sm transition-colors",
        @variant == "primary" && "bg-vermilion text-paper hover:bg-ink",
        @variant == "secondary" && "border border-ink text-ink hover:bg-ink hover:text-paper"
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  attr :field, Phoenix.HTML.FormField, required: true
  attr :label, :string, required: true
  attr :placeholder, :string, default: nil
  attr :rest, :global, include: ~w(autofocus autocomplete)

  def paper_field(assigns) do
    assigns = assign(assigns, :errors, Enum.map(assigns.field.errors, &translate_error/1))

    ~H"""
    <label class="block">
      <span class="block font-serif text-3xl leading-none mb-3">{@label}</span>
      <input
        type="text"
        id={@field.id}
        name={@field.name}
        value={Phoenix.HTML.Form.normalize_value("text", @field.value)}
        placeholder={@placeholder}
        class="w-full bg-paper-raised border-0 border-b-2 border-ink px-2 py-2 text-lg focus:outline-none focus:border-vermilion"
        {@rest}
      />
      <span :for={error <- @errors} class="block mt-2 text-vermilion underline underline-offset-4">
        {error}
      </span>
    </label>
    """
  end

  attr :flash, :map, required: true

  def paper_flash(assigns) do
    ~H"""
    <div id="flash-group" aria-live="polite" class="fixed top-4 right-4 z-50 space-y-2">
      <p
        :for={{kind, message} <- @flash}
        :if={kind in ["info", "error"]}
        id={"flash-#{kind}"}
        phx-click={
          Phoenix.LiveView.JS.push("lv:clear-flash", value: %{key: kind})
          |> Phoenix.LiveView.JS.hide(to: "#flash-#{kind}")
        }
        class={[
          "cursor-pointer bg-paper-raised border px-4 py-2 text-sm",
          kind == "info" && "border-ink",
          kind == "error" && "border-vermilion text-vermilion"
        ]}
      >
        {message}
      </p>
    </div>
    """
  end

  defp translate_error({msg, opts}) do
    Enum.reduce(opts, msg, fn {key, value}, acc ->
      String.replace(acc, "%{#{key}}", fn _ -> to_string(value) end)
    end)
  end
end
