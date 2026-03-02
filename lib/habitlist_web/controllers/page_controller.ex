defmodule HabitlistWeb.PageController do
  use HabitlistWeb, :controller

  import HabitlistWeb.UserAuth, only: [authenticated?: 1]

  def home(conn, _params) do
    if authenticated?(conn) do
      redirect(conn, to: ~p"/today")
    else
      render(conn, :home)
    end
  end
end
