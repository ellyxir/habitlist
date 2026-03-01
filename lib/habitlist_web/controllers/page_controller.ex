defmodule HabitlistWeb.PageController do
  use HabitlistWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
