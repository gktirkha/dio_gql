import 'package:source_gen/source_gen.dart';

const _dg = 'dio_graphql';
const _ja = 'json_annotation';

/// `@GraphQLApi`.
const graphQLApiChecker = TypeChecker.typeNamedLiterally(
  'GraphQLApi',
  inPackage: _dg,
);

/// `@Query` / `@Mutation`.
const operationChecker = TypeChecker.typeNamedLiterally(
  'GraphQLOperation',
  inPackage: _dg,
);

/// `@Mutation`.
const mutationChecker = TypeChecker.typeNamedLiterally(
  'Mutation',
  inPackage: _dg,
);

/// `@Arg`.
const argChecker = TypeChecker.typeNamedLiterally('Arg', inPackage: _dg);

/// `@Header`.
const headerChecker = TypeChecker.typeNamedLiterally('Header', inPackage: _dg);

/// `@StaticHeaders`.
const headersChecker = TypeChecker.typeNamedLiterally(
  'StaticHeaders',
  inPackage: _dg,
);

/// `@Extra`.
const extraChecker = TypeChecker.typeNamedLiterally('Extra', inPackage: _dg);

/// `@CancelRequest`.
const cancelRequestChecker = TypeChecker.typeNamedLiterally(
  'CancelRequest',
  inPackage: _dg,
);

/// `@SendProgress`.
const sendProgressChecker = TypeChecker.typeNamedLiterally(
  'SendProgress',
  inPackage: _dg,
);

/// `@ReceiveProgress`.
const receiveProgressChecker = TypeChecker.typeNamedLiterally(
  'ReceiveProgress',
  inPackage: _dg,
);

/// `GqlUpload`.
const uploadChecker = TypeChecker.typeNamedLiterally(
  'GqlUpload',
  inPackage: _dg,
);

/// `GqlResponse`.
const gqlResponseChecker = TypeChecker.typeNamedLiterally(
  'GqlResponse',
  inPackage: _dg,
);

/// `CancelToken`.
const cancelTokenChecker = TypeChecker.typeNamedLiterally(
  'CancelToken',
  inPackage: 'dio',
);

/// `@JsonKey`.
const jsonKeyChecker = TypeChecker.typeNamedLiterally(
  'JsonKey',
  inPackage: _ja,
);

/// `@JsonSerializable`.
const jsonSerializableChecker = TypeChecker.typeNamedLiterally(
  'JsonSerializable',
  inPackage: _ja,
);

/// `@JsonValue`.
const jsonValueChecker = TypeChecker.typeNamedLiterally(
  'JsonValue',
  inPackage: _ja,
);

/// `@JsonEnum`.
const jsonEnumChecker = TypeChecker.typeNamedLiterally(
  'JsonEnum',
  inPackage: _ja,
);

/// `JsonConverter` implementations.
const jsonConverterChecker = TypeChecker.typeNamedLiterally(
  'JsonConverter',
  inPackage: _ja,
);

/// `@freezed` / `@Freezed()` / `@unfreezed`.
const freezedChecker = TypeChecker.typeNamedLiterally(
  'Freezed',
  inPackage: 'freezed_annotation',
);
