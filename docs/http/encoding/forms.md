# Forms

Form encoding uses the `@Form` field attribute. It applies to
`application/x-www-form-urlencoded` bodies and to query parameters for `GET`
requests.

```c3
struct Product
{
    String name @Form("name", true);
    String category @Form("category", true);
    float price @Form("price", true);
    uint quantity @Form("quantity", true);
}
```

`@Form(name, required)` sets the form field name and whether the field must be
present. If `@Form` is omitted, the C3 member name is used. A missing required
field faults with `FORM_MISSING_FIELD`, an optional field keeps its zero value.
Use `@Form("-", false)` to explicitly exclude a member from form data.

## Field names

Top-level fields use their attribute name:

```text
name=Mechanical+Keyboard&category=electronics&price=89.99&quantity=2
```

Nested structs use bracketed names:

```text
supplier[name]=Example+Electronics&supplier[email]=sales%40example.com
```

Brackets and other reserved characters are URL-encoded on the wire. The parser
accepts both the encoded form (`%5B`, `%5D`) and literal brackets.

Slice fields are serialized as repeated empty-bracket keys:

```text
tags[]=keyboard&tags[]=mechanical
```

## Encoding rules

Form components are URL-decoded during binding:

- `+` becomes a space.
- `%XX` sequences become the corresponding byte.
- Malformed `%` sequences fault with `FORM_MALFORMED`.
- Empty keys are ignored.

Numeric fields parse their text into the destination numeric type. Other
values remain text. Keys are matched exactly against the `@Form` names.

When serializing, unreserved characters (`A-Z`, `a-z`, `0-9`, `-`, `_`, `.`,
and `~`) are written as-is, spaces become `+`, and all other bytes use uppercase
percent escapes.

## Binding forms

`request::from_form` selects its input from the request method:

- `GET` binds `req.query`.
- Every other method binds `req.body`.

```c3
import c3api;
import c3api::encoding;
import c3api::http::request;
import c3api::http::response;

fn void create_product(
    void* self = null,
    Allocator allocator,
    HandlerContext* ctx,
    HttpRequest* req,
    HttpResponse* res,
)
{
    Product*? product_opt = request::from_form{Product}(req, allocator);

    if (catch err = product_opt)
    {
        res.status = HttpStatus.BAD_REQUEST;
        res.body = string::format(allocator, "invalid form: %s", err);
        return;
    }

    Product product = *product_opt;

    // Continue processing the parsed product
}
```

`request::from_form` does not inspect `Content-Type`, validate the header
yourself when an endpoint accepts multiple representations.

For raw bytes, use `encoding::bind_form{Product}(allocator, &product, req.body)!`.
To bind an existing query collection, use
`encoding::bind_form_query_params{Product}(allocator, &product, &req.query)!`.
These are the lower-level functions behind `request::from_form`.

### Binding errors

| Error | Meaning |
| --- | --- |
| `FORM_MALFORMED` | The body or query string is not valid form data. |
| `FORM_MISSING_FIELD` | A field marked required with `@Form(name, true)` is absent. |

Binding also converts each field's parsed value into the member's C3 type.
When a present field cannot be converted, the underlying conversion fault
propagates unchanged instead of being wrapped in `FORM_MALFORMED`:

- `TYPE_MISMATCH` when the parsed value's type cannot convert to the field type.
- `string::MALFORMED_INTEGER` when a string value cannot be parsed as an integer
  field.
- `string::MALFORMED_FLOAT` when a string value cannot be parsed as a float
  field.

## Serializing forms

`response::as_form` marshals a struct and sets
`Content-Type: application/x-www-form-urlencoded; charset=utf-8`:

```c3
res.status = HttpStatus.OK;
response::as_form{Product}(res, allocator, &product);
```

To serialize without setting a response, use the form module directly.
`form::marshal_form(allocator, value)` returns a `String` allocated with
`allocator`:

```c3
String body = form::marshal_form(allocator, product);
```

`form::marshal_form_to(stream, value)` writes the encoded form to any
`OutStream` and returns `void?`. Use it when you already have a destination
stream instead of needing a newly allocated `String`:

```c3
import std::core::dstring;
import c3api::encoding::form;

DString out;
out.tinit();
defer out.free();

form::marshal_form_to(&out, product)!;
```

Both functions require a struct with serializable fields.

### Serialization errors

`marshal_form_to` returns `void?` and can fault with an output-stream error when
a write fails. Form serialization has no format-specific fault. `marshal_form`
and `response::as_form` fault on the same stream errors.

See [Struct binding](binding.md#supported-types) for the types that can be
serialized.

## See also

- [Struct binding](binding.md) — shared attributes and binding rules.
- [JSON](json.md) — JSON binding and serialization.
- [XML](xml.md) — XML binding and serialization.
- [Path & query parameters](../../routing/parameters.md) — query parsing rules.
