// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module auth;

import c3api;
import c3api::http::cookies;
import c3api::http::request;
import c3api::http::response;

import main;

<*
 Resolve the session cookie to a registered current user.

 Unauthenticated requests receive a `401` JSON response.
*>
fn void AuthStorage.auth_middleware(
	&self,
	Allocator allocator,
	MiddlewareContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	String? token = req.get_cookie(SESSION_COOKIE);
	if (catch err = token)
	{
		main::respond_error(res, allocator, HttpStatus.UNAUTHORIZED, "Authentication required.");
		return;
	}

	CurrentUser? current = self.resolve_session(allocator, token);
	if (catch err = current)
	{
		main::respond_error(res, allocator, HttpStatus.UNAUTHORIZED, "Authentication required.");
		return;
	}

	CurrentUser* registered = alloc::new(allocator, CurrentUser, current);
	ctx.register(CurrentUser, registered);
	ctx.next(allocator, req, res);
}
