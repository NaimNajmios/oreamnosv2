/// AI styles for rewriting a generated post's title on its own.
///
/// Every style is grounded **only** in the main generated content (the
/// current title + generated body) — see
/// `GenerationPromptManager.buildTitleRewritePrompt`. The original source,
/// any extracted linked article, research context, hashtags and source
/// attribution are deliberately never supplied, and the body itself is
/// never modified by a title rewrite.
enum TitleRewriteStyle {
  faithful(
    label: 'Faithful',
    instruction:
        'Rewrite the title with different wording but exactly the same '
        'meaning and facts. Keep it concise Bahasa Malaysia suitable for a '
        'social media post.',
  ),
  engaging(
    label: 'More engaging',
    instruction:
        'Make the title more engaging and attention-grabbing: use a '
        'stronger opening word or verb and foreground the most '
        'newsworthy point that is already in the generated content. Do '
        'not add any fact, name, number or claim that is not already '
        'there.',
  ),
  clickbait(
    label: 'Clickbait',
    instruction:
        'Make the title clickbaity in a truthful way: open a curiosity '
        'gap that the generated content actually answers, using only '
        'names, stakes and details already present there. Never '
        'exaggerate a score, result, injury or transfer, and never '
        'invent a hook the content does not pay off. If a truthful '
        'curiosity gap is impossible, stay faithful instead.',
  ),
  question(
    label: 'Question hook',
    instruction:
        'Turn the title into a direct question that the generated content '
        'answers, addressed to the reader. Keep every name and fact '
        'exactly as supported by the generated content.',
  );

  const TitleRewriteStyle({required this.label, required this.instruction});

  final String label;
  final String instruction;
}
