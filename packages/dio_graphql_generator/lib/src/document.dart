/// A field in a generated selection set.
class FieldNode {
  /// Creates a [FieldNode].
  FieldNode(this.name, {this.arguments = const {}, this.children});

  /// GraphQL field name.
  final String name;

  /// Argument name → variable name.
  final Map<String, String> arguments;

  /// Sub-selection, or `null` for a leaf.
  final List<FieldNode>? children;
}

/// A variable definition such as `$id: ID!`.
class VariableNode {
  /// Creates a [VariableNode].
  VariableNode(this.name, this.type);

  /// Variable name without `$`.
  final String name;

  /// GraphQL type, such as `[String!]!`.
  final String type;
}

/// A generated operation.
class OperationNode {
  /// Creates an [OperationNode].
  OperationNode({
    required this.type,
    required this.name,
    required this.variables,
    required this.root,
  });

  /// `query` or `mutation`.
  final String type;

  /// Operation name.
  final String name;

  /// Variable definitions.
  final List<VariableNode> variables;

  /// The single root field.
  final FieldNode root;

  /// Prints the operation as a GraphQL document.
  String print() {
    final out = StringBuffer('$type $name');
    if (variables.isNotEmpty) {
      out.write('(');
      out.write(variables.map((v) => '\$${v.name}: ${v.type}').join(', '));
      out.write(')');
    }
    out.write(' {\n');
    _printField(out, root, 1);
    out.write('}');
    return out.toString();
  }

  static void _printField(StringBuffer out, FieldNode field, int depth) {
    final indent = '  ' * depth;
    out.write('$indent${field.name}');
    if (field.arguments.isNotEmpty) {
      out.write('(');
      out.write(
        field.arguments.entries.map((e) => '${e.key}: \$${e.value}').join(', '),
      );
      out.write(')');
    }
    final children = field.children;
    if (children != null) {
      out.write(' {\n');
      for (final c in children) {
        _printField(out, c, depth + 1);
      }
      out.write('$indent}');
    }
    out.write('\n');
  }
}

const _graphQLName = r'^[_A-Za-z][_0-9A-Za-z]*$';

/// Whether [name] is a valid GraphQL name.
bool isGraphQLName(String name) => RegExp(_graphQLName).hasMatch(name);

/// Whether [type] is a syntactically valid GraphQL type reference.
bool isGraphQLTypeRef(String type) {
  var t = type.trim();
  if (t.endsWith('!')) t = t.substring(0, t.length - 1).trim();
  if (t.startsWith('[') && t.endsWith(']')) {
    return isGraphQLTypeRef(t.substring(1, t.length - 1));
  }
  return isGraphQLName(t);
}
