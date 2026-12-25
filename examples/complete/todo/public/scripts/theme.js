const THEME_STORAGE_KEY = "todo-theme";

function readStoredTheme() {
	try {
		return localStorage.getItem(THEME_STORAGE_KEY);
	} catch (err) {
		return null;
	}
}

function storeTheme(theme) {
	try {
		localStorage.setItem(THEME_STORAGE_KEY, theme);
	} catch (err) {
		// Ignore storage failures; the theme still applies for this page view.
	}
}

export function initTheme() {
	const root = document.documentElement;
	const toggle = document.getElementById("theme-toggle");
	const stateNode = document.getElementById("theme-state");

	function applyTheme(theme) {
		root.setAttribute("data-theme", theme);
		if (stateNode) {
			stateNode.textContent = theme === "dark" ? "Dark" : "Light";
		}
	}

	const saved = readStoredTheme();
	const prefersDark = Boolean(
		window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches
	);
	const initial =
		saved === "light" || saved === "dark" ? saved : prefersDark ? "dark" : "light";
	applyTheme(initial);

	if (!toggle) return;

	toggle.addEventListener("click", () => {
		const next = root.getAttribute("data-theme") === "dark" ? "light" : "dark";
		storeTheme(next);
		applyTheme(next);
	});
}
