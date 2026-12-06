import 'package:flickrate_mobile/models/title_identity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('provider-qualified numeric IDs remain distinct', () {
    final frameXtv = TitleIdentity.fromProviderValue(
      provider: 'framextv',
      providerId: 12345,
      mediaType: 'movie',
    );
    final tmdb = TitleIdentity.fromProviderValue(
      provider: 'tmdb',
      providerId: 12345,
      mediaType: 'movie',
    );

    expect(frameXtv.providerId, '12345');
    expect(frameXtv.providerIdType, 'number');
    expect(frameXtv.key, isNot(tmdb.key));
  });

  test('string IDs preserve exact value and source type', () {
    final identity = TitleIdentity.fromProviderValue(
      provider: 'framextv',
      providerId: '00123/season:2',
      mediaType: 'tv',
    );

    expect(identity.providerId, '00123/season:2');
    expect(identity.providerIdType, 'string');
    expect(identity.mediaType, 'tv');
  });

  test('media types are separate identities', () {
    final movie = TitleIdentity.fromProviderValue(
      provider: 'tmdb',
      providerId: 123,
      mediaType: 'movie',
    );
    final series = TitleIdentity.fromProviderValue(
      provider: 'tmdb',
      providerId: 123,
      mediaType: 'tv',
    );

    expect(movie.key, isNot(series.key));
  });

  test('JSON and serialized forms round-trip', () {
    final original = TitleIdentity.fromProviderValue(
      provider: 'framextv',
      providerId: 'a:b/c %',
      mediaType: 'tv',
    );

    expect(TitleIdentity.fromJson(original.toJson()), original);
    expect(TitleIdentity.fromSerialized(original.serialized), original);
  });

  test('rejects missing IDs, unsafe numbers and invalid providers', () {
    expect(
      () => TitleIdentity.fromProviderValue(
        provider: 'tmdb',
        providerId: null,
        mediaType: 'movie',
      ),
      throwsFormatException,
    );
    expect(
      () => TitleIdentity.fromProviderValue(
        provider: 'tmdb',
        providerId: 9007199254740992,
        mediaType: 'movie',
      ),
      throwsFormatException,
    );
    expect(
      () => TitleIdentity.fromProviderValue(
        provider: 'legacy',
        providerId: 123,
        mediaType: 'movie',
      ),
      throwsFormatException,
    );
    expect(
      () => TitleIdentity.fromJson({'provider': 'tmdb'}),
      throwsFormatException,
    );
  });
}
