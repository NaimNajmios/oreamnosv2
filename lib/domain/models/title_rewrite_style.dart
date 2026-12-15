/// AI styles for rewriting a generated post's title on its own.
///
/// Every style is grounded **only** in the main generated content (the
/// original generated title + generated body) — see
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
        'social media post. It must make complete sense as a standalone '
        'headline. Shape example (never copy its names or scores; adapt to '
        'the post): "Pasukan A tewaskan Pasukan B 2-0 di tempat sendiri".',
  ),
  engaging(
    label: 'More engaging',
    instruction:
        'Make the title more engaging and attention-grabbing: use a '
        'stronger opening word or verb and foreground the most newsworthy '
        'point that is already in the generated content. Do not add any '
        'fact, name, number or claim that is not already there. It must '
        'make complete sense as a standalone headline that clearly names '
        'the main subject. Shape example (never copy its names or scores; '
        'adapt to the post): "Dua gol pantas, Pasukan A benam Pasukan B '
        '2-0".',
  ),
  clickbait(
    label: 'Clickbait',
    instruction:
        'Make the title a truthful, concrete hook in Bahasa Malaysia. '
        'Rules: (1) name the main team, player or subject from the content; '
        '(2) include at least one verified detail already in the content '
        '(score, event, transfer, injury, stat); (3) you may withhold at '
        'most one detail that the post body reveals so the reader wants to '
        'read on; (4) never invent names, numbers, scores, quotes or claims '
        'and never exaggerate a score, result, injury or transfer; (5) never '
        'use generic teasers such as "Anda tidak akan percaya", "Apa yang '
        'berlaku seterusnya?", "Jangan terkejut", "Anda perlu tahu" or "Ini '
        'yang perlu anda tahu"; (6) it must make complete sense on its own. '
        'Good shape (never copy names/scores): "Pasukan A 2-0 Pasukan B: Apa '
        'maksud keputusan ini untuk liga?" Bad shape: "Anda tidak akan '
        'percaya apa yang berlaku di sini". If no grounded, concrete hook is '
        'possible, set style_applied to false and return a clear grounded '
        'title instead.',
  ),
  question(
    label: 'Question hook',
    instruction:
        'Turn the title into one natural Bahasa Malaysia question that the '
        'generated content directly answers. Rules: (1) name the main team, '
        'player or subject from the content; (2) include the key verified '
        'fact or event from the content; (3) use a real question word '
        '(Adakah, Apakah, Siapakah, Bagaimana, Mengapa, Bila, Berapa); '
        '(4) end with exactly one "?" and nothing after it; (5) do not use '
        '"anda"/"awak"/"kamu", no "Apa pendapat anda?", no rhetorical or '
        'engagement-bait questions, and do not append the answer; (6) it '
        'must make complete sense on its own without the body. Good shape '
        '(never copy names/scores): "Adakah kemenangan 2-0 ini cukup untuk '
        'Pasukan A?" Bad shape: "Adakah anda tahu Pasukan A menang?" or '
        '"Apa yang berlaku seterusnya?". If no natural, truthful question '
        'fits, set style_applied to false and return a clear grounded title '
        'instead.',
  );

  const TitleRewriteStyle({required this.label, required this.instruction});

  final String label;
  final String instruction;
}
