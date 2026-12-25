// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module auth;

import c3api;
import c3api::http::cookies;
import c3api::http::request;
import c3api::http::response;
import c3api::encoding;

import main;

struct LoginRequest
{
	String username @Json("username", true);
	String password @Json("password", true);
}

struct SessionResponse
{
	String username @Json("username", true);
	String display_name @Json("displayName", true);
}

fn String trim_field(String value) @private
{
	if (value.len == 0) return "";
	return value.trim();
}

fn void AuthStorage.login_handler(
	&self,
	Allocator allocator,
	HandlerContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	LoginRequest*? parsed = request::from_json{LoginRequest}(req, allocator);
	if (catch err = parsed)
	{
		main::respond_error(res, allocator, HttpStatus.BAD_REQUEST, "Invalid login request.");
		return;
	}

	LoginRequest payload = *parsed;
	String username = trim_field(payload.username);

	if (username.len == 0 || payload.password.len == 0)
	{
		main::respond_error(
			res,
			allocator,
			HttpStatus.BAD_REQUEST,
			"Username and password are required."
		);
		return;
	}

	CurrentUser? authenticated = self.authenticate(allocator, username, payload.password);
	if (catch err = authenticated)
	{
		main::respond_error(
			res,
			allocator,
			HttpStatus.UNAUTHORIZED,
			"Invalid username or password."
		);
		return;
	}

	String token = self.create_session(allocator, authenticated.username);

	CookieOptions options = { };
	options.with_path("/")
		.with_max_age(cookies::DAY)
		.with_http_only()
		.with_same_site(SameSite.LAX);
	res.set_cookie(allocator, SESSION_COOKIE, token, options);

	SessionResponse body = {
		.username = authenticated.username,
		.display_name = authenticated.display_name,
	};
	res.status = HttpStatus.OK;
	response::as_json{SessionResponse}(res, allocator, &body);
}

fn void AuthStorage.logout_handler(
	&self,
	Allocator allocator,
	HandlerContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	if (try token = req.get_cookie(SESSION_COOKIE))
	{
		self.remove_session(token);
	}

	CookieOptions options = { };
	options.with_path("/").with_http_only().with_same_site(SameSite.LAX);
	res.delete_cookie(allocator, SESSION_COOKIE, options);
	res.status = HttpStatus.NO_CONTENT;
}

fn void AuthStorage.session_handler(
	&self,
	Allocator allocator,
	HandlerContext* ctx,
	HttpRequest* req,
	HttpResponse* res
)
{
	CurrentUser* current = ctx.resolve(CurrentUser)!!;
	SessionResponse body = {
		.username = current.username,
		.display_name = current.display_name,
	};
	res.status = HttpStatus.OK;
	response::as_json{SessionResponse}(res, allocator, &body);
}
