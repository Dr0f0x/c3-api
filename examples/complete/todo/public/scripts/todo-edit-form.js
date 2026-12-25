import { DESCRIPTION_MAX_LENGTH, TITLE_MAX_LENGTH } from "./todo-validation.js";

export function createEditForm(todo, { onSave, onCancel }) {
	const form = document.createElement("form");
	form.className = "edit-form";
	form.noValidate = true;

	const titleField = document.createElement("div");
	titleField.className = "field";
	const titleLabel = document.createElement("label");
	titleLabel.textContent = "Title";
	titleLabel.htmlFor = "edit-title-" + todo.id;
	const titleInput = document.createElement("input");
	titleInput.id = titleLabel.htmlFor;
	titleInput.type = "text";
	titleInput.maxLength = TITLE_MAX_LENGTH;
	titleInput.required = true;
	titleInput.value = todo.title;
	titleInput.setAttribute("aria-label", "Edit title");
	titleField.appendChild(titleLabel);
	titleField.appendChild(titleInput);

	const descriptionField = document.createElement("div");
	descriptionField.className = "field";
	const descriptionLabel = document.createElement("label");
	descriptionLabel.textContent = "Description";
	descriptionLabel.htmlFor = "edit-description-" + todo.id;
	const descriptionInput = document.createElement("textarea");
	descriptionInput.id = descriptionLabel.htmlFor;
	descriptionInput.rows = 2;
	descriptionInput.maxLength = DESCRIPTION_MAX_LENGTH;
	descriptionInput.value = todo.description || "";
	descriptionInput.setAttribute("aria-label", "Edit description");
	descriptionField.appendChild(descriptionLabel);
	descriptionField.appendChild(descriptionInput);

	const actions = document.createElement("div");
	actions.className = "actions";
	const saveButton = document.createElement("button");
	saveButton.type = "submit";
	saveButton.className = "btn primary btn-small";
	saveButton.textContent = "Save";
	const cancelButton = document.createElement("button");
	cancelButton.type = "button";
	cancelButton.className = "btn ghost btn-small";
	cancelButton.textContent = "Cancel";
	actions.appendChild(saveButton);
	actions.appendChild(cancelButton);

	form.appendChild(titleField);
	form.appendChild(descriptionField);
	form.appendChild(actions);

	cancelButton.addEventListener("click", () => {
		onCancel();
	});

	form.addEventListener("submit", (event) => {
		event.preventDefault();
		onSave(todo, titleInput, descriptionInput, saveButton);
	});

	return form;
}
