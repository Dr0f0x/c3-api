export async function api(path, options = {}) {
	const request = {
		method: options.method || "GET",
		credentials: "same-origin",
		headers: {},
	};

	if (options.body !== undefined) {
		request.headers["Content-Type"] = "application/json";
		request.body = JSON.stringify(options.body);
	}

	let response;
	try {
		response = await fetch(path, request);
	} catch (err) {
		throw new Error("Unable to reach the server.");
	}

	let data = null;
	if (response.status !== 204) {
		const text = await response.text();
		if (text) {
			try {
				data = JSON.parse(text);
			} catch (err) {
				data = null;
			}
		}
	}

	if (!response.ok) {
		const message =
			data && typeof data.error === "string"
				? data.error
				: "Request failed (" + response.status + ").";
		const error = new Error(message);
		error.status = response.status;
		throw error;
	}

	return data;
}
