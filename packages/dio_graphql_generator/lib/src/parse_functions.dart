import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_system.dart';
import 'package:source_gen/source_gen.dart';

import 'checkers.dart';

/// A function annotated with `@Deserializer`, `@ListDeserializer`,
/// `@Serializer` or `@ListSerializer`.
class ParseFunction {
  /// Creates a [ParseFunction].
  ParseFunction(this.code, this.element, this.param);

  /// How generated code calls it, such as `readUser` or `Mappers.readUser`.
  final String code;

  /// The function.
  final ExecutableElement element;

  /// Its JSON (deserializers) or model (serializers) parameter.
  final DartType param;

  /// The type it returns.
  DartType get returnType => element.returnType;
}

/// The annotated parse functions visible in an API's library: its own
/// top-level and static functions, and those of the libraries it imports.
class ParseFunctions {
  ParseFunctions._(this.typeSystem);

  /// No functions.
  ParseFunctions.none() : typeSystem = null;

  /// The library's type system, to match serializer parameters.
  final TypeSystem? typeSystem;

  /// `@Deserializer` functions, by the class they return.
  final deserializers = <InterfaceElement, ParseFunction>{};

  /// `@ListDeserializer` functions, by item class.
  final listDeserializers = <InterfaceElement, ParseFunction>{};

  /// `@Serializer` functions, by the class they take.
  final serializers = <InterfaceElement, ParseFunction>{};

  /// `@ListSerializer` functions, by item class.
  final listSerializers = <InterfaceElement, ParseFunction>{};

  /// Libraries that cannot hold the user's parse functions, skipped for
  /// speed.
  static const _skipped = ['dart:', 'package:flutter/', 'package:dio/'];

  /// Finds the annotated functions [library] can call.
  static ParseFunctions find(LibraryElement library) {
    final found = ParseFunctions._(library.typeSystem);
    final candidates = <ExecutableElement, String>{};
    void addClass(InterfaceElement c, String prefix) {
      for (final m in c.methods) {
        if (m.isStatic) candidates.putIfAbsent(m, () => '$prefix.${m.name}');
      }
    }

    for (final f in library.topLevelFunctions) {
      candidates[f] = f.name!;
    }
    for (final c in library.classes) {
      addClass(c, c.name!);
    }
    for (final fragment in library.fragments) {
      for (final import in fragment.libraryImports) {
        final uri = import.importedLibrary?.uri.toString() ?? 'dart:';
        if (_skipped.any(uri.startsWith) ||
            uri.startsWith('package:dio_graphql/')) {
          continue;
        }
        final prefix = import.prefix?.name;
        for (final MapEntry(:key, :value)
            in import.namespace.definedNames2.entries) {
          final name = prefix == null ? key : '$prefix.$key';
          if (value is TopLevelFunctionElement) {
            candidates.putIfAbsent(value, () => name);
          } else if (value is ClassElement) {
            addClass(value, name);
          }
        }
      }
    }
    for (final MapEntry(key: fn, value: code) in candidates.entries) {
      if (fn.metadata.annotations.isEmpty) continue;
      found._add(fn, code);
    }
    return found;
  }

  void _add(ExecutableElement fn, String code) {
    for (final (checker, map, kind) in [
      (deserializerChecker, deserializers, _Kind.deserializer),
      (listDeserializerChecker, listDeserializers, _Kind.listDeserializer),
      (serializerChecker, serializers, _Kind.serializer),
      (listSerializerChecker, listSerializers, _Kind.listSerializer),
    ]) {
      final annotation = checker.firstAnnotationOf(
        fn,
        throwOnUnresolved: false,
      );
      if (annotation == null) continue;
      final at = '@${kind.annotation}';
      final type = annotation.getField('type')?.toTypeValue();
      if (type is! InterfaceType) {
        throw InvalidGenerationSource(
          '$at needs a class, enum or other interface type.',
          element: fn,
        );
      }
      final target = type.element;
      final param = _signature(fn, at, kind, target);
      final existing = map[target];
      if (existing != null) {
        throw InvalidGenerationSource(
          'Two $at functions for `${target.name}`: `${existing.code}` and '
          '`$code`. Keep one.',
          element: fn,
        );
      }
      map[target] = ParseFunction(code, fn, param);
    }
  }

  /// Checks [fn]'s signature for [kind] and returns its main parameter.
  static DartType _signature(
    ExecutableElement fn,
    String at,
    _Kind kind,
    InterfaceElement target,
  ) {
    final name = target.name!;
    final positional = fn.formalParameters
        .where((p) => p.isRequiredPositional)
        .toList();
    final wanted = switch (kind) {
      _Kind.deserializer => '`$name f(Map<String, dynamic> json)`',
      _Kind.listDeserializer =>
        '`List<$name> f(List<Map<String, dynamic>> json)`',
      _Kind.serializer => '`Object? f($name value)`',
      _Kind.listSerializer => '`Object? f(List<$name> values)`',
    };
    Never fail(String why) => throw InvalidGenerationSource(
      '$at($name) function $why. Expected $wanted.',
      element: fn,
    );
    if (fn.typeParameters.isNotEmpty) fail('cannot be generic');
    if (positional.length != 1 ||
        fn.formalParameters.any((p) => p.isRequiredNamed)) {
      fail('must take exactly one required positional parameter');
    }
    final param = positional.single.type;
    switch (kind) {
      case _Kind.deserializer:
        if (!_isClass(fn.returnType, target)) fail('must return `$name`');
      case _Kind.listDeserializer:
        if (!_isListOf(fn.returnType, target, listOnly: true)) {
          fail('must return `List<$name>`');
        }
        if (!_isAny(param) && !_isListOf(param, null)) {
          fail('must take a `List`');
        }
      case _Kind.serializer:
        if (!_isClass(param, target, nullable: true)) {
          fail('must take `$name`');
        }
      case _Kind.listSerializer:
        if (!_isListOf(param, target)) fail('must take `List<$name>`');
    }
    return param;
  }

  static bool _isAny(DartType t) => t is DynamicType || t.isDartCoreObject;

  static bool _isClass(
    DartType t,
    InterfaceElement target, {
    bool nullable = false,
  }) =>
      t is InterfaceType &&
      t.element == target &&
      (nullable || t.nullabilitySuffix == NullabilitySuffix.none);

  /// Whether [t] is a non-null `List` (or `Iterable`, unless [listOnly]) of
  /// non-null [item]s; any item when [item] is `null`.
  static bool _isListOf(
    DartType t,
    InterfaceElement? item, {
    bool listOnly = false,
  }) {
    if (t is! InterfaceType ||
        t.nullabilitySuffix != NullabilitySuffix.none ||
        !(t.isDartCoreList || (!listOnly && t.isDartCoreIterable))) {
      return false;
    }
    return item == null || _isClass(t.typeArguments.single, item);
  }
}

enum _Kind {
  deserializer('Deserializer'),
  listDeserializer('ListDeserializer'),
  serializer('Serializer'),
  listSerializer('ListSerializer');

  const _Kind(this.annotation);
  final String annotation;
}
