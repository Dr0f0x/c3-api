import { createEditForm } from "./todo-edit-form.js";

export function focusEditInput(elements) {
	const input = elements.todoList.querySelector(".edit-form input");
	if (input) {
		input.focus();
		input.setSelectionRange(input.value.length, input.value.length);
	}
}

function showListMessage(elements, message, action) {
	const element = elements.listMessage;
	element.replaceChildren();

	const text = document.createElement("span");
	text.textContent = message;
	element.appendChild(text);

	if (action) {
		element.appendChild(action);
	}
	element.hidden = false;
}

function hideListMessage(elements) {
	elements.listMessage.replaceChildren();
	elements.listMessage.hidden = true;
}

function createTodoItem(todo, state, actions) {
	const item = document.createElement("li");
	item.className = "todo-item" + (todo.completed ? " completed" : "");
	item.dataset.todoId = todo.id;

	const checkbox = document.createElement("input");
	checkbox.type = "checkbox";
	checkbox.className = "todo-toggle";
	checkbox.checked = Boolean(todo.completed);
	checkbox.setAttribute(
		"aria-label",
		todo.completed
			? 'Mark "' + todo.title + '" as active'
			: 'Mark "' + todo.title + '" as completed'
	);
	checkbox.addEventListener("change", () => {
		actions.onToggle(todo, checkbox);
	});
	item.appendChild(checkbox);

	if (state.editingId === todo.id) {
		item.appendChild(
			createEditForm(todo, {
				onSave: (current, titleInput, descriptionInput, saveButton) => {
					actions.onSaveEdit(current, titleInput, descriptionInput, saveButton);
				},
				onCancel: () => {
					actions.onCancelEdit();
				},
			})
		);
		return item;
	}

	const content = document.createElement("div");
	content.className = "todo-content";

	const title = document.createElement("h3");
	title.className = "todo-title";
	title.textContent = todo.title;
	content.appendChild(title);

	if (typeof todo.description === "string" && todo.description.trim().length > 0) {
		const description = document.createElement("p");
		description.className = "todo-description";
		description.textContent = todo.description;
		content.appendChild(description);
	}
	item.appendChild(content);

	const actionsNode = document.createElement("div");
	actionsNode.className = "todo-actions";

	const editButton = document.createElement("button");
	editButton.type = "button";
	editButton.className = "btn ghost btn-small";
	editButton.textContent = "Edit";
	editButton.setAttribute("aria-label", "Edit " + todo.title);
	editButton.addEventListener("click", () => {
		actions.onEdit(todo);
	});

	const deleteButton = document.createElement("button");
	deleteButton.type = "button";
	deleteButton.className = "btn danger btn-small";
	deleteButton.textContent = "Delete";
	deleteButton.setAttribute("aria-label", "Delete " + todo.title);
	deleteButton.addEventListener("click", () => {
		actions.onDelete(todo, deleteButton);
	});

	actionsNode.appendChild(editButton);
	actionsNode.appendChild(deleteButton);
	item.appendChild(actionsNode);

	return item;
}

export function renderTodos({ state, elements, actions }) {
	const total = state.todos.length;
	const active = state.todos.filter((todo) => !todo.completed).length;
	const completed = total - active;

	elements.filterAllCount.textContent = String(total);
	elements.filterActiveCount.textContent = String(active);
	elements.filterCompletedCount.textContent = String(completed);

	for (const button of elements.filterButtons) {
		const isActive = button.dataset.filter === state.filter;
		button.classList.toggle("active", isActive);
		button.setAttribute("aria-pressed", isActive ? "true" : "false");
	}

	elements.todoList.replaceChildren();

	if (state.loading) {
		showListMessage(elements, "Loading todos...");
		return;
	}

	if (state.listError) {
		const retry = document.createElement("button");
		retry.type = "button";
		retry.className = "btn ghost btn-small";
		retry.textContent = "Try again";
		retry.addEventListener("click", () => {
			actions.onRetry();
		});
		showListMessage(elements, state.listError, retry);
		return;
	}

	const visible = state.todos.filter((todo) => {
		if (state.filter === "active") return !todo.completed;
		if (state.filter === "completed") return todo.completed;
		return true;
	});

	if (visible.length === 0) {
		if (total === 0) {
			showListMessage(elements, "No todos yet. Create your first task to get started.");
		} else if (state.filter === "active") {
			showListMessage(elements, "All tasks are complete.");
		} else if (state.filter === "completed") {
			showListMessage(elements, "No completed tasks yet.");
		} else {
			showListMessage(elements, "Nothing to show.");
		}
		return;
	}

	hideListMessage(elements);
	const fragment = document.createDocumentFragment();
	for (const todo of visible) {
		fragment.appendChild(createTodoItem(todo, state, actions));
	}
	elements.todoList.appendChild(fragment);
}
