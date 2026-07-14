require "test_helper"

class EditionLinterTest < ActiveSupport::TestCase
  # --- reserved terms -------------------------------------------------

  test "Borne in a story body is a blocking violation at phase 3" do
    edition = build_edition(major_body: words(370) + " the iron giant men now call Borne strode east")
    violations = lint(edition, phase: 3)

    violation = violations.find { |v| v.rule == :reserved_term }
    assert violation, "expected a reserved_term violation"
    assert_equal :blocking, violation.severity
    assert_match(/Borne/, violation.message)
  end

  test "Borne is permitted at phase 5" do
    edition = build_edition(major_body: words(370) + " the iron giant men now call Borne strode east")
    assert_empty lint(edition, phase: 5).select { |v| v.rule == :reserved_term }
  end

  test "reserved-term matching is case-insensitive by default" do
    edition = build_edition(major_body: words(375) + " whispers of the OBSCURATI's hand")
    assert lint(edition, phase: 5).any? { |v| v.rule == :reserved_term && v.severity == :blocking }
    assert_empty lint(edition, phase: 6).select { |v| v.rule == :reserved_term }
  end

  test "lowercase borne as ordinary English does not match" do
    edition = build_edition(major_body: words(376) + " debris wind-borne across the quay")
    assert_empty lint(edition, phase: 1).select { |v| v.rule == :reserved_term }
  end

  test "reserved terms are scanned in comments and the attention bar" do
    edition = build_edition(attention_bar: "NICODEMUS SPEAKS")
    assert lint(edition, phase: 3).any? { |v| v.rule == :reserved_term }

    edition = build_edition
    edition.comments.first.body = "They say Nicodemus walks among us."
    assert lint(edition, phase: 3).any? { |v| v.rule == :reserved_term }
  end

  test "warning-severity terms warn instead of blocking" do
    edition = build_edition(major_body: words(373) + " Kasvarina was an eladrin matriarch of old")
    violation = lint(edition, phase: 3).find { |v| v.rule == :reserved_term }
    assert violation
    assert_equal :warning, violation.severity
  end

  # --- word budgets ---------------------------------------------------

  test "story bodies inside their budget bands pass" do
    assert_empty lint(build_edition, phase: 3).select { |v| v.rule == :word_budget }
  end

  test "a major story far under budget warns" do
    edition = build_edition(major_body: words(250))
    violation = lint(edition, phase: 3).find { |v| v.rule == :word_budget }
    assert violation
    assert_equal :warning, violation.severity
  end

  test "word budget tolerance boundary is min times 0.8" do
    assert_empty lint(build_edition(major_body: words(280)), phase: 3).select { |v| v.rule == :word_budget }
    assert lint(build_edition(major_body: words(279)), phase: 3).any? { |v| v.rule == :word_budget }
  end

  test "advertisements carry no word budget" do
    edition = build_edition
    edition.stories.build(story_type: :advertisement, position: 4, headline: "DR. WOLCOTT'S TONIC", body: words(12))
    assert_empty lint(edition, phase: 3).select { |v| v.rule == :word_budget }
  end

  # --- roster rules ---------------------------------------------------

  test "fewer than four comments warns" do
    edition = build_edition(comments: roster_comments.first(3))
    assert lint(edition, phase: 3).any? { |v| v.rule == :comment_count }
  end

  test "more than six comments warns" do
    extras = [ [ "Donat Fisk", "⚙️" ], [ "Elspeth Vane", "🧤" ], [ "Pell", "🐟" ] ].map { |n, e| [ n, e, "Hm." ] }
    edition = build_edition(comments: roster_comments + extras)
    assert lint(edition, phase: 3).any? { |v| v.rule == :comment_count }
  end

  test "a comment over 280 characters warns" do
    long = [ [ "Barb", "🍺", "a" * 281 ] ]
    edition = build_edition(comments: roster_comments.first(3) + long)
    assert lint(edition, phase: 3).any? { |v| v.rule == :comment_length }
  end

  test "no street-level voice warns" do
    posh = [ [ "Thames Grimsley", "⚓", "The movement stands." ],
             [ "Morgan Cippiano", "🌹", "Civic order, gentlemen." ],
             [ "Elspeth Vane", "🧤", "Quite." ],
             [ "Kvarti Gorbatiy", "🪨", "Paid opinion: bad." ] ]
    edition = build_edition(comments: posh)
    assert lint(edition, phase: 3).any? { |v| v.rule == :street_level }
  end

  test "a character outside the roster warns by name" do
    stranger = [ [ "Lord Whimsy", "🎩", "How droll." ] ]
    edition = build_edition(comments: roster_comments.first(4) + stranger)
    violation = lint(edition, phase: 3).find { |v| v.rule == :roster }
    assert violation
    assert_match(/Lord Whimsy/, violation.message)
  end

  # --- structure ------------------------------------------------------

  test "an edition without a major story warns" do
    edition = build_edition(include_major: false)
    assert lint(edition, phase: 3).any? { |v| v.rule == :structure }
  end

  test "a clean edition produces no violations" do
    assert_empty lint(build_edition, phase: 3)
  end

  # --- severity aggregation --------------------------------------------

  test "publishable? is false with blocking violations, true with only warnings" do
    blocked = build_edition(major_body: words(370) + " Borne walks")
    assert_not EditionLinter.new(blocked, phase: 3).publishable?

    warned = build_edition(major_body: words(250))
    assert EditionLinter.new(warned, phase: 3).publishable?

    clean = build_edition
    assert EditionLinter.new(clean, phase: 3).publishable?
  end

  private

  def lint(edition, phase:)
    EditionLinter.new(edition, phase: phase).violations
  end

  def words(count)
    Array.new(count) { |i| "word#{i}" }.join(" ")
  end

  def roster_comments
    [
      [ "Barb", "🍺", "Papers say a lot of things." ],
      [ "Marta Sholt", "🏭", "They never write about us till someone dies." ],
      [ "Thames Grimsley", "⚓", "Our people deserve better, brothers." ],
      [ "Rock Rackus", "🎸", "New song about this drops at the Thinking Man's." ]
    ]
  end

  def build_edition(major_body: words(380), attention_bar: nil, comments: roster_comments, include_major: true)
    edition = Edition.new(
      newspaper: Newspaper.new(name: "Flint Tribune"),
      year: 500, season: :autumn, day: 43, volume: 142, issue_number: 11_400,
      attention_bar: attention_bar
    )

    if include_major
      edition.stories.build(story_type: :major, position: 1, headline: "Assassins Strike at the Crown", body: major_body)
    end
    edition.stories.build(story_type: :secondary, position: 2, headline: "Dockers Clash", body: words(100))
    edition.stories.build(story_type: :tertiary, position: 3, headline: "Strange Airs", body: words(190))

    comments.each do |name, emoji, body|
      comment = edition.comments.build(body: body)
      comment.character = Character.new(name: name, emoji: emoji)
    end

    edition
  end
end
