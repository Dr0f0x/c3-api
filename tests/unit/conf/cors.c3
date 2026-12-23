// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module test::config;

import std::core::mem;
import std::core::mem::allocators;
import std::collections::object;
import std::encoding::json;

import c3api::config;
import c3api::http;

fn void test_cors_config_parses_arrays_into_verbs_and_strings() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	Object* json_obj = json::parse(
		&arena,
		`{
			"enabled": true,
			"allow_methods": ["GET", "PATCH", "OPTIONS", "DELETE"],
			"allow_headers": ["Content-Type", "Authorization"],
			"allow_origin": "https://example.com"
		}`
	)!!;

	config::CorsConfig cors;
	cors.parse_from_object(&arena, json_obj);
	defer cors.free(&arena);

	assert(cors.enabled);
	assert(cors.allow_origin == "https://example.com");
	assert(cors.allow_methods.len == 4);
	assert(cors.allow_methods[0] == HttpVerb.GET);
	assert(cors.allow_methods[1] == HttpVerb.PATCH);
	assert(cors.allow_methods[2] == HttpVerb.OPTIONS);
	assert(cors.allow_methods[3] == HttpVerb.DELETE);
	assert(cors.allow_headers.len == 2);
	assert(cors.allow_headers[0] == "Content-Type");
	assert(cors.allow_headers[1] == "Authorization");
}

fn void test_cors_config_parses_credentials_and_max_age() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	Object* json_obj = json::parse(&arena, `{
			"allow_credentials": true,
			"max_age": 600
		}`)!!;

	config::CorsConfig cors;
	cors.parse_from_object(&arena, json_obj);
	defer cors.free(&arena);

	assert(cors.allow_credentials);
	assert(cors.max_age == 600);
}

fn void test_cors_config_falls_back_for_invalid_credentials_and_max_age() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	Object* json_obj = json::parse(&arena, `{
			"allow_credentials": "yes",
			"max_age": -5
		}`)!!;

	config::CorsConfig cors;
	cors.parse_from_object(&arena, json_obj);
	defer cors.free(&arena);

	assert(!cors.allow_credentials);
	assert(cors.max_age == 0);
}

fn void test_cors_config_falls_back_for_invalid_array_entries() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	Object* json_obj = json::parse(
		&arena,
		`{
			"allow_methods": ["GET", "PATCH", "NOT_A_METHOD"],
			"allow_headers": ["Authorization", 7]
		}`
	)!!;

	config::CorsConfig cors;
	cors.parse_from_object(&arena, json_obj);
	defer cors.free(&arena);

	assert(!cors.enabled);
	assert(cors.allow_origin == "*");
	assert(cors.allow_methods.len == 3);
	assert(cors.allow_methods[0] == HttpVerb.GET);
	assert(cors.allow_methods[1] == HttpVerb.POST);
	assert(cors.allow_methods[2] == HttpVerb.OPTIONS);
	assert(cors.allow_headers.len == 1);
	assert(cors.allow_headers[0] == "Content-Type");
}

fn void test_cors_config_falls_back_for_non_array_options() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	Object* json_obj = json::parse(
		&arena,
		`{
			"allow_methods": "GET, POST, OPTIONS",
			"allow_headers": "Content-Type"
		}`
	)!!;

	config::CorsConfig cors;
	cors.parse_from_object(&arena, json_obj);
	defer cors.free(&arena);

	assert(cors.allow_methods.len == 3);
	assert(cors.allow_methods[0] == HttpVerb.GET);
	assert(cors.allow_methods[1] == HttpVerb.POST);
	assert(cors.allow_methods[2] == HttpVerb.OPTIONS);
	assert(cors.allow_headers.len == 1);
	assert(cors.allow_headers[0] == "Content-Type");
}

fn void test_default_config_serializes_cors_lists_as_json_arrays() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	String encoded            = json::marshal(&arena, config::DEFAULT_CONFIG);
	Object* root              = json::parse(&arena, encoded)!!;
	Object* cors              = root.get("cors")!!;
	Object* methods           = cors.get("allow_methods")!!;
	Object* headers           = cors.get("allow_headers")!!;
	Object* allow_credentials = cors.get("allow_credentials")!!;
	Object* max_age           = cors.get("max_age")!!;

	assert(methods.is_array());
	assert(methods.get_len() == 3);
	assert(methods.get_at(0).s == "GET");
	assert(methods.get_at(1).s == "POST");
	assert(methods.get_at(2).s == "OPTIONS");
	assert(headers.is_array());
	assert(headers.get_len() == 1);
	assert(headers.get_at(0).s == "Content-Type");
	assert(!allow_credentials.b);
	assert(max_age.i == 0);
}