import { api } from "./api.js";
import { goToApp, goToLogin } from "./navigation.js";
import { initTheme } from "./theme.js";
import { showAlert } from "./ui.js";

const message = document.getElementById("route-message");
const error = document.getElementById("route-error");
const actions = document.getElementById("route-actions");
const retryButton = document.getElementById("route-retry");

function resetView() {
	message.textContent = "Checking your session...";
	showAlert(error, "");
	actions.hidden = true;
	retryButton.disabled = true;
}

async function route() {
	resetView();

	try {
		await api("/api/auth/session");
		goToApp();
	} catch (err) {
		if (err.status === 401) {
			goToLogin();
			return;
		}
		message.textContent = "Could not check your session.";
		showAlert(error, err.message || "Unable to reach the server.");
		actions.hidden = false;
		retryButton.disabled = false;
	}
}

function init() {
	initTheme();
	retryButton.addEventListener("click", () => {
		void route();
	});
	void route();
}

void init();
