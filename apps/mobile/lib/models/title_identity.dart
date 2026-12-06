class TitleIdentity {
  const TitleIdentity({
    required this.provider,
    required this.providerId,
    required this.providerIdType,
    required this.mediaType,
  });

  static const providers = {'framextv', 'tmdb'};
  static const mediaTypes = {'movie', 'tv'};
  static const maxSafeInteger = 9007199254740991;

  final String provider;
  final String providerId;
  final String providerIdType;
  final String mediaType;

  String get serialized =>
      'v1:$provider:$mediaType:$providerIdType:${Uri.encodeComponent(providerId)}';

  String get key => serialized;

  factory TitleIdentity.fromProviderValue({
    required String provider,
    required Object? providerId,
    required String mediaType,
  }) {
    if (providerId is String) {
      return TitleIdentity(
        provider: provider,
        providerId: providerId,
        providerIdType: 'string',
        mediaType: mediaType,
      ).validated();
    }
    if (providerId is num &&
        providerId.isFinite &&
        providerId == providerId.toInt() &&
        providerId >= 0 &&
        providerId <= maxSafeInteger) {
      return TitleIdentity(
        provider: provider,
        providerId: providerId.toInt().toString(),
        providerIdType: 'number',
        mediaType: mediaType,
      ).validated();
    }
    throw const FormatException('Provider returned an invalid title ID.');
  }

  factory TitleIdentity.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('Title identity must be an object.');
    }
    final provider = value['provider'];
    final providerId = value['providerId'];
    final providerIdType = value['providerIdType'];
    final mediaType = value['mediaType'];
    if (provider is! String ||
        providerId is! String ||
        providerIdType is! String ||
        mediaType is! String) {
      throw const FormatException('Title identity fields are invalid.');
    }
    return TitleIdentity(
      provider: provider,
      providerId: providerId,
      providerIdType: providerIdType,
      mediaType: mediaType,
    ).validated();
  }

  factory TitleIdentity.fromSerialized(String value) {
    final parts = value.split(':');
    if (parts.length != 5 || parts.first != 'v1') {
      throw const FormatException('Serialized title identity is invalid.');
    }
    try {
      return TitleIdentity(
        provider: parts[1],
        mediaType: parts[2],
        providerIdType: parts[3],
        providerId: Uri.decodeComponent(parts[4]),
      ).validated();
    } on FormatException {
      throw const FormatException('Serialized title identity is invalid.');
    }
  }

  TitleIdentity validated() {
    if (!providers.contains(provider) || !mediaTypes.contains(mediaType)) {
      throw const FormatException('Title provider or media type is invalid.');
    }
    if (providerIdType != 'string' && providerIdType != 'number') {
      throw const FormatException('Provider ID type is invalid.');
    }
    if (providerId.isEmpty || providerId.trim().isEmpty) {
      throw const FormatException('Provider ID cannot be empty.');
    }
    if (providerIdType == 'number') {
      final parsed = int.tryParse(providerId);
      if (parsed == null ||
          parsed < 0 ||
          parsed > maxSafeInteger ||
          parsed.toString() != providerId) {
        throw const FormatException('Numeric provider ID is invalid.');
      }
    }
    try {
      Uri.encodeComponent(providerId);
    } on ArgumentError {
      throw const FormatException('Provider ID contains invalid text.');
    }
    return this;
  }

  Map<String, dynamic> toJson() => {
        'provider': provider,
        'providerId': providerId,
        'providerIdType': providerIdType,
        'mediaType': mediaType,
      };

  @override
  bool operator ==(Object other) => other is TitleIdentity && other.key == key;

  @override
  int get hashCode => key.hashCode;
}
