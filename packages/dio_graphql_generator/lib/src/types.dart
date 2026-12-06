import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';

import 'checkers.dart';
import 'document.dart';
import 'naming.dart';

/// Turns Dart types into GraphQL selections, variable types and the
/// expressions that convert values to and from JSON.
class TypeHelper {
  /// Creates a [TypeHelper].
  TypeHelper({required this.uploadScalar});

  /// GraphQL scalar name for `GqlUpload`.
  final String uploadScalar;

  // --- classification -----------------------------------------------------

  /// Whether [t] accepts `null`.
  static bool isNullable(DartType t) =>
      t is DynamicType ||
      t is InvalidType ||
      t.nullabilitySuffix == NullabilitySuffix.question;

  static bool _isCore(DartType t, String name) =>
      t is InterfaceType &&
      t.element.name == name &&
      t.element.library.isDartCore;

  /// Element type of a `List`, `Set` or `Iterable`, otherwise `null`.
  static DartType? iterableElement(DartType t) =>
      _isCore(t, 'List') || _isCore(t, 'Set') || _isCore(t, 'Iterable')
      ? (t as InterfaceType).typeArguments.single
      : null;

  static bool _isMap(DartType t) => _isCore(t, 'Map');

  static bool _isAny(DartType t) =>
      t is DynamicType || t is InvalidType || _isCore(t, 'Object');

  static bool _isEnum(DartType t) =>
      t is InterfaceType && t.element is EnumElement;

  /// Whether [t] is `GqlUpload`.
  static bool isUpload(DartType t) =>
      t is InterfaceType && uploadChecker.isExactlyType(t);

  /// Types json_serializable treats as plain values.
  static const _valueTypes = {
    'String', 'int', 'double', 'num', 'bool', 'DateTime', 'Duration', //
    'BigInt', 'Uri',
  };

  /// Whether [t] is a leaf in a selection set (no sub-selection).
  static bool _isLeaf(DartType t) =>
      _isAny(t) ||
      _isMap(t) ||
      _isEnum(t) ||
      (t is InterfaceType &&
          t.element.library.isInSdk &&
          _valueTypes.contains(t.element.name));

  /// Whether instances of [t] can be sent with `toJson()`: a declared or
  /// inherited `toJson` method, or a freezed / json_serializable class whose
  /// generated code adds one.
  static bool hasToJson(InterfaceType t) {
    final el = t.element;
    if ([t, ...t.allSupertypes].any(
      (s) => s.element.methods.any((m) => m.name == 'toJson' && !m.isStatic),
    )) {
      return true;
    }
    if (freezedChecker.hasAnnotationOf(el, throwOnUnresolved: false)) {
      return true;
    }
    final js = jsonSerializableChecker.firstAnnotationOf(
      el,
      throwOnUnresolved: false,
    );
    return js != null && js.getField('createToJson')?.toBoolValue() != false;
  }

  static bool _hasConverterAnnotation(Element e) {
    for (final a in e.metadata.annotations) {
      final type = a.computeConstantValue()?.type;
      if (type is InterfaceType &&
          type.allSupertypes.any(jsonConverterChecker.isExactlyType)) {
        return true;
      }
    }
    return false;
  }

  // --- selection sets -----------------------------------------------------

  /// The selection set for [type], or `null` if it is a leaf.
  ///
  /// [path] is the chain of model names used to report cycles.
  List<FieldNode>? selectionFor(
    DartType type,
    Element blame, [
    List<String> path = const [],
  ]) {
    final element = iterableElement(type);
    if (element != null) return selectionFor(element, blame, path);
    if (isUpload(type)) {
      throw InvalidGenerationSource(
        'GqlUpload can only be sent, not returned (${path.join('.')}).',
        element: blame,
      );
    }
    if (_isLeaf(type)) return null;
    if (type is! InterfaceType || type.element is! ClassElement) {
      throw InvalidGenerationSource(
        'Unsupported type `${type.getDisplayString()}` in a GraphQL result '
        '(${path.join('.')}).',
        element: blame,
      );
    }

    final name = type.element.name ?? '?';
    if (path.contains(name)) {
      throw InvalidGenerationSource(
        'Recursive model: ${[...path, name].join(' → ')}. '
        'Use a separate model for the nested level.',
        element: blame,
      );
    }
    final nextPath = [...path, name];
    return [
      for (final f in modelFields(type, blame))
        FieldNode(
          f.name,
          children: f.isLeaf
              ? null
              : selectionFor(f.type, blame, [...nextPath, f.name]),
        ),
    ];
  }

  /// The JSON fields of a json_serializable / freezed model.
  List<ModelField> modelFields(InterfaceType type, Element blame) {
    final cls = type.element as ClassElement;
    final name = cls.name;
    final fromJson = cls.getNamedConstructor('fromJson');
    if (fromJson == null) {
      throw InvalidGenerationSource(
        '`$name` has no `fromJson` constructor. Result types must be '
        'json_serializable or freezed classes.',
        element: blame,
      );
    }

    final classRename = _fieldRename(cls);
    final fields = <ModelField>[];

    if (freezedChecker.hasAnnotationOf(cls, throwOnUnresolved: false)) {
      final factories = [
        for (final c in type.constructors)
          if (c.isFactory && c.name != 'fromJson') c,
      ];
      if (factories.length != 1) {
        throw InvalidGenerationSource(
          '`$name` has ${factories.length} factory constructors. Freezed '
          'unions are not supported yet; use a class with one factory.',
          element: blame,
        );
      }
      final ctor = factories.single;
      final rename = _fieldRename(ctor) ?? classRename;
      for (final p in ctor.formalParameters) {
        final f = _field(p, p.type, rename);
        if (f != null) fields.add(f);
      }
    } else {
      final chain = <InterfaceType>[
        ...type.allSupertypes.where(
          (s) => s.element is ClassElement && !s.element.library.isInSdk,
        ),
      ].reversed.toList()..add(type);
      final seen = <String>{};
      for (final t in chain) {
        for (final fe in t.element.fields) {
          final fname = fe.name;
          if (fe.isStatic || !fe.isOriginDeclaration || fname == null) continue;
          if (!seen.add(fname)) continue;
          final ftype = type.getGetter(fname)?.returnType ?? fe.type;
          final f = _field(fe, ftype, classRename);
          if (f != null) fields.add(f);
        }
      }
    }
    return fields;
  }

  ModelField? _field(Element e, DartType type, String? rename) {
    final key = jsonKeyChecker.firstAnnotationOf(e, throwOnUnresolved: false);
    final reader = key == null ? null : ConstantReader(key);
    if (reader != null) {
      if (reader.peek('ignore')?.boolValue == true ||
          reader.peek('includeFromJson')?.boolValue == false) {
        return null;
      }
    }
    final dartName = e.name!;
    final jsonName =
        reader?.peek('name')?.stringValue ?? applyFieldRename(dartName, rename);
    final customParse =
        (reader?.peek('fromJson') != null) || _hasConverterAnnotation(e);
    return ModelField(
      name: jsonName,
      type: type,
      isLeaf: customParse || selectionIsLeaf(type),
    );
  }

  /// Whether [type] (after unwrapping lists) is a leaf.
  bool selectionIsLeaf(DartType type) {
    final element = iterableElement(type);
    if (element != null) return selectionIsLeaf(element);
    return _isLeaf(type);
  }

  static String? _fieldRename(Element e) {
    final a = jsonSerializableChecker.firstAnnotationOf(
      e,
      throwOnUnresolved: false,
    );
    return _enumName(a?.getField('fieldRename'));
  }

  static String? _enumName(DartObject? o) {
    if (o == null || o.isNull) return null;
    return o.variable?.name ?? o.getField('_name')?.toStringValue();
  }

  // --- variables ----------------------------------------------------------

  /// GraphQL type for a variable of Dart type [t].
  String graphQLType(DartType t, Element blame) {
    final suffix = isNullable(t) ? '' : '!';
    final element = iterableElement(t);
    if (element != null) return '[${graphQLType(element, blame)}]$suffix';
    if (isUpload(t)) return '$uploadScalar$suffix';
    if (t is InterfaceType) {
      final name = t.element.name;
      if (t.element.library.isDartCore) {
        final scalar = switch (name) {
          'String' => 'String',
          'int' => 'Int',
          'double' || 'num' => 'Float',
          'bool' => 'Boolean',
          _ => null,
        };
        if (scalar != null) return '$scalar$suffix';
      } else if (t.element is EnumElement ||
          (t.element is ClassElement && hasToJson(t))) {
        return '$name$suffix';
      }
    }
    throw InvalidGenerationSource(
      'Cannot infer a GraphQL type for `${t.getDisplayString()}`. '
      "Add @Arg(type: '...') to the parameter.",
      element: blame,
    );
  }

  /// Expression converting [expr] (of type [t]) to a JSON value.
  String serialize(DartType t, String expr, [int depth = 0]) {
    final nonNull = serializeNonNull(t, expr, depth);
    if (nonNull == expr || !isNullable(t)) return nonNull;
    return '$expr == null ? null : $nonNull';
  }

  /// Like [serialize], assuming [expr] is not `null` here.
  String serializeNonNull(DartType t, String expr, [int depth = 0]) {
    final element = iterableElement(t);
    if (element != null) {
      final v = 'v$depth';
      final inner = serialize(element, v, depth + 1);
      if (inner == v) return _isCore(t, 'List') ? expr : '$expr.toList()';
      return '$expr.map(($v) => $inner).toList()';
    }
    if (t is! InterfaceType || isUpload(t) || _isAny(t) || _isMap(t)) {
      return expr;
    }
    final el = t.element;
    if (el is EnumElement) return _serializeEnum(el, expr);
    if (el.library.isDartCore) {
      return switch (el.name) {
        'DateTime' => '$expr.toIso8601String()',
        'Uri' || 'BigInt' => '$expr.toString()',
        'Duration' => '$expr.inMicroseconds',
        _ => expr,
      };
    }
    if (hasToJson(t)) return '$expr.toJson()';
    return expr;
  }

  String _serializeEnum(EnumElement e, String expr) {
    if (e.getMethod('toJson') != null) return '$expr.toJson()';
    final jsonEnum = jsonEnumChecker.firstAnnotationOf(
      e,
      throwOnUnresolved: false,
    );
    final valueField = jsonEnum?.getField('valueField')?.toStringValue();
    if (valueField != null) return '$expr.$valueField';
    final rename = _enumName(jsonEnum?.getField('fieldRename'));

    final cases = <String, String>{};
    var identity = true;
    for (final c in e.constants) {
      final name = c.name!;
      final jv = jsonValueChecker.firstAnnotationOf(
        c,
        throwOnUnresolved: false,
      );
      final String literal;
      if (jv != null) {
        literal = _literal(ConstantReader(jv).read('value').literalValue);
        identity = false;
      } else {
        final value = applyFieldRename(name, rename);
        if (value != name) identity = false;
        literal = _literal(value);
      }
      cases['${e.name}.$name'] = literal;
    }
    if (identity) return '$expr.name';
    final arms = cases.entries.map((c) => '${c.key} => ${c.value}').join(', ');
    return 'switch ($expr) { $arms }';
  }

  static String _literal(Object? v) {
    if (v is String) {
      final escaped = v
          .replaceAll(r'\', r'\\')
          .replaceAll("'", r"\'")
          .replaceAll(r'$', r'\$');
      return "'$escaped'";
    }
    return '$v';
  }

  // --- results ------------------------------------------------------------

  /// Expression parsing the JSON value [expr] into Dart type [t].
  String deserialize(DartType t, String expr, Element blame, [int depth = 0]) {
    if (_isAny(t)) {
      return isNullable(t) ? expr : '$expr!';
    }
    final nonNull = _deserializeNonNull(t, expr, blame, depth);
    return isNullable(t) ? '$expr == null ? null : $nonNull' : nonNull;
  }

  String _deserializeNonNull(
    DartType t,
    String expr,
    Element blame,
    int depth,
  ) {
    final element = iterableElement(t);
    if (element != null) {
      final v = 'v$depth';
      final inner = deserialize(element, v, blame, depth + 1);
      final to = _isCore(t, 'Set') ? 'toSet' : 'toList';
      return '($expr as List).map(($v) => $inner).$to()';
    }
    if (t is! InterfaceType) {
      throw InvalidGenerationSource(
        'Unsupported result type `${t.getDisplayString()}`.',
        element: blame,
      );
    }
    final el = t.element;
    final display = t.getDisplayString().replaceAll('?', '');
    if (_isMap(t)) return '$display.from($expr as Map)';
    if (el is EnumElement) {
      return '${el.name}.values.firstWhere((e) => ${_serializeEnum(el, 'e')} == $expr)';
    }
    if (el.library.isDartCore) {
      return switch (el.name) {
        'String' => '$expr as String',
        'bool' => '$expr as bool',
        'num' => '$expr as num',
        'int' => '($expr as num).toInt()',
        'double' => '($expr as num).toDouble()',
        'DateTime' => 'DateTime.parse($expr as String)',
        'Uri' => 'Uri.parse($expr as String)',
        'BigInt' => 'BigInt.parse($expr as String)',
        'Duration' => 'Duration(microseconds: ($expr as num).toInt())',
        _ => throw InvalidGenerationSource(
          'Unsupported result type `$display`.',
          element: blame,
        ),
      };
    }
    final fromJson = el is ClassElement
        ? el.getNamedConstructor('fromJson')
        : null;
    if (fromJson == null || fromJson.formalParameters.isEmpty) {
      throw InvalidGenerationSource(
        '`$display` has no `fromJson` constructor.',
        element: blame,
      );
    }
    final paramType = fromJson.formalParameters.first.type.getDisplayString();
    return '$display.fromJson($expr as $paramType)';
  }
}

/// A JSON field of a model class.
class ModelField {
  /// Creates a [ModelField].
  ModelField({required this.name, required this.type, required this.isLeaf});

  /// JSON / GraphQL field name.
  final String name;

  /// Dart type.
  final DartType type;

  /// Whether the field has no sub-selection.
  final bool isLeaf;
}
