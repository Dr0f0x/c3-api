export function showAlert(node, message) {
	if (!node) return;

	if (message) {
		node.textContent = message;
		node.hidden = false;
	} else {
		node.textContent = "";
		node.hidden = true;
	}
}
