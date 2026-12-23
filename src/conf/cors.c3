// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module c3api::config;

import std::collections::object;

import c3api::http;

<*
 Cross-Origin Resource Sharing (CORS) configuration.

 Controls whether CORS is enabled and which origins, methods, headers,
 credentials, and preflight cache lifetime are allowed.
*>
struct CorsConfig
{
	bool enabled;
	HttpVerb[] allow_methods;
	String[] allow_headers;
	String allow_origin;
	bool allow_credentials;
	int max_age;
}

const CorsConfig DEFAULT_CORS_CONFIG = {
	.enabled = false,
	.allow_methods = { HttpVerb.GET, HttpVerb.POST, HttpVerb.OPTIONS },
	.allow_headers = { "Content-Type" },
	.allow_origin = "*",
	.allow_credentials = false,
	.max_age = 0
};

fn HttpVerb[] copy_allow_methods(HttpVerb[] methods, Allocator allocator) @private
{
	HttpVerb[] copy = alloc::new_array(allocator, HttpVerb, methods.len);
	foreach (i, method : methods)
	{
		copy[i] = method;
	}
	return copy;
}

fn String[] copy_allow_headers(String[] headers, Allocator allocator) @private
{
	String[] copy = alloc::new_array(allocator, String, headers.len);
	foreach (i, header : headers)
	{
		copy[i] = header.copy(allocator);
	}
	return copy;
}

fn HttpVerb[] parse_allow_methods(Object* cors_obj, Allocator allocator) @private
{
	Object*? field = cors_obj.get("allow_methods");
	if (catch err = field)
	{
		warn_invalid_config_value("allow_methods", "GET, POST, OPTIONS");
		return copy_allow_methods(DEFAULT_CORS_CONFIG.allow_methods, allocator);
	}

	if (!field.is_array())
	{
		warn_invalid_config_value("allow_methods", "GET, POST, OPTIONS");
		return copy_allow_methods(DEFAULT_CORS_CONFIG.allow_methods, allocator);
	}

	sz len             = field.get_len();
	HttpVerb[] methods = alloc::new_array(allocator, HttpVerb, len);
	for (sz i = 0; i < len; i++)
	{
		Object* item = field.get_at(i);
		if (!item || !item.is_string())
		{
			alloc::free(allocator, methods);
			warn_invalid_config_value("allow_methods", "GET, POST, OPTIONS");
			return copy_allow_methods(DEFAULT_CORS_CONFIG.allow_methods, allocator);
		}

		HttpVerb? parsed = http::parse_verb(item.s);
		if (catch err = parsed)
		{
			alloc::free(allocator, methods);
			warn_invalid_config_value("allow_methods", "GET, POST, OPTIONS");
			return copy_allow_methods(DEFAULT_CORS_CONFIG.allow_methods, allocator);
		}
		methods[i] = parsed;
	}
	return methods;
}

fn String[] parse_allow_headers(Object* cors_obj, Allocator allocator) @private
{
	Object*? field = cors_obj.get("allow_headers");
	if (catch err = field)
	{
		warn_invalid_config_value("allow_headers", "Content-Type");
		return copy_allow_headers(DEFAULT_CORS_CONFIG.allow_headers, allocator);
	}

	if (!field.is_array())
	{
		warn_invalid_config_value("allow_headers", "Content-Type");
		return copy_allow_headers(DEFAULT_CORS_CONFIG.allow_headers, allocator);
	}

	sz len           = field.get_len();
	String[] headers = alloc::new_array(allocator, String, len);
	for (sz i = 0; i < len; i++)
	{
		Object* item = field.get_at(i);
		if (!item || !item.is_string())
		{
			for (sz j = 0; j < i; j++)
			{
				headers[j].free(allocator);
			}
			alloc::free(allocator, headers);
			warn_invalid_config_value("allow_headers", "Content-Type");
			return copy_allow_headers(DEFAULT_CORS_CONFIG.allow_headers, allocator);
		}
		headers[i] = item.s.copy(allocator);
	}
	return headers;
}

fn int parse_max_age(Object* cors_obj) @private
{
	int max_age = get_or_default{int}(cors_obj, "max_age", DEFAULT_CORS_CONFIG.max_age);
	if (max_age < 0)
	{
		warn_invalid_config_value("max_age", "0");
		return DEFAULT_CORS_CONFIG.max_age;
	}
	return max_age;
}

<*
 Copy another CORS config into this instance.

 Performs deep copies for owned string and array fields using the provided
 allocator.

 @param [in] other : "Source CORS config"
 @param [&inout] allocator : "Allocator used for copied fields"
*>
fn void CorsConfig.from_other(&self, CorsConfig* other, Allocator allocator)
{
	self.enabled = other.enabled;
	self.allow_methods = copy_allow_methods(other.allow_methods, allocator);
	self.allow_headers = copy_allow_headers(other.allow_headers, allocator);
	self.allow_origin = other.allow_origin.copy(allocator);
	self.allow_credentials = other.allow_credentials;
	self.max_age = other.max_age;
}

<*
 Parse CORS configuration from a JSON object.

 @param [&inout] allocator : "Allocator used for copied fields"
 @param [in] cors_obj : "JSON object containing CORS settings"
*>
fn void CorsConfig.parse_from_object(&self, Allocator allocator, Object* cors_obj)
{
	@pool()
	{
		warn_unknown_keys(
			cors_obj,
			"cors",
			{ "enabled", "allow_methods", "allow_headers", "allow_origin", "allow_credentials", "max_age" }
		);

		String parsed_allow_origin = get_or_default{String}(cors_obj, "allow_origin", DEFAULT_CORS_CONFIG.allow_origin);

		self.enabled = get_or_default{bool}(cors_obj, "enabled", DEFAULT_CORS_CONFIG.enabled);
		self.allow_methods = parse_allow_methods(cors_obj, allocator);
		self.allow_headers = parse_allow_headers(cors_obj, allocator);
		self.allow_origin = parsed_allow_origin.copy(allocator);
		self.allow_credentials = get_or_default{bool}(
			cors_obj,
			"allow_credentials",
			DEFAULT_CORS_CONFIG.allow_credentials
		);
		self.max_age = parse_max_age(cors_obj);
	};
}

<*
 Free dynamically allocated CORS config fields.

 @param [&inout] allocator : "Allocator used for previously allocated fields"
*>
fn void CorsConfig.free(&self, Allocator allocator)
{
	for (sz i = 0; i < self.allow_headers.len; i++)
	{
		self.allow_headers[i].free(allocator);
	}
	alloc::free(allocator, self.allow_headers);
	alloc::free(allocator, self.allow_methods);
	alloc::free(allocator, self.allow_origin);
}