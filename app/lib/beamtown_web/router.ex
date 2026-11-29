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

    get "/", PageController, :home
    get "/handle", HandleController, :new
    post "/handle", HandleController, :create
  end

  # Other scopes may use custom stacks.
  # scope "/api", BeamtownWeb do
  #   pipe_through :api
  # end
end
