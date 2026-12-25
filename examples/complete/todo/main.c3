// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module main;

import std::io::path;

import c3api;
import c3api::routing;
import c3api::routing::router;
import c3api::routing::group;
import c3api::http::request;
import c3api::http::response;
import c3api::encoding;

import auth;
import todo;

struct ErrorResponse
{
	String error;
}

fn void respond_error(
	HttpResponse* res,
	Allocator allocator,
	HttpStatus status,
	String message
)
{
	ErrorResponse body = { .error = message };
	res.status = status;
	response::as_json{ErrorResponse}(res, allocator, &body);
}

<*
 Disable caching for all API responses.
*>
fn void no_store_middleware(
	void* self = null,
	Allocator allocator,
	MiddlewareContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	res.headers.set_header_value("Cache-Control", "no-store");
	ctx.next(allocator, req, res);
}

fn int main(String[] args)
{
	AuthStorage auth_storage;
	auth_storage.init(mem);
	auth_storage.add_user("alice", "Alice Rivera", "password123");
	auth_storage.add_user("bob", "Bob Chen", "password123");

	TodoStorage todo_storage;
	todo_storage.init(mem);
	todo_storage.create(
		mem,
		"alice",
		"Review API routes",
		"Check the todo endpoints and cookie auth flow.",
		false
	);
	todo_storage.create(
		mem,
		"alice",
		"Write frontend styles",
		"Match the c3-api static example palette.",
		true
	);
	todo_storage.create(
		mem,
		"alice",
		"Ship the demo",
		"Run through login, create, edit, toggle, and delete.",
		false
	);
	todo_storage.create(
		mem,
		"bob",
		"Prepare release notes",
		"Summarize cookie sessions and the todo example.",
		false
	);
	todo_storage.create(
		mem,
		"bob",
		"Clean up docs",
		"Update example references and route tables.",
		true
	);

	c3api::Server server;
	server.init(tmem)!!;
	defer server.free();

	router::Router* router = server.get_router();

	group::Group* api_group = router.group(mem, "/api");
	api_group.use("/", &no_store_middleware);

	group::post{AuthStorage}(
		api_group,
		"/auth/login",
		&AuthStorage.login_handler,
		&auth_storage
	);
	group::post{AuthStorage}(
		api_group,
		"/auth/logout",
		&AuthStorage.logout_handler,
		&auth_storage
	);
	group::use{AuthStorage}(
		api_group,
		"/auth/session",
		&AuthStorage.auth_middleware,
		&auth_storage
	);
	group::get{AuthStorage}(
		api_group,
		"/auth/session",
		&AuthStorage.session_handler,
		&auth_storage
	);

	group::Group* todos = api_group.group(mem, "/todos");
	group::use{AuthStorage}(todos, "/", &AuthStorage.auth_middleware, &auth_storage);
	group::get{TodoStorage}(
		todos,
		"/",
		&TodoStorage.list_todos_handler,
		&todo_storage
	);
	group::post{TodoStorage}(
		todos,
		"/",
		&TodoStorage.create_todo_handler,
		&todo_storage
	);
	group::put{TodoStorage}(
		todos,
		"/{id}",
		&TodoStorage.update_todo_handler,
		&todo_storage
	);
	group::patch{TodoStorage}(
		todos,
		"/{id}",
		&TodoStorage.patch_todo_handler,
		&todo_storage
	);
	group::delete{TodoStorage}(
		todos,
		"/{id}",
		&TodoStorage.delete_todo_handler,
		&todo_storage
	);

	Path cwd = path::tcwd()!!;
	Path dir = cwd.tappend("examples/complete/todo/public")!!;

	routing::StaticFiles static_files;
	static_files.init(mem, dir);
	defer static_files.free();

	router.serve_static("/", &static_files)!!;

	routing::print_routes(router);

	server.run()!!;
	return 0;
}
