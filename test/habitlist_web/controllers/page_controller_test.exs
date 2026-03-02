defmodule HabitlistWeb.PageControllerTest do
  use HabitlistWeb.ConnCase

  describe "GET / (unauthenticated)" do
    test "shows landing page", %{conn: conn} do
      conn = get(conn, ~p"/")
      assert html_response(conn, 200) =~ "A simple daily checklist to track your habits"
    end
  end

  describe "GET / (authenticated)" do
    setup :register_and_log_in_user

    test "redirects to /today", %{conn: conn} do
      conn = get(conn, ~p"/")
      assert redirected_to(conn) == ~p"/today"
    end
  end
end
