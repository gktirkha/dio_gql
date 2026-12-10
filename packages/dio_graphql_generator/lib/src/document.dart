/// A node in a generated selection set.
sealed class SelectionNode {}

/// A field, such as `alias: name(arg: $v) @include(if: $x) { ... }`.
class FieldNode extends SelectionNode {
  /// Creates a [FieldNode].
  FieldNode(
    this.name, {
    this.alias,
    Map<String, String>? arguments,
    List<String>? directives,
    this.children,
  }) : arguments = arguments ?? {},
       directives = directives ?? [];

  /// GraphQL field name.
  final String name;

  /// Alias, or `null`.
  final String? alias;

  /// Argument name → GraphQL value source, such as `$first` or `10`.
  final Map<String, String> arguments;

  /// Directive sources, such as `@include(if: $withPosts)`.
  final List<String> directives;

  /// Sub-selection, or `null` for a leaf.
  final List<SelectionNode>? children;

  /// The key of this field in the response.
  String get responseKey => alias ?? name;
}

/// An inline fragment, `... on Type { ... }`.
class InlineFragmentNode extends SelectionNode {
  /// Creates an [InlineFragmentNode].
  InlineFragmentNode(this.typeCondition, this.children);

  /// The type condition.
  final String typeCondition;

  /// The selection.
  final List<SelectionNode> children;
}

/// A fragment spread, `...Name`.
class FragmentSpreadNode extends SelectionNode {
  /// Creates a [FragmentSpreadNode].
  FragmentSpreadNode(this.name);

  /// Fragment name.
  final String name;
}

/// A named fragment definition.
class FragmentDefinitionNode {
  /// Creates a [FragmentDefinitionNode].
  FragmentDefinitionNode(this.name, this.typeCondition, this.children);

  /// Fragment name.
  final String name;

  /// The type condition.
  final String typeCondition;

  /// The selection.
  final List<SelectionNode> children;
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
    required List<SelectionNode> selections,
    this.fragments = const [],
  }) : selections = List.unmodifiable(selections);

  /// `query`, `mutation` or `subscription`.
  final String type;

  /// Operation name.
  final String name;

  /// Variable definitions.
  final List<VariableNode> variables;

  /// The root fields: one, or several with `@Query.roots`.
  final List<SelectionNode> selections;

  /// Named fragments used by the selection.
  final List<FragmentDefinitionNode> fragments;

  /// Prints the operation, followed by its fragments.
  String print() {
    final out = StringBuffer('$type $name');
    if (variables.isNotEmpty) {
      out.write('(');
      out.write(variables.map((v) => '\$${v.name}: ${v.type}').join(', '));
      out.write(')');
    }
    out.write(' {\n');
    for (final s in selections) {
      _printSelection(out, s, 1);
    }
    out.write('}');
    for (final f in fragments) {
      out.write('\n\nfragment ${f.name} on ${f.typeCondition} {\n');
      for (final c in f.children) {
        _printSelection(out, c, 1);
      }
      out.write('}');
    }
    return out.toString();
  }

  static void _printChildren(
    StringBuffer out,
    List<SelectionNode> children,
    int depth,
  ) {
    out.write(' {\n');
    for (final c in children) {
      _printSelection(out, c, depth + 1);
    }
    out.write('${'  ' * depth}}');
  }

  static void _printSelection(StringBuffer out, SelectionNode node, int depth) {
    final indent = '  ' * depth;
    switch (node) {
      case FieldNode():
        out.write(indent);
        if (node.alias != null) out.write('${node.alias}: ');
        out.write(node.name);
        if (node.arguments.isNotEmpty) {
          out.write('(');
          out.write(
            node.arguments.entries
                .map((e) => '${e.key}: ${e.value}')
                .join(', '),
          );
          out.write(')');
        }
        for (final d in node.directives) {
          out.write(' $d');
        }
        final children = node.children;
        if (children != null) _printChildren(out, children, depth);
      case InlineFragmentNode():
        out.write('$indent... on ${node.typeCondition}');
        _printChildren(out, node.children, depth);
      case FragmentSpreadNode():
        out.write('$indent...${node.name}');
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
