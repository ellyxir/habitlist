defmodule HabitlistWeb.TodayLive do
  @moduledoc """
  LiveView for the main daily checklist page.

  Displays tasks with completion checkboxes for the currently viewed date
  (defaulting to today). Users can navigate between dates using prev/next
  arrows and a "Today" button to return to the current date.

  Task items are streamed as `{task, completed}` tuples where `completed`
  is a boolean indicating the completion status for the viewed date.

  ## Date Navigation

  - The URL `/today` shows the current date
  - The URL `/today/2026-03-01` shows a specific date
  - Navigation arrows move forward/backward one day
  - The "Today" button appears when viewing a non-current date

  ## Auto Date Refresh

  At midnight UTC, if the user is viewing "today", the view automatically
  switches to the new day. If viewing a specific past/future date, the user
  stays on that date.

  ## PubSub

  Subscribes to user-scoped topics for real-time sync across tabs/devices:
  - `user:{id}:tasks` - Task create/update/archive events
  - `user:{id}:completions` - Completion toggle events
  """
  use HabitlistWeb, :live_view

  alias Habitlist.Checklists

  @typedoc "A task paired with its completion status for today"
  @type task_with_completion :: {Checklists.Task.t(), boolean()}

  @impl true
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      subscribe(socket.assigns.current_scope.user.id)
      schedule_midnight_check()
    end

    socket =
      socket
      |> assign(:today, Date.utc_today())
      |> assign(:viewing_date, Date.utc_today())
      |> assign(:editing_task_id, nil)
      |> assign(:new_task_form, to_form(%{"name" => ""}, as: :task))
      |> assign(:form_reset_counter, 0)
      |> stream_configure(:tasks, dom_id: &task_dom_id/1)

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), String.t(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_params(%{"date" => date_string}, _uri, socket) do
    case Date.from_iso8601(date_string) do
      {:ok, date} ->
        {:noreply, load_date(socket, date)}

      {:error, _} ->
        {:noreply, push_patch(socket, to: ~p"/today")}
    end
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, load_date(socket, Date.utc_today())}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6">
        <.header>
          <div class="flex items-center gap-2">
            <button
              id="date-nav-prev"
              phx-click="navigate"
              phx-value-direction="prev"
              class="btn btn-ghost btn-sm"
              aria-label="Previous day"
            >
              <.icon name="hero-chevron-left" class="size-5" />
            </button>
            <span id="viewing-date" class="min-w-32 sm:min-w-48 text-center">
              {format_date(@viewing_date)}
            </span>
            <button
              id="date-nav-next"
              phx-click="navigate"
              phx-value-direction="next"
              class="btn btn-ghost btn-sm"
              aria-label="Next day"
            >
              <.icon name="hero-chevron-right" class="size-5" />
            </button>
          </div>
          <:actions>
            <button
              :if={@viewing_date != @today}
              id="goto-today-btn"
              phx-click="goto_today"
              class="btn btn-outline btn-sm"
            >
              Today
            </button>
          </:actions>
        </.header>

        <div id="tasks" phx-update="stream" phx-hook="Sortable" class="space-y-2">
          <div id="tasks-empty" class="hidden only:block text-base-content/60 text-center py-8">
            No tasks yet. Add one below.
          </div>

          <div
            :for={{dom_id, {task, completed}} <- @streams.tasks}
            id={dom_id}
            data-completed={to_string(completed)}
            data-task-name={task.name}
            class={[
              "flex items-center gap-3 p-3 rounded-lg",
              "bg-base-200 hover:bg-base-300 transition-colors",
              "group"
            ]}
          >
            <span
              class="drag-handle cursor-grab active:cursor-grabbing touch-none text-base-content/40 hover:text-base-content/70"
              aria-label="Drag to reorder"
            >
              <.icon name="hero-bars-2" class="size-5" />
            </span>

            <input
              type="checkbox"
              id={"task-#{task.id}-checkbox"}
              checked={completed}
              phx-click="toggle_completion"
              phx-value-task-id={task.id}
              class="checkbox checkbox-sm"
            />

            <%= if @editing_task_id == task.id do %>
              <.form
                for={to_form(%{"name" => task.name}, as: :task)}
                id={"task-#{task.id}-edit-form"}
                phx-submit="update_task"
                phx-value-task-id={task.id}
                class="flex-1"
              >
                <input
                  type="text"
                  id={"task-#{task.id}-edit-input"}
                  name="task[name]"
                  value={task.name}
                  maxlength="255"
                  phx-keydown="cancel_edit"
                  phx-key="Escape"
                  phx-blur="cancel_edit"
                  class="input input-sm w-full"
                  autofocus
                  phx-mounted={JS.focus()}
                />
              </.form>
            <% else %>
              <span
                id={"task-#{task.id}-name"}
                phx-click="start_edit"
                phx-value-task-id={task.id}
                class={[
                  "flex-1 cursor-pointer",
                  completed && "line-through text-base-content/50"
                ]}
              >
                {task.name}
              </span>
            <% end %>

            <button
              id={"task-#{task.id}-archive"}
              phx-click="archive_task"
              phx-value-task-id={task.id}
              data-confirm="Archive this task?"
              class={[
                "btn btn-ghost btn-xs",
                "opacity-0 group-hover:opacity-100 focus:opacity-100 transition-opacity"
              ]}
              aria-label="Archive task"
            >
              <.icon name="hero-archive-box" class="size-4" />
            </button>
          </div>
        </div>

        <.form for={@new_task_form} id="new-task-form" phx-submit="add_task" class="flex gap-2">
          <.input
            field={@new_task_form[:name]}
            id={"new-task-input-#{@form_reset_counter}"}
            placeholder="Add a new task..."
            maxlength="255"
            class="input input-bordered flex-1"
            phx-mounted={JS.focus()}
          />
          <button type="submit" class="btn btn-primary">
            <.icon name="hero-plus" class="size-4" /> Add
          </button>
        </.form>
      </div>
    </Layouts.app>
    """
  end

  # Event Handlers

  @impl true
  def handle_event("navigate", %{"direction" => "prev"}, socket) do
    new_date = Date.add(socket.assigns.viewing_date, -1)
    {:noreply, push_patch(socket, to: "/today/#{Date.to_iso8601(new_date)}")}
  end

  @impl true
  def handle_event("navigate", %{"direction" => "next"}, socket) do
    new_date = Date.add(socket.assigns.viewing_date, 1)
    {:noreply, push_patch(socket, to: "/today/#{Date.to_iso8601(new_date)}")}
  end

  @impl true
  def handle_event("goto_today", _params, socket) do
    {:noreply, push_patch(socket, to: ~p"/today")}
  end

  @impl true
  def handle_event("toggle_completion", %{"task-id" => task_id}, socket) do
    user = socket.assigns.current_scope.user
    viewing_date = socket.assigns.viewing_date

    task = Checklists.get_task!(user, task_id)
    completions = Checklists.get_completions_for_date(user, viewing_date)
    current_completed = task_completed?(completions, task.id)
    new_completed = not current_completed

    case Checklists.toggle_completion(user, task, viewing_date, new_completed) do
      {:ok, _completion} ->
        # Context broadcasts; handle_info will update the stream
        {:noreply, socket}

      {:error, _changeset} ->
        # LWW conflict - refresh actual state from DB
        refreshed_completions = Checklists.get_completions_for_date(user, viewing_date)
        actual_completed = task_completed?(refreshed_completions, task.id)
        {:noreply, stream_insert(socket, :tasks, {task, actual_completed})}
    end
  end

  @impl true
  def handle_event("add_task", %{"task" => %{"name" => name}}, socket) do
    socket =
      case String.trim(name) do
        "" ->
          socket

        trimmed_name ->
          user = socket.assigns.current_scope.user

          case Checklists.create_task(user, %{name: trimmed_name}) do
            {:ok, _task} ->
              # Context broadcasts; handle_info will update the stream
              socket
              |> assign(:new_task_form, to_form(%{"name" => ""}, as: :task))
              |> update(:form_reset_counter, &(&1 + 1))

            {:error, _changeset} ->
              put_flash(socket, :error, "Could not create task")
          end
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("start_edit", %{"task-id" => task_id}, socket) do
    user = socket.assigns.current_scope.user
    viewing_date = socket.assigns.viewing_date

    task = Checklists.get_task!(user, task_id)
    completions = Checklists.get_completions_for_date(user, viewing_date)
    completed = task_completed?(completions, task.id)

    socket =
      socket
      |> assign(:editing_task_id, task.id)
      |> stream_insert(:tasks, {task, completed})

    {:noreply, socket}
  end

  @impl true
  def handle_event("cancel_edit", %{"key" => key}, socket) when key != "Escape" do
    # Ignore other key events (only Escape should cancel)
    {:noreply, socket}
  end

  @impl true
  def handle_event("cancel_edit", _params, socket) do
    # Handles both Escape key and blur events
    socket =
      case socket.assigns.editing_task_id do
        nil ->
          socket

        task_id ->
          user = socket.assigns.current_scope.user
          viewing_date = socket.assigns.viewing_date
          task = Checklists.get_task!(user, task_id)
          completions = Checklists.get_completions_for_date(user, viewing_date)
          completed = task_completed?(completions, task.id)

          socket
          |> assign(:editing_task_id, nil)
          |> stream_insert(:tasks, {task, completed})
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("update_task", %{"task-id" => task_id, "task" => %{"name" => name}}, socket) do
    socket =
      case String.trim(name) do
        "" ->
          assign(socket, :editing_task_id, nil)

        trimmed_name ->
          user = socket.assigns.current_scope.user
          task = Checklists.get_task!(user, task_id)

          case Checklists.update_task(task, %{name: trimmed_name}) do
            {:ok, _updated_task} ->
              # Context broadcasts; handle_info will update the stream
              assign(socket, :editing_task_id, nil)

            {:error, _changeset} ->
              socket
              |> assign(:editing_task_id, nil)
              |> put_flash(:error, "Could not update task")
          end
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("archive_task", %{"task-id" => task_id}, socket) do
    user = socket.assigns.current_scope.user
    task = Checklists.get_task!(user, task_id)

    case Checklists.toggle_archived(task, true) do
      {:ok, _archived_task} ->
        # Context broadcasts; handle_info will update the stream
        {:noreply, put_flash(socket, :info, "Task archived")}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Could not archive task")}
    end
  end

  @impl true
  def handle_event(
        "reorder",
        %{"id" => id, "before_id" => before_id, "after_id" => after_id},
        socket
      ) do
    user = socket.assigns.current_scope.user
    task = Checklists.get_task!(user, id)

    before_task = if before_id, do: Checklists.get_task!(user, before_id), else: nil
    after_task = if after_id, do: Checklists.get_task!(user, after_id), else: nil

    case Checklists.reorder_task(task, before_task, after_task) do
      {:ok, _updated_task} ->
        # Context broadcasts via update_task; handle_info will update the stream
        {:noreply, socket}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Could not reorder task")}
    end
  end

  # PubSub Handlers

  @impl true
  def handle_info({:task_created, task}, socket) do
    {:noreply, stream_insert(socket, :tasks, {task, false})}
  end

  @impl true
  def handle_info({:task_updated, task}, socket) do
    viewing_date = socket.assigns.viewing_date
    user = socket.assigns.current_scope.user
    completions = Checklists.get_completions_for_date(user, viewing_date)
    completed = task_completed?(completions, task.id)

    {:noreply, stream_insert(socket, :tasks, {task, completed})}
  end

  @impl true
  def handle_info({:task_archived, task}, socket) do
    {:noreply, stream_delete(socket, :tasks, {task, false})}
  end

  @impl true
  def handle_info({:tasks_reordered, _task}, socket) do
    # Reordering requires a full stream reset to reflect new positions
    user = socket.assigns.current_scope.user
    viewing_date = socket.assigns.viewing_date
    tasks = Checklists.list_tasks(user)
    completions = Checklists.get_completions_for_date(user, viewing_date)

    {:noreply, stream(socket, :tasks, tasks_with_completions(tasks, completions), reset: true)}
  end

  @impl true
  def handle_info({:task_unarchived, task}, socket) do
    viewing_date = socket.assigns.viewing_date
    user = socket.assigns.current_scope.user
    completions = Checklists.get_completions_for_date(user, viewing_date)
    completed = task_completed?(completions, task.id)

    {:noreply, stream_insert(socket, :tasks, {task, completed})}
  end

  @impl true
  def handle_info({:completion_toggled, task_id, date, completed}, socket) do
    # Only update if the completion is for the date we're currently viewing
    if date == socket.assigns.viewing_date do
      user = socket.assigns.current_scope.user

      # Fetch fresh task data in case it was also updated
      case fetch_task(user, task_id) do
        {:ok, task} ->
          {:noreply, stream_insert(socket, :tasks, {task, completed})}

        :error ->
          # Task may have been archived/deleted
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(:check_date, socket) do
    new_date = Date.utc_today()
    # Reschedule for the next midnight
    schedule_midnight_check()
    {:noreply, maybe_refresh_date(socket, new_date)}
  end

  # For testing: allow passing a specific date
  @impl true
  def handle_info({:check_date, %Date{} = new_date}, socket) do
    {:noreply, maybe_refresh_date(socket, new_date)}
  end

  # Private functions

  @spec subscribe(integer()) :: :ok
  defp subscribe(user_id) do
    Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user_id}:tasks")
    Phoenix.PubSub.subscribe(Habitlist.PubSub, "user:#{user_id}:completions")
  end

  @spec schedule_midnight_check() :: reference()
  defp schedule_midnight_check do
    Process.send_after(self(), :check_date, ms_until_midnight())
  end

  @spec ms_until_midnight() :: non_neg_integer()
  defp ms_until_midnight do
    now = DateTime.utc_now()
    midnight = DateTime.new!(Date.add(DateTime.to_date(now), 1), ~T[00:00:00], "Etc/UTC")
    DateTime.diff(midnight, now, :millisecond)
  end

  @spec fetch_task(Habitlist.Accounts.User.t(), Ecto.UUID.t()) ::
          {:ok, Checklists.Task.t()} | :error
  defp fetch_task(user, task_id) do
    {:ok, Checklists.get_task!(user, task_id)}
  rescue
    Ecto.NoResultsError -> :error
  end

  @spec task_completed?(map(), Ecto.UUID.t()) :: boolean()
  defp task_completed?(completions, task_id) do
    case Map.get(completions, task_id) do
      %{completed: true} -> true
      _ -> false
    end
  end

  @spec tasks_with_completions([Checklists.Task.t()], map()) :: [task_with_completion()]
  defp tasks_with_completions(tasks, completions) do
    Enum.map(tasks, fn task ->
      {task, task_completed?(completions, task.id)}
    end)
  end

  @spec format_date(Date.t()) :: String.t()
  defp format_date(date) do
    Calendar.strftime(date, "%A, %B %-d")
  end

  @spec task_dom_id(task_with_completion()) :: String.t()
  defp task_dom_id({task, _completed}) do
    "task-#{task.id}"
  end

  @spec load_date(Phoenix.LiveView.Socket.t(), Date.t()) :: Phoenix.LiveView.Socket.t()
  defp load_date(socket, %Date{} = date) do
    user = socket.assigns.current_scope.user
    tasks = Checklists.list_tasks(user)
    completions = Checklists.get_completions_for_date(user, date)

    socket
    |> assign(:viewing_date, date)
    |> stream(:tasks, tasks_with_completions(tasks, completions), reset: true)
  end

  @spec maybe_refresh_date(Phoenix.LiveView.Socket.t(), Date.t()) :: Phoenix.LiveView.Socket.t()
  defp maybe_refresh_date(%{assigns: %{today: date}} = socket, date), do: socket

  defp maybe_refresh_date(socket, %Date{} = new_date) do
    old_today = socket.assigns.today
    was_viewing_today = socket.assigns.viewing_date == old_today

    socket = assign(socket, :today, new_date)

    # If the user was viewing "today", navigate to the new today
    if was_viewing_today do
      load_date(socket, new_date)
    else
      # User was viewing a specific past/future date, keep them there
      socket
    end
  end
end
