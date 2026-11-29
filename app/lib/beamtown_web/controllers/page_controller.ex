defmodule BeamtownWeb.PageController do
  use BeamtownWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
