// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module todo;

import std::collections::list;
import std::thread;

struct Todo
{
	String id;
	String owner;
	String title;
	String description;
	bool completed;
}

struct TodoStorage
{
	Allocator allocator;
	Mutex mutex;
	List{Todo} todos;
	int next_todo_id;
}

<*
 Initialize the in-memory todo list.
*>
fn void TodoStorage.init(&self, Allocator allocator)
{
	self.allocator = allocator;
	self.mutex.init()!!;
	self.todos.init(allocator);
	self.next_todo_id = 1;
}

fn Todo copy_todo(Todo todo, Allocator allocator) @private
{
	return {
		.id = todo.id.copy(allocator),
		.owner = todo.owner.copy(allocator),
		.title = todo.title.copy(allocator),
		.description = todo.description.copy(allocator),
		.completed = todo.completed,
	};
}

<*
 Create and store a todo for the given owner.
*>
fn Todo TodoStorage.create(
	&self,
	Allocator allocator,
	String owner,
	String title,
	String description,
	bool completed
)
{
	Todo stored;
	self.mutex.@in_lock()
	{
		int id = self.next_todo_id++;
		stored = {
			.id = string::format(self.allocator, "todo-%d", id),
			.owner = owner.copy(self.allocator),
			.title = title.copy(self.allocator),
			.description = description.copy(self.allocator),
			.completed = completed,
		};
		self.todos.push(stored);
	};
	return copy_todo(stored, allocator);
}

<*
 Return snapshots of all todos owned by the given user.
*>
fn Todo[] TodoStorage.list_for_owner(&self, Allocator allocator, String owner)
{
	List{Todo} items;
	items.init(allocator);

	self.mutex.@in_lock()
	{
		foreach (&todo : self.todos)
		{
			if (todo.owner == owner)
			{
				items.push(copy_todo(*todo, allocator));
			}
		}
	};
	return items.to_array(allocator);
}

<*
 Replace a todo's mutable fields when it belongs to the given owner.
*>
fn Todo? TodoStorage.replace(
	&self,
	Allocator allocator,
	String owner,
	String id,
	String title,
	String description,
	bool completed
)
{
	Todo updated;
	bool found = false;

	self.mutex.@in_lock()
	{
		for (sz i = 0; i < self.todos.size; i++)
		{
			Todo* todo = &self.todos.entries[i];
			if (todo.id == id && todo.owner == owner)
			{
				todo.title = title.copy(self.allocator);
				todo.description = description.copy(self.allocator);
				todo.completed = completed;
				updated = copy_todo(*todo, allocator);
				found = true;
				break;
			}
		}
	};

	if (!found)
	{
		return NOT_FOUND~;
	}
	return updated;
}

<*
 Update a todo's completion state when it belongs to the given owner.
*>
fn Todo? TodoStorage.set_completed(
	&self,
	Allocator allocator,
	String owner,
	String id,
	bool completed
)
{
	Todo updated;
	bool found = false;

	self.mutex.@in_lock()
	{
		for (sz i = 0; i < self.todos.size; i++)
		{
			Todo* todo = &self.todos.entries[i];
			if (todo.id == id && todo.owner == owner)
			{
				todo.completed = completed;
				updated = copy_todo(*todo, allocator);
				found = true;
				break;
			}
		}
	};

	if (!found)
	{
		return NOT_FOUND~;
	}
	return updated;
}

<*
 Remove a todo when it belongs to the given owner.
*>
fn bool TodoStorage.remove(&self, String owner, String id)
{
	bool found = false;

	self.mutex.@in_lock()
	{
		for (sz i = 0; i < self.todos.size; i++)
		{
			Todo* todo = &self.todos.entries[i];
			if (todo.id == id && todo.owner == owner)
			{
				self.todos.remove_at(i);
				found = true;
				break;
			}
		}
	};
	return found;
}
