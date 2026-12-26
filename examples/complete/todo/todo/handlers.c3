// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module todo;

import std::collections::list;

import c3api;
import c3api::http::request;
import c3api::http::response;
import c3api::encoding;

import main;
import auth;

const sz MAX_TITLE_LENGTH       = 120;
const sz MAX_DESCRIPTION_LENGTH = 1000;

struct CreateTodoRequest
{
	String title @Json("title", true);
	String description @Json("description", false);
	bool completed @Json("completed", false);
}

struct ReplaceTodoRequest
{
	String title @Json("title", true);
	String description @Json("description", false);
	bool completed @Json("completed", false);
}

struct PatchTodoRequest
{
	bool completed @Json("completed", true);
}

struct TodoResponse
{
	String id;
	String title;
	String description;
	bool completed;
}

struct TodoListResponse
{
	TodoResponse[] todos;
}

fn String trim_field(String value) @private
{
	if (value.len == 0) return "";
	return value.trim();
}

fn String validation_error(String title, String description) @private
{
	if (title.len == 0) return "Title is required.";
	if (title.len > MAX_TITLE_LENGTH) return "Title must be 120 characters or fewer.";
	if (description.len > MAX_DESCRIPTION_LENGTH)
	{
		return "Description must be 1000 characters or fewer.";
	}
	return "";
}

fn TodoResponse todo_to_response(Todo todo) @private
{
	return {
		.id = todo.id,
		.title = todo.title,
		.description = todo.description,
		.completed = todo.completed,
	};
}

fn void TodoStorage.list_todos_handler(
	&self,
	Allocator allocator,
	HandlerContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	CurrentUser* current = ctx.resolve(CurrentUser)!!;
	Todo[] todos         = self.list_for_owner(allocator, current.username);

	List{TodoResponse} items;
	items.init(allocator);
	foreach (&todo : todos)
	{
		items.push(todo_to_response(*todo));
	}

	TodoListResponse body = { .todos = items.to_array(allocator) };
	res.status = HttpStatus.OK;
	response::as_json{TodoListResponse}(res, allocator, &body);
}

fn void TodoStorage.create_todo_handler(
	&self,
	Allocator allocator,
	HandlerContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	CurrentUser* current = ctx.resolve(CurrentUser)!!;

	CreateTodoRequest*? parsed = request::from_json{CreateTodoRequest}(req, allocator);
	if (catch err = parsed)
	{
		main::respond_error(res, allocator, HttpStatus.BAD_REQUEST, "Invalid JSON body.");
		return;
	}

	CreateTodoRequest payload = *parsed;
	String title              = trim_field(payload.title);
	String description        = trim_field(payload.description);
	String error              = validation_error(title, description);
	if (error.len > 0)
	{
		main::respond_error(res, allocator, HttpStatus.BAD_REQUEST, error);
		return;
	}

	Todo created      = self.create(allocator, current.username, title, description, payload.completed);
	TodoResponse body = todo_to_response(created);
	res.status = HttpStatus.CREATED;
	response::as_json{TodoResponse}(res, allocator, &body);
}

fn void TodoStorage.update_todo_handler(
	&self,
	Allocator allocator,
	HandlerContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	CurrentUser* current = ctx.resolve(CurrentUser)!!;
	String todo_id       = req.params["id"]!!;

	ReplaceTodoRequest*? parsed = request::from_json{ReplaceTodoRequest}(req, allocator);
	if (catch err = parsed)
	{
		main::respond_error(res, allocator, HttpStatus.BAD_REQUEST, "Invalid JSON body.");
		return;
	}

	ReplaceTodoRequest payload = *parsed;
	String title               = trim_field(payload.title);
	String description         = trim_field(payload.description);
	String error               = validation_error(title, description);
	if (error.len > 0)
	{
		main::respond_error(res, allocator, HttpStatus.BAD_REQUEST, error);
		return;
	}

	Todo? updated = self.replace(allocator, current.username, todo_id, title, description, payload.completed);
	if (catch err = updated)
	{
		main::respond_error(res, allocator, HttpStatus.NOT_FOUND, "Todo not found.");
		return;
	}

	TodoResponse body = todo_to_response(updated);
	res.status = HttpStatus.OK;
	response::as_json{TodoResponse}(res, allocator, &body);
}

fn void TodoStorage.patch_todo_handler(
	&self,
	Allocator allocator,
	HandlerContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	CurrentUser* current = ctx.resolve(CurrentUser)!!;
	String todo_id       = req.params["id"]!!;

	PatchTodoRequest*? parsed = request::from_json{PatchTodoRequest}(req, allocator);
	if (catch err = parsed)
	{
		main::respond_error(res, allocator, HttpStatus.BAD_REQUEST, "Invalid JSON body.");
		return;
	}

	PatchTodoRequest payload = *parsed;
	Todo? updated            = self.set_completed(allocator, current.username, todo_id, payload.completed);
	if (catch err = updated)
	{
		main::respond_error(res, allocator, HttpStatus.NOT_FOUND, "Todo not found.");
		return;
	}

	TodoResponse body = todo_to_response(updated);
	res.status = HttpStatus.OK;
	response::as_json{TodoResponse}(res, allocator, &body);
}

fn void TodoStorage.delete_todo_handler(
	&self,
	Allocator allocator,
	HandlerContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	CurrentUser* current = ctx.resolve(CurrentUser)!!;
	String todo_id       = req.params["id"]!!;

	if (!self.remove(current.username, todo_id))
	{
		main::respond_error(res, allocator, HttpStatus.NOT_FOUND, "Todo not found.");
		return;
	}

	res.status = HttpStatus.NO_CONTENT;
}