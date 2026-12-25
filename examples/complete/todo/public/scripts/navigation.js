const APP_PAGE = "./app.html";
const LOGIN_PAGE = "./login.html";

export function goToApp() {
	window.location.replace(APP_PAGE);
}

export function goToLogin(reason = "") {
	const query = reason ? "?reason=" + encodeURIComponent(reason) : "";
	window.location.replace(LOGIN_PAGE + query);
}
