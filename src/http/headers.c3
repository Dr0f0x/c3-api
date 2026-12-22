// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Dr0f0x

module c3api::http::headers;

import std::collections;
import std::io;

<*
 HTTP headers map keyed by header name.

 Header names are matched case-insensitively using ASCII letter folding.
 The spelling of the first inserted name is kept for storage and output.
*>
struct HttpHeaders (Printable)
{
	HashMap{String, List{String}} header_map;
	HashMap{String, String} canonical_map;

	Allocator allocator;
}

<*
 Initialize the headers collection with an allocator.

 @param self : "Header collection to initialize"
 @param [&inout] allocator : "Allocator to use for internal allocations"
 @return "The initialized headers collection"
*>
fn HttpHeaders* HttpHeaders.init(&self, Allocator allocator)
{
	self.header_map.init(allocator);
	self.canonical_map.init(allocator);
	self.allocator = allocator;
	return self;
}

<*
 Check if the headers collection has been initialized.

 @param self : "Header collection to inspect"
 @return "true if initialized, false otherwise"
*>
fn bool HttpHeaders.is_initialized(&self)
{
	return self.header_map.is_initialized();
}

<*
 Find a header entry regardless of the casing of the requested name.

 @param self : "Header collection to search"
 @param header_name : "Header field name"
 @return "The matching entry, or NOT_FOUND~ if no such header exists"
*>
fn map::Entry{String, List{String}}*? HttpHeaders.find_entry(&self, String header_name)
{
	@pool()
	{
		String normalized = header_name.to_lower_tcopy();
		if (try canonical = self.canonical_map.get_ref(normalized))
		{
			if (try entry = self.header_map.get_entry(*canonical))
			{
				return entry;
			}
		}
		return NOT_FOUND~;
	};
}

<*
 Store a new header entry and remember its canonical spelling.

 @param self : "Header collection to update"
 @param header_name : "Header field name"
 @param header_values : "List of header field values"
*>
fn void HttpHeaders.store_header(&self, String header_name, List{String} header_values)
{
	@pool()
	{
		String normalized = header_name.to_lower_tcopy();
		self.header_map.set(header_name, header_values);
		if (try entry = self.header_map.get_entry(header_name))
		{
			self.canonical_map.set(normalized, entry.key);
		}
	};
}

<*
 Set header values in the headers map.

 If the header key already exists, the value list is replaced with the new values.

 @param self : "Header collection to update"
 @param [in] header_name : "Header field name"
 @param [in] header_values : "List of header field values"
 @return "True if the header key already existed, false if a new header key was added"
*>
fn bool HttpHeaders.set_header_values(&self, String header_name, String ...header_values)
{
	if (try entry = self.find_entry(header_name))
	{
		entry.value.clear();
		entry.value.push_all(header_values);
		return true;
	}
	else
	{
		List{String} header;
		header.init(self.allocator);
		header.push_all(header_values);
		self.store_header(header_name, header);
		return false;
	}
}

<*
 Set header values in the headers map.

 If the header key already exists, the value list is replaced with the new values.

 @param self : "Header collection to update"
 @param [in] header_name : "Header field name"
 @param header_values : "Array of header field values"
 @return "True if the header key already existed, false if a new header key was added"
*>
fn bool HttpHeaders.set_header_values_list(&self, String header_name, List{String} header_values) @operator([]=)
{
	if (try entry = self.find_entry(header_name))
	{
		entry.value = header_values;
		return true;
	}
	else
	{
		self.store_header(header_name, header_values);
		return false;
	}
}

<*
 Set a header value in the headers map.

 If the header key already exists, the value list is replaced with the new value.

 @param self : "Header collection to update"
 @param [in] header_name : "Header field name"
 @param [in] header_value : "Header field value"
 @return "True if the header key already existed, false if a new header key was added"
*>
fn bool HttpHeaders.set_header_value(&self, String header_name, String header_value)
{
	if (try entry = self.find_entry(header_name))
	{
		entry.value.clear();
		entry.value.push(header_value);
		return true;
	}
	else
	{
		List{String} header;
		header.init(self.allocator);
		header.push(header_value);
		self.store_header(header_name, header);
		return false;
	}
}

<*
 Add mutiple header values to the headers map.

 If the header key already exists, the values are appended to its value list.

 @param self : "Header collection to update"
 @param [in] header_name : "Header field name"
 @param [in] header_values : "List of header field values"
 @return "True if the header key already existed, false if a new header key was added"
*>
fn bool HttpHeaders.add_header_values(&self, String header_name, String ...header_values)
{
	if (try entry = self.find_entry(header_name))
	{
		entry.value.push_all(header_values);
		return true;
	}
	else
	{
		List{String} header;
		header.init(self.allocator);
		header.push_all(header_values);
		self.store_header(header_name, header);
		return false;
	}
}

<*
 Add a header value in the headers map.

 If the header key already exists, the value is appended to its value list.

 @param self : "Header collection to update"
 @param [in] header_name : "Header field name"
 @param [in] header_value : "Header field value"
 @return "True if the header key already existed, false if a new header key was added"
*>
fn bool HttpHeaders.add_header_value(&self, String header_name, String header_value)
{
	if (try entry = self.find_entry(header_name))
	{
		entry.value.push(header_value);
		return true;
	}
	else
	{
		List{String} header;
		header.init(self.allocator);
		header.push(header_value);
		self.store_header(header_name, header);
		return false;
	}
}

<*
 Get the list of values for a given header key.

 @param self : "Header collection to query"
 @param [in] header_name : "Header field name"
 @return "The list of values for the header key, or NOT_FOUND~ if the key does not exist"
*>
fn List{String}? HttpHeaders.get_header_values(&self, String header_name) @operator([])
{
	if (try entry = self.find_entry(header_name))
	{
		return entry.value;
	}
	return NOT_FOUND~;
}

<*
 Get the number of unique header keys in the headers map.

 @param self : "Header collection to query"
 @return "The count of unique header keys"
*>
fn sz HttpHeaders.len(&self)
{
	return self.header_map.len();
}

<*
 Parse header lines into the headers map.
 Each line must be in the form `name: value`.

 Example:

 [
 "Content-Type: application/json",
 "Content-Length: 123",
 ""
 ]

 becomes:

 - Content-Type -> ["application/json"]
 - Content-Length -> ["123"]

 @param [&inout] self : "The header collection to populate"
 @param lines : "Header lines, consumed and freed by this function"
 @return "Success or a header parsing error"
*>
fn void? HttpHeaders.set_from_lines(&self, List{String} lines)
{
	@pool()
	{
		foreach (line : lines)
		{
			line = line.trim();
			if (line == "") continue;

			sz colon = line.index_of_char(':')!;

			String header_name  = line[0..colon - 1].trim();
			String header_value = line[colon + 1..].trim();

			self.set_header_value(header_name, header_value);
		}
		lines.free();
	};
}

<*
 Iterate over header names and their values.
 @param headers : "Header collection"
*>
macro HttpHeaders.@each(headers; @body(key, value))
{
	headers.header_map.@each_entry(; map::Entry{String, List{String}}* entry)
	{
		@body(entry.key, entry.value);
	};
}

<*
 Iterate over internal header map entries.
 @param headers : "Header collection"
*>
macro HttpHeaders.@each_entry(headers; @body(entry))
{
	if (!headers.header_map.count) return;
	foreach (&entry : headers.header_map.table)
	{
		while (entry)
		{
			@body(entry);
			entry = entry.next;
		}
	}
}

<*
 Clear all headers and free their value lists.

 @param self : "Header collection to clear"
*>
fn void HttpHeaders.clear(&self)
{
	foreach (List{String} value : self.header_map.value_iter())
	{
		value.free();
	}
	self.header_map.clear();
	self.canonical_map.clear();
}

<*
 Free the header collection and its internal resources.

 @param self : "Header collection to free"
*>
fn void HttpHeaders.free(&self)
{
	self.clear();
	self.header_map.free();
	self.canonical_map.free();
}

<*
 Format the header collection using the underlying headers map formatter.

 @param self : "Header collection to format"
 @param [inout] formatter : "Formatter to write output to"
 @return "The number of characters written, or an error"
*>
fn sz? HttpHeaders.to_format(&self, Formatter* formatter) @dynamic
{
	return self.header_map.to_format(formatter);
}