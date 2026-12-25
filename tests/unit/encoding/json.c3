// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module test::encoding::json;

import std::core::mem;
import std::core::mem::allocators;

import c3api::encoding::json;

typedef Count = int;

struct TodoItem
{
	String title;
	bool completed;
}

struct TodoListPayload
{
	String label;
	Count total;
	TodoItem[] items;
}

fn void test_marshal_json_serializes_slices_and_typedefs() @test
{
	DynamicArenaAllocator arena;
	arena.init(mem, 4096);
	defer arena.free();

	TodoItem[2] items = {
		{ .title = "First", .completed = false },
		{ .title = "Second", .completed = true },
	};
	TodoListPayload payload = {
		.label = "demo",
		.total = (Count)2,
		.items = items[..],
	};

	String encoded = json::marshal_json(&arena, payload);
	assert(encoded
		== `{"label":"demo","total":2,"items":[{"title":"First","completed":false},{"title":"Second","completed":true}]}`);
}
