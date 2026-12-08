# Card Studio — Template Minimization Decisions

Source plan: `card-template-minimization-plan.md` (pasted by owner; not present in repo).
Scope guard: classifier/extraction workflow, `forcedTemplate`, empty-field (`'N/A'`) handling and
fill-gaps are already resolved (v1.15.0) and out of scope. This log covers template inventory/design only.

## Phase 0 — Audit (complete)

- 29 `CardTemplate` values; 17 dedicated canvases (incl. `freeform`); 12 moment-family templates
  share `moment_canvas.dart` + one 22-field `_moment` registry set.
- Heuristic classifier was removed in v1.15.0; classification is AI-only
  (RULE 4 intent list, few-shots for playerSpotlight/transferNews, classify prompt derived from
  `CardTemplate.all`). No heuristic rules reference any template.
- Only `detailedScoreboard` branches on ratio/compact. All other canvases scale via
  font-size multiplier / FittedBox.
- Global chrome: `BroadcastBackground` on every canvas; `BrandFooter` on all except
  `detailedScoreboard` (CardChrome) and `freeform` (none).
- Large dead tail: many registry fields are extracted + deck-editable but never rendered.
  Worst: rivalry 8/13, startingXI 7/12, awardNominee 7/10, playerSpotlight 6/14,
  tableStandings 6/10, socialPost 5/11, onThisDay 5/9, matchPreview 4/11, contractExpiry 4/7 (top-level).
  Moment family: `kickoff`, `result` never rendered for any of the 12.
- Suspected overlaps/dead elements listed in conversation (Phase 0 output) — hypotheses, not conclusions.

## Phase 1 — Global design decisions

### Batch 1 (owner answers)
- **Density target:** Hero + 2–3 points. One hero element, at most 2 supporting
  lines/data points; optional elements hide and collapse when empty.
- **Removal appetite:** Aggressive. Target roughly 12–16 templates total.
- **Freeform:** Keep as the manual escape hatch (3 fields, own canvas, never auto-classified).

### Batch 2 (owner answers)
- **Global decorative elements kept:** grain overlay (grain surface mode only),
  vignette + scrim (gradient/photo surfaces), glass tiles.
  **Not globally kept:** crest badge, subject glow — both become per-template
  opt-in-or-remove decisions in Phase 3 (crest appears in BrandFooter lockup +
  detailedScoreboard CardChrome; subject glow is transferNews-only today).
- **Brand/footer/watermark:** Keep as is. BrandFooter lockup stays on every
  canvas (except detailedScoreboard/freeform as today); watermark settings untouched.
  Nuance: crest usage inside the footer is per-template (see above).
- **Empty-field behaviour (global default):** Hide + collapse. Blank optional
  elements disappear and their space collapses; cards reflow around filled content.
  Per-template overrides possible in Phase 3.

## Phase 2 — Consolidation / removal (in progress)

### Batch A (owner answers) — 29 → 24 templates
- `nextUp` → merge into **matchPreview**. (Identical "Upcoming fixture" descriptions;
  lose nextUp's minimal home-vs-away hero.)
- `goal` + `fullTime` → merge into **detailedScoreboard**. (Lose the minimal goal
  scorer/minute hero and full-time scoreline hero.)
- `signing` + `kitReveal` → merge into **transferNews**. (Action badge covers signing
  announcements; lose kit-name hero and signing name-only hero.)

### Batch B (owner answers) — 24 → 18 templates
- `socialPost` → merge into **breakingNews**. (Lose handle/verified/metrics social-mimic
  look; `headlineQuote` stays reserved for attributed quotes.)
- `rivalry` → merge into **matchStatsComparison**; `statsDashboard` → merge into
  **topStats**. (Lose radar/xG/shot-map/bump charts and their comma-string fields;
  two data templates remain: topStats, matchStatsComparison.)
- `playerOfTheMatch` → merge into **playerSpotlight**; `milestone` + `birthday` →
  merge into **onThisDay**. (Lose three-nominees treatment and minimal
  birthday/milestone heroes.)

### Batch C (owner answers) — 18 → 13 templates
- `awardNominee` → merge into **topStats**; `contractExpiry` → merge into
  **transferNews**. (Lose nominee odds/favorite display and the expiring-players list.)
- `profileQA` → merge into **headlineQuote**; `seasonReview` → merge into **topStats**.
  (Lose dedicated Q&A and season-cover treatments.)
- `substitution` → merge into **detailedScoreboard**. (Lose the minimal SUB hero.)

### Proposed final template list (13, incl. freeform) — APPROVED by owner
1. playerSpotlight (absorbs playerOfTheMatch)
2. headlineQuote (absorbs profileQA)
3. topStats (absorbs statsDashboard, seasonReview, awardNominee)
4. transferNews (absorbs signing, kitReveal, contractExpiry)
5. breakingNews (absorbs socialPost)
6. matchPreview (absorbs nextUp)
7. detailedScoreboard (absorbs goal, fullTime, substitution)
8. onThisDay (absorbs milestone, birthday)
9. startingXI
10. matchStatsComparison (absorbs rivalry)
11. tableStandings
12. injuryReport
13. freeform (escape hatch, kept per Phase 1)

Consequence: all 12 moment intents are absorbed, so `moment_canvas.dart`, the
`_moment` registry set and the `Moment` freezed variant become deletion candidates
in Phase 4 — subject to old-draft/snapshot fallback mapping (fromIntent / fromJson
runtimeType) so saved drafts with removed templates still open.

## Phase 3 — Per-template design (in progress)

## detailedScoreboard
- Status: keep (absorbs goal, fullTime, substitution)
- Removed elements: corners + fouls split-stat rows; referee meta line; attendance footer slot.
  Dead registry fields removed regardless: yellowCards, redCards, assistProviders.
- Hero: scoreline (giant tabular score; crests + team names flank it).
- Empty-field behaviour: hide + collapse (global default, confirmed).
- Registry fields removed: corners, fouls, referee, attendance, yellowCards, redCards, assistProviders.
  Stat bars remaining: possession, shotsOnTarget (max 2); meta lines remaining: penaltyShootout.
- Notes: Absorbed moments handled by existing fields (owner: "scorers cover it") —
  goal/fullTime via score+scorers+status; substitution on/off data drops
  (no playersIn/playersOut/minute fields added).
  Wide/compact layout branch unchanged unless revisited.

## playerSpotlight
- Status: keep (absorbs playerOfTheMatch)
- Removed elements: rating badge (top-right star pill); keyAction chip;
  appearances stat pill; position subline segment.
- Hero: player name.
- Empty-field behaviour: hide + collapse (global default, confirmed).
- Registry fields removed: rating, keyAction, appearances, position, plus dead
  minutesPlayed, nationality, cleanSheets, passes, tackles.
  Registry remaining: playerName*, club*, goals, assists, keyQuote.
- Notes: POTM absorption — keyQuote is REVIVED as a rendered supporting
  quote/shortlist line (nominees context); POTM posts lose the rating badge.
  Stat pills remaining: GOALS, ASSISTS only.

## headlineQuote
- Status: keep (absorbs profileQA)
- Removed elements: category kicker (top); author title line under speaker name;
  related-teams footer trailing slot.
- Hero: the quote (giant italic display type).
- Empty-field behaviour: hide + collapse (global), WITH today's subtext→headline
  fallback retained (empty quote renders the headline hook as quote text).
- Registry fields removed: category, authorTitle, relatedTeams.
  Registry remaining: quoteAuthor*, subtext*, headline* (fallback role).
- Notes: profileQA absorption — questions text goes into subtext (quote slot),
  player into quoteAuthor, topic into headline.

## Phase 3 checkpoint 1 (after 3 templates: detailedScoreboard, playerSpotlight, headlineQuote)
- Registry fields removed so far: detailedScoreboard 7, playerSpotlight 9, headlineQuote 3.
- Pattern emerging: every template keeps its hero + author/content attribution only;
  metadata tails (referee, attendance, position, category, titles) are being cut.
- Crest badge nuance (Batch 2 did not globally keep it): default Phase 4 action would be
  BrandFooter crest OFF (showCrest=false everywhere); detailedScoreboard's crest
  monograms are team-name content marks, not decoration, so they stay.

## topStats
- Status: keep (absorbs statsDashboard, seasonReview, awardNominee)
- Removed elements: match-context top-right kicker; per-stat context line;
  glass-tile backing (per-template override of the Batch 2 global keep);
  empty-state placeholder text ("Top Performance").
- Hero: stat values (giant numbers).
- Empty-field behaviour: hide + collapse, strict — empty stats list renders
  no rows and no placeholder.
- Registry fields removed: matchContext; nested StatItem.context subfield.
  Registry remaining: stats list (label + value only).
  Phase 4 note: StatItem.context is shared with onThisDay keyStats — removing it
  changes that model too (keyStats is currently never rendered there).
- Notes: Absorbed data carried by stat items (label+value): dashboard headline
  numbers, season-review Goals/Apps, top nominees (name/odds pairs reduce to
  label+value). Charts, form pills, favorite/odds extras drop.

## transferNews
- Status: keep (absorbs signing, kitReveal, contractExpiry)
- Removed elements: quote block (hairline + italic quote). Nothing else.
- Hero: **fee** (giant fee dominates when present; player name is supporting.
  Phase 4 note: fee-less posts — signing/kit reveals — fall back to player-name hero.)
- Empty-field behaviour: hide + collapse (global default, confirmed). FROM/TO
  labels print even when a team value is blank.
- Registry fields removed: quote, plus dead medicalCompleted, workPermit, agentName.
  Kept despite Batch 2: SubjectGlow arrow (per-template opt-in exercised here);
  feeCategory tag, contractLength label, transferType footer all stay.
- Notes: Absorbed announcements ride the action badge — signing = SAH + name;
  kitReveal = kit/club name in hero slot with action 'KIT REVEAL'; contractExpiry =
  top expiring player as subject + contractLength as expiry, full list drops.

## breakingNews
- Status: keep (absorbs socialPost)
- Removed elements: alert banner (flash icon + label); related-teams footer slot.
- Hero: headline.
- Empty-field behaviour: hide + collapse (global; banner fallback moot once banner removed).
- Registry fields removed: label, relatedTeams, plus dead impactRating.
  Registry remaining: headline*, subtext*. ADDED for social absorption: name, handle, metrics.
- Notes: socialPost absorption — footer identity line: name + handle above the footer,
  metrics in the footer trailing slot. (Phase 4: BreakingNews freezed variant gains
  name/handle/metrics fields.)

## matchPreview
- Status: keep (absorbs nextUp)
- Removed elements: form chips under each team.
- Hero: matchup card (teams + VS block).
- Empty-field behaviour: hide + collapse (global; competition pill keeps its
  'MATCHDAY PREVIEW' fallback text).
- Registry fields removed: homeForm, awayForm, plus dead tvChannel, referee,
  weather, capacity.
- Notes: nextUp absorption — preview card suffices, no enlarged hero treatment.
  Accepted duplication: kickoffTime (top-right) and model matchTime (bottom meta
  row) both stay; registry declares only kickoffTime.

## onThisDay
- Status: keep (absorbs milestone, birthday)
- Removed elements: date label line; significance paragraph.
- Hero: headline.
- Empty-field behaviour: hide + collapse (global; hardcoded pill stays as identity).
- Registry fields removed: dateLabel, significance, plus dead competition, result,
  venue, attendance, keyStats. Registry remaining: yearsAgo*, headline*.
- Notes: birthday/milestone facts ride in the headline text; years-ago chip hides
  (0) for those posts rather than mislabelling age/count as 'YEARS AGO'.

## startingXI
- Status: keep (no absorptions)
- Removed elements: subs count footer ("N Subs" bottom-right).
- Hero: lineup grid (starters, capped at 11 as today).
- Empty-field behaviour: hide + collapse, strict — no 'Lineup Announced'
  placeholder text when starters are empty.
- Registry fields removed: subs, plus dead captain, viceCaptain, keyAbsences,
  tactics, averageAge, injuredPlayers, suspendedPlayers.
  Registry remaining: teamName*, formation*, manager, starters*.

## Phase 3 checkpoint 3 (after 9 templates)
- Done: detailedScoreboard, playerSpotlight, headlineQuote, topStats, transferNews,
  breakingNews, matchPreview, onThisDay, startingXI.
- Remaining: matchStatsComparison, tableStandings, injuryReport, freeform.
- Crest note: startingXI footer uses showCrest=true — checkpoint 1 default (footer
  crest OFF) applies in Phase 4 unless overridden per template.

## matchStatsComparison
- Status: keep (absorbs rivalry)
- Removed elements: top "MATCH COMPARISON" pill; team header row (Home VS Away);
  empty-stats placeholder text.
- Hero: split stat bars.
- Empty-field behaviour: hide + collapse, strict (no placeholder).
- Registry fields removed: homeTeam, awayTeam (header gone; bars' home/away values
  become unlabeled sides). Registry remaining: stats* (label, homeValue, awayValue).
  (Removed fields stay as dormant '' model fields unless Phase 4 deletes variants.)
- Notes: rivalry absorption — unified stats (sides' stat lists merge into stats items);
  verdict headline and head-to-head record drop.

## tableStandings
- Status: keep (no absorptions)
- Removed elements: GD column (was derived as won − lost, not real goal difference).
  Nested won/lost fields become display-dead (Phase 4: trim from list aiHint).
- Hero: standings table block.
- Empty-field behaviour: hide + collapse, strict (no 'League Table' placeholder).
- Registry fields removed: dead promotionZone, relegationZone, gamesInHand,
  pointsBehindLeader, topScorer, topAssists. Registry remaining: leagueName*,
  matchday, highlightedTeam, standings*.
- Notes: list length — show ALL extracted rows (remove the 6-row clamp);
  density/auto-size handles fit. Top-4 warning color on positions unchanged.

## injuryReport
- Status: keep (no absorptions)
- Removed elements: next-match top-right text; status/recovery chip on each row.
- Hero: player list.
- Empty-field behaviour: hide + collapse, strict (no 'Squad Fitness Update' placeholder).
- Registry fields removed: nextMatch, plus dead reportDate, doubtfits, returns,
  top-level recoveryPercentage. Nested display-dead after chip removal:
  status, recoveryPercentage, isLongTerm (position, surgeryRequired already dead).
  Registry remaining: teamName*, injuries* (playerName + injury lines only).
- Notes: list length — show ALL extracted injuries (remove 4-row clamp).

## freeform
- Status: keep (escape hatch, per Phase 1)
- Removed elements: none.
- Hero: headline (default hierarchy; user arrangement still wins via offsets).
- Empty-field behaviour: hide + collapse (today's behaviour: empty elements
  don't render; Studio Deck re-adds text).
- Registry fields removed: none. Registry remains headline*, subtext*, microStat.
- Notes: stays footerless (no BrandFooter) as the pure escape hatch.

## Phase 3 complete — all 13 survivors decided
Survivors: playerSpotlight, headlineQuote, topStats, transferNews, breakingNews,
matchPreview, detailedScoreboard, onThisDay, startingXI, matchStatsComparison,
tableStandings, injuryReport, freeform.
Every template: hero + at most 2–3 supporting elements; hide+collapse everywhere;
all dead registry fields removed.

## Proposed Phase 4 batches (APPROVED by owner — implement after switching out of plan mode)
1. **Inventory surgery:** remove 16 CardTemplate values + `_moment` registry set +
   moment_canvas; update dispatcher, CardPromptManager (RULE 4 list, few-shots,
   derived classify prompt), extractor switch, OCR mapper/parser, carousel,
   template picker, deck lists, legacy card_canvas, Settings text.
   Intent mapping: every removed intent → its Phase 2 survivor in
   `fromIntent`/`fromLegacy`/`adaptToTemplate`. Open sub-decision: `Moment`
   freezed variant — delete (needs fromJson runtimeType fallback for old drafts)
   or keep dormant rendering via a survivor canvas.
2. **Per-template trims** (survivors, grouped commits): detailedScoreboard,
   playerSpotlight, headlineQuote | topStats (incl. StatItem.context removal —
   also touches onThisDay keyStats, already dead), transferNews, breakingNews
   (incl. ADDING name/handle/metrics to BreakingNews variant) | matchPreview,
   onThisDay, startingXI, matchStatsComparison, tableStandings, injuryReport.
   Each: canvas element deletions + registry field removals + build_runner +
   analyze + targeted tests.
3. **Absorption wiring verification:** fee-hero fallback (transferNews name hero
   when no fee), spotlight keyQuote revival rendering, detailedScoreboard
   goal/fullTime/substitution via existing fields, topStats label+value items
   for absorbed data, breakingNews identity line. Old-draft fallback test:
   a saved draft/snapshot with a removed template opens on its mapped survivor.
4. **Verification (Phase 5):** analyze clean, build_runner clean, full test suite;
   render all 13 survivors at 5 ratios × full/sparse/max-length cases checking
   overflow; repo-wide unused-primitive check (FormDots, HalftoneOverlay,
   MotionFrame, GrainOverlay suspected dead); docs (AGENTS.md card section) +
   changelog entry.

## Phase 4 implementation log

Branch: `feat/card-template-minimization`. One commit per batch (trims grouped).

### Batch 1 — Inventory surgery (29 → 13 templates)
- `CardTemplate`: removed 16 values (goal, fullTime, nextUp, substitution, kitReveal,
  signing, birthday, milestone, playerOfTheMatch, profileQA, seasonReview,
  statsDashboard, socialPost, rivalry, contractExpiry, awardNominee). `all` now 13.
  Added `_legacyIntentMap`/`_legacyNameMap` (removed intent/name → survivor) used by
  `fromIntent`/`fromLegacy`; defaults now resolve to `breakingNews` (was socialPost).
  Added `CardTemplate.isKnownIntent` for classifier parsing.
- `CardFieldRegistry`: deleted `_socialPost`, `_rivalry`, `_contractExpiry`,
  `_awardNominee`, `_moment` field sets and their switch branches.
- `CardData`: deleted freezed variants SocialPost, Rivalry, ContractExpiry,
  AwardNominee, Moment (+ nested ContractPlayer, NomineeItem); getters/
  effectiveTemplate/adaptToTemplate rewired to the 13 survivors (SparseCard now
  defaults to breakingNews). Added `name`/`handle`/`metrics` fields to BreakingNews
  (social absorption). New `CardData.fromJson` legacy intercept `_legacyConvert`:
  removed runtimeTypes (socialPost/rivalry/awardNominee/contractExpiry/moment) convert
  to survivor payloads; removed `suggestedTemplate` values remap via `fromLegacy`;
  moment payloads convert by suggested intent (goal/fullTime/substitution→detailed,
  nextUp→matchPreview, signing/kitReveal→transferNews, birthday/milestone→onThisDay,
  POTM→playerSpotlight, profileQA→headlineQuote, seasonReview/statsDashboard→topStats).
- Deleted canvases: moment_canvas, social_post_canvas, rivalry_canvas,
  award_nominee_canvas, contract_expiry_canvas; also deleted dead legacy
  `card_canvas.dart` (no usages in lib/test). Dispatcher now maps 12 variants + sparse
  (sparse → BreakingNewsCanvas conversion with microStat→metrics, freeform unchanged).
- `CardDataExtractor`: removed deleted-template cases; sentinel reworked — prompt
  template defaults to breakingNews, `_mapToCardData` takes nullable requested template
  (null → LLM intent via fromIntent → breakingNews); breakingNews case maps
  name/handle/metrics. Curators' prompt-template fallback → breakingNews.
- `CardPromptManager`: RULE 4 intent list reduced to 13; stale heuristic comment
  removed; legacy wrappers default to breakingNews. Classification prompt derives
  from `CardTemplate.all` unchanged.
- `CardTemplateClassifier.parseAiResponse`: unknown-intent rejection now via
  `isKnownIntent` (survivor or legacy-mapped intents accepted).
- VM/state: default selectedTemplate → breakingNews; removed deleted-variant cases
  from updateHeadline/updateSubtext/updateMicroStat maps. Carousel cover/cta slides →
  breakingNews. Template picker auto-derives from `CardTemplate.all` (no change needed).
  OCR mapper/parser only referenced survivors (no change in this batch).
- Tests: deleted moment_templates_test + moment_canvas_test (moment family gone);
  removed-variant fixtures deleted from renderers/card_data/extended tests; VM tests
  retargeted (goal→detailedScoreboard fake, adapt test, bool-field test on
  transferNews); prompt/workflow/extractor tests updated to breakingNews defaults and
  legacy intent mapping; orphan golden PNGs for 16 removed templates deleted.
  Added 7 legacy-conversion tests in card_data_test.
- Verified: build_runner regen, `flutter analyze` clean, targeted suites green
  (card_data, extractor×2, workflow, VM, renderers, surface, giant-text, field
  contract, prompt manager, goldens).

### Batch 2a — Trims: detailedScoreboard, playerSpotlight, headlineQuote
- Registry: deleted corners/fouls/yellowCards/redCards/attendance/referee/
  assistProviders (detailedScoreboard); position/rating/keyAction/minutesPlayed/
  nationality/appearances/cleanSheets/passes/tackles (playerSpotlight);
  authorTitle/category/relatedTeams (headlineQuote). Note: global key deletion also
  removed breakingNews `relatedTeams`, matchPreview `referee` and onThisDay
  `attendance` registry entries early — all were already slated for 2b/2c.
- detailedScoreboard canvas: corners/fouls split rows deleted (bars now max 2:
  possession, shotsOnTarget; compact still 1), referee meta line deleted (penalty
  shootout only), attendance footer slot deleted. Extractor + OCR mapper/detail
  low-confidence keys cleaned to match (possession/shots only); unused `_d` helper
  removed from extractor.
- playerSpotlight canvas rewritten minimal: name hero, club subline, GOALS/ASSISTS
  pills (appearances pill gone), revived italic keyQuote supporting line; rating
  badge, position segment and keyAction chip deleted. Extractor mapping reduced to
  playerName/club/goals/assists/keyQuote; prompt few-shot Example 1 reduced to the
  surviving fields; adaptToTemplate spotlight target drops keyAction arg; VM
  microStat editor now maps spotlight→keyQuote; deck int/double coercion keys
  pruned (minutesPlayed/appearances/cleanSheets/passes/tackles/promotionZone/
  relegationZone/totalNominees/impactRating, rating double set emptied).
- headlineQuote canvas: category kicker, author-title line and BrandFooter
  relatedTeams trailing deleted (unused card_slot import removed); extractor mapping
  reduced to headline/subtext/quoteAuthor; adaptToTemplate headlineQuote target
  drops authorTitle/category args; VM microStat headlineQuote case is now a no-op.
- Verified: `flutter analyze` clean; targeted suites green (VM, renderers,
  extractor×2, field contract, prompt manager, surface, OCR mapper).

### Batch 2b — Trims: topStats, transferNews, breakingNews
- Model (build_runner regen): `StatItem.context` deleted (topStats + onThisDay
  keyStats share it); BreakingNews `label`/`impactRating`/`relatedTeams` fields
  deleted (name/handle/metrics added in Batch 1 remain). Canonical microStat
  getter for breakingNews now returns metrics.
- Registry: deleted matchContext (topStats; stats aiHint now "label and value"),
  quote/medicalCompleted/workPermit/agentName (transferNews), label/impactRating
  (breakingNews — relatedTeams already went in 2a). Added breakingNews identity
  descriptors name/handle/metrics (primary group, no subtext alias on metrics to
  avoid alias collision with its own subtext field).
- topStats canvas: matchContext kicker slot, glass-tile backing and per-stat
  context line deleted (label+value rows on plain surface); empty-stats
  placeholder replaced with shrink (strict hide+collapse).
- transferNews canvas: quote block (hairline + italic quote) deleted; **fee is
  now the hero** (54pt when present, player name shrinks to 28pt supporting;
  fee-less posts keep the big name). SubjectGlow arrow, feeCategory tag,
  contractLength label and transferType footer kept per decisions. Prompt
  Example 2 updated to surviving fields. VM deck bool coercion keys pruned to
  injury nested bools (isLongTerm/surgeryRequired).
- breakingNews canvas: alert banner deleted; related-teams trailing deleted;
  footer identity line added (name • handle above footer when present) and
  metrics rendered in the footer trailing slot. Extractor/adapt/VM microStat
  mappings updated (label→metrics).
- Extractor: stats3 and onThisDay keyStats mappings drop context; transferNews
  and breakingNews mappings reduced to surviving fields.
- Tests: breakingNews label test replaced with identity-defaults test; fillGaps
  VM test reseeded on metrics instead of relatedTeams; renderers TopStats
  expectation now checks the stat label (matchContext no longer rendered).
- Verified: build_runner regen, `flutter analyze` clean, targeted suites green
  (data, VM, extractor×2, renderers, prompt, field contract, goldens).

### Batch 2c — Trims: matchPreview, onThisDay, startingXI, matchStatsComparison, tableStandings, injuryReport
- Registry: deleted homeForm/awayForm (matchPreview); dateLabel/significance/
  competition/result/venue/keyStats (onThisDay); subs + captain/viceCaptain/
  keyAbsences/tactics/averageAge/injuredPlayers/suspendedPlayers (startingXI);
  homeTeam/awayTeam (matchStatsComparison — targeted block edit, same key names
  survive on matchPreview/detailedScoreboard); promotionZone/relegationZone/
  gamesInHand/pointsBehindLeader/topScorer/topAssists (tableStandings);
  nextMatch/reportDate/doubtfits/returns/recoveryPercentage (injuryReport).
  Standings list aiHint trimmed to position/teamName/played/points; injury list
  aiHint trimmed to playerName/injury.
- matchPreview canvas: form chips deleted; extractor mapping reduced to
  competition/home/away/matchTime/stadium/kickoffTime (dead tv/referee/weather/
  capacity mappings also removed). Kickoff duplication (kickoffTime + matchTime)
  retained per decision.
- onThisDay canvas: date-label line and significance paragraph deleted (pill,
  years-ago chip, headline remain); extractor reduced to yearsAgo/headline.
- startingXI canvas: subs-count footer deleted, empty-lineup placeholder replaced
  with shrink, footer crest turned off (checkpoint-1 default; headlineQuote
  showCrest also removed in this batch for the same reason). Extractor + OCR mapper
  subs emission removed; extractor reduced to teamName/formation/starters/manager.
- matchStatsComparison canvas: top pill and Home-VS-Away header row deleted (bare
  split bars remain), empty placeholder replaced with shrink; unused card_fonts
  import + fontMultiplier removed. Extractor mapping reduced to stats only.
- tableStandings canvas: GD column deleted (header + derived won−lost cell),
  6-row clamp removed (all extracted rows render), empty placeholder replaced with
  shrink. Extractor `.take(5)` on standings removed to match.
- injuryReport canvas: next-match text and per-row status chip deleted (rows are
  name + injury only), 4-row clamp removed (all extracted shown), empty placeholder
  replaced with shrink; extractor reduced to teamName + injuries(playerName/injury/
  status:'' dormant-required), nested aiHint trimmed.
- VM legacy editors: onThisDay subtext→noop, injuryReport subtext/microStat→noop,
  matchPreview microStat (ex-homeForm)→noop.
- Tests: renderers MatchStatsComparison expectation now checks the 'POSS' stat
  label (team header gone).
- Verified: `flutter analyze` clean; targeted suites green (renderers, VM,
  extractor×2, field contract, OCR mapper, goldens).

### Batch 3 — Absorption wiring verification + orphaned primitive cleanup
- New widget tests `test/widget/card_absorption_test.dart`: transferNews fee hero
  renders fee + name + route; playerSpotlight revived keyQuote line renders while
  removed position/rating stay absent even when data carries them; breakingNews
  identity line (@handle) + metrics render and the alert banner is gone;
  detailedScoreboard absorbed-goal scorers render while corners stay off-card;
  legacy moment-goal JSON converts and renders as DetailedScoreboardCanvas.
  (Legacy intent/value conversions themselves are covered by Batch 1 unit tests.)
- Primitive audit (repo-wide, lib+test): deleted now-unused primitives whose only
  consumers were the deleted moment canvas or nothing — `form_dots.dart`,
  `halftone_overlay.dart`, `form_pills.dart`, `stat_tile.dart`,
  `data_viz_advanced.dart` (BumpChart/RadarChart/XgTimeline/ShotMap/DataVizInput),
  `sparkline.dart`. Barrel exports removed. Tests trimmed accordingly: data_viz
  unit/widget tests reduced to the surviving StatBar, halftone case removed from
  phase1_overlays_test, FormDots group removed from card_surface_test.
  **Correction caught during audit:** `split_bar.dart` was briefly deleted in
  error — it defines `SplitStatRow`, used by detailedScoreboard; restored with its
  barrel export before commit. `GrainOverlay` also stays: `ShaderGrainOverlay`
  falls back to it. Halftone texture asset + pubspec entry removed (grain.png kept).
- detailed_scoreboard_canvas_test portrait expectations updated: 2 bars
  (possession/shots), corners/fouls values absent, attendance footer absent.
- Verified: `flutter analyze` clean; absorption + data-viz + overlays + surface +
  detailed canvas + grain suites green.

## Next batch (FitText, density, panel v2, crop) — implementation log

Branch: `feat/card-fittext-background`, off v1.16.0. Verified-claims audit and
owner decisions (FitText first; per-field A−/A+ deferred; panel v2 retires legacy)
are recorded in the plan-folder decision log; batch entries below mirror it.

### Next-batch 1 — FitText primitive + plain-field migration
- New `widgets/fit_text.dart`: measurement-based shrink-to-fit. Binary search over
  candidate sizes (base → minFontSize, stepGranularity) using `TextPainter`
  (`didExceedMaxLines` + height check; multi-line totals require 0.5px slack for
  rounding). With `fieldKey` it delegates to `EditableCanvasText(autoSize: false)`
  at the fitted size (tap/double-tap editing preserved); without, a plain fitted
  `Text`. Optional `onTrimmed` callback reserved for Batch 2 reporting.
- Migrated plain `Text` → `FitText`: StatBar values/label· tableStandings
  leagueName/matchday (keyed), row team/played/points (unkeyed nested)·
  startingXI formation/teamName (keyed), manager line + grid names (unkeyed)·
  injuryReport teamName (keyed), player/injury rows (unkeyed)· onThisDay headline
  (keyed)· playerSpotlight club/keyQuote (keyed), stat-pill values (unkeyed)·
  topStats hero values (replaces FittedBox) + labels (unkeyed)· transferNews fee
  (keyed), contract/action/feeCategory/transferType (unkeyed, uppercase display
  preserved)· matchPreview pill/kickoff (kickoff keyed), stadium/matchTime
  (unkeyed)· detailedScoreboard scorers (keyed per side), shootout meta (keyed),
  status pill (unkeyed)· breakingNews identity line (unkeyed), metrics (keyed).
  Existing `EditableCanvasText` fields unchanged (already fit + tap-edit).
- Wide-fit follow-ups found by the render matrix: breakingNews/playerSpotlight
  wide vertical padding 26→8 (0.5px-level overflows), on top of Batch-4 wide rules.
- New `test/widget/fit_text_test.dart`: keeps size when short, shrinks when long,
  ellipsizes at floor, fieldKey delegates to EditableCanvasText (fake VM override).
- Verified: `flutter analyze` clean; fit_text + render matrix (13×5×3) + renderers
  + absorption + detailed + headlineQuote + VM suites green.

### Next-batch 2 — Trim feedback + Shorten to fit
- State: `trimmedFields` (ephemeral set, deliberately NOT in CardConfigSnapshot/
  toSnapshot/_applySnapshot — recomputed on render, same precedent as locks).
  `VM.reportFieldTrimmed` dedups (no state change when value unchanged).
- Reporting: `EditableCanvasText` now measures at its min-size floor in a
  LayoutBuilder (same fit definition as FitText: exceed maxLines/width at the
  floor = trimmed) and reports post-frame, deduped per element; fieldKey changes
  clear the old key's mark. FitText's unused `onTrimmed` callback was removed —
  keyed FitTexts report through the EditableCanvasText they delegate to.
  Nested/unkeyed FitTexts don't report (no top-level field to badge).
- Studio Deck: header subtitle gains "· N trimmed"; per-field TRIMMED chip next to
  BLANK/MISSING; the field's polish button becomes an amber auto-fix
  "Shorten to fit" action (same existing `rewriteDynamicField` path) when trimmed.
- Tests: VM report toggle/dedupe unit test; EditableCanvasText trim-report widget
  tests (long text at floor reports, short text doesn't); deck TRIMMED chip +
  header count + shorten icon test via UncontrolledProviderScope.
- Verified: build_runner regen (state), `flutter analyze` clean, targeted suites
  green (fit_text, VM, deck sheet, renderers, render matrix, headlineQuote).

### Next-batch 3 — Density everywhere
- Existing resolver callers now pass `exportSize: config.exportSize`
  (headlineQuote, topStats, transferNews; detailedScoreboard already did), so the
  wide-ratio load factor (1.35×) actually applies everywhere.
- Adopted `ContentFitResolver` in the 9 canvases that previously hard-coded sizes:
  breakingNews (compact headline 32/maxLines3, summary 12), playerSpotlight
  (compact name 21, quote 2 lines), matchPreview (compact teams 13pt),
  onThisDay (compact headline 17/3 lines), startingXI (compact team 17, manager 11,
  grid names 10), matchStatsComparison (row cap by density: compact 3/normal 4/
  spacious 5, replacing fixed clamp 5), tableStandings (compact league 16, row
  teams 10), injuryReport (compact team 17, players 11, injuries 10).
  `isWide` layout branches/padding from Batch 4 retained where they are layout
  (not sizing) decisions. freeform intentionally does not consume density
  (user-arranged escape hatch).
- Verified: `flutter analyze` clean; render matrix (13×5×3) + renderers +
  absorption suites green.

### Batch 4 — Verification (Phase 5) + docs
- New `test/widget/card_minimization_render_test.dart`: all 13 survivors × all 5
  export ratios (square/portrait/story/wide/photo34) × 3 data cases (full,
  sparse required-only, max-length) render via CardCanvasDispatcher with no
  exception. This exposed wide-ratio (16:9) bottom overflows in 6 canvases;
  fixed with compact wide treatments: headlineQuote quote cap 28pt/3 lines,
  playerSpotlight name 18pt + quote 1 line at wide, topStats values 30pt +
  tighter gaps, transferNews fee 36pt + route 13pt at wide, breakingNews
  headline 24pt/3 lines + summary 2 lines at wide, matchPreview/tableStandings
  compact wide padding. Right-edge hardening: Flexibles/ellipsis on
  matchPreview pill + kickoff + stadium/time rows, tableStandings matchday,
  breakingNews metrics trailing, StatBar home/away values; topStats hero values
  now FittedBox-scale inside Flexible. Long fixtures are registry-cap-realistic
  (matchday ≤15ch, metrics ≤30ch, stat values ≤10ch, names ≤ registry caps).
- Full-suite fallout fixed: football_lexicon intent list → surviving 13;
  headlineQuote canvas test now expects crest OFF + no category kicker
  (checkpoint-1 crest default); StudioDeckSheet test retargeted to the new
  default template (breakingNews fields + MISSING chip).
- Docs: AGENTS.md inventory updated (CardData/CardTemplate 13, Card Generator
  bullet rewritten for minimization + legacy fallback, test counts);
  CHANGELOG.md gains an Unreleased minimization entry (recent releases were not
  individually changelogged, but this pass is documentation-led per owner request).
- Final gates: `dart format --set-exit-if-changed` 0 changed, `flutter analyze`
  clean, full `flutter test` green (1230 tests).
- Before/after: 29 templates → 13; ~60 dead registry fields removed; moment
  canvas + 5 data variants + 7 orphaned primitives deleted. Follow-ups for owner:
  (1) dormant model fields (e.g. DetailedScoreboard corners/fouls) remain in the
  freezed variants with '' defaults — delete in a later model-cleanup pass if desired;
  (2) matchPreview kickoffTime/matchTime duplication retained per Phase 3 decision;
  (3) footer crest is off everywhere except detailedScoreboard team monograms (content).

### Next-batch 4 — One scrim + real contrast
- `AutoScrim.requiredStep(palette)` maps the luminance floor to the discrete
  `ScrimStep` preset (soft ≤0.35 < medium ≤0.55 < strong); the generator screen
  now raises the effective step to that floor (`max(userStep, requiredStep)`),
  so the preset system and the legacy `overlayOpacity` (still AutoScrim-adjusted
  for the gradient path) share one floor. User choice is never weakened.
- `AutoScrim.averageColor(palette)` (per-channel average, non-deprecated
  component accessors) added for representative-color measurement.
- `_ContrastOverlay` now measures dominant white card text against the effective
  background (palette average when a photo palette exists, else
  `CardTheme.surface0`) instead of accent-vs-hardcoded-black; badge still shows
  the ratio / low-contrast warning at 4.5:1, editor-only as before.
- Tests: requiredStep mapping (white→strong, black→soft, mid-grey→medium,
  null/empty→soft) and averageColor channel averaging.
- Verified: `flutter analyze` clean; auto_scrim + contrast badge + render matrix
  suites green.

### Next-batch 5 — Background panel v2 (thumbnails, retire legacy, grain toggle)
- Panel rewritten: Surface chips replaced by 4 live thumbnails (Clean / Gradient /
  Duotone / Photo band) built from the existing renderers (duotone thumb uses
  `CardFilters.duotoneWithStrength` with the palette accent; band thumb mocks the
  38% band; photo thumbs disabled without an image). Duotone-strength, band-position
  and scrim-step chips retained under their modes.
- Retired from the panel (state/model fields remain for back-compat snapshots):
  PhotoFilter + ImagePosition dropdowns, image opacity/blur sliders, preset and
  backgroundType chips, and BackgroundPicker's legacy Overlay scrim slider
  (`BackgroundPicker` API slimmed to image/pick/remove). Auto-Extract Palette
  switch kept (now ungated by surface mode).
- Ungated: Badge Text field and Safe-zone switch are always visible (previously
  inside the `!hasImage` branch). Solid swatches remain in the no-image section.
- Grain texture: new `showGrainOverlay` state (+snapshot lists ×3 + undo-tested
  setter); screen wraps the canvas in `ShaderGrainOverlay` when on and surface
  mode isn't already grain (no double grain; exported with the stage).
- Auto-switch note: `pickImage` already migrates Solid→photoBand (or duotone when
  the legacy duotone filter was selected) via `migrateSurfaceMode`, so a picked
  photo is never silently hidden — that existing behavior is retained; Duotone is
  one thumbnail tap away.
- Verified: build_runner regen (state), `flutter analyze` clean; VM (grain toggle
  + undo round-trip), render matrix, absorption, deck suites green. No prior
  panel widget tests existed to update.

### Next-batch 6 — Crop persistence
- State: `cropMatrix` (Matrix4 storage, null = identity) added to
  `CardGeneratorState`, `CardConfigSnapshot`, `toSnapshot()` and `_applySnapshot`
  (all three explicit lists). VM: `setCropTransform` (snapshot-saving, called on
  gesture end only) and `resetCrop`.
- `CardBackgroundRenderer` is now stateful and owns one
  `TransformationController` shared by all five InteractiveViewer sites
  (duotone, photo band, split-left/right, full-bleed gradient): initialized from
  stored matrix, synced in `didUpdateWidget` when not interacting (undo/reset/
  external changes), saved on `onInteractionEnd`. Fixed-position legacy modes
  without a viewer ignore the transform (unchanged behavior).
- Panel: "Reset crop" button (visible with an image, disabled when already
  identity) wired to `resetCrop`.
- Tests: VM crop set/undo/reset round-trip.
- Verified: build_runner regen (state), `flutter analyze` clean; VM + render
  matrix + surface + detailed canvas suites green.

### Next-batch 7 — Theme literal sweep (rolling, landed as its own commit)
- `Colors.white70` → `CardTheme.ink60` and `Colors.white54` → `CardTheme.ink38`
  across startingXI, playerSpotlight, tableStandings, breakingNews,
  injuryReport, freeform, matchPreview and transferNews canvases (22 literals);
  each file's material import now hides `CardTheme` and imports
  `config/theme/card_theme.dart`. Pure `Colors.white` primary text intentionally
  kept (token `ink` is near-identical; alpha variants were the debt).
- Verified: `flutter analyze` clean; render matrix + renderers + absorption green.
- Final gates for the whole next-batch branch: `dart format` 0 changed,
  `flutter analyze` clean, full `flutter test` green (1242 tests).
  CHANGELOG Unreleased entry extended with the FitText/panel/crop follow-up.

## Residual batch (R0–R3) — closing the v1.17.0 plan's literal criteria

Owner decisions (2026-12-08): shipped deviations accepted as final;
double-tap arbitrated contextually by hit target; absorption fallback
stays `breakingNews`.

### R0 — Deviations formally accepted
- `isWide` layout branches in renderers stay (already the shipped design;
  the plan's "zero isWide" criterion is retired, not met). `freeform`
  continues to ignore density. `AutoSizeText` remains intentionally at the
  scoreboard hero and in `EditableCanvasText`'s autoSize branch.
- FitText stays height-less with no extra-lines strategy; overflow control
  remains density + per-canvas wide padding + the all-ratio matrix.
- Scrim stays the luminance floor (`max(userStep, AutoScrim.requiredStep)`)
  over preset + legacy paths; no text-side-anchored gradient. Contrast
  badge stays editor-only on the canvas overlay.
- Shipped in v1.17.0 (`387dc5d`…`dba793f`); this residual batch lands on
  `main` post-v1.18.2.

### R1 — Absorption unification
- `CardTemplate.absorb(raw)` is now the single parse boundary: surviving
  intent or enum name, else the 16 legacy names in **both** spellings
  (26 map entries), else `breakingNews` (never throws). `fromIntent` /
  `fromLegacy` are thin back-compat wrappers; `isKnownIntent` accepts
  either spelling. Shipped mappings preserved exactly — the draft plan's
  sample map was wrong (milestone→onThisDay not playerSpotlight,
  profileQA→headlineQuote, kitReveal→transferNews; injuryReport is a
  survivor) and was not used.
- Tests: `test/unit/card_template_absorption_test.dart` (16×2 spellings,
  survivors, unknown/null/blank → breakingNews).

### R2 — Deck feedback completion
- Advisory char counters: no `maxLength` hard cap in Studio Deck fields;
  counter shows `n/maxChars` (registry budget, 120 fallback) and turns
  error-coloured over budget, so AI-filled overlong values stay visible
  instead of truncating on first edit. List subfield rows keep their caps.
- Shorten-to-fit now passes a budget instruction ("at most N characters
  including spaces…") through the existing `rewriteField(instruction:)`
  chain; plain AI Polish passes none (unchanged behaviour).
- Batch action: "Shorten trimmed fields (n)" in the deck header area runs
  the single-field path per trimmed field in registry order (locked
  skipped), each landing as its own undo step.
- Coverage subtitle is tappable: toggles an amber highlight wash on blank
  fields (`deck-highlight-<key>`). Canvas-overlay dot remains descoped —
  the deck TRIMMED chip is the badge, and an in-canvas mark risks export
  leakage.
- Tests: VM fake-repo scope/instruction/lock-skip tests; deck widget tests
  for counter (61/60 stays intact, updates on edit), header-tap highlight,
  batch-button presence.

### R3 — Focal point + contextual double-tap
- `focalPoint` (normalized 0..1) in state + `CardConfigSnapshot` (all three
  lists), `setFocalPoint` (clamped, snapshot-saving, exits picking),
  `clearFocalPoint`, ephemeral `isPickingFocalPoint`. `resetCrop` clears
  crop **and** focal (and picking). `focalAlignment` converts to
  `Alignment` (-1..1); null = centre = previous rendering (goldens unmoved).
- Renderer: `_photoImage` and the legacy-position image now use
  `alignment: state.focalAlignment` — uniform across duotone, band
  (inside its clip) and legacy position modes, including modes that ignore
  `cropMatrix`. Chosen over recentering the crop matrix on switches.
- Picking: "Set focal point" toggle in the background panel arms picking;
  `FocalPickOverlay` (editor-only `CardStage.overlay`, outside the export
  boundary) captures the next canvas tap, reports normalized coordinates,
  and offers cancel. Picking never sticks: pick/cancel/reset/undo clear it.
- Double-tap arbitration is contextual by hit target: text sits above the
  background in the screen stack, so double-tap on text keeps inline
  editing; double-tap elsewhere on the photo calls `resetCrop`. Proven by
  gesture-arena widget tests in both directions.
- Descoped: automatic photo placement opposite a text zone (depended on the
  rejected Batch-3 zone table); manual focal covers the intent.
- Tests: VM focal clamp/pick/undo/reset round-trips; overlay tap-math +
  cancel-not-a-pick; arena tests (photo resets, text edits).
