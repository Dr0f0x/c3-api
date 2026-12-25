import { api } from "./api.js";
import { goToLogin } from "./navigation.js";
import { initTheme } from "./theme.js";
import { initCreateModal } from "./todo-create-modal.js";
import { focusEditInput, renderTodos } from "./todo-view.js";
import { showAlert } from "./ui.js";
import { validateTodoInput } from "./todo-validation.js";

const state = {
	user: null,
	todos: [],
	filter: "all",
	editingId: null,
	loading: false,
	listError: null,
	logoutPending: false,
};

const elements = {
	bootView: document.getElementById("boot-view"),
	bootMessage: document.getElementById("boot-message"),
	appView: document.getElementById("app-view"),
	welcomeHeading: document.getElementById("welcome-heading"),
	userAvatar: document.getElementById("user-avatar"),
	userDisplayName: document.getElementById("user-display-name"),
	userUsername: document.getElementById("user-username"),
	logoutButton: document.getElementById("logout-button"),
	appError: document.getElementById("app-error"),
	openCreateButton: document.getElementById("open-create-modal"),
	createModal: document.getElementById("create-modal"),
	createForm: document.getElementById("create-form"),
	createTitle: document.getElementById("todo-title"),
	createDescription: document.getElementById("todo-description"),
	createSubmit: document.getElementById("create-submit"),
	createCancel: document.getElementById("create-cancel"),
	createClose: document.getElementById("create-close"),
	createError: document.getElementById("create-error"),
	filterButtons: Array.from(document.querySelectorAll("[data-filter]")),
	filterAllCount: document.getElementById("filter-all-count"),
	filterActiveCount: document.getElementById("filter-active-count"),
	filterCompletedCount: document.getElementById("filter-completed-count"),
	todoError: document.getElementById("todo-error"),
	listMessage: document.getElementById("list-message"),
	todoList: document.getElementById("todo-list"),
};

const actions = {
	onRetry: () => {
		void loadTodos();
	},
	onToggle: (todo, checkbox) => {
		void toggleTodo(todo, checkbox);
	},
	onEdit: (todo) => {
		state.editingId = todo.id;
		showAlert(elements.todoError, "");
		render();
		focusEditInput(elements);
	},
	onCancelEdit: () => {
		state.editingId = null;
		showAlert(elements.todoError, "");
		render();
	},
	onSaveEdit: (todo, titleInput, descriptionInput, saveButton) => {
		void saveTodoEdit(todo, titleInput, descriptionInput, saveButton);
	},
	onDelete: (todo, deleteButton) => {
		void deleteTodo(todo, deleteButton);
	},
};

function render() {
	renderTodos({ state, elements, actions });
}

const createModal = initCreateModal(elements, {
	onCreate: createTodo,
});

function showBootError(message) {
	elements.bootMessage.textContent = message;
	elements.bootMessage.classList.add("error");
}

function showApp(user) {
	state.user = user;
	state.todos = [];
	state.filter = "all";
	state.editingId = null;
	state.loading = false;
	state.listError = null;

	const displayName =
		typeof user.displayName === "string" && user.displayName.trim()
			? user.displayName.trim()
			: user.username;
	const initial = displayName.trim().charAt(0).toUpperCase() || "?";

	elements.bootView.hidden = true;
	elements.appView.hidden = false;
	elements.welcomeHeading.textContent = "Welcome, " + displayName + ".";
	elements.userAvatar.textContent = initial;
	elements.userDisplayName.textContent = displayName;
	elements.userUsername.textContent = "@" + user.username;
	elements.logoutButton.disabled = false;
	elements.logoutButton.textContent = "Sign out";
	showAlert(elements.appError, "");
	showAlert(elements.todoError, "");
	createModal.reset();
}

function updateTodoInState(updated) {
	const index = state.todos.findIndex((todo) => todo.id === updated.id);
	if (index >= 0) {
		state.todos[index] = updated;
	}
}

function handleSessionExpired() {
	goToLogin("expired");
}

async function loadTodos() {
	state.loading = true;
	state.listError = null;
	showAlert(elements.todoError, "");
	render();

	try {
		const data = await api("/api/todos");
		const todos = data && Array.isArray(data.todos) ? data.todos : [];
		state.todos = todos;
		state.loading = false;
		render();
	} catch (err) {
		state.loading = false;
		if (err.status === 401) {
			handleSessionExpired();
			return;
		}
		state.listError = err.message || "Could not load todos.";
		render();
	}
}

async function toggleTodo(todo, checkbox) {
	checkbox.disabled = true;
	showAlert(elements.todoError, "");

	try {
		const updated = await api("/api/todos/" + encodeURIComponent(todo.id), {
			method: "PATCH",
			body: { completed: checkbox.checked },
		});
		updateTodoInState(updated);
		render();
	} catch (err) {
		checkbox.checked = !checkbox.checked;
		checkbox.disabled = false;
		if (err.status === 401) {
			handleSessionExpired();
			return;
		}
		showAlert(elements.todoError, err.message || "Could not update todo.");
	}
}

async function saveTodoEdit(todo, titleInput, descriptionInput, saveButton) {
	const result = validateTodoInput(titleInput.value, descriptionInput.value);
	showAlert(elements.todoError, "");

	if (!result.valid) {
		showAlert(elements.todoError, result.message);
		if (result.field === "description") {
			descriptionInput.focus();
		} else {
			titleInput.focus();
		}
		return;
	}

	saveButton.disabled = true;
	saveButton.textContent = "Saving...";

	try {
		const updated = await api("/api/todos/" + encodeURIComponent(todo.id), {
			method: "PUT",
			body: {
				title: result.title,
				description: result.description,
				completed: todo.completed,
			},
		});
		updateTodoInState(updated);
		state.editingId = null;
		showAlert(elements.todoError, "");
		render();
	} catch (err) {
		saveButton.disabled = false;
		saveButton.textContent = "Save";
		if (err.status === 401) {
			handleSessionExpired();
			return;
		}
		showAlert(elements.todoError, err.message || "Could not save todo.");
	}
}

async function deleteTodo(todo, deleteButton) {
	showAlert(elements.todoError, "");
	deleteButton.disabled = true;

	try {
		await api("/api/todos/" + encodeURIComponent(todo.id), {
			method: "DELETE",
		});
		state.todos = state.todos.filter((item) => item.id !== todo.id);
		if (state.editingId === todo.id) {
			state.editingId = null;
		}
		render();
	} catch (err) {
		deleteButton.disabled = false;
		if (err.status === 401) {
			handleSessionExpired();
			return;
		}
		showAlert(elements.todoError, err.message || "Could not delete todo.");
	}
}

async function createTodo(result) {
	try {
		const created = await api("/api/todos", {
			method: "POST",
			body: {
				title: result.title,
				description: result.description,
				completed: false,
			},
		});
		state.todos.push(created);
		state.filter = "all";
		state.editingId = null;
		showAlert(elements.todoError, "");
		render();
		createModal.close();
	} catch (err) {
		if (err.status === 401) {
			handleSessionExpired();
			return;
		}
		showAlert(elements.createError, err.message || "Could not add todo.");
	}
}

async function handleLogout() {
	if (state.logoutPending) return;

	state.logoutPending = true;
	elements.logoutButton.disabled = true;
	elements.logoutButton.textContent = "Signing out...";
	showAlert(elements.appError, "");

	try {
		await api("/api/auth/logout", { method: "POST" });
		goToLogin();
	} catch (err) {
		state.logoutPending = false;
		elements.logoutButton.disabled = false;
		elements.logoutButton.textContent = "Sign out";
		showAlert(elements.appError, err.message || "Could not sign out.");
	}
}

function bindEvents() {
	elements.logoutButton.addEventListener("click", () => {
		void handleLogout();
	});

	for (const button of elements.filterButtons) {
		button.addEventListener("click", () => {
			const filter = button.dataset.filter;
			if (filter === "all" || filter === "active" || filter === "completed") {
				state.filter = filter;
				render();
			}
		});
	}
}

async function init() {
	initTheme();
	bindEvents();

	try {
		const user = await api("/api/auth/session");
		showApp(user);
		await loadTodos();
	} catch (err) {
		if (err.status === 401) {
			goToLogin();
			return;
		}
		showBootError(err.message || "Unable to reach the server.");
	}
}

void init();
