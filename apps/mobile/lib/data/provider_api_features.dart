import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProviderApiFeatureGate {
  const ProviderApiFeatureGate({
    required this.catalogReadsConfigured,
    required this.userReadsConfigured,
    required this.identityRegistrationConfigured,
    required this.userWritesConfigured,
    this.releaseMode = kReleaseMode,
  });

  final bool catalogReadsConfigured;
  final bool userReadsConfigured;
  final bool identityRegistrationConfigured;
  final bool userWritesConfigured;
  final bool releaseMode;

  bool get catalogReadsEnabled => catalogReadsConfigured;
  bool get userReadsEnabled => userReadsConfigured;
  bool get identityRegistrationEnabled =>
      identityRegistrationConfigured && !releaseMode;
  bool get userWritesEnabled => userWritesConfigured && !releaseMode;

  String get userWriteStatus => userWritesEnabled
      ? 'Provider-aware writes are enabled for this build.'
      : 'Provider-aware writes are disabled until production database and index readiness is confirmed.';

  factory ProviderApiFeatureGate.fromEnvironment() =>
      const ProviderApiFeatureGate(
        catalogReadsConfigured:
            bool.fromEnvironment('FLICKRATE_V2_CATALOG_READS'),
        userReadsConfigured: bool.fromEnvironment('FLICKRATE_V2_USER_READS'),
        identityRegistrationConfigured:
            bool.fromEnvironment('FLICKRATE_V2_IDENTITY_REGISTRATION'),
        userWritesConfigured: bool.fromEnvironment('FLICKRATE_V2_USER_WRITES'),
      );
}

final providerApiFeatureGateProvider = Provider<ProviderApiFeatureGate>(
  (ref) => ProviderApiFeatureGate.fromEnvironment(),
);
