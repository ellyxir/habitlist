defmodule HabitlistWeb.TodayLive do
  @moduledoc """
  LiveView for the main daily checklist page.

  Displays today's tasks with completion checkboxes, inline editing,
  and the ability to add/archive tasks.

  Task items are streamed as `{task, completed}` tuples where `completed`
  is a boolean indicating the completion status for today's date.
  """
  use HabitlistWeb, :live_view

  alias Habitlist.Checklists

  @typedoc "A task paired with its completion status for today"
  @type task_with_completion :: {Checklists.Task.t(), boolean()}

  @impl true
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user
    today = Date.utc_today()

    tasks = Checklists.list_tasks(user)
    completions = Checklists.get_completions_for_date(user, today)

    socket =
      socket
      |> assign(:today, today)
      |> assign(:editing_task_id, nil)
      |> assign(:new_task_form, to_form(%{"name" => ""}, as: :task))
      |> stream_configure(:tasks, dom_id: &task_dom_id/1)
      |> stream(:tasks, tasks_with_completions(tasks, completions))

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6">
        <.header>
          <span id="today-date">{format_date(@today)}</span>
        </.header>

        <div id="tasks" phx-update="stream" class="space-y-2">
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
                  phx-keydown="cancel_edit"
                  phx-key="Escape"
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
            id="new-task-input"
            placeholder="Add a new task..."
            class="input input-bordered flex-1"
          />
          <button type="submit" class="btn btn-primary">
            <.icon name="hero-plus" class="size-4" /> Add
          </button>
        </.form>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("toggle_completion", %{"task-id" => task_id}, socket) do
    user = socket.assigns.current_scope.user
    today = socket.assigns.today

    task = Checklists.get_task!(user, task_id)
    completions = Checklists.get_completions_for_date(user, today)
    current_completed = task_completed?(completions, task.id)

    {:ok, _completion} = Checklists.toggle_completion(user, task, today, not current_completed)

    {:noreply, stream_insert(socket, :tasks, {task, not current_completed})}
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
            {:ok, task} ->
              socket
              |> stream_insert(:tasks, {task, false})
              |> assign(:new_task_form, to_form(%{"name" => ""}, as: :task))

            {:error, _changeset} ->
              socket
          end
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("start_edit", %{"task-id" => task_id}, socket) do
    user = socket.assigns.current_scope.user
    today = socket.assigns.today

    task = Checklists.get_task!(user, task_id)
    completions = Checklists.get_completions_for_date(user, today)
    completed = task_completed?(completions, task.id)

    socket =
      socket
      |> assign(:editing_task_id, task_id)
      |> stream_insert(:tasks, {task, completed})

    {:noreply, socket}
  end

  @impl true
  def handle_event("cancel_edit", %{"key" => "Escape"}, socket) do
    socket =
      case socket.assigns.editing_task_id do
        nil ->
          socket

        task_id ->
          user = socket.assigns.current_scope.user
          today = socket.assigns.today
          task = Checklists.get_task!(user, task_id)
          completions = Checklists.get_completions_for_date(user, today)
          completed = task_completed?(completions, task.id)

          socket
          |> assign(:editing_task_id, nil)
          |> stream_insert(:tasks, {task, completed})
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("cancel_edit", _params, socket) do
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
          today = socket.assigns.today
          task = Checklists.get_task!(user, task_id)

          case Checklists.update_task(task, %{name: trimmed_name}) do
            {:ok, updated_task} ->
              completions = Checklists.get_completions_for_date(user, today)
              completed = task_completed?(completions, task.id)

              socket
              |> stream_insert(:tasks, {updated_task, completed})
              |> assign(:editing_task_id, nil)

            {:error, _changeset} ->
              assign(socket, :editing_task_id, nil)
          end
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("archive_task", %{"task-id" => task_id}, socket) do
    user = socket.assigns.current_scope.user
    task = Checklists.get_task!(user, task_id)

    case Checklists.toggle_archived(task, true) do
      {:ok, archived_task} ->
        socket =
          socket
          |> stream_delete(:tasks, {archived_task, false})
          |> put_flash(:info, "Task archived")

        {:noreply, socket}

      {:error, _changeset} ->
        {:noreply, socket}
    end
  end

  # Private functions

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
end
