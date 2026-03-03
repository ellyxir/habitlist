defmodule Habitlist.ChecklistsTest do
  use Habitlist.DataCase

  alias Habitlist.Checklists
  alias Habitlist.Checklists.Completion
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

    test "create_task/2 uses provided position", %{user: user} do
      {:ok, task} = Checklists.create_task(user, %{name: "Custom", position: "abc"})

      assert task.position == "abc"
    end

    test "create_task/2 sets all LWW timestamps on create", %{user: user} do
      {:ok, task} = Checklists.create_task(user, %{name: "Test"})

      assert task.name_updated_at != nil
      assert task.position_updated_at != nil
      assert task.visibility_updated_at != nil
      assert task.archived_updated_at != nil
    end

    test "update_task/2 can change visibility", %{user: user} do
      task = task_fixture(user, %{visibility: :public})

      assert {:ok, updated} = Checklists.update_task(task, %{visibility: :private})
      assert updated.visibility == :private
      assert updated.visibility_updated_at != nil
    end

    test "update_task/2 with empty attrs succeeds without timestamp changes", %{user: user} do
      task = task_fixture(user)
      original_name_updated_at = task.name_updated_at

      assert {:ok, updated} = Checklists.update_task(task, %{})
      assert updated.name_updated_at == original_name_updated_at
    end

    test "update_task/2 can change position and sets timestamp", %{user: user} do
      task = task_fixture(user, %{position: "n"})
      original_position_updated_at = task.position_updated_at

      assert {:ok, updated} = Checklists.update_task(task, %{position: "a"})
      assert updated.position == "a"

      assert DateTime.compare(updated.position_updated_at, original_position_updated_at) in [
               :eq,
               :gt
             ]
    end

    test "create_task/2 rejects empty name", %{user: user} do
      assert {:error, changeset} = Checklists.create_task(user, %{name: ""})
      # validate_required triggers first for empty string
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end

    test "create_task/2 rejects name exceeding 255 chars", %{user: user} do
      long_name = String.duplicate("a", 256)

      assert {:error, changeset} = Checklists.create_task(user, %{name: long_name})
      assert %{name: ["should be at most 255 character(s)"]} = errors_on(changeset)
    end

    test "create_task/2 rejects invalid visibility", %{user: user} do
      assert {:error, changeset} =
               Checklists.create_task(user, %{name: "Test", visibility: :invalid})

      assert %{visibility: ["is invalid"]} = errors_on(changeset)
    end

    test "create_task/2 rejects position exceeding 1024 chars", %{user: user} do
      long_position = String.duplicate("a", 1025)

      assert {:error, changeset} =
               Checklists.create_task(user, %{name: "Test", position: long_position})

      assert %{position: ["should be at most 1024 character(s)"]} = errors_on(changeset)
    end

    test "update_task/2 rejects name exceeding 255 chars", %{user: user} do
      task = task_fixture(user)
      long_name = String.duplicate("a", 256)

      assert {:error, changeset} = Checklists.update_task(task, %{name: long_name})
      assert %{name: ["should be at most 255 character(s)"]} = errors_on(changeset)
    end

    test "update_task/2 rejects invalid visibility", %{user: user} do
      task = task_fixture(user)

      assert {:error, changeset} = Checklists.update_task(task, %{visibility: :invalid})
      assert %{visibility: ["is invalid"]} = errors_on(changeset)
    end
  end

  describe "completions" do
    setup do
      user = Habitlist.AccountsFixtures.user_fixture()
      task = task_fixture(user, %{name: "Daily task"})
      %{user: user, task: task}
    end

    test "get_completions_for_date/2 returns empty map when no completions", %{user: user} do
      date = ~D[2026-03-01]

      assert Checklists.get_completions_for_date(user, date) == %{}
    end

    test "get_completions_for_date/2 returns map of task_id to completion", %{
      user: user,
      task: task
    } do
      date = ~D[2026-03-01]
      {:ok, completion} = Checklists.toggle_completion(user, task, date, true)

      completions = Checklists.get_completions_for_date(user, date)

      assert map_size(completions) == 1
      assert completions[task.id].id == completion.id
      assert completions[task.id].completed == true
    end

    test "get_completions_for_date/2 only returns completions for given date", %{
      user: user,
      task: task
    } do
      today = ~D[2026-03-01]
      yesterday = ~D[2026-02-28]

      {:ok, _} = Checklists.toggle_completion(user, task, today, true)
      {:ok, _} = Checklists.toggle_completion(user, task, yesterday, true)

      completions = Checklists.get_completions_for_date(user, today)

      assert map_size(completions) == 1
    end

    test "get_completions_for_date/2 only returns completions for given user", %{
      user: user,
      task: task
    } do
      other_user = Habitlist.AccountsFixtures.user_fixture()
      other_task = task_fixture(other_user, %{name: "Other task"})
      date = ~D[2026-03-01]

      {:ok, _} = Checklists.toggle_completion(user, task, date, true)
      {:ok, _} = Checklists.toggle_completion(other_user, other_task, date, true)

      completions = Checklists.get_completions_for_date(user, date)

      assert map_size(completions) == 1
      assert Map.has_key?(completions, task.id)
    end

    test "toggle_completion/4 creates completion when none exists", %{user: user, task: task} do
      date = ~D[2026-03-01]

      assert {:ok, %Completion{} = completion} =
               Checklists.toggle_completion(user, task, date, true)

      assert completion.user_id == user.id
      assert completion.task_id == task.id
      assert completion.date == date
      assert completion.completed == true
      assert completion.updated_at != nil
    end

    test "toggle_completion/4 updates existing completion", %{user: user, task: task} do
      date = ~D[2026-03-01]

      {:ok, completion1} = Checklists.toggle_completion(user, task, date, true)
      {:ok, completion2} = Checklists.toggle_completion(user, task, date, false)

      # Same record updated
      assert completion1.id == completion2.id
      assert completion2.completed == false
      assert DateTime.compare(completion2.updated_at, completion1.updated_at) in [:gt, :eq]
    end

    test "toggle_completion/4 can complete and uncomplete repeatedly", %{user: user, task: task} do
      date = ~D[2026-03-01]

      {:ok, c1} = Checklists.toggle_completion(user, task, date, true)
      assert c1.completed == true

      {:ok, c2} = Checklists.toggle_completion(user, task, date, false)
      assert c2.completed == false

      {:ok, c3} = Checklists.toggle_completion(user, task, date, true)
      assert c3.completed == true

      # All same record
      assert c1.id == c2.id
      assert c2.id == c3.id
    end

    test "toggle_completion/4 handles multiple tasks on same date", %{user: user, task: task1} do
      task2 = task_fixture(user, %{name: "Second task", position: "z"})
      date = ~D[2026-03-01]

      {:ok, c1} = Checklists.toggle_completion(user, task1, date, true)
      {:ok, c2} = Checklists.toggle_completion(user, task2, date, true)

      # Different records
      assert c1.id != c2.id

      completions = Checklists.get_completions_for_date(user, date)
      assert map_size(completions) == 2
    end

    test "toggle_completion/4 handles same task on different dates", %{user: user, task: task} do
      date1 = ~D[2026-03-01]
      date2 = ~D[2026-03-02]

      {:ok, c1} = Checklists.toggle_completion(user, task, date1, true)
      {:ok, c2} = Checklists.toggle_completion(user, task, date2, true)

      # Different records
      assert c1.id != c2.id
    end

    test "toggle_completion/4 accepts client-provided timestamp", %{user: user, task: task} do
      date = ~D[2026-03-01]
      client_timestamp = ~U[2026-03-01 10:00:00.123456Z]

      {:ok, completion} =
        Checklists.toggle_completion(user, task, date, true, client_timestamp)

      assert completion.updated_at == client_timestamp
    end

    test "toggle_completion/4 uses current time when no timestamp provided", %{
      user: user,
      task: task
    } do
      date = ~D[2026-03-01]
      before = DateTime.utc_now(:microsecond)

      {:ok, completion} = Checklists.toggle_completion(user, task, date, true)

      after_time = DateTime.utc_now(:microsecond)

      assert DateTime.compare(completion.updated_at, before) in [:gt, :eq]
      assert DateTime.compare(completion.updated_at, after_time) in [:lt, :eq]
    end

    test "completions have UUID primary key", %{user: user, task: task} do
      date = ~D[2026-03-01]

      {:ok, completion} = Checklists.toggle_completion(user, task, date, true)

      # UUID format: 8-4-4-4-12 hex chars
      assert String.match?(
               completion.id,
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
             )
    end

    test "toggle_completion/4 rejects stale timestamp (LWW)", %{user: user, task: task} do
      date = ~D[2026-03-01]
      newer_timestamp = ~U[2026-03-01 12:00:00.000000Z]
      older_timestamp = ~U[2026-03-01 10:00:00.000000Z]

      {:ok, _} = Checklists.toggle_completion(user, task, date, true, newer_timestamp)

      # Attempt update with older timestamp should fail
      assert {:error, changeset} =
               Checklists.toggle_completion(user, task, date, false, older_timestamp)

      assert %{updated_at: ["must be newer than existing timestamp"]} = errors_on(changeset)
    end

    test "toggle_completion/4 accepts equal timestamp", %{user: user, task: task} do
      date = ~D[2026-03-01]
      timestamp = ~U[2026-03-01 12:00:00.000000Z]

      {:ok, _} = Checklists.toggle_completion(user, task, date, true, timestamp)

      # Same timestamp should succeed (idempotent)
      assert {:ok, completion} =
               Checklists.toggle_completion(user, task, date, false, timestamp)

      assert completion.completed == false
    end

    test "toggle_completion/4 fails for non-existent task", %{user: user} do
      fake_task = %Task{id: Ecto.UUID.generate(), user_id: user.id}
      date = ~D[2026-03-01]

      # SQLite raises Ecto.ConstraintError for foreign key violations
      assert_raise Ecto.ConstraintError, fn ->
        Checklists.toggle_completion(user, fake_task, date, true)
      end
    end

    test "toggle_completion/4 fails when task belongs to different user", %{user: user} do
      other_user = Habitlist.AccountsFixtures.user_fixture()
      other_task = task_fixture(other_user, %{name: "Other's task"})
      date = ~D[2026-03-01]

      # Pattern match guard prevents mismatched user/task
      assert_raise FunctionClauseError, fn ->
        Checklists.toggle_completion(user, other_task, date, true)
      end
    end
  end

  describe "reorder_task/3" do
    setup do
      user = Habitlist.AccountsFixtures.user_fixture()
      %{user: user}
    end

    test "moves task to beginning when before_task is nil", %{user: user} do
      # Use realistic positions - system starts at "n", not "a"
      task1 = task_fixture(user, %{name: "First", position: "g"})
      task2 = task_fixture(user, %{name: "Second", position: "n"})
      task3 = task_fixture(user, %{name: "Third", position: "z"})

      # Move task3 to the beginning (before task1)
      {:ok, moved} = Checklists.reorder_task(task3, nil, task1)

      assert moved.position < task1.position
      assert moved.position < task2.position
    end

    test "moves task to end when after_task is nil", %{user: user} do
      task1 = task_fixture(user, %{name: "First", position: "g"})
      task2 = task_fixture(user, %{name: "Second", position: "n"})
      task3 = task_fixture(user, %{name: "Third", position: "t"})

      # Move task1 to the end (after task3)
      {:ok, moved} = Checklists.reorder_task(task1, task3, nil)

      assert moved.position > task3.position
      assert moved.position > task2.position
    end

    test "moves task between two other tasks", %{user: user} do
      task1 = task_fixture(user, %{name: "First", position: "g"})
      task2 = task_fixture(user, %{name: "Second", position: "n"})
      task3 = task_fixture(user, %{name: "Third", position: "t"})

      # Move task3 between task1 and task2
      {:ok, moved} = Checklists.reorder_task(task3, task1, task2)

      assert moved.position > task1.position
      assert moved.position < task2.position
    end

    test "updates position_updated_at timestamp", %{user: user} do
      task = task_fixture(user, %{name: "Test", position: "z"})
      original_timestamp = task.position_updated_at

      {:ok, moved} = Checklists.reorder_task(task, nil, nil)

      assert DateTime.compare(moved.position_updated_at, original_timestamp) in [:eq, :gt]
    end

    test "broadcasts tasks_reordered on successful reorder", %{user: user} do
      task = task_fixture(user, %{name: "Test", position: "z"})
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")

      {:ok, moved} = Checklists.reorder_task(task, nil, nil)

      assert_receive {:tasks_reordered, ^moved}
    end

    test "handles moving to same position (no neighbors)", %{user: user} do
      task = task_fixture(user, %{name: "Only task", position: "n"})

      # Move with no neighbors - should still succeed
      {:ok, moved} = Checklists.reorder_task(task, nil, nil)

      assert moved.position == "n"
    end
  end

  describe "pubsub broadcasts" do
    setup do
      user = Habitlist.AccountsFixtures.user_fixture()
      %{user: user}
    end

    test "create_task/2 broadcasts task_created to tasks channel", %{user: user} do
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")

      {:ok, task} = Checklists.create_task(user, %{name: "Test task"})

      assert_receive {:task_created, ^task}
    end

    test "create_task/2 does not broadcast on error", %{user: user} do
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")

      {:error, _changeset} = Checklists.create_task(user, %{name: ""})

      refute_receive {:task_created, _}
    end

    test "update_task/2 broadcasts task_updated to tasks channel", %{user: user} do
      task = task_fixture(user, %{name: "Original"})
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")

      {:ok, updated_task} = Checklists.update_task(task, %{name: "Updated"})

      assert_receive {:task_updated, ^updated_task}
    end

    test "update_task/2 does not broadcast on error", %{user: user} do
      task = task_fixture(user)
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")

      {:error, _changeset} = Checklists.update_task(task, %{name: String.duplicate("a", 256)})

      refute_receive {:task_updated, _}
    end

    test "toggle_archived/2 broadcasts task_archived when archiving", %{user: user} do
      task = task_fixture(user)
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")

      {:ok, archived_task} = Checklists.toggle_archived(task, true)

      assert_receive {:task_archived, ^archived_task}
    end

    test "toggle_archived/2 broadcasts task_unarchived when unarchiving", %{user: user} do
      task = task_fixture(user, %{archived: true})
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:tasks")

      {:ok, unarchived_task} = Checklists.toggle_archived(task, false)

      assert_receive {:task_unarchived, ^unarchived_task}
    end

    test "toggle_completion/4 broadcasts completion_toggled with date to completions channel", %{
      user: user
    } do
      task = task_fixture(user)
      date = ~D[2026-03-01]
      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:completions")

      {:ok, _completion} = Checklists.toggle_completion(user, task, date, true)

      assert_receive {:completion_toggled, task_id, ^date, true}
      assert task_id == task.id
    end

    test "toggle_completion/4 does not broadcast on stale timestamp error", %{user: user} do
      task = task_fixture(user)
      date = ~D[2026-03-01]
      newer_timestamp = ~U[2026-03-01 12:00:00.000000Z]
      older_timestamp = ~U[2026-03-01 10:00:00.000000Z]

      {:ok, _} = Checklists.toggle_completion(user, task, date, true, newer_timestamp)

      Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user.id}:completions")

      {:error, _changeset} =
        Checklists.toggle_completion(user, task, date, false, older_timestamp)

      refute_receive {:completion_toggled, _, _, _}
    end
  end
end
