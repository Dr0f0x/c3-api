# Struct Binding

Request bodies and query parameters can be decoded into C3 structs. Field
names and required fields are declared with attributes, so the same structure
can be used for JSON, XML, and form data.

```c3
struct Product
{
    String name @Json("name", true) @Xml("name", true) @Form("name", true);
    String category @Json("category", true) @Xml("category", true) @Form("category", true);
    float price @Json("price", true) @Xml("price", true) @Form("price", true);
    uint quantity @Json("quantity", true) @Xml("quantity", true) @Form("quantity", true);

    Supplier supplier @Json("supplier", true) @Xml("supplier", true) @Form("supplier", true);
}

struct Supplier
{
    String name @Json("name", true) @Xml("name", true) @Form("name", true);
    String email @Json("email", true) @Xml("email", true) @Form("email", true);
}
```

## Field attributes

| Attribute | Used for | Arguments |
| --- | --- | --- |
| `@Json` | JSON binding and serialization | Field name, required flag |
| `@Xml` | XML binding and serialization | Field name, required flag |
| `@Form` | Form binding and serialization | Field name, required flag |

The first argument is the external field name. If a format attribute is
missing, the parser for the format falls back to the C3 member name. The second argument
controls whether a missing field is an error:

- `true`: a missing field faults with `JSON_MISSING_FIELD`,
  `XML_MISSING_FIELD`, or `FORM_MISSING_FIELD`.
- `false`: a missing field leaves the member at its zero value.

Use the special field name `"-"` to exclude a member from a format:

```c3
String internal @Json("-", false) @Xml("-", false) @Form("-", false);
```

Attributes are independent. A member can use one encoding, all three, or none.
Nested structs are bound recursively. Fields that are present in the input but
not declared on the struct are ignored.

## Binding a request

The request module provides convenience functions that bind request data:

| Function | Input |
| --- | --- |
| `request::from_json{Type}(req, allocator)` | JSON request body |
| `request::from_xml{Type}(req, allocator)` | XML request body |
| `request::from_form{Type}(req, allocator)` | Form body, or query parameters for `GET` |

Each returns `Type*?`. The returned value is allocated with the supplied
allocator.

```c3
import c3api;
import c3api::encoding;
import c3api::http::request;
import c3api::http::response;

struct User
{
    String name @Json("name", true) @Xml("name", true) @Form("name", true);
    String email @Json("email", false) @Xml("email", false) @Form("email", false);
}

fn void create_user(
    void* self = null,
    Allocator allocator,
    HandlerContext* ctx,
    HttpRequest* req,
    HttpResponse* res,
)
{
    User*? user_opt = request::from_json{User}(req, allocator);

    if (catch err = user_opt)
    {
        res.status = HttpStatus.BAD_REQUEST;
        res.body = string::format(allocator, "invalid request: %s", err);
        return;
    }

    User user = *user_opt;

    // Continue processing the request
}
```

`from_form` selects its input from the method:

- `GET` binds `req.query`.
- Every other method binds `req.body`.

The binding functions do not inspect `Content-Type`. They parse the available
bytes using the requested format, so validate the header yourself when the
endpoint accepts multiple representations.

## Writing a response

The response module provides convenience functions that marshal a struct and
set the response body and `Content-Type`:

| Function | Output |
| --- | --- |
| `response::as_json{Type}(res, allocator, value)` | JSON response body |
| `response::as_xml{Type}(res, allocator, value, root: "response")` | XML response body |
| `response::as_form{Type}(res, allocator, value)` | Form-encoded response body |

The `value` argument is a pointer to `Type`. Each helper sets `Content-Type`
and replaces `res.body`. They do not change `res.status`, so set the status
code before returning.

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
    Product product = {
        .name = "Mechanical Keyboard",
        .category = "electronics",
        .price = 89.99,
        .quantity = 2,
        .supplier = {
            .name = "Example Electronics",
            .email = "sales@example.com"
        }
    };

    res.status = HttpStatus.CREATED;
    response::as_json{Product}(res, allocator, &product);
}
```

`as_json` accepts an optional `indent` argument, and `as_xml` accepts an
optional `root` element name. For format-specific serialization options and
the lower-level marshalling helpers (`json::marshal_json`, `xml::marshal_xml`,
and `form::marshal_form`), see [JSON](json.md), [XML](xml.md), and
[Forms](forms.md).

## Supported types

All three encodings support structs, nested structs, strings, signed and
unsigned integers, floats, booleans, enums, and arrays, slices, and vectors of
those values.

## Binding errors

| Error | Meaning |
| --- | --- |
| `JSON_MALFORMED` | The body could not be parsed as JSON. |
| `JSON_MISSING_FIELD` | A field marked required was absent. |
| `XML_MALFORMED` | The body could not be parsed as XML. |
| `XML_MISSING_FIELD` | A field marked required was absent. |
| `FORM_MALFORMED` | The form data could not be parsed. |
| `FORM_MISSING_FIELD` | A field marked required was absent. |

Use `if (catch err = value)` to turn a binding failure into an error response.

## See also

- [JSON](json.md) — JSON-specific behavior and serialization.
- [XML](xml.md) — XML-specific behavior and serialization.
- [Forms](forms.md) — form field names, nested values, and arrays.
- [Request](../request.md) — request bodies and parsing.
- [Response](../response.md) — status codes and response bodies.
