import { showAlert } from "./ui.js";
import { validateTodoInput } from "./todo-validation.js";

export function initCreateModal(elements, { onCreate }) {
	let pending = false;

	function reset() {
		elements.createForm.reset();
		showAlert(elements.createError, "");
	}

	function setPending(value) {
		pending = value;
		elements.createSubmit.disabled = value;
		elements.createSubmit.textContent = value ? "Adding..." : "Add todo";
		elements.createCancel.disabled = value;
		elements.createClose.disabled = value;
	}

	function finishClose() {
		reset();
		elements.openCreateButton.focus();
	}

	function open() {
		if (pending || elements.createModal.open) return;
		reset();
		elements.createModal.showModal();
		elements.createTitle.focus();
	}

	function close() {
		if (!elements.createModal.open) return;
		elements.createModal.close();
		finishClose();
	}

	elements.openCreateButton.addEventListener("click", open);
	elements.createCancel.addEventListener("click", () => {
		if (!pending) close();
	});
	elements.createClose.addEventListener("click", () => {
		if (!pending) close();
	});
	elements.createModal.addEventListener("click", (event) => {
		if (event.target === elements.createModal && !pending) {
			close();
		}
	});
	elements.createModal.addEventListener("cancel", (event) => {
		if (pending) {
			event.preventDefault();
		}
	});
	elements.createModal.addEventListener("close", finishClose);

	elements.createTitle.addEventListener("input", () => {
		showAlert(elements.createError, "");
	});
	elements.createDescription.addEventListener("input", () => {
		showAlert(elements.createError, "");
	});

	elements.createForm.addEventListener("submit", async (event) => {
		event.preventDefault();
		if (pending) return;

		showAlert(elements.createError, "");
		const result = validateTodoInput(
			elements.createTitle.value,
			elements.createDescription.value
		);
		if (!result.valid) {
			showAlert(elements.createError, result.message);
			if (result.field === "description") {
				elements.createDescription.focus();
			} else {
				elements.createTitle.focus();
			}
			return;
		}

		setPending(true);
		try {
			await onCreate(result);
		} finally {
			setPending(false);
		}
	});

	return { open, close, reset };
}
