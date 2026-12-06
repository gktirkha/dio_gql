/// Thrown for invalid hand-written GraphQL documents.
class GraphQLSyntaxError implements Exception {
  /// Creates a [GraphQLSyntaxError].
  GraphQLSyntaxError(this.message, this.line, this.column);

  /// What is wrong.
  final String message;

  /// 1-based line.
  final int line;

  /// 1-based column.
  final int column;

  @override
  String toString() => '$message (line $line, column $column)';
}

/// What the generator needs to know about a hand-written document.
class ParsedOperation {
  /// Creates a [ParsedOperation].
  ParsedOperation({
    required this.type,
    required this.name,
    required this.variables,
    required this.rootFields,
  });

  /// `query`, `mutation` or `subscription`.
  final String type;

  /// Operation name, or `null` for an anonymous operation.
  final String? name;

  /// Declared variable names, without `$`.
  final Set<String> variables;

  /// Response keys (alias or name) of the root fields.
  final List<String> rootFields;
}

enum _Kind { punct, name, value, eof }

class _Token {
  _Token(this.kind, this.text, this.line, this.column);
  final _Kind kind;
  final String text;
  final int line;
  final int column;
}

List<_Token> _lex(String src) {
  final tokens = <_Token>[];
  var i = 0;
  var line = 1;
  var lineStart = 0;

  Never fail(String msg) =>
      throw GraphQLSyntaxError(msg, line, i - lineStart + 1);

  while (i < src.length) {
    final c = src[i];
    final col = i - lineStart + 1;
    if (c == '\n') {
      line++;
      i++;
      lineStart = i;
    } else if (c == ' ' || c == '\t' || c == '\r' || c == ',' || c == '﻿') {
      i++;
    } else if (c == '#') {
      while (i < src.length && src[i] != '\n') {
        i++;
      }
    } else if (src.startsWith('...', i)) {
      tokens.add(_Token(_Kind.punct, '...', line, col));
      i += 3;
    } else if ('!\$&()[]{}:=@|'.contains(c)) {
      tokens.add(_Token(_Kind.punct, c, line, col));
      i++;
    } else if (RegExp('[_A-Za-z]').hasMatch(c)) {
      final start = i;
      while (i < src.length && RegExp('[_0-9A-Za-z]').hasMatch(src[i])) {
        i++;
      }
      tokens.add(_Token(_Kind.name, src.substring(start, i), line, col));
    } else if (RegExp('[-0-9]').hasMatch(c)) {
      final start = i;
      i++;
      while (i < src.length && RegExp('[0-9.eE+-]').hasMatch(src[i])) {
        i++;
      }
      tokens.add(_Token(_Kind.value, src.substring(start, i), line, col));
    } else if (src.startsWith('"""', i)) {
      final start = i;
      i += 3;
      while (true) {
        if (i >= src.length) fail('Unterminated block string');
        if (src.startsWith(r'\"""', i)) {
          i += 4;
        } else if (src.startsWith('"""', i)) {
          i += 3;
          break;
        } else {
          if (src[i] == '\n') {
            line++;
            lineStart = i + 1;
          }
          i++;
        }
      }
      tokens.add(_Token(_Kind.value, src.substring(start, i), line, col));
    } else if (c == '"') {
      final start = i;
      i++;
      while (true) {
        if (i >= src.length || src[i] == '\n') fail('Unterminated string');
        if (src[i] == r'\') {
          i += 2;
        } else if (src[i] == '"') {
          i++;
          break;
        } else {
          i++;
        }
      }
      tokens.add(_Token(_Kind.value, src.substring(start, i), line, col));
    } else {
      fail('Unexpected character "$c"');
    }
  }
  tokens.add(_Token(_Kind.eof, '', line, i - lineStart + 1));
  return tokens;
}

/// Parses the structure of a document: its operations, their variables and
/// root fields. It checks brackets and the shape of definitions, not types.
///
/// Throws [GraphQLSyntaxError] if the document is malformed or does not
/// contain exactly one operation.
ParsedOperation parseOperation(String source) {
  final t = _lex(source);
  var p = 0;

  _Token peek() => t[p];
  Never fail(String msg, [_Token? at]) {
    final tok = at ?? peek();
    throw GraphQLSyntaxError(msg, tok.line, tok.column);
  }

  _Token expect(String text) {
    final tok = peek();
    if (tok.text != text || tok.kind == _Kind.value) {
      fail(
        'Expected "$text" but found "${tok.text.isEmpty ? 'end of document' : tok.text}"',
      );
    }
    p++;
    return tok;
  }

  String expectName() {
    final tok = peek();
    if (tok.kind != _Kind.name) fail('Expected a name');
    p++;
    return tok.text;
  }

  // Skips a balanced group starting at the current opening bracket.
  void skipGroup() {
    const pairs = {'(': ')', '[': ']', '{': '}'};
    final stack = <String>[];
    do {
      final tok = peek();
      if (tok.kind == _Kind.eof) fail('Unbalanced "${stack.last}"');
      if (tok.kind == _Kind.punct && pairs.containsKey(tok.text)) {
        stack.add(pairs[tok.text]!);
      } else if (tok.kind == _Kind.punct && pairs.containsValue(tok.text)) {
        if (stack.isEmpty || stack.last != tok.text) {
          fail('Unexpected "${tok.text}"');
        }
        stack.removeLast();
      }
      p++;
    } while (stack.isNotEmpty);
  }

  void skipDirectives() {
    while (peek().text == '@') {
      p++;
      expectName();
      if (peek().text == '(') skipGroup();
    }
  }

  // Parses a selection set and returns root response keys.
  List<String> selectionSet() {
    expect('{');
    final keys = <String>[];
    while (peek().text != '}') {
      if (peek().kind == _Kind.eof) fail('Unclosed "{"');
      if (peek().text == '...') {
        p++;
        if (peek().text == 'on') {
          p++;
          expectName();
        } else if (peek().kind == _Kind.name) {
          expectName();
        }
        skipDirectives();
        if (peek().text == '{') skipGroup();
        continue;
      }
      var key = expectName();
      if (peek().text == ':') {
        p++;
        expectName();
      }
      if (peek().text == '(') skipGroup();
      skipDirectives();
      if (peek().text == '{') skipGroup();
      keys.add(key);
    }
    expect('}');
    return keys;
  }

  final operations = <ParsedOperation>[];
  while (peek().kind != _Kind.eof) {
    final tok = peek();
    if (tok.text == '{') {
      operations.add(
        ParsedOperation(
          type: 'query',
          name: null,
          variables: {},
          rootFields: selectionSet(),
        ),
      );
    } else if (tok.text == 'query' ||
        tok.text == 'mutation' ||
        tok.text == 'subscription') {
      p++;
      final name = peek().kind == _Kind.name ? expectName() : null;
      final variables = <String>{};
      if (peek().text == '(') {
        p++;
        while (peek().text != ')') {
          expect('\$');
          variables.add(expectName());
          expect(':');
          // Type, default value and directives up to the next variable.
          var depth = 0;
          while (true) {
            final x = peek();
            if (x.kind == _Kind.eof) fail('Unclosed "("');
            if (depth == 0 && (x.text == '\$' || x.text == ')')) break;
            if (x.text == '(' || x.text == '[' || x.text == '{') depth++;
            if (x.text == ')' || x.text == ']' || x.text == '}') depth--;
            p++;
          }
        }
        expect(')');
      }
      skipDirectives();
      operations.add(
        ParsedOperation(
          type: tok.text,
          name: name,
          variables: variables,
          rootFields: selectionSet(),
        ),
      );
    } else if (tok.text == 'fragment') {
      p++;
      expectName();
      expect('on');
      expectName();
      skipDirectives();
      if (peek().text != '{') fail('Expected "{"');
      skipGroup();
    } else {
      fail('Expected an operation or fragment, found "${tok.text}"');
    }
  }

  if (operations.length != 1) {
    throw GraphQLSyntaxError(
      'Expected exactly one operation, found ${operations.length}',
      1,
      1,
    );
  }
  return operations.single;
}
