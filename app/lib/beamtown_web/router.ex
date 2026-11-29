defmodule BeamtownWeb.Router do
  use BeamtownWeb, :router

  import BeamtownWeb.CurrentHandle

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {BeamtownWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug BeamtownWeb.Plugs.CrossOriginIsolation
    plug :fetch_current_handle
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", BeamtownWeb do
    pipe_through :browser

    get "/handle", HandleController, :new
    post "/handle", HandleController, :create

    live_session :default, on_mount: [{BeamtownWeb.CurrentHandle, :mount_current_handle}] do
      live "/", HomeLive
      live "/:at/:val", EditorLive, :latest
      live "/:at/:val/v/:n", EditorLive, :version
    end

    live_session :require_handle, on_mount: [{BeamtownWeb.CurrentHandle, :require_handle}] do
      live "/new", NewValLive
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", BeamtownWeb do
  #   pipe_through :api
  # end
end
