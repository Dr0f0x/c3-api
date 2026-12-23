// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module c3api::config;

import std::collections::object;
import std::time;

import c3api::log;
import c3api::concurrency;

struct ConcurrencyConfig
{
	ConcurrencyMode mode;

	struct thread_pool
	{
		uint max_threads;
		uint queue_capacity;
		Duration keep_alive_ms;
	}
}

const ConcurrencyConfig DEFAULT_CONCURRENCY_CONFIG = {
	.mode = ConcurrencyMode.THREAD_POOL,
	.thread_pool = {
		.max_threads = 32,
		.queue_capacity = 10000,
		.keep_alive_ms = 30 * time::SEC,
	},
};

<*
 Copy another concurrency config into this instance.

 @param [&in] other : "Source concurrency config"
 @param [&inout] allocator : "Unused, kept for API consistency"
*>
fn void ConcurrencyConfig.from_other(&self, ConcurrencyConfig* other, Allocator allocator)
{
	self.mode = other.mode;

	self.thread_pool.max_threads = other.thread_pool.max_threads;
	self.thread_pool.queue_capacity = other.thread_pool.queue_capacity;
	self.thread_pool.keep_alive_ms = other.thread_pool.keep_alive_ms;
}

<*
 Parse concurrency configuration from a JSON object.

 @param [&inout] allocator : "Unused, kept for API consistency"
 @param [&in] concurrency_obj : "JSON object containing concurrency settings"
*>
fn void ConcurrencyConfig.parse_from_object(&self, Allocator allocator, Object* concurrency_obj)
{
	@pool()
	{
		warn_unknown_keys(concurrency_obj, "concurrency", { "mode", "thread_pool" });

		String mode = get_or_default{String}(
			concurrency_obj,
			"mode",
			DEFAULT_CONCURRENCY_CONFIG.mode.to_constant_string()
		);
		self.mode = parse_or_default{concurrency::ConcurrencyMode}(
			"mode",
			mode,
			&parse_concurrency_mode,
			DEFAULT_CONCURRENCY_CONFIG.mode
		);

		Object* thread_pool_obj = concurrency_obj.get_or_create_obj("thread_pool");
		warn_unknown_keys(
			thread_pool_obj,
			"concurrency.thread_pool",
			{ "max_threads", "queue_capacity", "keep_alive_ms" }
		);

		switch (self.mode)
		{
			case ConcurrencyMode.THREAD_POOL:
				self.thread_pool.max_threads = get_or_default{uint}(
					thread_pool_obj,
					"max_threads",
					DEFAULT_CONCURRENCY_CONFIG.thread_pool.max_threads
				);

				self.thread_pool.queue_capacity = get_or_default{uint}(
					thread_pool_obj,
					"queue_capacity",
					DEFAULT_CONCURRENCY_CONFIG.thread_pool.queue_capacity
				);

				self.thread_pool.keep_alive_ms = (Duration)get_or_default{long}(
					thread_pool_obj,
					"keep_alive_ms",
					(long)(DEFAULT_CONCURRENCY_CONFIG.thread_pool.keep_alive_ms / time::MS)
				) * time::MS;

			case ConcurrencyMode.THREAD_PER_REQUEST:
				self.thread_pool = DEFAULT_CONCURRENCY_CONFIG.thread_pool;
		}
	};
}

<*
 Free resources owned by this concurrency config.

 ConcurrencyConfig currently owns no dynamic memory.

 @param [&inout] allocator : "Unused, kept for API consistency"
*>
fn void ConcurrencyConfig.free(&self, Allocator allocator)
{
	// No dynamic memory to free for ConcurrencyConfig
}