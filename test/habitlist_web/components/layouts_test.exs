defmodule HabitlistWeb.LayoutsTest do
  use HabitlistWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias HabitlistWeb.Layouts

  describe "app/1" do
    test "includes footer" do
      html =
        render_component(&Layouts.app/1, %{
          flash: %{},
          current_scope: nil,
          inner_block: []
        })

      assert html =~ "<footer"
      assert html =~ "https://codeberg.org/ellyxir/habitlist"
    end
  end

  describe "footer/1" do
    test "renders repository link" do
      html = render_component(&Layouts.footer/1, %{})

      assert html =~ "https://codeberg.org/ellyxir/habitlist"
      assert html =~ "Source"
    end

    test "renders license link" do
      html = render_component(&Layouts.footer/1, %{})

      assert html =~ "https://codeberg.org/ellyxir/habitlist/src/branch/main/LICENSE"
      assert html =~ "License"
    end

    test "links open in new tab" do
      html = render_component(&Layouts.footer/1, %{})

      assert html =~ ~s(target="_blank")
      assert html =~ ~s(rel="noopener noreferrer")
    end
  end
end
