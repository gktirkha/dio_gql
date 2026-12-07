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

/// `@Subscription`.
const subscriptionChecker = TypeChecker.typeNamedLiterally(
  'Subscription',
  inPackage: _dg,
);

/// `@GqlArgs`.
const gqlArgsChecker = TypeChecker.typeNamedLiterally(
  'GqlArgs',
  inPackage: _dg,
);

/// `GqlEnum`.
const gqlEnumChecker = TypeChecker.typeNamedLiterally(
  'GqlEnum',
  inPackage: _dg,
);

/// `GqlVar`.
const gqlVarChecker = TypeChecker.typeNamedLiterally('GqlVar', inPackage: _dg);

/// `@GqlAlias`.
const gqlAliasChecker = TypeChecker.typeNamedLiterally(
  'GqlAlias',
  inPackage: _dg,
);

/// `@GqlIgnore`.
const gqlIgnoreChecker = TypeChecker.typeNamedLiterally(
  'GqlIgnore',
  inPackage: _dg,
);

/// `@GqlRecursion`.
const gqlRecursionChecker = TypeChecker.typeNamedLiterally(
  'GqlRecursion',
  inPackage: _dg,
);

/// `@GqlInclude`.
const gqlIncludeChecker = TypeChecker.typeNamedLiterally(
  'GqlInclude',
  inPackage: _dg,
);

/// `@GqlSkipIf`.
const gqlSkipIfChecker = TypeChecker.typeNamedLiterally(
  'GqlSkipIf',
  inPackage: _dg,
);

/// `@GqlFragment`.
const gqlFragmentChecker = TypeChecker.typeNamedLiterally(
  'GqlFragment',
  inPackage: _dg,
);

/// `SubscriptionTransport`.
const subscriptionTransportChecker = TypeChecker.typeNamedLiterally(
  'SubscriptionTransport',
  inPackage: _dg,
);

/// freezed `@FreezedUnionValue`.
const freezedUnionValueChecker = TypeChecker.typeNamedLiterally(
  'FreezedUnionValue',
  inPackage: 'freezed_annotation',
);

/// freezed `@Default`.
const freezedDefaultChecker = TypeChecker.typeNamedLiterally(
  'Default',
  inPackage: 'freezed_annotation',
);

/// `CallAdapter`.
const callAdapterChecker = TypeChecker.typeNamedLiterally(
  'CallAdapter',
  inPackage: _dg,
);

/// `@UseCallAdapter`.
const useCallAdapterChecker = TypeChecker.typeNamedLiterally(
  'UseCallAdapter',
  inPackage: _dg,
);

/// `@Deserializer`.
const deserializerChecker = TypeChecker.typeNamedLiterally(
  'Deserializer',
  inPackage: _dg,
);

/// `@ListDeserializer`.
const listDeserializerChecker = TypeChecker.typeNamedLiterally(
  'ListDeserializer',
  inPackage: _dg,
);

/// `@Serializer`.
const serializerChecker = TypeChecker.typeNamedLiterally(
  'Serializer',
  inPackage: _dg,
);

/// `@ListSerializer`.
const listSerializerChecker = TypeChecker.typeNamedLiterally(
  'ListSerializer',
  inPackage: _dg,
);
