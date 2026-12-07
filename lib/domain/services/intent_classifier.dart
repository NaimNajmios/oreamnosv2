import 'input_parser.dart';

enum InputIntent { fullArticle, url, textWithLink, shortQuery }

class IntentClassifier {
  /// Classifies [input] by what it contains, not by how it starts:
  /// a pure link is [InputIntent.url], user text plus an embedded link is
  /// [InputIntent.textWithLink] (the link must be fetched *and* the text
  /// kept), and anything else keeps the length-based article/query split.
  static InputIntent classify(String input) {
    final parsed = InputParser.parse(input);
    if (parsed.isPureLink) return InputIntent.url;
    if (parsed.hasTextWithLink) return InputIntent.textWithLink;

    final trimmed = input.trim();
    if (trimmed.length < 300 && !trimmed.contains('\n\n')) {
      return InputIntent.shortQuery;
    }
    return InputIntent.fullArticle;
  }

  /// The first link anywhere in [input], if any. Kept on the classifier so
  /// callers that already depend on it do not need a second import.
  static String? findLink(String input) => InputParser.findLink(input);
}
