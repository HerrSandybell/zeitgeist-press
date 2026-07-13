require "test_helper"

class EditionSpecTest < ActiveSupport::TestCase
  def valid_attributes
    {
      newspaper_id: newspapers(:one).id,
      year: 500, season: "autumn", day: 43, volume: 2, issue_number: 99,
      stories: [
        { story_type: "major", prompt: "The Cauldron Hill disaster" },
        { story_type: "advertisement", prompt: "" }
      ]
    }
  end

  test "valid with metadata and typed stories" do
    assert_predicate EditionSpec.new(valid_attributes), :valid?
  end

  test "invalid without stories" do
    spec = EditionSpec.new(valid_attributes.merge(stories: []))
    assert_not spec.valid?
    assert_match(/at least one story/, spec.errors[:stories].join)
  end

  test "invalid with unknown story type" do
    spec = EditionSpec.new(valid_attributes.merge(stories: [ { story_type: "editorial", prompt: "x" } ]))
    assert_not spec.valid?
    assert_match(/unknown story type/, spec.errors[:stories].join)
  end

  test "blank story rows from the wizard are dropped" do
    spec = EditionSpec.new(valid_attributes.merge(stories: valid_attributes[:stories] + [ { story_type: "", prompt: "" } ]))
    assert_equal 2, spec.stories.size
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
