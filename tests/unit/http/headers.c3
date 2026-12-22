// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module test::http::headers;

import std::core::mem;
import std::core::mem::allocators;
import std::collections::list;

import c3api::http::headers;

fn void test_header_lookup_is_case_insensitive() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	HttpHeaders headers;
	headers.init(&arena);
	defer headers.free();

	assert(!headers.set_header_value("Content-Type", "application/json"));

	if (try values = headers.get_header_values("content-type"))
	{
		assert(values.len() == 1);
		assert(values[0] == "application/json");
	}
	else
	{
		assert(false);
	}

	if (try values = headers.get_header_values("CONTENT-TYPE"))
	{
		assert(values.len() == 1);
		assert(values[0] == "application/json");
	}
	else
	{
		assert(false);
	}

	// Replacing a header through another casing updates the existing entry and
	// keeps the original spelling.
	assert(headers.set_header_value("content-type", "text/plain"));
	assert(headers.len() == 1);

	if (try values = headers.get_header_values("Content-Type"))
	{
		assert(values.len() == 1);
		assert(values[0] == "text/plain");
	}
	else
	{
		assert(false);
	}

	if (try values = headers.get_header_values("missing"))
	{
		assert(false);
	}
}

fn void test_add_header_values_merges_case_insensitively() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	HttpHeaders headers;
	headers.init(&arena);
	defer headers.free();

	assert(!headers.add_header_value("Set-Cookie", "a=1"));
	assert(headers.add_header_value("set-cookie", "b=2"));
	assert(headers.add_header_values("SET-COOKIE", "c=3", "d=4"));
	assert(headers.len() == 1);

	if (try values = headers.get_header_values("set-Cookie"))
	{
		assert(values.len() == 4);
		assert(values[0] == "a=1");
		assert(values[1] == "b=2");
		assert(values[2] == "c=3");
		assert(values[3] == "d=4");
	}
	else
	{
		assert(false);
	}

	bool saw_set_cookie = false;
	headers.@each(; String name, List{String} values)
	{
		assert(name == "Set-Cookie");
		assert(values.len() == 4);
		saw_set_cookie = true;
	};
	assert(saw_set_cookie);
}

fn void test_set_header_values_list_is_case_insensitive() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	HttpHeaders headers;
	headers.init(&arena);
	defer headers.free();

	List{String} values;
	values.init(&arena);
	values.push("one");
	values.push("two");

	assert(!headers.set_header_values_list("X-Values", values));
	assert(headers.len() == 1);

	if (try stored = headers.get_header_values("x-values"))
	{
		assert(stored.len() == 2);
		assert(stored[0] == "one");
		assert(stored[1] == "two");
	}
	else
	{
		assert(false);
	}

	List{String} replacement;
	replacement.init(&arena);
	replacement.push("three");

	assert(headers.set_header_values_list("X-VALUES", replacement));
	assert(headers.len() == 1);

	if (try stored = headers.get_header_values("X-Values"))
	{
		assert(stored.len() == 1);
		assert(stored[0] == "three");
	}
	else
	{
		assert(false);
	}
}

fn void test_set_from_lines_is_case_insensitive() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	HttpHeaders headers;
	headers.init(&arena);
	defer headers.free();

	List{String} lines;
	lines.init(&arena);
	lines.push_all(
		{
			"content-type: application/json",
			"X-Test: first",
			"x-test: second",
			"cookie: session=abc",
		}
	);

	headers.set_from_lines(lines)!!;

	if (try values = headers.get_header_values("Content-Type"))
	{
		assert(values.len() == 1);
		assert(values[0] == "application/json");
	}
	else
	{
		assert(false);
	}

	if (try values = headers.get_header_values("x-TEST"))
	{
		assert(values.len() == 1);
		assert(values[0] == "second");
	}
	else
	{
		assert(false);
	}

	if (try values = headers.get_header_values("COOKIE"))
	{
		assert(values.len() == 1);
		assert(values[0] == "session=abc");
	}
	else
	{
		assert(false);
	}

	assert(headers.len() == 3);
}

fn void test_clear_resets_header_lookups() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	HttpHeaders headers;
	headers.init(&arena);
	defer headers.free();

	headers.set_header_value("Content-Type", "application/json");
	headers.add_header_value("Vary", "Origin");
	assert(headers.len() == 2);

	headers.clear();
	assert(headers.len() == 0);

	if (try values = headers.get_header_values("content-type"))
	{
		assert(false);
	}

	assert(!headers.set_header_value("content-type", "text/plain"));
	assert(headers.len() == 1);

	if (try values = headers.get_header_values("Content-Type"))
	{
		assert(values.len() == 1);
		assert(values[0] == "text/plain");
	}
	else
	{
		assert(false);
	}
}
