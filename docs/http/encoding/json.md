# JSON

JSON uses the `@Json` field attribute. The attribute name is the JSON key.

```c3
struct Product
{
    String name @Json("name", true);
    String category @Json("category", true);
    float price @Json("price", true);
    uint quantity @Json("quantity", true);
}
```

`@Json(name, required)` sets the JSON key and whether the field must be
present. If `@Json` is omitted, the C3 member name is used. A missing required
field faults with `JSON_MISSING_FIELD`, an optional field keeps its zero value.
Use `@Json("-", false)` to explicitly exclude a member from JSON.

## Binding JSON

`request::from_json` parses `req.body` and binds it to a struct:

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
    Product*? product_opt = request::from_json{Product}(req, allocator);

    if (catch err = product_opt)
    {
        res.status = HttpStatus.BAD_REQUEST;
        res.body = string::format(allocator, "invalid JSON: %s", err);
        return;
    }

    Product product = *product_opt;

    // Continue processing the parsed product
}
```

The function allocates the result with the supplied allocator and returns
`Type*?`. Binding is recursive for nested struct fields. Fields present in the
document but absent from the struct are ignored.

For raw bytes, use `encoding::bind_json{Product}(allocator, &product, req.body)!`.
It is the lower-level function behind `request::from_json`. Neither function
inspects `Content-Type`, they parse the bytes as JSON regardless of the header,
so validate it yourself when an endpoint accepts multiple representations.

### Binding errors

| Error | Meaning |
| --- | --- |
| `JSON_MALFORMED` | The body is not valid JSON. |
| `JSON_MISSING_FIELD` | A field marked required with `@Json(name, true)` is absent. |

Binding also converts each field's parsed value into the member's C3 type.
When a present field cannot be converted, the underlying conversion fault
propagates unchanged instead of being wrapped in `JSON_MALFORMED`:

- `TYPE_MISMATCH` when the parsed value's type cannot convert to the field type.
- `string::MALFORMED_INTEGER` when a string value cannot be parsed as an integer
  field.
- `string::MALFORMED_FLOAT` when a string value cannot be parsed as a float
  field.

## Serializing JSON

`response::as_json` marshals a struct and sets
`Content-Type: application/json; charset=utf-8`:

```c3
Product product = {
    .name = "Mechanical Keyboard",
    .category = "electronics",
    .price = 89.99,
    .quantity = 2
};

res.status = HttpStatus.CREATED;
response::as_json{Product}(res, allocator, &product);
```

You can pass an additional argument to customize the indentation style of the JSON output:

```c3
import c3api::encoding::json;

response::as_json{Product}(
    res,
    allocator,
    &product,
    indent: json::Indent.SPACE_2
);
```

Available indentation values are `NONE`, `TAB`, and `SPACE_1` through
`SPACE_5`.

To serialize without setting a response, use the JSON module directly.
`json::marshal_json(allocator, value, indent = json::Indent.NONE)` returns a
`String` allocated with `allocator`:

```c3
import c3api::encoding::json;

String json_text = json::marshal_json(allocator, product);
String pretty = json::marshal_json(
    allocator,
    product,
    indent: json::Indent.SPACE_2
);
```

`json::marshal_json_to(stream, value, indent = json::Indent.NONE)` writes the
same representation to any `OutStream` and returns `void?`. This avoids
allocating the complete JSON string:

```c3
import std::core::dstring;
import c3api::encoding::json;

DString out;
out.tinit();
defer out.free();

json::marshal_json_to(&out, product, indent: json::Indent.SPACE_2)!;
```

Both functions require a struct with serializable fields.

### Serialization errors

`marshal_json_to` returns `void?` and can fault with `json::INVALID_NUMBER` when
a float field is `NaN` or infinity, or with an output-stream error when a write
fails. `marshal_json` and `response::as_json` fault on the same conditions.

See [Struct binding](binding.md#supported-types) for the types that can be
serialized.

## See also

- [Struct binding](binding.md) — shared attributes and binding rules.
- [XML](xml.md) — XML binding and serialization.
- [Forms](forms.md) — form binding and serialization.
- [Response](../response.md) — status codes and response bodies.
