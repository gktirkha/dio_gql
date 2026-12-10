import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:build/build.dart';
import 'package:code_builder/code_builder.dart';
import 'package:dio_graphql/dio_graphql.dart' show GraphQLApi;
import 'package:source_gen/source_gen.dart';

import 'call_adapters.dart';
import 'checkers.dart';
import 'document.dart';
import 'document_parser.dart';
import 'naming.dart';
import 'parse_functions.dart';
import 'type_helper.dart';

/// Generates implementations for classes annotated with [GraphQLApi].
class GraphQLApiGenerator extends GeneratorForAnnotation<GraphQLApi> {
  /// Creates the generator from builder [options]:
  /// `upload_scalar`, `scalars`, `recursion_depth`, `query_method` and
  /// `mutation_method`.
  GraphQLApiGenerator([BuilderOptions? options])
    : uploadScalar = options?.config['upload_scalar'] as String? ?? 'Upload',
      scalars = {
        for (final e
            in ((options?.config['scalars'] as Map?) ?? const {}).entries)
          '${e.key}': '${e.value}',
      },
      recursionDepth = options?.config['recursion_depth'] as int? ?? 0,
      queryMethod = _methodOption(options?.config, 'query_method'),
      mutationMethod = _methodOption(options?.config, 'mutation_method'),
      inUrl = options?.config['in_url'] as bool?,
      super(inPackage: 'dio_graphql');

  static String _methodOption(Map<String, dynamic>? config, String option) {
    final value = config?[option];
    final name = (value as String? ?? 'post').toLowerCase();
    if (!_methods.contains(name)) {
      throw ArgumentError.value(
        value,
        option,
        'Must be one of ${_methods.join(', ')}',
      );
    }
    return name;
  }

  /// Every `GqlMethod` name.
  static const _methods = [
    'post',
    'get',
    'query',
    'put',
    'patch',
    'delete',
    'head',
    'options',
  ];

  /// Methods that put the request in the URL by default, with no body.
  static const _urlMethods = ['get', 'head'];

  /// GraphQL scalar name for `GqlUpload` variables.
  final String uploadScalar;

  /// Custom scalars: Dart type name → GraphQL scalar name.
  final Map<String, String> scalars;

  /// Default recursion depth for recursive model fields.
  final int recursionDepth;

  /// Default HTTP method for queries, a `GqlMethod` name (`post` unless
  /// set). `@GraphQLApi(queryMethod:)` and `@Query(method:)` override it.
  final String queryMethod;

  /// Default HTTP method for mutations, a `GqlMethod` name (`post` unless
  /// set). `@GraphQLApi(mutationMethod:)` and `@Mutation(method:)` override
  /// it.
  final String mutationMethod;

  /// Default for whether requests go in the URL (`true`) or the body
  /// (`false`); `null` lets the method decide. `@GraphQLApi(inUrl:)` and
  /// an operation's `inUrl` override it.
  final bool? inUrl;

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
    for (final g in element.getters) {
      if (g.isAbstract) {
        throw InvalidGenerationSource(
          'Abstract getters are not supported in a @GraphQLApi class.',
          element: g,
        );
      }
    }
    final types = TypeHelper(
      uploadScalar: uploadScalar,
      scalars: scalars,
      recursionDepth: recursionDepth,
      parsers: ParseFunctions.find(element.library),
    );
    final apiName = element.name!;
    final baseUrl = annotation.peek('baseUrl')?.stringValue;
    final preflight =
        annotation.peek('uploadPreflightHeader')?.boolValue ?? true;
    final preflightHeaders = _preflightHeadersCode(
      annotation.peek('preflightHeaders')?.objectValue,
    );
    final apiKeys = annotation.peek('keys')?.objectValue;
    final apiQueryMethod =
        _methodName(annotation.peek('queryMethod')) ?? queryMethod;
    final apiMutationMethod =
        _methodName(annotation.peek('mutationMethod')) ?? mutationMethod;
    final apiInUrl = annotation.peek('inUrl')?.boolValue ?? inUrl;
    final apiContentType = annotation.peek('contentType')?.stringValue;
    final apiAdapter = annotation.peek('callAdapter')?.typeValue;
    final apiOnRunner = annotation.peek('parseOnRunner')?.boolValue ?? false;

    final plans = <(MethodElement, _Plan)>[
      for (final m in element.methods)
        if (m.isAbstract && !m.isStatic)
          (
            m,
            await _plan(
              m,
              types,
              buildStep,
              apiQueryMethod: apiQueryMethod,
              apiMutationMethod: apiMutationMethod,
              apiInUrl: apiInUrl,
              apiContentType: apiContentType,
              apiAdapter: apiAdapter,
              apiOnRunner: apiOnRunner,
            ),
          ),
    ];
    final hasSubscriptions = plans.any((p) => p.$2.opType == 'subscription');
    final nullAware = _supportsNullAwareElements(element.library);

    final cls = Class(
      (c) => c
        ..name = '_$apiName'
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
          Field(
            (f) => f
              ..name = 'errorLogger'
              ..type = refer('ParseErrorLogger?')
              ..docs.add(
                '/// Told about errors thrown while parsing results; they '
                'are still rethrown.',
              ),
          ),
          Field(
            (f) => f
              ..name = 'parseRunner'
              ..type = refer('GqlParseRunner?')
              ..docs.add(
                '/// Parses results of operations with `parseOnRunner: true`, '
                'such as `Isolate.run`.',
              ),
          ),
          if (hasSubscriptions)
            Field(
              (f) => f
                ..name = 'subscriptionTransport'
                ..type = refer('SubscriptionTransport?')
                ..docs.add('/// Delivers subscription results.'),
            ),
          for (final (m, plan) in plans)
            Field(
              (f) => f
                ..static = true
                ..modifier = FieldModifier.constant
                ..type = refer('String')
                ..name = '${m.name}Document'
                ..docs.add('/// GraphQL document sent by [${m.name}].')
                ..assignment = Code(_dartString(plan.document)),
            ),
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
              ..optionalParameters.addAll([
                Parameter(
                  (p) => p
                    ..name = 'baseUrl'
                    ..named = true
                    ..toThis = true,
                ),
                Parameter(
                  (p) => p
                    ..name = 'errorLogger'
                    ..named = true
                    ..toThis = true,
                ),
                Parameter(
                  (p) => p
                    ..name = 'parseRunner'
                    ..named = true
                    ..toThis = true,
                ),
                if (hasSubscriptions)
                  Parameter(
                    (p) => p
                      ..name = 'subscriptionTransport'
                      ..named = true
                      ..toThis = true,
                  ),
              ])
              ..body = baseUrl == null
                  ? null
                  : Code('baseUrl ??= ${_dartString(baseUrl)};'),
          ),
        )
        ..methods.addAll([
          for (final (m, plan) in plans)
            ..._emitMethods(
              element,
              m,
              plan,
              types,
              preflight,
              preflightHeaders,
              nullAware,
              _keysCode(_operationKeys(m) ?? apiKeys),
            ),
        ]),
    );

    final emitter = DartEmitter(useNullSafetySyntax: true);
    // Below Dart 3.10 maps keep `if (x != null)` entries, which the
    // use_null_aware_elements lint reports from Dart 3.8 on.
    // The factory may leave out `errorLogger:` or `parseRunner:`.
    final ignores = [
      'no_leading_underscores_for_local_identifiers',
      'unused_element_parameter',
      if (!nullAware) 'use_null_aware_elements',
    ];
    return '// ignore_for_file: ${ignores.join(', ')}\n'
        '${cls.accept(emitter)}';
  }

  // --- planning -------------------------------------------------------------

  Future<_Plan> _plan(
    MethodElement m,
    TypeHelper types,
    BuildStep buildStep, {
    required String apiQueryMethod,
    required String apiMutationMethod,
    required bool? apiInUrl,
    required String? apiContentType,
    required DartType? apiAdapter,
    required bool apiOnRunner,
  }) async {
    final opObject = operationChecker.firstAnnotationOf(m);
    if (opObject == null) {
      throw InvalidGenerationSource(
        'Methods of a @GraphQLApi class need @Query, @Mutation or '
        '@Subscription.',
        element: m,
      );
    }
    final op = ConstantReader(opObject);
    final opType = switch (opObject.type!) {
      final t when mutationChecker.isExactlyType(t) => 'mutation',
      final t when subscriptionChecker.isExactlyType(t) => 'subscription',
      _ => 'query',
    };
    final isSubscription = opType == 'subscription';

    // Return type: the method's, or with a call adapter, the call's.
    final adapter = resolveCallAdapter(m, apiAdapter);
    final returnType = adapter?.call ?? m.returnType;
    final wrapperOk =
        returnType is InterfaceType &&
        (isSubscription
            ? returnType.isDartAsyncStream
            : returnType.isDartAsyncFuture);
    if (!wrapperOk) {
      final what = adapter == null
          ? ''
          : ' (the call ${adapter.type.element.name} adapts, '
                '${returnType.getDisplayString()})';
      throw InvalidGenerationSource(
        isSubscription
            ? '@Subscription methods must return a Stream$what.'
            : 'Return type must be a Future$what. Use @Subscription for '
                  'Streams.',
        element: m,
      );
    }
    final inner = returnType.typeArguments.single;
    final _ResultKind kind;
    final DartType? resultType;
    if (inner is VoidType) {
      if (isSubscription) {
        throw InvalidGenerationSource(
          'Subscriptions must return a Stream of a result type.',
          element: m,
        );
      }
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
      final isHttpOnly =
          header != null ||
          cancelRequestChecker.hasAnnotationOf(p) ||
          sendProgressChecker.hasAnnotationOf(p) ||
          receiveProgressChecker.hasAnnotationOf(p) ||
          extraChecker.hasAnnotationOf(p);
      if (isHttpOnly && isSubscription) {
        throw InvalidGenerationSource(
          'Subscriptions do not use Dio, so @Header, @Extra, @CancelRequest '
          'and progress callbacks are not supported. Cancel the stream '
          'subscription instead.',
          element: p,
        );
      }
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
        if (argReader?.peek('ignore')?.boolValue ?? false) continue;
        final path = argReader?.peek('path')?.stringValue;
        final argName = argReader?.peek('name')?.stringValue ?? name;
        final varName = path == null ? argName : name;
        for (final n in {argName, varName}) {
          if (!isGraphQLName(n)) {
            throw InvalidGenerationSource(
              '`$n` is not a valid GraphQL name.',
              element: p,
            );
          }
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
        if (isSubscription && TypeHelper.containsUpload(p.type)) {
          throw InvalidGenerationSource(
            'Subscriptions cannot send file uploads.',
            element: p,
          );
        }
        variables.add(
          _Variable(
            varName,
            argName,
            path,
            p,
            explicitType == null
                ? null
                : TypeHelper.withNullability(explicitType, p.type),
            argReader?.peek('required')?.boolValue,
          ),
        );
      }
    }

    // The operation's own `method`, else `@GraphQLApi(queryMethod:)` /
    // `(mutationMethod:)`, else the `query_method` / `mutation_method` build
    // option. Subscriptions use their transport, not an HTTP method.
    final method = switch (opType) {
      'query' => _methodName(op.peek('method')) ?? apiQueryMethod,
      'mutation' => _methodName(op.peek('method')) ?? apiMutationMethod,
      _ => 'post',
    };
    // URL or body: the operation's own `inUrl`, else `@GraphQLApi(inUrl:)`,
    // else the `in_url` build option, else the method decides at runtime.
    final inUrl = isSubscription
        ? null
        : op.peek('inUrl')?.boolValue ?? apiInUrl;
    if (!isSubscription && (inUrl ?? _urlMethods.contains(method))) {
      for (final v in variables) {
        if (TypeHelper.containsUpload(v.param.type)) {
          throw InvalidGenerationSource(
            'File uploads need a body, but this ${method.toUpperCase()} '
            'request goes in the URL. Use `inUrl: false` or another method.',
            element: v.param,
          );
        }
      }
    }

    // Content type: the operation's own, else `@GraphQLApi(contentType:)`.
    final contentType = isSubscription
        ? null
        : op.peek('contentType')?.stringValue ?? apiContentType;
    if (contentType != null &&
        !contentType.trim().toLowerCase().startsWith('multipart/')) {
      for (final v in variables) {
        if (TypeHelper.containsUpload(v.param.type)) {
          throw InvalidGenerationSource(
            'File uploads need a multipart content type, not '
            '"$contentType". Use `contentType: GqlContentType.multipart`.',
            element: v.param,
          );
        }
      }
    }

    final customDocument = op.peek('document')?.stringValue;
    final file = op.peek('file')?.stringValue;
    final opName = op.peek('name')?.stringValue ?? pascalCase(m.name!);
    _Plan plan({
      required String? operationName,
      required String document,
      required String? field,
    }) => _Plan(
      opType: opType,
      method: method,
      inUrl: inUrl,
      contentType: contentType,
      operationName: operationName,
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
      adapter: adapter,
      onRunner:
          kind != _ResultKind.none &&
          (op.peek('parseOnRunner')?.boolValue ?? apiOnRunner),
    );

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
        if (v.path != null) {
          throw InvalidGenerationSource(
            '@Arg(path:) only works with generated documents. Use '
            '\$${v.name} in the document instead.',
            element: v.param,
          );
        }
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
      return plan(
        operationName: parsed.name,
        document: _dedent(source),
        field: field ?? '',
      );
    }

    if (op.peek('roots')?.boolValue ?? false) {
      return _rootsPlan(
        m,
        types,
        opType,
        opName,
        kind,
        resultType,
        variables,
        plan,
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

    final ctx = SelectionContext();
    final root = FieldNode(
      field,
      children: resultType == null
          ? null
          : types.selectionFor(resultType, m, ctx, trail: [field]),
    );
    for (final v in variables) {
      final path = v.path;
      if (path != null) {
        _findPath(root, path, m, v.param).arguments[v.argName] = '\$${v.name}';
      } else if (!ctx.usedVariables.contains(v.name)) {
        root.arguments[v.argName] = '\$${v.name}';
      }
    }
    for (final used in ctx.usedVariables) {
      if (!variables.any((v) => v.name == used)) {
        throw InvalidGenerationSource(
          'The result uses the variable `\$$used` (from @GqlInclude, '
          '@GqlSkipIf or GqlVar), but the method has no parameter for it.',
          element: m,
        );
      }
    }

    final document = OperationNode(
      type: opType,
      name: opName,
      variables: [
        for (final v in variables)
          VariableNode(
            v.name,
            TypeHelper.withRequired(
              v.type ?? types.parameterType(v.param),
              v.required,
            ),
          ),
      ],
      selections: [root],
      fragments: ctx.fragments.values.toList(),
    ).print();
    return plan(operationName: opName, document: document, field: field);
  }

  /// `@Query.roots` / `@Mutation.roots`: one root field per field of the
  /// return model, all of `data` parsed into it.
  _Plan _rootsPlan(
    MethodElement m,
    TypeHelper types,
    String opType,
    String opName,
    _ResultKind kind,
    DartType? resultType,
    List<_Variable> variables,
    _Plan Function({
      required String? operationName,
      required String document,
      required String? field,
    })
    plan,
  ) {
    final roots = opType == 'mutation' ? '@Mutation.roots' : '@Query.roots';
    if (kind == _ResultKind.none || resultType == null) {
      throw InvalidGenerationSource(
        '$roots needs a model to return: its fields are the root fields.',
        element: m,
      );
    }
    if (!isGraphQLName(opName)) {
      throw InvalidGenerationSource(
        '`$opName` is not a valid operation name.',
        element: m,
      );
    }
    final shapeError = InvalidGenerationSource(
      '$roots must return a model class whose fields are the root fields, '
      'not `${resultType.getDisplayString()}`: no list, scalar, '
      '@GqlFragment or union.',
      element: m,
    );
    if (TypeHelper.iterableElement(resultType) != null) throw shapeError;
    final ctx = SelectionContext();
    final selections = types.selectionFor(
      resultType,
      m,
      ctx,
      trail: const ['data'],
    );
    if (selections == null || selections.any((s) => s is! FieldNode)) {
      throw shapeError;
    }
    if (selections.isEmpty) {
      throw InvalidGenerationSource(
        '$roots: `${resultType.getDisplayString()}` has no fields to select '
        'as root fields.',
        element: m,
      );
    }
    final rootFields = selections.cast<FieldNode>();
    // Paths start at `data`, so their first key is a root field.
    final data = FieldNode('data', children: selections);
    for (final v in variables) {
      final path = v.path;
      if (path != null) {
        _findPath(data, path, m, v.param).arguments[v.argName] = '\$${v.name}';
      } else if (!ctx.usedVariables.contains(v.name)) {
        for (final root in rootFields) {
          root.arguments[v.argName] = '\$${v.name}';
        }
      }
    }
    for (final used in ctx.usedVariables) {
      if (!variables.any((v) => v.name == used)) {
        throw InvalidGenerationSource(
          'The result uses the variable `\$$used` (from @GqlInclude, '
          '@GqlSkipIf or GqlVar), but the method has no parameter for it.',
          element: m,
        );
      }
    }
    final document = OperationNode(
      type: opType,
      name: opName,
      variables: [
        for (final v in variables)
          VariableNode(
            v.name,
            TypeHelper.withRequired(
              v.type ?? types.parameterType(v.param),
              v.required,
            ),
          ),
      ],
      selections: selections,
      fragments: ctx.fragments.values.toList(),
    ).print();
    return plan(operationName: opName, document: document, field: null);
  }

  /// Finds the field at a dotted [path] of response keys below [root].
  static FieldNode _findPath(
    FieldNode root,
    String path,
    Element m,
    Element param,
  ) {
    var current = root;
    for (final key in path.split('.')) {
      final candidates = <SelectionNode>[...?current.children];
      FieldNode? next;
      var throughFragment = false;
      while (candidates.isNotEmpty && next == null) {
        final c = candidates.removeAt(0);
        switch (c) {
          case FieldNode() when c.responseKey == key:
            next = c;
          case InlineFragmentNode():
            candidates.addAll(c.children);
          case FragmentSpreadNode():
            throughFragment = true;
          case FieldNode():
            break;
        }
      }
      if (next == null) {
        throw InvalidGenerationSource(
          throughFragment
              ? '@Arg(path: \'$path\'): `$key` may be inside a @GqlFragment, '
                    'which is shared between operations. Use '
                    '@GqlArgs({...: GqlVar(...)}) on the model field instead.'
              : '@Arg(path: \'$path\'): no field `$key` in the selection.',
          element: param,
        );
      }
      current = next;
    }
    return current;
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

  /// Whether [library] can use null-aware map entries (`'k': ?v`).
  ///
  /// Uses the library's language version, set by its package's SDK lower
  /// bound or a `// @dart=` comment, not the SDK that runs the build.
  static bool _supportsNullAwareElements(LibraryElement library) {
    final v = library.languageVersion.effective;
    return v.major > 3 || (v.major == 3 && v.minor >= 10);
  }

  /// A map entry for the nullable variable [name], left out when it is null.
  ///
  /// [value] is [name] converted for sending. A null-aware entry needs
  /// [value] to be [name] itself, so converted values keep the `if` form.
  static String _nullableEntry(
    String key,
    String name,
    String value,
    bool nullAware,
  ) => nullAware && value == name
      ? '$key: ?$name,'
      : 'if ($name != null) $key: $value,';

  /// The method, or with a call adapter, the method that adapts the call and
  /// the private method that makes it.
  List<Method> _emitMethods(
    ClassElement api,
    MethodElement m,
    _Plan plan,
    TypeHelper types,
    bool preflight,
    String? preflightHeaders,
    bool nullAware,
    String? keys,
  ) {
    final body = StringBuffer();
    final isSubscription = plan.opType == 'subscription';

    body.writeln('final _variables = <String, dynamic>{');
    for (final v in plan.variables) {
      final p = v.param;
      final pname = p.name!;
      final converter = TypeHelper.converterOf(p);
      if (TypeHelper.isNullable(p.type)) {
        final value = converter != null
            ? '${converter.code}.toJson($pname)'
            : types.serializeNonNull(p.type, pname);
        body.writeln(_nullableEntry("'${v.name}'", pname, value, nullAware));
      } else {
        final value = converter != null
            ? '${converter.code}.toJson($pname)'
            : types.serialize(p.type, pname);
        body.writeln("'${v.name}': $value,");
      }
    }
    body.writeln('};');

    final field = plan.field == null ? 'null' : _dartString(plan.field!);
    final t = plan.resultType;
    final operationName = plan.operationName == null
        ? 'null'
        : _dartString(plan.operationName!);
    // On a runner, a static method: a closure here could hold the API
    // instance, whose Dio cannot be sent to another isolate.
    final parseName = '_parse${pascalCase(m.name!)}';
    String convert() => plan.onRunner
        ? parseName
        : '(json) => ${types.deserialize(t!, 'json', m)}';
    final async = plan.onRunner ? 'Async' : '';

    // Lets errorLogger see parse errors with the operation they belong to.
    final logged =
        '${plan.onRunner ? 'parseRunner: parseRunner, ' : ''}'
        'errorLogger: errorLogger, operationName: $operationName, '
        "operationType: '${plan.opType}'";

    if (isSubscription) {
      final map = plan.kind == _ResultKind.response
          ? '_result.toResponse$async($field, ${convert()}, $logged)'
          : '_result.unwrap$async($field, ${convert()}, '
                'nullable: ${TypeHelper.isNullable(t!)}, $logged)';
      body
        ..writeln('return GqlRuntime.subscribe(')
        ..writeln('subscriptionTransport,')
        ..writeln('document: ${m.name}Document,')
        ..writeln('operationName: $operationName,')
        ..writeln('variables: _variables,')
        ..writeln(keys == null ? '' : 'keys: $keys,')
        ..writeln(
          ').${plan.onRunner ? 'asyncMap' : 'map'}((_result) => $map);',
        );
    } else {
      _writeHttpCall(
        body,
        api,
        m,
        plan,
        operationName,
        preflight,
        preflightHeaders,
        nullAware,
        keys,
      );
      switch (plan.kind) {
        case _ResultKind.none:
          body.writeln('_result.ensureNoErrors();');
        case _ResultKind.unwrap:
          body.writeln(
            'return _result.unwrap$async($field, ${convert()}, '
            'nullable: ${TypeHelper.isNullable(t!)}, $logged);',
          );
        case _ResultKind.response:
          body.writeln(
            'return _result.toResponse$async($field, ${convert()}, $logged);',
          );
      }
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

    final required = m.formalParameters
        .where((p) => p.isRequiredPositional)
        .map(param);
    final optional = m.formalParameters
        .where((p) => !p.isRequiredPositional)
        .map(param);
    final adapter = plan.adapter;
    final callName = adapter == null ? m.name! : '_${m.name}Call';
    final call = Method(
      (b) => b
        ..annotations.addAll([if (adapter == null) refer('override')])
        ..name = callName
        ..returns = refer(
          _typeCode(adapter == null ? m.returnType : adapter.call),
        )
        ..modifier = isSubscription ? null : MethodModifier.async
        ..requiredParameters.addAll(required)
        ..optionalParameters.addAll(optional)
        ..body = Code(body.toString()),
    );
    final parse = plan.onRunner
        ? Method(
            (b) => b
              ..static = true
              ..name = parseName
              ..returns = refer(_typeCode(t!))
              ..requiredParameters.add(
                Parameter(
                  (p) => p
                    ..name = 'json'
                    ..type = refer('Object?'),
                ),
              )
              ..lambda = true
              ..body = Code(types.deserialize(t, 'json', m)),
          )
        : null;
    if (adapter == null) return [call, ?parse];

    final args = [
      for (final p in m.formalParameters)
        p.isNamed ? '${p.name}: ${p.name}' : p.name!,
    ].join(', ');
    return [
      Method(
        (b) => b
          ..annotations.add(refer('override'))
          ..name = m.name
          ..returns = refer(_typeCode(m.returnType))
          ..requiredParameters.addAll(required)
          ..optionalParameters.addAll(optional)
          ..body = Code(
            'return ${_typeCode(adapter.type)}()'
            '.adapt(() => $callName($args));',
          ),
      ),
      call,
      ?parse,
    ];
  }

  void _writeHttpCall(
    StringBuffer body,
    ClassElement api,
    MethodElement m,
    _Plan plan,
    String operationName,
    bool preflight,
    String? preflightHeaders,
    bool nullAware,
    String? keys,
  ) {
    // The API class's values first, so the method's win on the same key.
    final staticHeaders = {
      ..._mapLiteral(headersChecker.firstAnnotationOf(api)?.getField('value')),
      ..._mapLiteral(headersChecker.firstAnnotationOf(m)?.getField('value')),
    };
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
              ? _nullableEntry(key, pname, pname, nullAware)
              : '$key: $pname,',
        );
      }
      body.writeln('};');
    }

    final staticExtra = {
      ..._mapLiteral(extraChecker.firstAnnotationOf(api)?.getField('value')),
      ..._mapLiteral(extraChecker.firstAnnotationOf(m)?.getField('value')),
    };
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
      ..writeln('operationName: $operationName,')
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
    if (preflight && preflightHeaders != null) {
      body.writeln('preflightHeaders: $preflightHeaders,');
    }
    if (keys != null) body.writeln('keys: $keys,');
    if (plan.method != 'post') {
      body.writeln('method: GqlMethod.${plan.method},');
    }
    if (plan.inUrl != null) body.writeln('inUrl: ${plan.inUrl},');
    if (plan.contentType case final type?) {
      body.writeln('contentType: ${_dartString(type)},');
    }
    body.writeln(');');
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

  /// `const {...}` for `@GraphQLApi(preflightHeaders:)`, or `null` when it
  /// is unset or Apollo's default.
  static String? _preflightHeadersCode(DartObject? headers) {
    if (headers == null || headers.isNull) return null;
    final map = _mapLiteral(headers);
    if (map.length == 1 && map["'Apollo-Require-Preflight'"] == "'true'") {
      return null;
    }
    return 'const {${[for (final e in map.entries) '${e.key}: ${e.value}'].join(', ')}}';
  }

  /// The default names of `GqlKeys`, from the GraphQL over HTTP and
  /// multipart request specs.
  static const _defaultKeys = {
    'query': 'query',
    'operationName': 'operationName',
    'variables': 'variables',
    'data': 'data',
    'errors': 'errors',
    'extensions': 'extensions',
    'operations': 'operations',
    'map': 'map',
    'filePrefix': '',
    'fileSuffix': '',
    'errorCode': 'code',
  };

  /// The name of [method], a `GqlMethod` constant, or null when unset.
  static String? _methodName(ConstantReader? method) =>
      method?.objectValue.getField('_name')?.toStringValue();

  /// The `keys` of [m]'s `@Query` / `@Mutation` / `@Subscription`, if set.
  static DartObject? _operationKeys(MethodElement m) {
    final op = operationChecker.firstAnnotationOf(m);
    return op == null ? null : ConstantReader(op).peek('keys')?.objectValue;
  }

  /// `const GqlKeys(...)` with the names that differ from the spec, or
  /// `null` when [keys] is unset or all default.
  static String? _keysCode(DartObject? keys) {
    if (keys == null) return null;
    final args = [
      for (final MapEntry(key: name, value: fallback) in _defaultKeys.entries)
        if (keys.getField(name)?.toStringValue() case final v?
            when v != fallback)
          '$name: ${_dartString(v)}',
    ];
    return args.isEmpty ? null : 'const GqlKeys(${args.join(', ')})';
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
  _Variable(
    this.name,
    this.argName,
    this.path,
    this.param,
    this.type,
    this.required,
  );
  final String name;
  final String argName;
  final String? path;
  final FormalParameterElement param;
  final String? type;

  /// `@Arg(required:)`: forces the outer `!` on or off; null follows the
  /// Dart type.
  final bool? required;
}

class _Plan {
  _Plan({
    required this.opType,
    required this.method,
    required this.inUrl,
    required this.contentType,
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
    required this.adapter,
    required this.onRunner,
  });

  final String opType;

  /// `GqlMethod` name, such as `post`, `get` or `query`.
  final String method;

  /// Whether the request goes in the URL; `null` lets the method decide.
  final bool? inUrl;
  final String? contentType;
  final String? operationName;
  final String document;

  /// The root field to unwrap, or `null` to parse all of `data`.
  final String? field;
  final _ResultKind kind;
  final DartType? resultType;
  final List<_Variable> variables;
  final Map<String, FormalParameterElement> headerParams;
  final List<FormalParameterElement> extraParams;
  final String? cancelToken;
  final String? onSend;
  final String? onReceive;

  /// The call adapter, if the method has one.
  final ResolvedCallAdapter? adapter;

  /// Whether the result is parsed with the factory's `parseRunner`.
  final bool onRunner;
}
