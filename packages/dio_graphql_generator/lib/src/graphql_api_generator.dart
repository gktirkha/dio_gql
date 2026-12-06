import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:build/build.dart';
import 'package:code_builder/code_builder.dart';
import 'package:dio_graphql/dio_graphql.dart' show GraphQLApi;
import 'package:source_gen/source_gen.dart';

import 'checkers.dart';
import 'document.dart';
import 'document_parser.dart';
import 'naming.dart';
import 'types.dart';

/// Generates implementations for classes annotated with [GraphQLApi].
class GraphQLApiGenerator extends GeneratorForAnnotation<GraphQLApi> {
  /// Creates the generator. Reads `upload_scalar` from [options].
  GraphQLApiGenerator([BuilderOptions? options])
    : uploadScalar = options?.config['upload_scalar'] as String? ?? 'Upload',
      super(inPackage: 'dio_graphql');

  /// GraphQL scalar name for `GqlUpload` variables.
  final String uploadScalar;

  @override
  Future<String> generateForAnnotatedElement(
    Element element,
    ConstantReader annotation,
    BuildStep buildStep,
  ) async {
    if (element is! ClassElement || !element.isAbstract) {
      throw InvalidGenerationSource(
        '@GraphQLApi can only be used on abstract classes.',
        element: element,
      );
    }
    final types = TypeHelper(uploadScalar: uploadScalar);
    final apiName = element.name!;
    final implName = '_$apiName';
    final baseUrl = annotation.peek('baseUrl')?.stringValue;
    final preflight =
        annotation.peek('uploadPreflightHeader')?.boolValue ?? true;

    final methods = <Method>[];
    final documents = <Field>[];
    for (final m in element.methods) {
      if (!m.isAbstract || m.isStatic) continue;
      final plan = await _plan(m, types, buildStep);
      documents.add(
        Field(
          (f) => f
            ..static = true
            ..modifier = FieldModifier.constant
            ..type = refer('String')
            ..name = '${m.name}Document'
            ..docs.add('/// GraphQL document sent by [${m.name}].')
            ..assignment = Code(_dartString(plan.document)),
        ),
      );
      methods.add(_emitMethod(m, plan, types, preflight));
    }
    for (final g in element.getters) {
      if (g.isAbstract) {
        throw InvalidGenerationSource(
          'Abstract getters are not supported in a @GraphQLApi class.',
          element: g,
        );
      }
    }

    final cls = Class(
      (c) => c
        ..name = implName
        ..implements.add(refer(apiName))
        ..fields.addAll([
          Field(
            (f) => f
              ..name = '_dio'
              ..modifier = FieldModifier.final$
              ..type = refer('Dio'),
          ),
          Field(
            (f) => f
              ..name = 'baseUrl'
              ..type = refer('String?')
              ..docs.add(
                '/// GraphQL endpoint; `null` uses `dio.options.baseUrl`.',
              ),
          ),
          ...documents,
        ])
        ..constructors.add(
          Constructor(
            (k) => k
              ..requiredParameters.add(
                Parameter(
                  (p) => p
                    ..name = '_dio'
                    ..toThis = true,
                ),
              )
              ..optionalParameters.add(
                Parameter(
                  (p) => p
                    ..name = 'baseUrl'
                    ..named = true
                    ..toThis = true,
                ),
              )
              ..body = baseUrl == null
                  ? null
                  : Code('baseUrl ??= ${_dartString(baseUrl)};'),
          ),
        )
        ..methods.addAll(methods),
    );

    final emitter = DartEmitter(useNullSafetySyntax: true);
    return '// ignore_for_file: no_leading_underscores_for_local_identifiers\n'
        '${cls.accept(emitter)}';
  }

  // --- planning -------------------------------------------------------------

  Future<_Plan> _plan(
    MethodElement m,
    TypeHelper types,
    BuildStep buildStep,
  ) async {
    final opObject = operationChecker.firstAnnotationOf(m);
    if (opObject == null) {
      throw InvalidGenerationSource(
        'Methods of a @GraphQLApi class need @Query or @Mutation.',
        element: m,
      );
    }
    final op = ConstantReader(opObject);
    final opType = mutationChecker.isExactlyType(opObject.type!)
        ? 'mutation'
        : 'query';

    // Return type.
    final returnType = m.returnType;
    if (returnType is! InterfaceType || !returnType.isDartAsyncFuture) {
      throw InvalidGenerationSource(
        'Return type must be a Future. Subscriptions (Stream) are not '
        'supported yet.',
        element: m,
      );
    }
    final inner = returnType.typeArguments.single;
    final _ResultKind kind;
    final DartType? resultType;
    if (inner is VoidType) {
      kind = _ResultKind.none;
      resultType = null;
    } else if (inner is InterfaceType &&
        gqlResponseChecker.isExactlyType(inner)) {
      kind = _ResultKind.response;
      resultType = inner.typeArguments.single;
    } else {
      kind = _ResultKind.unwrap;
      resultType = inner;
    }

    // Parameters.
    final variables = <_Variable>[];
    final headerParams = <String, FormalParameterElement>{};
    final extraParams = <FormalParameterElement>[];
    String? cancelToken;
    String? onSend;
    String? onReceive;
    for (final p in m.formalParameters) {
      final name = p.name!;
      final header = headerChecker.firstAnnotationOf(p);
      if (header != null) {
        headerParams[ConstantReader(header).read('name').stringValue] = p;
      } else if (cancelRequestChecker.hasAnnotationOf(p)) {
        if (!cancelTokenChecker.isExactlyType(p.type)) {
          throw InvalidGenerationSource(
            '@CancelRequest parameter must be a CancelToken.',
            element: p,
          );
        }
        cancelToken = name;
      } else if (sendProgressChecker.hasAnnotationOf(p)) {
        onSend = name;
      } else if (receiveProgressChecker.hasAnnotationOf(p)) {
        onReceive = name;
      } else if (extraChecker.hasAnnotationOf(p)) {
        extraParams.add(p);
      } else {
        final arg = argChecker.firstAnnotationOf(p);
        final argReader = arg == null ? null : ConstantReader(arg);
        final varName = argReader?.peek('name')?.stringValue ?? name;
        if (!isGraphQLName(varName)) {
          throw InvalidGenerationSource(
            '`$varName` is not a valid GraphQL variable name.',
            element: p,
          );
        }
        final explicitType = argReader?.peek('type')?.stringValue;
        if (explicitType != null && !isGraphQLTypeRef(explicitType)) {
          throw InvalidGenerationSource(
            '`$explicitType` is not a valid GraphQL type.',
            element: p,
          );
        }
        if (variables.any((v) => v.name == varName)) {
          throw InvalidGenerationSource(
            'Duplicate GraphQL variable `$varName`.',
            element: p,
          );
        }
        variables.add(_Variable(varName, p, explicitType));
      }
    }

    final customDocument = op.peek('document')?.stringValue;
    final file = op.peek('file')?.stringValue;
    final opName = op.peek('name')?.stringValue ?? pascalCase(m.name!);

    if (customDocument != null || file != null) {
      final source = file == null
          ? customDocument!
          : await _readFile(file, m, buildStep);
      final ParsedOperation parsed;
      try {
        parsed = parseOperation(source);
      } on GraphQLSyntaxError catch (e) {
        throw InvalidGenerationSource(
          'Invalid GraphQL document${file == null ? '' : ' in $file'}: $e',
          element: m,
        );
      }
      if (parsed.type != opType) {
        throw InvalidGenerationSource(
          'The document is a ${parsed.type}, but the method is annotated '
          'as a $opType.',
          element: m,
        );
      }
      for (final v in variables) {
        if (!parsed.variables.contains(v.name)) {
          throw InvalidGenerationSource(
            'The document does not declare variable `\$${v.name}`.',
            element: v.param,
          );
        }
      }
      var field = op.peek('field')?.stringValue;
      if (field == null && kind != _ResultKind.none) {
        if (parsed.rootFields.length != 1) {
          throw InvalidGenerationSource(
            'The document selects ${parsed.rootFields.length} root fields. '
            'Pass `field:` to choose which one to return.',
            element: m,
          );
        }
        field = parsed.rootFields.single;
      }
      return _Plan(
        opType: opType,
        operationName: parsed.name,
        document: _dedent(source),
        field: field ?? '',
        kind: kind,
        resultType: resultType,
        variables: variables,
        headerParams: headerParams,
        extraParams: extraParams,
        cancelToken: cancelToken,
        onSend: onSend,
        onReceive: onReceive,
      );
    }

    final field = op.read('field').stringValue;
    if (!isGraphQLName(field)) {
      throw InvalidGenerationSource(
        '`$field` is not a valid field name.',
        element: m,
      );
    }
    if (!isGraphQLName(opName)) {
      throw InvalidGenerationSource(
        '`$opName` is not a valid operation name.',
        element: m,
      );
    }
    final selection = resultType == null
        ? null
        : types.selectionFor(resultType, m, [field]);
    final document = OperationNode(
      type: opType,
      name: opName,
      variables: [
        for (final v in variables)
          VariableNode(
            v.name,
            v.type ?? types.graphQLType(v.param.type, v.param),
          ),
      ],
      root: FieldNode(
        field,
        arguments: {for (final v in variables) v.name: v.name},
        children: selection,
      ),
    ).print();

    return _Plan(
      opType: opType,
      operationName: opName,
      document: document,
      field: field,
      kind: kind,
      resultType: resultType,
      variables: variables,
      headerParams: headerParams,
      extraParams: extraParams,
      cancelToken: cancelToken,
      onSend: onSend,
      onReceive: onReceive,
    );
  }

  Future<String> _readFile(String path, Element m, BuildStep buildStep) async {
    final id = AssetId(buildStep.inputId.package, path);
    if (!await buildStep.canRead(id)) {
      throw InvalidGenerationSource(
        'Cannot read `$path`. Paths are relative to the package root, and '
        'the file must be included in the build (for example under lib/).',
        element: m,
      );
    }
    return buildStep.readAsString(id);
  }

  // --- emission -------------------------------------------------------------

  Method _emitMethod(
    MethodElement m,
    _Plan plan,
    TypeHelper types,
    bool preflight,
  ) {
    final body = StringBuffer();

    body.writeln('final _variables = <String, dynamic>{');
    for (final v in plan.variables) {
      final p = v.param;
      final pname = p.name!;
      if (TypeHelper.isNullable(p.type)) {
        final value = types.serializeNonNull(p.type, pname);
        body.writeln("if ($pname != null) '${v.name}': $value,");
      } else {
        body.writeln("'${v.name}': ${types.serialize(p.type, pname)},");
      }
    }
    body.writeln('};');

    final staticHeaders = _mapLiteral(
      headersChecker.firstAnnotationOf(m)?.getField('value'),
    );
    final hasHeaders = staticHeaders.isNotEmpty || plan.headerParams.isNotEmpty;
    if (hasHeaders) {
      body.writeln('final _headers = <String, dynamic>{');
      for (final e in staticHeaders.entries) {
        body.writeln('${e.key}: ${e.value},');
      }
      for (final e in plan.headerParams.entries) {
        final pname = e.value.name!;
        final key = _dartString(e.key);
        body.writeln(
          TypeHelper.isNullable(e.value.type)
              ? 'if ($pname != null) $key: $pname,'
              : '$key: $pname,',
        );
      }
      body.writeln('};');
    }

    final staticExtra = _mapLiteral(
      extraChecker.firstAnnotationOf(m)?.getField('value'),
    );
    final hasExtra = staticExtra.isNotEmpty || plan.extraParams.isNotEmpty;
    if (hasExtra) {
      body.writeln('final _extra = <String, Object?>{');
      for (final e in staticExtra.entries) {
        body.writeln('${e.key}: ${e.value},');
      }
      for (final p in plan.extraParams) {
        body.writeln('...?${p.name},');
      }
      body.writeln('};');
    }

    body
      ..writeln('final _result = await GqlRuntime.execute(')
      ..writeln('_dio,')
      ..writeln('baseUrl: baseUrl,')
      ..writeln('document: ${m.name}Document,')
      ..writeln(
        'operationName: ${plan.operationName == null ? 'null' : _dartString(plan.operationName!)},',
      )
      ..writeln("operationType: '${plan.opType}',")
      ..writeln('variables: _variables,');
    if (hasHeaders) body.writeln('headers: _headers,');
    if (hasExtra) body.writeln('extra: _extra,');
    if (plan.cancelToken != null) {
      body.writeln('cancelToken: ${plan.cancelToken},');
    }
    if (plan.onSend != null) body.writeln('onSendProgress: ${plan.onSend},');
    if (plan.onReceive != null) {
      body.writeln('onReceiveProgress: ${plan.onReceive},');
    }
    if (!preflight) body.writeln('uploadPreflightHeader: false,');
    body.writeln(');');

    final field = _dartString(plan.field);
    final t = plan.resultType;
    switch (plan.kind) {
      case _ResultKind.none:
        body.writeln('_result.ensureNoErrors();');
      case _ResultKind.unwrap:
        final convert = types.deserialize(t!, 'json', m);
        final nullable = TypeHelper.isNullable(t);
        body.writeln(
          'return _result.unwrap($field, (json) => $convert, nullable: $nullable);',
        );
      case _ResultKind.response:
        final convert = types.deserialize(t!, 'json', m);
        body.writeln('return _result.toResponse($field, (json) => $convert);');
    }

    Parameter param(FormalParameterElement p) => Parameter(
      (b) => b
        ..name = p.name!
        ..type = refer(_typeCode(p.type))
        ..named = p.isNamed
        ..required = p.isRequiredNamed
        ..defaultTo = p.defaultValueCode == null
            ? null
            : Code(p.defaultValueCode!),
    );

    return Method(
      (b) => b
        ..annotations.add(refer('override'))
        ..name = m.name
        ..returns = refer(_typeCode(m.returnType))
        ..modifier = MethodModifier.async
        ..requiredParameters.addAll(
          m.formalParameters.where((p) => p.isRequiredPositional).map(param),
        )
        ..optionalParameters.addAll(
          m.formalParameters.where((p) => !p.isRequiredPositional).map(param),
        )
        ..body = Code(body.toString()),
    );
  }

  /// Dart source for [t], keeping typedef names such as `ProgressCallback`.
  static String _typeCode(DartType t) {
    final alias = t.alias;
    if (alias == null) return t.getDisplayString();
    final args = alias.typeArguments.isEmpty
        ? ''
        : '<${alias.typeArguments.map(_typeCode).join(', ')}>';
    final q = t.nullabilitySuffix == NullabilitySuffix.question ? '?' : '';
    return '${alias.element.name}$args$q';
  }

  /// Removes surrounding blank lines and the common indentation.
  static String _dedent(String s) {
    final lines = s.split('\n');
    while (lines.isNotEmpty && lines.first.trim().isEmpty) {
      lines.removeAt(0);
    }
    while (lines.isNotEmpty && lines.last.trim().isEmpty) {
      lines.removeLast();
    }
    final indents = [
      for (final l in lines)
        if (l.trim().isNotEmpty) l.length - l.trimLeft().length,
    ];
    final cut = indents.isEmpty ? 0 : indents.reduce((a, b) => a < b ? a : b);
    return lines
        .map((l) => l.length >= cut ? l.substring(cut).trimRight() : l.trim())
        .join('\n');
  }

  /// Dart source for the entries of a const map, keyed by Dart literal.
  static Map<String, String> _mapLiteral(DartObject? map) {
    final value = map?.toMapValue();
    if (value == null) return const {};
    return {
      for (final e in value.entries)
        _constLiteral(e.key): _constLiteral(e.value),
    };
  }

  static String _constLiteral(DartObject? o) {
    if (o == null || o.isNull) return 'null';
    final r = ConstantReader(o);
    if (r.isString) return _dartString(r.stringValue);
    if (r.isBool || r.isInt || r.isDouble) return '${r.literalValue}';
    throw InvalidGenerationSource(
      'Only String, num and bool values are supported in @StaticHeaders / @Extra.',
    );
  }

  static String _dartString(String s) {
    if (!s.contains("'''") && !s.endsWith("'")) {
      return s.contains('\n') ? "r'''$s'''" : _quoted(s);
    }
    return _quoted(s);
  }

  static String _quoted(String s) {
    final escaped = s
        .replaceAll(r'\', r'\\')
        .replaceAll("'", r"\'")
        .replaceAll(r'$', r'\$')
        .replaceAll('\n', r'\n')
        .replaceAll('\r', r'\r');
    return "'$escaped'";
  }
}

enum _ResultKind { none, unwrap, response }

class _Variable {
  _Variable(this.name, this.param, this.type);
  final String name;
  final FormalParameterElement param;
  final String? type;
}

class _Plan {
  _Plan({
    required this.opType,
    required this.operationName,
    required this.document,
    required this.field,
    required this.kind,
    required this.resultType,
    required this.variables,
    required this.headerParams,
    required this.extraParams,
    required this.cancelToken,
    required this.onSend,
    required this.onReceive,
  });

  final String opType;
  final String? operationName;
  final String document;
  final String field;
  final _ResultKind kind;
  final DartType? resultType;
  final List<_Variable> variables;
  final Map<String, FormalParameterElement> headerParams;
  final List<FormalParameterElement> extraParams;
  final String? cancelToken;
  final String? onSend;
  final String? onReceive;
}
