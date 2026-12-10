import 'dart:convert';

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';

import 'checkers.dart';
import 'document.dart';
import 'naming.dart';
import 'parse_functions.dart';

/// State shared while building one operation's selection.
class SelectionContext {
  /// Named fragments, in the order they were completed.
  final fragments = <String, FragmentDefinitionNode>{};

  /// Variables referenced by directives and [GqlVar] arguments.
  final usedVariables = <String>{};

  final _building = <String>{};
}

/// Turns Dart types into GraphQL selections, variable types and the
/// expressions that convert values to and from JSON.
class TypeHelper {
  /// Creates a [TypeHelper].
  TypeHelper({
    required this.uploadScalar,
    this.scalars = const {},
    this.recursionDepth = 0,
    ParseFunctions? parsers,
  }) : parsers = parsers ?? ParseFunctions.none();

  /// GraphQL scalar name for `GqlUpload`.
  final String uploadScalar;

  /// Custom scalars: Dart type name → GraphQL scalar name.
  final Map<String, String> scalars;

  /// Default for `@GqlRecursion(maxDepth:)` on recursive fields.
  final int recursionDepth;

  /// The user's `@Deserializer` / `@Serializer` functions, used in place
  /// of `fromJson` / `toJson`.
  final ParseFunctions parsers;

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

  bool _isScalar(DartType t) =>
      t is InterfaceType && scalars.containsKey(t.element.name);

  /// Whether [t] is a leaf in a selection set (no sub-selection).
  bool _isLeaf(DartType t) =>
      _isAny(t) ||
      _isMap(t) ||
      _isEnum(t) ||
      _isScalar(t) ||
      (t is InterfaceType &&
          t.element.library.isInSdk &&
          _valueTypes.contains(t.element.name));

  /// Whether [type] (after unwrapping lists) is a leaf.
  bool selectionIsLeaf(DartType type) {
    final element = iterableElement(type);
    if (element != null) return selectionIsLeaf(element);
    return _isLeaf(type);
  }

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

  /// Whether a model field may be absent from the response: nullable or
  /// with a default value.
  static bool canBeMissing(Element e, DartType type) {
    if (isNullable(type)) return true;
    if (e is FormalParameterElement && e.hasDefaultValue) return true;
    if (freezedDefaultChecker.hasAnnotationOf(e, throwOnUnresolved: false)) {
      return true;
    }
    final key = jsonKeyChecker.firstAnnotationOf(e, throwOnUnresolved: false);
    final dv = key?.getField('defaultValue');
    return dv != null && !dv.isNull;
  }

  // --- selection sets -----------------------------------------------------

  /// The selection set for [type], or `null` if it is a leaf.
  ///
  /// [trail] describes where we are, for messages; [classes] lists the
  /// model classes above this point, for recursion limits.
  List<SelectionNode>? selectionFor(
    DartType type,
    Element blame,
    SelectionContext ctx, {
    List<String> trail = const [],
    List<String> classes = const [],
  }) {
    final element = iterableElement(type);
    if (element != null) {
      return selectionFor(element, blame, ctx, trail: trail, classes: classes);
    }
    if (isUpload(type)) {
      throw InvalidGenerationSource(
        'GqlUpload can only be sent, not returned (${trail.join('.')}).',
        element: blame,
      );
    }
    if (_isLeaf(type)) return null;
    if (type is! InterfaceType || type.element is! ClassElement) {
      throw InvalidGenerationSource(
        'Unsupported type `${type.getDisplayString()}` in a GraphQL result '
        '(${trail.join('.')}).',
        element: blame,
      );
    }

    final cls = type.element as ClassElement;
    final fragment = gqlFragmentChecker.firstAnnotationOf(
      cls,
      throwOnUnresolved: false,
    );
    if (fragment == null) {
      return _objectSelection(type, blame, ctx, trail, classes);
    }

    final reader = ConstantReader(fragment);
    final name = reader.peek('name')?.stringValue ?? '${cls.name}Fields';
    final on = reader.peek('on')?.stringValue ?? cls.name!;
    if (ctx._building.contains(name)) {
      throw InvalidGenerationSource(
        'Fragment `$name` contains itself (${trail.join(' → ')}). GraphQL '
        'fragments cannot be recursive; remove @GqlFragment from '
        '`${cls.name}` or the recursive field.',
        element: blame,
      );
    }
    if (!ctx.fragments.containsKey(name)) {
      ctx._building.add(name);
      final children = _objectSelection(type, blame, ctx, trail, classes);
      ctx._building.remove(name);
      ctx.fragments[name] = FragmentDefinitionNode(name, on, children);
    }
    return [FragmentSpreadNode(name)];
  }

  List<SelectionNode> _objectSelection(
    InterfaceType type,
    Element blame,
    SelectionContext ctx,
    List<String> trail,
    List<String> classes,
  ) {
    final cls = type.element as ClassElement;
    final name = cls.name!;
    if (cls.getNamedConstructor('fromJson') == null &&
        !parsers.deserializers.containsKey(cls)) {
      throw InvalidGenerationSource(
        '`$name` has no `fromJson` constructor. Result types must be '
        'json_serializable or freezed classes, or have a @Deserializer '
        'function.',
        element: blame,
      );
    }
    final nextTrail = [...trail, _modelKey(type)];
    final nextClasses = [...classes, _modelKey(type)];
    final classRename = _fieldRename(cls);

    final freezed = freezedChecker.firstAnnotationOf(
      cls,
      throwOnUnresolved: false,
    );
    if (freezed == null) {
      return _fieldSelections(
        _classFields(type, classRename, blame, ctx),
        blame,
        ctx,
        nextTrail,
        nextClasses,
      );
    }

    final factories = [
      for (final c in type.constructors)
        if (c.isFactory && c.name != 'fromJson') c,
    ];
    if (factories.isEmpty) {
      throw InvalidGenerationSource(
        '`$name` has no factory constructor.',
        element: blame,
      );
    }
    if (factories.length == 1) {
      return _fieldSelections(
        _ctorFields(factories.single, classRename, blame, ctx),
        blame,
        ctx,
        nextTrail,
        nextClasses,
      );
    }

    // A freezed union: one inline fragment per constructor, keyed by
    // __typename (aliased to the union key freezed reads).
    final unionKey =
        freezed.getField('unionKey')?.toStringValue() ?? 'runtimeType';
    final unionCase = _enumName(freezed.getField('unionValueCase'));
    return [
      FieldNode(
        '__typename',
        alias: unionKey == '__typename' ? null : unionKey,
      ),
      for (final c in factories)
        InlineFragmentNode(
          _unionValue(c, unionCase),
          _fieldSelections(
            _ctorFields(c, classRename, blame, ctx),
            blame,
            ctx,
            [...nextTrail, _unionValue(c, unionCase)],
            nextClasses,
          ),
        ),
    ];
  }

  static String _unionValue(ConstructorElement c, String? unionCase) {
    final explicit = freezedUnionValueChecker.firstAnnotationOf(
      c,
      throwOnUnresolved: false,
    );
    final value = explicit?.getField('value')?.toStringValue();
    if (value != null) return value;
    final name = c.name == null || c.name == 'new' ? 'default' : c.name!;
    return applyFieldRename(name, unionCase);
  }

  List<SelectionNode> _fieldSelections(
    List<ModelField> fields,
    Element blame,
    SelectionContext ctx,
    List<String> trail,
    List<String> classes,
  ) {
    final out = <SelectionNode>[];
    for (final f in fields) {
      final fieldTrail = [...trail, f.name];
      List<SelectionNode>? children;
      if (!f.isLeaf) {
        final target = _targetClass(f.type);
        if (target != null && classes.contains(target)) {
          final allowed = f.recursion ?? recursionDepth;
          if (allowed <= 0) {
            throw InvalidGenerationSource(
              'Recursive model: ${[...fieldTrail, target].join(' → ')}. '
              'Add @GqlRecursion(maxDepth: n) to `${f.name}`, set the '
              '`recursion_depth` option, or use a separate model.',
              element: blame,
            );
          }
          if (classes.where((c) => c == target).length > allowed) {
            if (!canBeMissing(f.element, f.type)) {
              throw InvalidGenerationSource(
                '`${f.name}` in ${trail.last} must be nullable or have a '
                'default value: it is left out below the recursion limit.',
                element: blame,
              );
            }
            continue;
          }
        }
        children = selectionFor(
          f.type,
          blame,
          ctx,
          trail: fieldTrail,
          classes: classes,
        );
      }
      out.add(
        FieldNode(
          f.field,
          alias: f.field == f.name ? null : f.name,
          arguments: Map.of(f.arguments),
          directives: List.of(f.directives),
          children: children,
        ),
      );
    }
    return out;
  }

  /// Key of the model class at the bottom of lists, see [_modelKey].
  String? _targetClass(DartType t) {
    final inner = iterableElement(t);
    if (inner != null) return _targetClass(inner);
    return t is InterfaceType && t.element is ClassElement
        ? _modelKey(t)
        : null;
  }

  /// Identifies a model for recursion limits. Generic models include their
  /// type arguments: `Connection<Article>` holding an `Article` that holds a
  /// `Connection<Author>` is not recursive.
  static String _modelKey(InterfaceType t) =>
      t.getDisplayString().replaceAll('?', '');

  List<ModelField> _ctorFields(
    ConstructorElement ctor,
    String? classRename,
    Element blame,
    SelectionContext ctx,
  ) {
    final rename = _fieldRename(ctor) ?? classRename;
    return [
      for (final p in ctor.formalParameters)
        ?_field(p, p.type, rename, blame, ctx),
    ];
  }

  List<ModelField> _classFields(
    InterfaceType type,
    String? rename,
    Element blame,
    SelectionContext ctx,
  ) {
    final chain = <InterfaceType>[
      ...type.allSupertypes.where(
        (s) => s.element is ClassElement && !s.element.library.isInSdk,
      ),
    ].reversed.toList()..add(type);
    final seen = <String>{};
    final fields = <ModelField>[];
    for (final t in chain) {
      for (final fe in t.element.fields) {
        final fname = fe.name;
        if (fe.isStatic || !fe.isOriginDeclaration || fname == null) continue;
        if (!seen.add(fname)) continue;
        final ftype = type.getGetter(fname)?.returnType ?? fe.type;
        final f = _field(fe, ftype, rename, blame, ctx);
        if (f != null) fields.add(f);
      }
    }
    return fields;
  }

  ModelField? _field(
    Element e,
    DartType type,
    String? rename,
    Element blame,
    SelectionContext ctx,
  ) {
    final key = jsonKeyChecker.firstAnnotationOf(e, throwOnUnresolved: false);
    final reader = key == null ? null : ConstantReader(key);
    if (reader != null &&
        (reader.peek('ignore')?.boolValue == true ||
            reader.peek('includeFromJson')?.boolValue == false)) {
      return null;
    }
    final dartName = e.name!;
    String where() => '`$dartName` in `${e.enclosingElement?.name}`';

    if (gqlIgnoreChecker.hasAnnotationOf(e, throwOnUnresolved: false)) {
      if (!canBeMissing(e, type)) {
        throw InvalidGenerationSource(
          '${where()} has @GqlIgnore, so it must be nullable or have a '
          'default value.',
          element: blame,
        );
      }
      return null;
    }

    final jsonName =
        reader?.peek('name')?.stringValue ?? applyFieldRename(dartName, rename);
    final alias = gqlAliasChecker
        .firstAnnotationOf(e, throwOnUnresolved: false)
        ?.getField('field')
        ?.toStringValue();

    final arguments = <String, String>{};
    final args = gqlArgsChecker
        .firstAnnotationOf(e, throwOnUnresolved: false)
        ?.getField('args')
        ?.toMapValue();
    if (args != null) {
      for (final entry in args.entries) {
        final name = entry.key?.toStringValue();
        if (name == null || !isGraphQLName(name)) {
          throw InvalidGenerationSource(
            '@GqlArgs on ${where()}: `$name` is not a valid argument name.',
            element: blame,
          );
        }
        arguments[name] = _gqlLiteral(entry.value, ctx, blame, where);
      }
    }

    final directives = <String>[];
    for (final (checker, directive) in [
      (gqlIncludeChecker, 'include'),
      (gqlSkipIfChecker, 'skip'),
    ]) {
      final variable = checker
          .firstAnnotationOf(e, throwOnUnresolved: false)
          ?.getField('variable')
          ?.toStringValue();
      if (variable == null) continue;
      if (!canBeMissing(e, type)) {
        throw InvalidGenerationSource(
          '${where()} has a @$directive condition, so it must be nullable or '
          'have a default value.',
          element: blame,
        );
      }
      ctx.usedVariables.add(variable);
      directives.add('@$directive(if: \$$variable)');
    }

    final recursion = gqlRecursionChecker
        .firstAnnotationOf(e, throwOnUnresolved: false)
        ?.getField('maxDepth')
        ?.toIntValue();
    final customParse =
        (reader?.peek('fromJson') != null) || _hasConverterAnnotation(e);
    return ModelField(
      element: e,
      name: jsonName,
      field: alias ?? jsonName,
      type: type,
      isLeaf: customParse || selectionIsLeaf(type),
      arguments: arguments,
      directives: directives,
      recursion: recursion,
    );
  }

  String _gqlLiteral(
    DartObject? o,
    SelectionContext ctx,
    Element blame,
    String Function() where,
  ) {
    if (o == null || o.isNull) return 'null';
    final type = o.type;
    if (type is InterfaceType && gqlEnumChecker.isExactlyType(type)) {
      return o.getField('value')!.toStringValue()!;
    }
    if (type is InterfaceType && gqlVarChecker.isExactlyType(type)) {
      final name = o.getField('name')!.toStringValue()!;
      ctx.usedVariables.add(name);
      return '\$$name';
    }
    if (type is InterfaceType && type.element is EnumElement) {
      return o.variable!.name!;
    }
    final r = ConstantReader(o);
    if (r.isString) return jsonEncode(r.stringValue);
    if (r.isBool || r.isInt || r.isDouble) return '${r.literalValue}';
    if (r.isList) {
      return '[${r.listValue.map((v) => _gqlLiteral(v, ctx, blame, where)).join(', ')}]';
    }
    if (r.isMap) {
      final entries = r.mapValue.entries.map(
        (e) =>
            '${e.key?.toStringValue()}: ${_gqlLiteral(e.value, ctx, blame, where)}',
      );
      return '{${entries.join(', ')}}';
    }
    throw InvalidGenerationSource(
      '@GqlArgs on ${where()}: unsupported value `$o`. Use String, num, '
      'bool, null, List, Map, an enum, GqlEnum or GqlVar.',
      element: blame,
    );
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

  /// Whether a variable of type [t] may contain a `GqlUpload`, looking into
  /// lists and input classes.
  static bool containsUpload(DartType t, [Set<String>? seen]) {
    final inner = iterableElement(t);
    if (inner != null) return containsUpload(inner, seen);
    if (isUpload(t)) return true;
    if (t is! InterfaceType ||
        t.element is! ClassElement ||
        t.element.library.isInSdk) {
      return false;
    }
    final visited = seen ?? <String>{};
    if (!visited.add(t.element.name ?? '')) return false;
    final types = [
      for (final c in t.constructors)
        if (c.isFactory && c.name != 'fromJson')
          for (final p in c.formalParameters) p.type,
      for (final f in t.element.fields)
        if (!f.isStatic && f.isOriginDeclaration) f.type,
    ];
    return types.any((x) => containsUpload(x, visited));
  }

  // --- variables ----------------------------------------------------------

  /// The `JsonConverter` annotation on parameter [p], such as
  /// `@EpochConverter() DateTime since`: the code of the converter and its
  /// JSON type.
  static ({String code, DartType json})? converterOf(Element p) {
    for (final a in p.metadata.annotations) {
      final type = a.computeConstantValue()?.type;
      if (type is! InterfaceType) continue;
      for (final s in type.allSupertypes) {
        if (!jsonConverterChecker.isExactlyType(s)) continue;
        final source = a.toSource().substring(1);
        return (
          code: source.contains('(') ? 'const $source' : source,
          json: s.typeArguments[1],
        );
      }
    }
    return null;
  }

  /// GraphQL type for parameter [p]: from its `JsonConverter`'s JSON type
  /// if it has one, else from its Dart type.
  String parameterType(FormalParameterElement p) {
    final converter = converterOf(p);
    if (converter == null) return graphQLType(p.type, p);
    var type = graphQLType(converter.json, p);
    if (type.endsWith('!')) type = type.substring(0, type.length - 1);
    return isNullable(p.type) ? type : '$type!';
  }

  /// [ref], a GraphQL type from `@Arg(type:)`, with `!` added at each level
  /// where the Dart type [t] is non-nullable: `ID` on a `String` is `ID!`,
  /// `[ID]` on a `List<String>` is `[ID!]!`. A `!` already written is kept.
  static String withNullability(String ref, DartType t) {
    final trimmed = ref.trim();
    var nonNull = trimmed.endsWith('!');
    var core = nonNull
        ? trimmed.substring(0, trimmed.length - 1).trimRight()
        : trimmed;
    final item = iterableElement(t);
    if (item != null && core.startsWith('[') && core.endsWith(']')) {
      core = '[${withNullability(core.substring(1, core.length - 1), item)}]';
    }
    nonNull = nonNull || !isNullable(t);
    return nonNull ? '$core!' : core;
  }

  /// [type] with its outer `!` set by [required] (`@Arg(required:)`):
  /// added for `true`, removed for `false`, unchanged for `null`. Inner list
  /// levels keep theirs.
  static String withRequired(String type, bool? required) {
    if (required == null) return type;
    var core = type.trim();
    if (core.endsWith('!')) {
      core = core.substring(0, core.length - 1).trimRight();
    }
    return required ? '$core!' : core;
  }

  /// GraphQL type for a variable of Dart type [t].
  String graphQLType(DartType t, Element blame) {
    final suffix = isNullable(t) ? '' : '!';
    final element = iterableElement(t);
    if (element != null) return '[${graphQLType(element, blame)}]$suffix';
    if (isUpload(t)) return '$uploadScalar$suffix';
    if (t is InterfaceType) {
      final name = t.element.name;
      final scalar = scalars[name];
      if (scalar != null) return '$scalar$suffix';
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
          (t.element is ClassElement &&
              (hasToJson(t) || parsers.serializers.containsKey(t.element)))) {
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
    if (_serializer(t) case final f?) return '${f.code}($expr)';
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
    if (hasToJson(t)) {
      final converters = _takesTypeConverters(t)
          ? _typeConverters(t, depth, (arg, v) => serialize(arg, v, depth + 1))
          : '';
      return '$expr.toJson($converters)';
    }
    if (_isScalar(t)) return '$expr.toString()';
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

  /// The user's `@Serializer` or `@ListSerializer` function for [t].
  ParseFunction? _serializer(DartType t) {
    final ts = parsers.typeSystem;
    if (ts == null || t is! InterfaceType) return null;
    final nonNull = ts.promoteToNonNull(t);
    final item = iterableElement(t);
    final f = item is InterfaceType && !isNullable(item)
        ? parsers.listSerializers[item.element]
        : parsers.serializers[t.element];
    return f != null && ts.isAssignableTo(nonNull, f.param) ? f : null;
  }

  /// The user's `@Deserializer` or `@ListDeserializer` function for [t]:
  /// for generic classes, only one that returns exactly [t].
  ParseFunction? _deserializer(InterfaceType t) {
    final ts = parsers.typeSystem;
    if (ts == null) return null;
    final item = iterableElement(t);
    final ParseFunction? f;
    final InterfaceType model;
    if (item != null) {
      if (!_isCore(t, 'List') || item is! InterfaceType || isNullable(item)) {
        return null;
      }
      f = parsers.listDeserializers[item.element];
      model = item;
    } else {
      f = parsers.deserializers[t.element];
      model = t;
    }
    if (f == null) return null;
    if (model.typeArguments.isNotEmpty &&
        f.returnType != ts.promoteToNonNull(t)) {
      return null;
    }
    return f;
  }

  /// [expr], a JSON value, cast for the parameter type [param].
  static String _jsonArgument(String expr, DartType param) {
    if (_isAny(param)) return expr;
    final item = iterableElement(param);
    if (item != null) {
      return _isAny(item)
          ? '$expr as List'
          : '($expr as List).cast<${item.getDisplayString()}>()';
    }
    return '$expr as ${param.getDisplayString()}';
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
    if (t is InterfaceType) {
      if (_deserializer(t) case final f?) {
        return '${f.code}(${_jsonArgument(expr, f.param)})';
      }
    }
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
    final params = fromJson.formalParameters;
    final paramType = params.first.type.getDisplayString();
    final positional = params.where((p) => p.isPositional).length;
    if (positional > 1 && positional - 1 != t.typeArguments.length) {
      throw InvalidGenerationSource(
        '`$display.fromJson` takes ${positional - 1} converter(s), but the '
        'type has ${t.typeArguments.length} type argument(s).',
        element: blame,
      );
    }
    final converters = positional > 1
        ? ', ${_typeConverters(t, depth, (arg, v) => deserialize(arg, v, blame, depth + 1))}'
        : '';
    return '$display.fromJson($expr as $paramType$converters)';
  }

  /// One converter per type argument of [t], such as `(v0) => v0.toJson()`,
  /// for classes with json_serializable's `genericArgumentFactories`.
  static String _typeConverters(
    InterfaceType t,
    int depth,
    String Function(DartType arg, String v) convert,
  ) {
    final v = 'v$depth';
    return [for (final arg in t.typeArguments) '($v) => ${convert(arg, v)}']
        .join(', ');
  }

  /// Whether `toJson` on [t] takes a converter per type argument: a declared
  /// `toJson` with positional parameters, or generated code with
  /// `genericArgumentFactories: true`.
  static bool _takesTypeConverters(InterfaceType t) {
    if (t.typeArguments.isEmpty) return false;
    for (final s in [t, ...t.allSupertypes]) {
      for (final m in s.element.methods) {
        if (m.name == 'toJson' && !m.isStatic) {
          return m.formalParameters.any((p) => p.isPositional);
        }
      }
    }
    for (final checker in [freezedChecker, jsonSerializableChecker]) {
      final a = checker.firstAnnotationOf(t.element, throwOnUnresolved: false);
      if (a?.getField('genericArgumentFactories')?.toBoolValue() ?? false) {
        return true;
      }
    }
    return false;
  }
}

/// A JSON field of a model class.
class ModelField {
  /// Creates a [ModelField].
  ModelField({
    required this.element,
    required this.name,
    required this.field,
    required this.type,
    required this.isLeaf,
    this.arguments = const {},
    this.directives = const [],
    this.recursion,
  });

  /// The parameter or field it comes from.
  final Element element;

  /// JSON key (the response key).
  final String name;

  /// GraphQL field to select; differs from [name] with `@GqlAlias`.
  final String field;

  /// Dart type.
  final DartType type;

  /// Whether the field has no sub-selection.
  final bool isLeaf;

  /// Static arguments.
  final Map<String, String> arguments;

  /// Directives.
  final List<String> directives;

  /// `@GqlRecursion(maxDepth:)`, if set.
  final int? recursion;
}
