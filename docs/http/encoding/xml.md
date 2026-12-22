# XML

XML uses the `@Xml` field attribute. The attribute name is the element name.

```c3
struct Product
{
    String name @Xml("name", true);
    String category @Xml("category", true);
    float price @Xml("price", true);
    uint quantity @Xml("quantity", true);
}
```

`@Xml(name, required)` sets the element name and whether the field must be
present. If `@Xml` is omitted, the C3 member name is used. A missing required
field faults with `XML_MISSING_FIELD`; an optional field keeps its zero value.
Use `@Xml("-", false)` to explicitly exclude a member from XML.

## XML structure

Binding ignores the name of the root element and reads the fields from its
child elements:

```xml
<product>
    <name>Mechanical Keyboard</name>
    <category>electronics</category>
    <price>89.99</price>
    <quantity>2</quantity>
</product>
```

The root element could be named `item` or `response`. Only the child element
names are matched against the struct fields. Nested structs use nested
elements.

Element text is converted to the field type during binding. Boolean text
`true` and `false`, integer text, and decimal text containing a `.` are parsed
as the corresponding scalar values while other text is treated as a string.

## Binding XML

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
    Product*? product_opt = request::from_xml{Product}(req, allocator);

    if (catch err = product_opt)
    {
        res.status = HttpStatus.BAD_REQUEST;
        res.body = string::format(allocator, "invalid XML: %s", err);
        return;
    }

    Product product = *product_opt;

    // Continue processing the parsed product
}
```

For raw bytes, use `encoding::bind_xml{Product}(allocator, &product, req.body)!`.
It is the lower-level function behind `request::from_xml`. Neither function
inspects `Content-Type`. They parse the bytes as XML regardless of the header,
so validate it yourself when an endpoint accepts multiple representations.

### Binding errors

| Error | Meaning |
| --- | --- |
| `XML_MALFORMED` | The body is not valid XML. |
| `XML_MISSING_FIELD` | A field marked required with `@Xml(name, true)` is absent. |

Binding also converts each field's parsed value into the member's C3 type.
When a present field cannot be converted, the underlying conversion fault
propagates unchanged instead of being wrapped in `XML_MALFORMED`:

- `TYPE_MISMATCH` when the parsed value's type cannot convert to the field type.
- `string::MALFORMED_INTEGER` when a string value cannot be parsed as an integer
  field.
- `string::MALFORMED_FLOAT` when a string value cannot be parsed as a float
  field.

## Serializing XML

`response::as_xml` marshals a struct, writes the XML declaration, and sets
`Content-Type: application/xml; charset=utf-8`:

```c3
Product product = {
    .name = "Mechanical Keyboard",
    .category = "electronics",
    .price = 89.99,
    .quantity = 2
};

res.status = HttpStatus.OK;
response::as_xml{Product}(res, allocator, &product, root: "product");
```

The `root` argument defaults to `"response"` but it can be set to virtually any value.
Struct fields become child
elements. Slice fields are emitted as repeated elements with the field name.
Element content and attribute-like text are escaped by the XML serializer.

To serialize without setting a response, use the XML module directly.
`xml::marshal_xml(allocator, value, root = "response")` returns a `String`
allocated with `allocator`. It writes the XML declaration and uses `root` as
the root element name:

```c3
String xml_text = xml::marshal_xml(allocator, product, "product");
```

`xml::marshal_xml_to(stream, value, root = "response")` writes the same
document to any `OutStream` and returns `void?`. This avoids allocating the
complete XML string:

```c3
import std::core::dstring;
import c3api::encoding::xml;

DString out;
out.tinit();
defer out.free();

xml::marshal_xml_to(&out, product, "product")!;
```

Both functions require a struct with serializable fields.

### Serialization errors

`marshal_xml_to` returns `void?` and can fault with an output-stream error when
a write fails. XML serialization has no format-specific fault. `marshal_xml`
and `response::as_xml` fault on the same stream errors.

See [Struct binding](binding.md#supported-types) for the types that can be
serialized.

## See also

- [Struct binding](binding.md) — shared attributes and binding rules.
- [JSON](json.md) — JSON binding and serialization.
- [Forms](forms.md) — form binding and serialization.
- [Response](../response.md) — status codes and response bodies.
