import { api } from "./api.js";
import { goToApp } from "./navigation.js";
import { initTheme } from "./theme.js";
import { showAlert } from "./ui.js";

const EXPIRED_MESSAGE = "Your session expired. Please sign in again.";

const el = {
	form: document.getElementById("login-form"),
	username: document.getElementById("login-username"),
	password: document.getElementById("login-password"),
	submit: document.getElementById("login-submit"),
	error: document.getElementById("login-error"),
	demoButtons: Array.from(document.querySelectorAll("[data-demo-username]")),
};

let loginPending = false;

async function handleSubmit(event) {
	event.preventDefault();
	if (loginPending) return;

	showAlert(el.error, "");
	const username = el.username.value.trim();
	const password = el.password.value;

	if (!username || !password) {
		showAlert(el.error, "Enter your username and password.");
		return;
	}

	let redirecting = false;
	loginPending = true;
	el.submit.disabled = true;
	el.submit.textContent = "Signing in...";

	try {
		await api("/api/auth/login", {
			method: "POST",
			body: { username, password },
		});
		el.password.value = "";
		redirecting = true;
		goToApp();
	} catch (err) {
		showAlert(el.error, err.message || "Unable to sign in.");
	} finally {
		loginPending = false;
		if (!redirecting) {
			el.submit.disabled = false;
			el.submit.textContent = "Sign in";
		}
	}
}

function bindEvents() {
	el.form.addEventListener("submit", handleSubmit);

	for (const button of el.demoButtons) {
		button.addEventListener("click", () => {
			el.username.value = button.dataset.demoUsername || "";
			el.password.value = button.dataset.demoPassword || "";
			showAlert(el.error, "");
			el.submit.focus();
		});
	}

	el.username.addEventListener("input", () => showAlert(el.error, ""));
	el.password.addEventListener("input", () => showAlert(el.error, ""));
}

function init() {
	initTheme();
	bindEvents();

	const reason = new URLSearchParams(window.location.search).get("reason");
	if (reason === "expired") {
		showAlert(el.error, EXPIRED_MESSAGE);
	}
}

void init();
