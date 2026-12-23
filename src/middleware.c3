// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module c3api @private;

import std::io;
import std::time;
import std::time::clock;
import std::collections::list;

import c3api::config;
import c3api::context;

<*
 Built-in middleware implementations provided by the framework.

 The CORS middleware validates request origins and adds the configured
 cross-origin headers, while the logging middleware reports each request once
 the pipeline has completed.
*>
struct BuiltinMiddleware
{
	config::Config* conf;
	log::Logger log;
}

fn String cors_request_origin(HttpRequest* req) @private
{
	if (try values = req.headers.get_header_values("Origin"))
	{
		foreach (value : values)
		{
			if (value.len > 0) return value;
		}
	}
	return "";
}

fn void ensure_vary_origin(HttpResponse* res) @private
{
	List{String}? values = res.headers.get_header_values("Vary");
	if (catch err = values)
	{
		res.headers.set_header_value("Vary", "Origin");
		return;
	}

	foreach (value : values)
	{
		foreach (part : value.tsplit(","))
		{
			String token = part.trim();
			if (token == "*" || token.compare_to_ignore_case("Origin") == 0)
			{
				return;
			}
		}
	}
	res.headers.add_header_value("Vary", "Origin");
}

<*
 Built-in CORS middleware.

 Validates the request `Origin` against the configured `allow_origin` and adds
 the allowed cross-origin response headers. `OPTIONS` requests also receive
 the configured methods, headers, and preflight max age. Adds `Vary: Origin`
 when the response depends on the request origin.

 @param [&inout] self : "Builtin middleware state holding the server config"
 @param [&inout] allocator : "Allocator available during the request processing"
 @param [&inout] ctx : "Middleware-facing request context"
 @param [&inout] req : "Incoming HTTP request"
 @param [&inout] res : "HTTP response being built"
*>
fn void BuiltinMiddleware.cors(&self, Allocator allocator, MiddlewareContext* ctx, HttpRequest* req, HttpResponse* res)
{
	config::CorsConfig* cors = &self.conf.cors;
	String origin            = cors_request_origin(req);
	bool wildcard            = cors.allow_origin == "*";

	String allowed_origin = "";
	bool origin_allowed   = false;

	if (wildcard && !cors.allow_credentials)
	{
		allowed_origin = "*";
		origin_allowed = true;
	}
	else if (wildcard)
	{
		ensure_vary_origin(res);
		allowed_origin = origin;
		origin_allowed = origin.len > 0;
	}
	else
	{
		ensure_vary_origin(res);
		origin_allowed = origin.len > 0 && origin == cors.allow_origin;
		if (origin_allowed) allowed_origin = cors.allow_origin;
	}

	if (origin_allowed)
	{
		res.headers.set_header_value("Access-Control-Allow-Origin", allowed_origin);

		if (cors.allow_credentials)
		{
			res.headers.set_header_value("Access-Control-Allow-Credentials", "true");
		}

		if (req.method == HttpVerb.OPTIONS)
		{
			DString methods = dstring::new_with_capacity(allocator, 64);
			foreach (i, method : cors.allow_methods)
			{
				if (i > 0) methods.append(", ");
				methods.append(method.to_constant_string());
			}
			res.headers.set_header_value("Access-Control-Allow-Methods", methods.str_view());

			DString headers = dstring::new_with_capacity(allocator, 64);
			foreach (i, header : cors.allow_headers)
			{
				if (i > 0) headers.append(", ");
				headers.append(header);
			}
			res.headers.set_header_value("Access-Control-Allow-Headers", headers.str_view());
			res.headers.set_header_value("Access-Control-Max-Age", string::tformat("%d", cors.max_age));
		}
	}

	ctx.next(allocator, req, res);
}

<*
 Built-in request logging middleware.

 Collects request metadata, continues the pipeline, and logs the method, URI,
 user agent, content type, content length, and elapsed time after the rest of
 the pipeline has finished.

 @param [&inout] self : "Builtin middleware state holding the server logger"
 @param [&inout] allocator : "Allocator available during the request processing"
 @param [&inout] ctx : "Middleware-facing request context"
 @param [&inout] req : "Incoming HTTP request"
 @param [&inout] res : "HTTP response being built"
*>
fn void BuiltinMiddleware.logging(
	&self,
	Allocator allocator,
	MiddlewareContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	DString user_agent     = dstring::temp();
	DString content_type   = dstring::temp();
	DString content_length = dstring::temp();

	if (try values = req.headers.get_header_values("User-Agent"))
	{
		foreach (i, value : values)
		{
			if (i != 0) user_agent.append(", ");
			user_agent.append(value);
		}
	}

	if (try values = req.headers.get_header_values("Content-Type"))
	{
		foreach (i, value : values)
		{
			if (i != 0) content_type.append(", ");
			content_type.append(value);
		}
	}

	if (try values = req.headers.get_header_values("Content-Length"))
	{
		foreach (i, value : values)
		{
			if (i != 0) content_length.append(", ");
			content_length.append(value);
		}
	}

	String user_agent_str     = user_agent.len() ? user_agent.str_view() : "-";
	String content_type_str   = content_type.len() ? content_type.str_view() : "-";
	String content_length_str = content_length.len() ? content_length.str_view() : "-";

	Clock start = clock::now();
	ctx.next(allocator, req, res);
	long elapsed_ms = start.to_now().to_ms();

	self.log.infof(
		"%s | %s | %s | %s | %s | %d ms",
		"request",
		log::_enum("method", &req.method),
		log::_string("uri", &req.uri),
		log::_string("user_agent", &user_agent_str),
		log::_string("content_type", &content_type_str),
		log::_string("content_length", &content_length_str),
		log::_long("elapsed_ms", &elapsed_ms)
	);
}