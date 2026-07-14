require "test_helper"

class EditionSpecTest < ActiveSupport::TestCase
  def valid_stories
    [
      { story_type: "major", prompt: "The Cauldron Hill disaster" },
      { story_type: "secondary", prompt: "Guild vote" },
      { story_type: "tertiary", prompt: "Weather" },
      { story_type: "advertisement", prompt: "" }
    ]
  end

  def valid_attributes
    {
      newspaper_id: newspapers(:one).id,
      year: 500, season: "autumn", day: 43, volume: 2, issue_number: 99,
      stories: valid_stories
    }
  end

  test "valid with the fixed front-page composition" do
    assert_predicate EditionSpec.new(valid_attributes), :valid?
  end

  test "valid with three ads (within cap) and zero ads" do
    ads = valid_stories.first(3) + Array.new(3) { { story_type: "advertisement", prompt: "" } }
    assert_predicate EditionSpec.new(valid_attributes.merge(stories: ads)), :valid?

    no_ads = valid_stories.first(3)
    assert_predicate EditionSpec.new(valid_attributes.merge(stories: no_ads)), :valid?
  end

  test "invalid with two major stories, error names the type" do
    two_majors = valid_stories + [ { story_type: "major", prompt: "Second lead" } ]
    spec = EditionSpec.new(valid_attributes.merge(stories: two_majors))
    assert_not spec.valid?
    assert_match(/major/, spec.errors[:stories].join)
  end

  test "invalid when a required article slot is missing" do
    without_secondary = valid_stories.reject { |s| s[:story_type] == "secondary" }
    spec = EditionSpec.new(valid_attributes.merge(stories: without_secondary))
    assert_not spec.valid?
    assert_match(/secondary/, spec.errors[:stories].join)
  end

  test "invalid with six advertisements, valid with five" do
    six_ads = valid_stories.first(3) + Array.new(6) { { story_type: "advertisement", prompt: "" } }
    assert_not EditionSpec.new(valid_attributes.merge(stories: six_ads)).valid?

    five_ads = valid_stories.first(3) + Array.new(5) { { story_type: "advertisement", prompt: "" } }
    assert_predicate EditionSpec.new(valid_attributes.merge(stories: five_ads)), :valid?
  end

  test "invalid with unknown story type" do
    spec = EditionSpec.new(valid_attributes.merge(stories: [ { story_type: "editorial", prompt: "x" } ]))
    assert_not spec.valid?
    assert_match(/unknown story type/, spec.errors[:stories].join)
  end

  test "blank story rows from the wizard are dropped" do
    spec = EditionSpec.new(valid_attributes.merge(stories: valid_stories + [ { story_type: "", prompt: "" } ]))
    assert_equal 4, spec.stories.size
  end

  test "derives the phase from the date" do
    assert_equal 3, EditionSpec.new(valid_attributes).effective_phase
  end

  test "phase override wins over the derived phase" do
    spec = EditionSpec.new(valid_attributes.merge(year: 501, season: "spring", day: 11, phase_override: 3))
    assert_equal 4, spec.derived_phase
    assert_equal 3, spec.effective_phase
  end

  test "survives a JSON round trip" do
    spec = EditionSpec.new(valid_attributes)
    restored = EditionSpec.from_h(JSON.parse(spec.to_h.to_json))

    assert_equal spec.year, restored.year
    assert_equal spec.stories.map(&:story_type), restored.stories.map(&:story_type)
    assert_equal spec.stories.map(&:prompt), restored.stories.map(&:prompt)
    assert_predicate restored, :valid?
  end
end
