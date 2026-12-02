import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/services/extraction/adapters/reddit_adapter.dart';
import 'package:oreamnos/data/services/extraction/adapters/twitter_adapter.dart';
import 'package:oreamnos/data/services/extraction/adapters/wikipedia_adapter.dart';

/// Returns [data] for every GET; real endpoints are selected in each test by
/// asserting on the request path instead of hitting the network.
class _JsonApiClient extends ApiClient {
  _JsonApiClient(this.data);

  final Object? data;
  String? lastPath;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    lastPath = path;
    return Response<T>(
      data: data as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }
}

void main() {
  tearDown(() {
    if (getIt.isRegistered<ApiClient>()) getIt.unregister<ApiClient>();
  });

  test('TwitterAdapter only handles status links', () {
    const adapter = TwitterAdapter();
    expect(
      adapter.canHandle(Uri.parse('https://x.com/User/status/123')),
      isTrue,
    );
    expect(adapter.canHandle(Uri.parse('https://example.com/a')), isFalse);
    expect(adapter.priority, greaterThan(0));
  });

  test('RedditAdapter parses a self-post', () async {
    final client = _JsonApiClient([
      {
        'data': {
          'children': [
            {
              'data': {
                'title': 'Match thread: Arsenal v Chelsea',
                'selftext': 'Arsenal lined up with a new midfield pairing.',
                'author': 'football_fan',
                'created_utc': 1764200000,
              },
            },
          ],
        },
      },
    ]);
    getIt.registerLazySingleton<ApiClient>(() => client);
    final article = await const RedditAdapter().extract(
      Uri.parse('https://www.reddit.com/r/soccer/comments/abc/match_thread/'),
    );
    expect(article, isNotNull);
    expect(article!.method, 'reddit');
    expect(article.text, contains('Match thread'));
    expect(article.text, contains('midfield pairing'));
    expect(article.author, 'football_fan');
    expect(article.publishedAt, isNotNull);
    expect(client.lastPath, contains('.json'));
  });

  test('WikipediaAdapter parses a plain-text extract', () async {
    final client = _JsonApiClient({
      'query': {
        'pages': {
          '123': {
            'title': 'Arsenal F.C.',
            'extract':
                'Arsenal Football Club is a professional club in London.',
          },
        },
      },
    });
    getIt.registerLazySingleton<ApiClient>(() => client);
    final article = await const WikipediaAdapter().extract(
      Uri.parse('https://en.wikipedia.org/wiki/Arsenal_F.C.'),
    );
    expect(article, isNotNull);
    expect(article!.method, 'wikipedia');
    expect(article.pageTitle, 'Arsenal F.C.');
    expect(article.text, contains('professional club'));
    expect(client.lastPath, contains('explaintext=1'));
  });

  test('TwitterAdapter falls back to X oEmbed when Fx/Vx fail', () async {
    final client = _JsonApiClient({
      'author_name': 'Jane Doe',
      'html':
          '<blockquote class="twitter-tweet"><p lang="en">Arsenal win again '
          'in London.</p>&mdash; Jane Doe</blockquote>',
    });
    // Fx/Vx requests return the same map but lack a 'tweet' field, so their
    // extraction yields null and the oEmbed stage is reached.
    getIt.registerLazySingleton<ApiClient>(() => client);
    final article = await const TwitterAdapter().extract(
      Uri.parse('https://x.com/JaneDoe/status/12345'),
    );
    expect(article, isNotNull);
    expect(article!.method, 'twitter');
    expect(article.text, contains('Arsenal win again'));
    expect(client.lastPath, contains('publish.x.com/oembed'));
  });
}
