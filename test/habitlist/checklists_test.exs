defmodule Habitlist.ChecklistsTest do
  use Habitlist.DataCase

  alias Habitlist.Checklists
  alias Habitlist.Checklists.Task

  import Habitlist.ChecklistsFixtures

  describe "tasks" do
    setup do
      user = Habitlist.AccountsFixtures.user_fixture()
      %{user: user}
    end

    test "list_tasks/1 returns active tasks ordered by position", %{user: user} do
      _task1 = task_fixture(user, %{name: "First", position: "n"})
      _task2 = task_fixture(user, %{name: "Second", position: "a"})
      _archived = task_fixture(user, %{name: "Archived", position: "z", archived: true})

      tasks = Checklists.list_tasks(user)

      assert length(tasks) == 2
      assert [%Task{name: "Second"}, %Task{name: "First"}] = tasks
    end

    test "list_tasks/1 uses id as tiebreaker when positions are equal", %{user: user} do
      # UUIDs that sort in known order: "a..." < "z..."
      id_first = "aaaa0000-0000-0000-0000-000000000000"
      id_second = "zzzz0000-0000-0000-0000-000000000000"

      # Insert in reverse order (second first) to prove we're sorting by id
      _task2 = task_fixture(user, %{id: id_second, name: "Second", position: "n"})
      _task1 = task_fixture(user, %{id: id_first, name: "First", position: "n"})

      tasks = Checklists.list_tasks(user)

      # Should come back sorted by id: First (aaaa...) before Second (zzzz...)
      assert [%Task{name: "First"}, %Task{name: "Second"}] = tasks
    end

    test "list_tasks/1 returns empty list for user with no tasks", %{user: user} do
      assert Checklists.list_tasks(user) == []
    end

    test "list_archived_tasks/1 returns only archived tasks", %{user: user} do
      _active = task_fixture(user, %{name: "Active"})
      archived = task_fixture(user, %{name: "Archived", archived: true})

      tasks = Checklists.list_archived_tasks(user)

      assert length(tasks) == 1
      assert hd(tasks).id == archived.id
    end

    test "create_task/2 creates a task with valid attrs", %{user: user} do
      attrs = %{name: "Take meds"}

      assert {:ok, %Task{} = task} = Checklists.create_task(user, attrs)
      assert task.name == "Take meds"
      assert task.user_id == user.id
      assert task.archived == false
      assert task.visibility == :public
      assert task.position != nil
    end

    test "create_task/2 assigns position at end of list", %{user: user} do
      {:ok, task1} = Checklists.create_task(user, %{name: "First"})
      {:ok, task2} = Checklists.create_task(user, %{name: "Second"})

      assert task2.position > task1.position
    end

    test "create_task/2 returns error for missing name", %{user: user} do
      assert {:error, changeset} = Checklists.create_task(user, %{})
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end

    test "get_task!/2 returns task for correct user", %{user: user} do
      task = task_fixture(user)

      assert Checklists.get_task!(user, task.id).id == task.id
    end

    test "get_task!/2 raises for wrong user", %{user: user} do
      other_user = Habitlist.AccountsFixtures.user_fixture()
      task = task_fixture(other_user)

      assert_raise Ecto.NoResultsError, fn ->
        Checklists.get_task!(user, task.id)
      end
    end

    test "update_task/2 updates task fields", %{user: user} do
      task = task_fixture(user, %{name: "Old name"})

      assert {:ok, updated} = Checklists.update_task(task, %{name: "New name"})
      assert updated.name == "New name"
      assert updated.name_updated_at != nil
    end

    test "update_task/2 sets per-field timestamps", %{user: user} do
      task = task_fixture(user)
      now = DateTime.utc_now(:microsecond)

      {:ok, updated} = Checklists.update_task(task, %{name: "Changed"})

      assert DateTime.compare(updated.name_updated_at, now) in [:eq, :gt]
    end

    test "toggle_archived/2 archives a task", %{user: user} do
      task = task_fixture(user)

      assert {:ok, archived} = Checklists.toggle_archived(task, true)
      assert archived.archived == true
      assert archived.archived_updated_at != nil
    end

    test "toggle_archived/2 unarchives a task", %{user: user} do
      task = task_fixture(user, %{archived: true})

      assert {:ok, unarchived} = Checklists.toggle_archived(task, false)
      assert unarchived.archived == false
    end
  end
end
