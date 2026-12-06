## 1.0.0

* Support generic models such as `Page<T>` (json_serializable or freezed
  `genericArgumentFactories`): `fromJson` and `toJson` get a converter per
  type argument.
* **Breaking:** `Connection<T>` is no longer special. Relay connections are
  your own generic models; the query selects exactly their fields.
* Recursion limits tell generic models apart by type arguments, so
  `Connection<Article>` holding a `Connection<Author>` is not recursive.
* Requires dio_graphql 1.0.0.

## 0.0.2

* Add an example.

## 0.0.1

* Initial package skeleton.
