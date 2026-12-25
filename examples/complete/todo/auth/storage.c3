// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module auth;

import std::collections::map;
import std::math::uuid;
import std::thread;

const String SESSION_COOKIE = "todo_session";

struct User
{
	String username;
	String display_name;
	String password;
}

struct CurrentUser
{
	String username;
	String display_name;
}

struct AuthStorage
{
	Allocator allocator;
	Mutex mutex;
	HashMap{String, User} users;
	HashMap{String, String} sessions;
}

<*
 Initialize the user and session maps.
*>
fn void AuthStorage.init(&self, Allocator allocator)
{
	self.allocator = allocator;
	self.mutex.init()!!;
	self.users.init(allocator);
	self.sessions.init(allocator);
}

<*
 Add a user to the in-memory user map.
*>
fn void AuthStorage.add_user(
	&self,
	String username,
	String display_name,
	String password
)
{
	User user = {
		.username = username.copy(self.allocator),
		.display_name = display_name.copy(self.allocator),
		.password = password.copy(self.allocator),
	};

	self.mutex.@in_lock()
	{
		self.users.set(user.username, user);
	};
}

<*
 Verify credentials and return the matching user snapshot.
*>
fn CurrentUser? AuthStorage.authenticate(
	&self,
	Allocator allocator,
	String username,
	String password
)
{
	CurrentUser user;
	bool authenticated = false;

	self.mutex.@in_lock()
	{
		if (try stored = self.users.get_ref(username))
		{
			if (stored.password == password)
			{
				user = {
					.username = stored.username.copy(allocator),
					.display_name = stored.display_name.copy(allocator),
				};
				authenticated = true;
			}
		}
	};

	if (!authenticated)
	{
		return NOT_FOUND~;
	}
	return user;
}

<*
 Create a session token for a user and return a caller-owned copy.
*>
fn String AuthStorage.create_session(
	&self,
	Allocator allocator,
	String username
)
{
	String token = uuid::generate().to_string(allocator);

	self.mutex.@in_lock()
	{
		self.sessions.set(token.copy(self.allocator), username.copy(self.allocator));
	};
	return token;
}

<*
 Remove a session token if it exists.
*>
fn void AuthStorage.remove_session(&self, String token)
{
	self.mutex.@in_lock()
	{
		self.sessions.remove(token);
	};
}

<*
 Resolve a session token to the current user snapshot.
*>
fn CurrentUser? AuthStorage.resolve_session(
	&self,
	Allocator allocator,
	String token
)
{
	CurrentUser user;
	bool authenticated = false;

	self.mutex.@in_lock()
	{
		if (try session_user = self.sessions.get_ref(token))
		{
			if (try stored = self.users.get_ref(*session_user))
			{
				user = {
					.username = stored.username.copy(allocator),
					.display_name = stored.display_name.copy(allocator),
				};
				authenticated = true;
			}
		}
	};

	if (!authenticated)
	{
		return NOT_FOUND~;
	}
	return user;
}
