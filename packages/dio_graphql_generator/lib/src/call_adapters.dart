import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';

import 'checkers.dart';

/// A method's call adapter, with its type arguments found.
class ResolvedCallAdapter {
  /// Creates a [ResolvedCallAdapter].
  ResolvedCallAdapter(this.type, this.call);

  /// The adapter instantiated for the method, such as `ResultAdapter<User>`.
  final InterfaceType type;

  /// The type of the call the adapter wraps, such as `Future<User>`: what
  /// the generator builds the request for.
  final DartType call;
}

/// Finds the call adapter of [m]: its `@UseCallAdapter`, else [apiAdapter]
/// (from `@GraphQLApi(callAdapter:)`) when the method returns its adapted
/// type. Returns `null` when there is none.
ResolvedCallAdapter? resolveCallAdapter(MethodElement m, DartType? apiAdapter) {
  final own = useCallAdapterChecker
      .firstAnnotationOf(m)
      ?.getField('callAdapter')
      ?.toTypeValue();
  if (own != null) {
    final resolved = _resolve(own, m);
    if (resolved == null) {
      final adapted = _signature(own, m).$2;
      throw InvalidGenerationSource(
        '${m.name} returns ${m.returnType.getDisplayString()}, which does '
        'not match ${own.element!.name}\'s adapted type '
        '${adapted.getDisplayString()}.',
        element: m,
      );
    }
    return resolved;
  }
  // The API's adapter applies only where the return type fits it.
  return apiAdapter == null ? null : _resolve(apiAdapter, m);
}

/// The adapter's `CallAdapter<R, T>` type arguments, written with its own
/// type parameters.
(DartType, DartType) _signature(DartType adapter, MethodElement m) {
  final element = adapter.element;
  if (element is! ClassElement) {
    throw InvalidGenerationSource(
      'A call adapter must be a class extending CallAdapter, not '
      '${adapter.getDisplayString()}.',
      element: m,
    );
  }
  final base = _callAdapterOf(element.thisType);
  if (base == null) {
    throw InvalidGenerationSource(
      '${element.name} is not a CallAdapter. Extend CallAdapter<R, T>.',
      element: m,
    );
  }
  if (element.isAbstract) {
    throw InvalidGenerationSource(
      'The call adapter ${element.name} is abstract.',
      element: m,
    );
  }
  final constructor = element.unnamedConstructor;
  if (constructor == null ||
      constructor.formalParameters.any((p) => p.isRequired)) {
    throw InvalidGenerationSource(
      'The call adapter ${element.name} needs an unnamed constructor '
      'without required parameters: it is created for each call.',
      element: m,
    );
  }
  return (base.typeArguments[0], base.typeArguments[1]);
}

ResolvedCallAdapter? _resolve(DartType adapter, MethodElement m) {
  final (_, adapted) = _signature(adapter, m);
  final element = adapter.element! as ClassElement;
  final params = element.typeParameters;
  final bindings = <TypeParameterElement, DartType>{};
  if (!_match(adapted, m.returnType, params, bindings)) return null;
  final missing = params.where((p) => !bindings.containsKey(p));
  if (missing.isNotEmpty) {
    throw InvalidGenerationSource(
      'The call adapter ${element.name} declares '
      '${missing.map((p) => p.name).join(', ')} but does not use '
      '${missing.length == 1 ? 'it' : 'them'} in its adapted type, so '
      '${missing.length == 1 ? 'it' : 'they'} cannot be found from '
      '${m.name}\'s return type.',
      element: m,
    );
  }
  final instance = element.instantiate(
    typeArguments: [for (final p in params) bindings[p]!],
    nullabilitySuffix: NullabilitySuffix.none,
  );
  return ResolvedCallAdapter(
    instance,
    _callAdapterOf(instance)!.typeArguments[0],
  );
}

InterfaceType? _callAdapterOf(InterfaceType type) => [
  type,
  ...type.allSupertypes,
].where((t) => callAdapterChecker.isExactly(t.element)).firstOrNull;

/// Matches [pattern], written with [params], against [actual], recording
/// what each parameter stands for in [bindings].
bool _match(
  DartType pattern,
  DartType actual,
  List<TypeParameterElement> params,
  Map<TypeParameterElement, DartType> bindings,
) {
  if (pattern is TypeParameterType && params.contains(pattern.element)) {
    var value = actual;
    if (pattern.nullabilitySuffix == NullabilitySuffix.question) {
      // `T?` against `User?` gives `T = User`.
      if (actual.nullabilitySuffix != NullabilitySuffix.question ||
          actual is! InterfaceType) {
        return false;
      }
      value = actual.element.instantiate(
        typeArguments: actual.typeArguments,
        nullabilitySuffix: NullabilitySuffix.none,
      );
    }
    final previous = bindings[pattern.element];
    if (previous != null) return previous == value;
    bindings[pattern.element] = value;
    return true;
  }
  if (pattern is InterfaceType && actual is InterfaceType) {
    if (pattern.element != actual.element ||
        pattern.nullabilitySuffix != actual.nullabilitySuffix ||
        pattern.typeArguments.length != actual.typeArguments.length) {
      return false;
    }
    for (var i = 0; i < pattern.typeArguments.length; i++) {
      if (!_match(
        pattern.typeArguments[i],
        actual.typeArguments[i],
        params,
        bindings,
      )) {
        return false;
      }
    }
    return true;
  }
  return pattern == actual;
}
