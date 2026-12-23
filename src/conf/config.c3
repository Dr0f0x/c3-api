// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module c3api::config;

import std::io;
import std::io::os;
import std::io::file;
import std::io::path;
import std::collections::object;
import std::encoding::json;
import std::core::string;
import std::time::datetime;

const Path DEFAULT_CONF_PATH = "c3api.conf.json";

<*
 Application configuration.

 Contains network binding settings and nested feature-specific config sections.
*>
struct Config
{
	String address;
	uint port;
	int tcp_backlog;

	HttpConfig http;
	CorsConfig cors;
	ConcurrencyConfig concurrency;
	LoggingConfig logging;
}

const Config DEFAULT_CONFIG = {
	.address = "127.0.0.1",
	.port = 8080,
	.tcp_backlog = 10000,
	.http = DEFAULT_HTTP_CONFIG,
	.cors = DEFAULT_CORS_CONFIG,
	.logging = DEFAULT_LOGGING_CONFIG,
	.concurrency = DEFAULT_CONCURRENCY_CONFIG,
};

<*
 Copy another config into this config instance.

 Performs deep copies for owned string fields using the provided allocator.

 @param [&in] other : "Source config to copy from"
 @param [&inout] allocator : "Allocator used for copied string fields"
*>
fn void Config.from_other(&self, Config* other, Allocator allocator)
{
	self.address = other.address.copy(allocator);
	self.port = other.port;
	self.tcp_backlog = other.tcp_backlog;

	HttpConfig http;
	http.from_other(&other.http, allocator);
	self.http = http;

	CorsConfig cors;
	cors.from_other(&other.cors, allocator);
	self.cors = cors;

	LoggingConfig logging;
	logging.from_other(&other.logging, allocator);
	self.logging = logging;

	ConcurrencyConfig concurrency;
	concurrency.from_other(&other.concurrency, allocator);
	self.concurrency = concurrency;
}

fn void Config.from_default(&self, Allocator allocator)
{
	self.from_other(&DEFAULT_CONFIG, allocator);
}

<*
 Load configuration from `c3api.conf.json` in the current working directory.

 Falls back to [DEFAULT_CONFIG] if loading or parsing fails.

 @param [&inout] allocator : "Allocator used for parsed and copied config fields"
 @param create_if_missing : "When true, writes a default config file if missing"
*>
fn void Config.from_file(&self, Allocator allocator, Path file = DEFAULT_CONF_PATH, bool create_if_missing = true)
{
	@pool()
	{
		if (!path::is_file(file))
		{
			if (create_if_missing)
			{
				if (catch error = write_to_file(&DEFAULT_CONFIG, file))
				{
					io::eprintfn("Failed to write default config: %s", error);
				}
				self.from_other(&DEFAULT_CONFIG, allocator);
				return;
			}
			else
			{
				io::eprintfn("Config file not found: %s", file);
				self.from_other(&DEFAULT_CONFIG, allocator);
				return;
			}
		}

		if (catch error = self.parse_from_file(allocator, file))
		{
			io::eprintfn("Failed to parse config: %s", error);
			self.from_other(&DEFAULT_CONFIG, allocator);
			return;
		}
	};
}

<*
 Write a config instance to `config.json` to a path.

 @param [&in] config : "Config data to serialize and write"
 @param [in] path : "Path to the file where the config should be written"
*>
fn void? write_to_file(Config* config, Path path)
{
	@pool()
	{
		// Ensure parent directory
		if (try parent = path.parent())
		{
			path::mkdir(parent, true)!;
		}
		File file = file::open_path(path, "w")!;

		Config serializable = *config;
		serializable.http.keep_alive.idle_timeout_ms /= time::MS;
		serializable.concurrency.thread_pool.keep_alive_ms /= time::MS;
		String json_str = json::marshal(tmem, serializable, indent: Indent.SPACE_2);
		file.write(json_str)!!;
		file.flush()!;
		file.close()!;
	};
}

<*
 Parse a config file and populate this config instance.

 @param [&inout] allocator : "Allocator used for copied string fields"
 @param [in] path : "Path to the config JSON file"
*>
fn void? Config.parse_from_file(&self, Allocator allocator, Path path)
{
	@pool()
	{
		File file = file::open_path(path, "r")!;

		sz size       = file::get_size(path)!;
		char[] buffer = alloc::new_array(tmem, char, size + 1);
		defer alloc::free(tmem, buffer);

		sz read = file.read(buffer)!!;
		buffer[read] = 0;

		String content = (String)buffer[:read];
		Object* json   = json::tparse(content)!!;
		file.close()!;

		warn_unknown_keys(
			json,
			"config",
			{ "address", "port", "tcp_backlog", "http", "cors", "concurrency", "logging" }
		);

		String parsed_address = get_or_default{String}(json, "address", DEFAULT_CONFIG.address);

		self.address = parsed_address.copy(allocator);
		self.port = get_or_default{uint}(json, "port", DEFAULT_CONFIG.port);
		self.tcp_backlog = get_or_default{int}(json, "tcp_backlog", DEFAULT_CONFIG.tcp_backlog);

		HttpConfig http;
		http.parse_from_object(allocator, json.get_or_create_obj("http"));
		self.http = http;

		CorsConfig cors;
		cors.parse_from_object(allocator, json.get_or_create_obj("cors"));
		self.cors = cors;

		LoggingConfig logging;
		logging.parse_from_object(allocator, json.get_or_create_obj("logging"));
		self.logging = logging;

		ConcurrencyConfig concurrency;
		concurrency.parse_from_object(allocator, json.get_or_create_obj("concurrency"));
		self.concurrency = concurrency;
	};
}

<*
 Free dynamically allocated resources owned by this config instance.

 @param [&inout] allocator : "Allocator used for previously allocated fields"
*>
fn void Config.free(&self, Allocator allocator)
{
	alloc::free(allocator, self.address);
	self.http.free(allocator);
	self.cors.free(allocator);
	self.logging.free(allocator);
	self.concurrency.free(allocator);
}

macro void warn_unknown_keys(Object* obj, String context, String[] known_keys) @private
{
	obj.@each_entry(; String key, Object* value)
	{
		bool known = false;
		foreach (known_key : known_keys)
		{
			if (key == known_key)
			{
				known = true;
				break;
			}
		}
		if (!known)
		{
			io::printfn("[%s] [WARN] parsed config contained unknown key %s in %s, ignoring it", datetime::now()
				.format(tmem, DateTimeFormat.UNIXDATE), key, context);
		}
	};
}

fn void warn_invalid_config_value(String key, String default_value) @private
{
	io::printfn(
		"[%s] [WARN] parsed config contained no or invalid value for %s, falling back to default %s",
		datetime::now()
		.format(tmem, DateTimeFormat.UNIXDATE), key, default_value);
}

macro Type get_or_default(Object* obj, String key, Type default_val) <Type> @private
{
	$switch Type:
		$case String:
			return get_specific(obj, &Object.get_string, key, default_val);
		$case uint:
			return get_specific(obj, &Object.get_uint, key, default_val);
		$case int:
			return get_specific(obj, &Object.get_int, key, default_val);
		$case long:
			return get_specific(obj, &Object.get_long, key, default_val);
		$case ulong:
			return get_specific(obj, &Object.get_ulong, key, default_val);
		$case bool:
			return get_specific(obj, &Object.get_bool, key, default_val);
		$default:
			@compile_error("get_or_default: unsupported type");
	$endswitch
}

alias ObjGetFunc <Type> @private = fn Type?(Object* self, String key);

macro Type get_specific(Object* obj, ObjGetFunc{Type} getter, String key, Type default_val) <Type> @private
{
	if (try val = getter(obj, key))
	{
		return val;
	}
	io::printfn(
		"[%s] [WARN] parsed config contained no or invalid value for %s, falling back to default %s",
		datetime::now()
		.format(tmem, DateTimeFormat.UNIXDATE), key, default_val);
	return default_val;
}

alias ParseFunc <Type> @private = fn Type?(String str);

macro Type parse_or_default(String key, String str, ParseFunc{Type} parse, Type default_val) <Type> @private
{
	if (try val = parse(str))
	{
		return val;
	}
	io::printfn(
		"[%s] [WARN] parsed config contained invalid value %s for %s, falling back to default %s",
		datetime::now()
		.format(tmem, DateTimeFormat.UNIXDATE), str, key, default_val);
	return default_val;
}