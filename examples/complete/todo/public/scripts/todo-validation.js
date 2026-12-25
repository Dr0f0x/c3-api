export const TITLE_MAX_LENGTH = 120;
export const DESCRIPTION_MAX_LENGTH = 1000;

export function validateTodoInput(titleValue, descriptionValue) {
	const title = titleValue.trim();
	const description = descriptionValue.trim();

	if (!title) {
		return { valid: false, field: "title", message: "Title is required." };
	}
	if (title.length > TITLE_MAX_LENGTH) {
		return {
			valid: false,
			field: "title",
			message: "Title must be 120 characters or fewer.",
		};
	}
	if (description.length > DESCRIPTION_MAX_LENGTH) {
		return {
			valid: false,
			field: "description",
			message: "Description must be 1000 characters or fewer.",
		};
	}

	return { valid: true, title, description };
}
