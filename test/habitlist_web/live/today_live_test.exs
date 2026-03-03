defmodule HabitlistWeb.TodayLiveTest do
  @moduledoc """
  Tests for TodayLive - the main daily checklist view.
  """
  use HabitlistWeb.ConnCase

  import Phoenix.LiveViewTest
  import Habitlist.ChecklistsFixtures

  setup :register_and_log_in_user

  describe "mount" do
    test "displays today's date", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")

      today = Date.utc_today()
      formatted = Calendar.strftime(today, "%A, %B %-d")

      assert has_element?(view, "#viewing-date", formatted)
    end

    test "does not display phoenix framework links", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/today")

      refute html =~ "phoenixframework.org"
      refute html =~ "github.com/phoenixframework"
      refute html =~ "hexdocs.pm/phoenix"
    end

    test "redirects unauthenticated users to login", %{conn: conn} do
      conn = conn |> delete_session(:user_token)
      {:error, {:redirect, %{to: path}}} = live(conn, ~p"/today")
      assert path =~ "/users/log-in"
    end

    test "streams user's active tasks", %{conn: conn, user: user} do
      task1 = task_fixture(user, %{name: "Morning routine", position: "a"})
      task2 = task_fixture(user, %{name: "Exercise", position: "b"})
      _archived = task_fixture(user, %{name: "Archived task", position: "c", archived: true})

      {:ok, view, _html} = live(conn, ~p"/today")

      assert has_element?(view, "#task-#{task1.id}")
      assert has_element?(view, "#task-#{task2.id}")
      refute has_element?(view, "[data-task-name='Archived task']")
    end

    test "displays empty state when no tasks", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")

      assert has_element?(view, "#tasks-empty")
    end
  end

  describe "toggle completion" do
    test "checking a task marks it completed for today", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Test task"})

      {:ok, view, _html} = live(conn, ~p"/today")

      refute has_element?(view, "#task-#{task.id}[data-completed='true']")

      view
      |> element("#task-#{task.id}-checkbox")
      |> render_click()

      assert has_element?(view, "#task-#{task.id}[data-completed='true']")
    end

    test "unchecking a task removes completion for today", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Test task"})

      # First, complete the task
      {:ok, _completion} =
        Habitlist.Checklists.toggle_completion(
          user,
          task,
          Date.utc_today(),
          true
        )

      {:ok, view, _html} = live(conn, ~p"/today")

      assert has_element?(view, "#task-#{task.id}[data-completed='true']")

      view
      |> element("#task-#{task.id}-checkbox")
      |> render_click()

      refute has_element?(view, "#task-#{task.id}[data-completed='true']")
    end
  end

  describe "add task" do
    test "submitting the new task form creates a task", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> form("#new-task-form", task: %{name: "New habit"})
      |> render_submit()

      assert has_element?(view, "[data-task-name='New habit']")
    end

    test "clears the input after adding a task", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> form("#new-task-form", task: %{name: "New habit"})
      |> render_submit()

      # Input should be cleared (id is dynamic: new-task-input-0, new-task-input-1, etc.)
      assert view
             |> element("[id^='new-task-input']")
             |> render() =~ ~s(value="")
    end

    test "does not create task with empty name", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> form("#new-task-form", task: %{name: ""})
      |> render_submit()

      assert has_element?(view, "#tasks-empty")
    end

    test "input has phx-mounted focus after adding a task", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")

      # Input starts with counter 0 and has phx-mounted
      assert has_element?(view, "#new-task-input-0")
      html_before = view |> element("#new-task-input-0") |> render()
      assert html_before =~ "phx-mounted"

      view
      |> form("#new-task-form", task: %{name: "Test task"})
      |> render_submit()

      # After submission, counter increments to 1 - new element triggers phx-mounted
      refute has_element?(view, "#new-task-input-0")
      assert has_element?(view, "#new-task-input-1")
      html_after = view |> element("#new-task-input-1") |> render()
      assert html_after =~ "phx-mounted"
    end
  end

  describe "inline edit" do
    test "clicking task name shows edit form", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Original name"})

      {:ok, view, _html} = live(conn, ~p"/today")

      refute has_element?(view, "#task-#{task.id}-edit-form")

      view
      |> element("#task-#{task.id}-name")
      |> render_click()

      assert has_element?(view, "#task-#{task.id}-edit-form")
    end

    test "submitting edit form updates task name", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Original name"})

      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> element("#task-#{task.id}-name")
      |> render_click()

      view
      |> form("#task-#{task.id}-edit-form", task: %{name: "Updated name"})
      |> render_submit()

      assert has_element?(view, "[data-task-name='Updated name']")
      refute has_element?(view, "#task-#{task.id}-edit-form")
    end

    test "pressing escape cancels edit", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Original name"})

      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> element("#task-#{task.id}-name")
      |> render_click()

      view
      |> element("#task-#{task.id}-edit-input")
      |> render_keydown(%{"key" => "Escape"})

      refute has_element?(view, "#task-#{task.id}-edit-form")
      assert has_element?(view, "[data-task-name='Original name']")
    end

    test "blur cancels edit", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Original name"})

      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> element("#task-#{task.id}-name")
      |> render_click()

      assert has_element?(view, "#task-#{task.id}-edit-form")

      view
      |> element("#task-#{task.id}-edit-input")
      |> render_blur()

      refute has_element?(view, "#task-#{task.id}-edit-form")
      assert has_element?(view, "[data-task-name='Original name']")
    end
  end

  describe "archive task" do
    test "clicking archive button removes task from list", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Task to archive"})

      {:ok, view, _html} = live(conn, ~p"/today")

      assert has_element?(view, "#task-#{task.id}")

      view
      |> element("#task-#{task.id}-archive")
      |> render_click()

      refute has_element?(view, "#task-#{task.id}")
    end

    test "archiving task shows flash message", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Task to archive"})

      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> element("#task-#{task.id}-archive")
      |> render_click()

      assert has_element?(view, "[role='alert']", "Task archived")
    end
  end

  describe "drag handle" do
    test "each task has a drag handle element", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Draggable task"})

      {:ok, view, _html} = live(conn, ~p"/today")

      assert has_element?(view, "#task-#{task.id} .drag-handle")
    end
  end

  describe "task ordering" do
    test "tasks are displayed in position order", %{conn: conn, user: user} do
      _task3 = task_fixture(user, %{name: "Third", position: "c"})
      _task1 = task_fixture(user, %{name: "First", position: "a"})
      _task2 = task_fixture(user, %{name: "Second", position: "b"})

      {:ok, _view, html} = live(conn, ~p"/today")

      # Check the order of tasks in the HTML
      first_pos = :binary.match(html, "First") |> elem(0)
      second_pos = :binary.match(html, "Second") |> elem(0)
      third_pos = :binary.match(html, "Third") |> elem(0)

      assert first_pos < second_pos
      assert second_pos < third_pos
    end

    test "reorder event moves task between neighbors", %{conn: conn, user: user} do
      task1 = task_fixture(user, %{name: "First", position: "g"})
      task2 = task_fixture(user, %{name: "Second", position: "n"})
      task3 = task_fixture(user, %{name: "Third", position: "t"})

      {:ok, view, _html} = live(conn, ~p"/today")

      # Simulate drag: move task3 between task1 and task2
      render_hook(view, :reorder, %{
        "id" => task3.id,
        "before_id" => task1.id,
        "after_id" => task2.id
      })

      # Verify the task was reordered by checking updated position
      updated_task = Habitlist.Checklists.get_task!(user, task3.id)
      assert updated_task.position > task1.position
      assert updated_task.position < task2.position
    end

    test "reorder event broadcasts tasks_reordered", %{conn: conn, user: user} do
      task1 = task_fixture(user, %{name: "First", position: "g"})
      task2 = task_fixture(user, %{name: "Second", position: "t"})

      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")
      {:ok, view, _html} = live(conn, ~p"/today")

      render_hook(view, :reorder, %{
        "id" => task2.id,
        "before_id" => nil,
        "after_id" => task1.id
      })

      assert_receive {:tasks_reordered, updated_task}
      assert updated_task.id == task2.id
      assert updated_task.position < task1.position
    end
  end

  describe "pubsub sync" do
    test "receives task_created broadcast from another session", %{conn: conn, user: user} do
      {:ok, view, _html} = live(conn, ~p"/today")

      # Simulate another session creating a task
      {:ok, task} = Habitlist.Checklists.create_task(user, %{name: "Remote task"})

      Phoenix.PubSub.broadcast(
        Habitlist.PubSub,
        "user:#{user.id}:tasks",
        {:task_created, task}
      )

      # Give the LiveView time to process the message
      assert_receive_and_render(view)

      assert has_element?(view, "[data-task-name='Remote task']")
    end

    test "receives task_updated broadcast from another session", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Original name"})

      {:ok, view, _html} = live(conn, ~p"/today")
      assert has_element?(view, "[data-task-name='Original name']")

      # Simulate another session updating the task
      {:ok, updated_task} = Habitlist.Checklists.update_task(task, %{name: "Updated remotely"})

      Phoenix.PubSub.broadcast(
        Habitlist.PubSub,
        "user:#{user.id}:tasks",
        {:task_updated, updated_task}
      )

      assert_receive_and_render(view)

      assert has_element?(view, "[data-task-name='Updated remotely']")
      refute has_element?(view, "[data-task-name='Original name']")
    end

    test "receives task_archived broadcast from another session", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Task to archive remotely"})

      {:ok, view, _html} = live(conn, ~p"/today")
      assert has_element?(view, "#task-#{task.id}")

      # Simulate another session archiving the task
      {:ok, archived_task} = Habitlist.Checklists.toggle_archived(task, true)

      Phoenix.PubSub.broadcast(
        Habitlist.PubSub,
        "user:#{user.id}:tasks",
        {:task_archived, archived_task}
      )

      assert_receive_and_render(view)

      refute has_element?(view, "#task-#{task.id}")
    end

    test "receives completion_toggled broadcast from another session", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Test task"})
      today = Date.utc_today()

      {:ok, view, _html} = live(conn, ~p"/today")
      refute has_element?(view, "#task-#{task.id}[data-completed='true']")

      # Simulate another session toggling completion for today
      Phoenix.PubSub.broadcast(
        Habitlist.PubSub,
        "user:#{user.id}:completions",
        {:completion_toggled, task.id, today, true}
      )

      assert_receive_and_render(view)

      assert has_element?(view, "#task-#{task.id}[data-completed='true']")
    end

    test "receives tasks_reordered broadcast and re-sorts task list", %{conn: conn, user: user} do
      # Create tasks in specific order: A, B, C
      task_a = task_fixture(user, %{name: "Task A", position: "g"})
      _task_b = task_fixture(user, %{name: "Task B", position: "n"})
      task_c = task_fixture(user, %{name: "Task C", position: "t"})

      {:ok, view, html} = live(conn, ~p"/today")

      # Verify initial order: A, B, C
      assert html =~ ~r/Task A.*Task B.*Task C/s

      # Simulate another tab reordering: move C to the beginning (before A)
      {:ok, _moved_task} = Habitlist.Checklists.reorder_task(task_c, nil, task_a)

      # The reorder broadcasts {:tasks_reordered, moved_task}
      # The handler should reset the stream with new order

      assert_receive_and_render(view)

      # Verify new order: C, A, B
      html = render(view)
      assert html =~ ~r/Task C.*Task A.*Task B/s
    end

    test "does not receive broadcasts from other users", %{conn: conn, user: _user} do
      other_user = Habitlist.AccountsFixtures.user_fixture()
      {:ok, other_task} = Habitlist.Checklists.create_task(other_user, %{name: "Other user task"})

      {:ok, view, _html} = live(conn, ~p"/today")

      # Broadcast to other user's channel
      Phoenix.PubSub.broadcast(
        Habitlist.PubSub,
        "user:#{other_user.id}:tasks",
        {:task_created, other_task}
      )

      # Give time for any potential (incorrect) message processing
      Process.sleep(50)
      render(view)

      refute has_element?(view, "[data-task-name='Other user task']")
    end

    test "ignores completion_toggled broadcast for different date", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Test task"})
      yesterday = Date.add(Date.utc_today(), -1)
      today = Date.utc_today()

      # View today - task should NOT be completed
      {:ok, view, _html} = live(conn, ~p"/today")
      refute has_element?(view, "#task-#{task.id}[data-completed='true']")

      # Simulate broadcast with date (new format) - should be ignored for different date
      Phoenix.PubSub.broadcast(
        Habitlist.PubSub,
        "user:#{user.id}:completions",
        {:completion_toggled, task.id, yesterday, true}
      )

      assert_receive_and_render(view)

      # Should NOT show as completed because we're viewing today, not yesterday
      refute has_element?(view, "#task-#{task.id}[data-completed='true']")

      # Simulate broadcast with date (new format) for today - SHOULD update
      Phoenix.PubSub.broadcast(
        Habitlist.PubSub,
        "user:#{user.id}:completions",
        {:completion_toggled, task.id, today, true}
      )

      assert_receive_and_render(view)

      # NOW it should show as completed because the date matches
      assert has_element?(view, "#task-#{task.id}[data-completed='true']")
    end
  end

  describe "pubsub broadcasts" do
    test "toggling completion broadcasts to other tabs", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Test task"})
      today = Date.utc_today()
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:completions")

      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> element("#task-#{task.id}-checkbox")
      |> render_click()

      assert_receive {:completion_toggled, task_id, ^today, true}
      assert task_id == task.id
    end

    test "adding task broadcasts to other tabs", %{conn: conn, user: user} do
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")

      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> form("#new-task-form", task: %{name: "Broadcast test"})
      |> render_submit()

      assert_receive {:task_created, task}
      assert task.name == "Broadcast test"
    end

    test "updating task broadcasts to other tabs", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Original"})
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")

      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> element("#task-#{task.id}-name")
      |> render_click()

      view
      |> form("#task-#{task.id}-edit-form", task: %{name: "Updated"})
      |> render_submit()

      assert_receive {:task_updated, updated_task}
      assert updated_task.name == "Updated"
    end

    test "archiving task broadcasts to other tabs", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "To archive"})
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")

      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> element("#task-#{task.id}-archive")
      |> render_click()

      assert_receive {:task_archived, archived_task}
      assert archived_task.id == task.id
      assert archived_task.archived == true
    end
  end

  # Helper to wait for PubSub message to be processed and re-render
  defp assert_receive_and_render(view) do
    # Small delay to allow async message processing
    Process.sleep(50)
    render(view)
  end

  describe "date navigation" do
    test "displays today's date by default", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")

      today = Date.utc_today()
      formatted = Calendar.strftime(today, "%A, %B %-d")

      assert has_element?(view, "#viewing-date", formatted)
    end

    test "navigating to /today/:date displays that date", %{conn: conn} do
      yesterday = Date.add(Date.utc_today(), -1)
      formatted = Calendar.strftime(yesterday, "%A, %B %-d")

      {:ok, view, _html} = live(conn, "/today/#{Date.to_iso8601(yesterday)}")

      assert has_element?(view, "#viewing-date", formatted)
    end

    test "shows completions for the viewed date", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Test task"})
      yesterday = Date.add(Date.utc_today(), -1)

      # Complete the task for yesterday
      {:ok, _completion} = Habitlist.Checklists.toggle_completion(user, task, yesterday, true)

      # View yesterday - should show as completed
      {:ok, view, _html} = live(conn, "/today/#{Date.to_iso8601(yesterday)}")
      assert has_element?(view, "#task-#{task.id}[data-completed='true']")

      # View today - should show as not completed
      {:ok, view, _html} = live(conn, ~p"/today")
      refute has_element?(view, "#task-#{task.id}[data-completed='true']")
    end

    test "invalid date in URL redirects to today", %{conn: conn} do
      {:error, {:live_redirect, %{to: "/today"}}} = live(conn, "/today/invalid-date")

      # Follow the redirect
      {:ok, view, _html} = live(conn, ~p"/today")

      today = Date.utc_today()
      formatted = Calendar.strftime(today, "%A, %B %-d")

      assert has_element?(view, "#viewing-date", formatted)
    end

    test "clicking prev navigates to previous day", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> element("#date-nav-prev")
      |> render_click()

      yesterday = Date.add(Date.utc_today(), -1)
      formatted = Calendar.strftime(yesterday, "%A, %B %-d")

      assert has_element?(view, "#viewing-date", formatted)
      assert_patched(view, "/today/#{Date.to_iso8601(yesterday)}")
    end

    test "clicking next navigates to next day", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")

      view
      |> element("#date-nav-next")
      |> render_click()

      tomorrow = Date.add(Date.utc_today(), 1)
      formatted = Calendar.strftime(tomorrow, "%A, %B %-d")

      assert has_element?(view, "#viewing-date", formatted)
      assert_patched(view, "/today/#{Date.to_iso8601(tomorrow)}")
    end

    test "today button appears when viewing a different date", %{conn: conn} do
      yesterday = Date.add(Date.utc_today(), -1)

      {:ok, view, _html} = live(conn, "/today/#{Date.to_iso8601(yesterday)}")

      assert has_element?(view, "#goto-today-btn")
    end

    test "today button does not appear when viewing today", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")

      refute has_element?(view, "#goto-today-btn")
    end

    test "clicking today button navigates to today", %{conn: conn} do
      yesterday = Date.add(Date.utc_today(), -1)

      {:ok, view, _html} = live(conn, "/today/#{Date.to_iso8601(yesterday)}")

      view
      |> element("#goto-today-btn")
      |> render_click()

      today = Date.utc_today()
      formatted = Calendar.strftime(today, "%A, %B %-d")

      assert has_element?(view, "#viewing-date", formatted)
      assert_patched(view, ~p"/today")
    end

    test "toggling completion on a past date saves for that date", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Test task"})
      yesterday = Date.add(Date.utc_today(), -1)

      {:ok, view, _html} = live(conn, "/today/#{Date.to_iso8601(yesterday)}")

      view
      |> element("#task-#{task.id}-checkbox")
      |> render_click()

      assert has_element?(view, "#task-#{task.id}[data-completed='true']")

      # Verify it was saved for yesterday, not today
      completions = Habitlist.Checklists.get_completions_for_date(user, yesterday)
      assert Map.has_key?(completions, task.id)

      today_completions = Habitlist.Checklists.get_completions_for_date(user, Date.utc_today())
      refute Map.has_key?(today_completions, task.id)
    end
  end

  describe "auto date refresh" do
    test "refreshes date and completions when day changes via timer", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Test task"})
      today = Date.utc_today()
      tomorrow = Date.add(today, 1)

      # Complete the task for today
      {:ok, _completion} = Habitlist.Checklists.toggle_completion(user, task, today, true)

      {:ok, view, _html} = live(conn, ~p"/today")

      # Verify task shows as completed for today
      assert has_element?(view, "#task-#{task.id}[data-completed='true']")
      assert has_element?(view, "#viewing-date", Calendar.strftime(today, "%A, %B %-d"))

      # Send the check_date message with a simulated new date
      send(view.pid, {:check_date, tomorrow})
      render(view)

      # Date should be updated
      assert has_element?(view, "#viewing-date", Calendar.strftime(tomorrow, "%A, %B %-d"))

      # Task should show as not completed (no completion for tomorrow)
      refute has_element?(view, "#task-#{task.id}[data-completed='true']")
    end

    test "does not refresh when date has not changed", %{conn: conn, user: user} do
      task = task_fixture(user, %{name: "Test task"})
      today = Date.utc_today()

      # Complete the task for today
      {:ok, _completion} = Habitlist.Checklists.toggle_completion(user, task, today, true)

      {:ok, view, _html} = live(conn, ~p"/today")

      assert has_element?(view, "#task-#{task.id}[data-completed='true']")

      # Send check_date with same date
      send(view.pid, {:check_date, today})
      render(view)

      # Should still show as completed (no unnecessary refresh)
      assert has_element?(view, "#task-#{task.id}[data-completed='true']")
    end

    test "midnight rollover keeps user on past date when viewing history", %{
      conn: conn,
      user: user
    } do
      yesterday = Date.add(Date.utc_today(), -1)
      tomorrow = Date.add(Date.utc_today(), 1)
      task = task_fixture(user, %{name: "Test task"})

      # Complete the task for yesterday
      {:ok, _completion} = Habitlist.Checklists.toggle_completion(user, task, yesterday, true)

      {:ok, view, _html} = live(conn, "/today/#{Date.to_iso8601(yesterday)}")

      # Verify viewing yesterday with completion
      assert has_element?(view, "#viewing-date", Calendar.strftime(yesterday, "%A, %B %-d"))
      assert has_element?(view, "#task-#{task.id}[data-completed='true']")

      # Simulate midnight rollover - real today becomes tomorrow
      send(view.pid, {:check_date, tomorrow})
      render(view)

      # Should still be viewing yesterday, not auto-navigate to tomorrow
      assert has_element?(view, "#viewing-date", Calendar.strftime(yesterday, "%A, %B %-d"))
      assert has_element?(view, "#task-#{task.id}[data-completed='true']")
    end
  end
end
