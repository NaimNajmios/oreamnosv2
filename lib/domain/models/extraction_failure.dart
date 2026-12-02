/// Why a web extraction attempt failed. Replaces the old sentinel strings
/// (`text == url` / 'No readable content found on this page.').
enum ExtractionFailure {
  blocked,
  paywall,
  empty,
  nonHtml,
  tooLarge,
  timeout,
  unsupported;

  String get label => switch (this) {
    ExtractionFailure.blocked => 'Blocked by the site',
    ExtractionFailure.paywall => 'Behind a paywall',
    ExtractionFailure.empty => 'No readable content',
    ExtractionFailure.nonHtml => 'Not an HTML page',
    ExtractionFailure.tooLarge => 'Page too large',
    ExtractionFailure.timeout => 'Page took too long to load',
    ExtractionFailure.unsupported => 'Unsupported page',
  };
}
