require "test_helper"

class NewspaperTest < ActiveSupport::TestCase
  test "is invalid without name" do
    newspaper = Newspaper.new(name: nil)
    assert_not newspaper.valid?
    assert_includes newspaper.errors[:name], "can't be blank"
  end

  test "is valid with name" do
    assert_predicate newspapers(:one), :valid?
  end

  test "has many editions" do
    association = Newspaper.reflect_on_association(:editions)
    assert_equal :has_many, association.macro
  end

  test "slug parameterizes the name" do
    newspaper = Newspaper.new(name: "Pryce of Progress")
    assert_equal "pryce-of-progress", newspaper.slug
  end

  test "slug handles punctuation and ampersands" do
    newspaper = Newspaper.new(name: "The Times & Echo")
    assert_equal "the-times-echo", newspaper.slug
  end

  test "tagline is nil by default" do
    assert_nil Newspaper.new(name: "Test").tagline
  end

  test "print_location is nil by default" do
    assert_nil Newspaper.new(name: "Test").print_location
  end

  test "sync_from_voice_files! creates a paper per voice file without duplicating by slug" do
    Newspaper.destroy_all
    Newspaper.create!(name: "Pryce of Progress")

    assert_difference -> { Newspaper.count }, +1 do
      Newspaper.sync_from_voice_files!
    end

    slugs = Newspaper.all.map(&:slug)
    assert_includes slugs, "flint-tribune"
    assert_equal 1, slugs.count("pryce-of-progress")
  end

  test "synced names round-trip to their voice filename via parameterize" do
    Newspaper.destroy_all
    Newspaper.sync_from_voice_files!

    Newspaper::VOICE_ROOT.glob("*.md").each do |path|
      filename = path.basename(".md").to_s
      assert Newspaper.all.any? { |n| n.slug == filename },
        "expected a newspaper whose slug is #{filename}"
    end
  end

  test "sync_from_voice_files! is idempotent" do
    Newspaper.destroy_all
    Newspaper.sync_from_voice_files!

    assert_no_difference -> { Newspaper.count } do
      Newspaper.sync_from_voice_files!
    end
  end

  test "volume_for advances one per year from the founding year" do
    paper = Newspaper.new(name: "X", founding_year: 358)
    assert_equal 142, paper.volume_for(500)
    assert_equal 143, paper.volume_for(501)
  end

  test "volume_for falls back to 1 when no founding year is recorded" do
    assert_equal 1, Newspaper.new(name: "X").volume_for(500)
  end

  test "issue_number_for grows monotonically with the date" do
    paper = Newspaper.new(name: "X", founding_year: 499)
    early = paper.issue_number_for(500, "spring", 1)
    later_same_year = paper.issue_number_for(500, "winter", 80)
    next_year = paper.issue_number_for(501, "spring", 1)

    assert early < later_same_year
    assert later_same_year < next_year
  end

  test "issue_number_for keeps an old paper's numbers large" do
    flint = Newspaper.new(name: "Flint Tribune", founding_year: 358)
    assert_operator flint.issue_number_for(500, "spring", 10), :>, 11_000
  end
end
