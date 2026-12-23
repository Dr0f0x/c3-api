// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module integration_app;

import c3api;
import c3api::http::cookies;
import c3api::routing;
import c3api::routing::router;

fn void health(void* self = null, Allocator allocator, HandlerContext* ctx, HttpRequest* req, HttpResponse* res)
{
	res.status = HttpStatus.OK;
	res.body = "ok";
}

fn void echo_body(void* self = null, Allocator allocator, HandlerContext* ctx, HttpRequest* req, HttpResponse* res)
{
	res.status = HttpStatus.OK;
	res.body = req.body;
}

fn void read_cookie(void* self = null, Allocator allocator, HandlerContext* ctx, HttpRequest* req, HttpResponse* res)
{
	res.status = HttpStatus.OK;
	res.body = req.get_cookie("session") ?? "none";
}

fn void set_cookie_lower(
	void* self = null,
	Allocator allocator,
	HandlerContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	res.status = HttpStatus.OK;
	res.body = "ok";
	res.headers.add_header_value("set-cookie", "a=1");
	res.headers.add_header_value("SET-COOKIE", "b=2");
}

fn void context_scope(void* self = null, Allocator allocator, HandlerContext* ctx, HttpRequest* req, HttpResponse* res)
{
	int marker;
	bool string_seen = ctx.set("context-marker", &marker);
	bool type_seen   = @ok(ctx.resolve(int));
	if (!type_seen) ctx.register(int, &marker);

	res.status = HttpStatus.OK;
	res.body = (string_seen || type_seen) ? "leaked" : "clean";
}

fn int main(String[] args)
{
	c3api::Server server;
	server.init(tmem)!!;

	router::Router* router = server.get_router();
	router.get("/health", &health);
	router.post("/echo-body", &echo_body);
	router.get("/cookie", &read_cookie);
	router.get("/set-cookie", &set_cookie_lower);
	router.get("/context-scope", &context_scope);

	server.run()!!;

	return 0;
}