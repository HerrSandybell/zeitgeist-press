require "test_helper"

class StoryStreamScannerTest < ActiveSupport::TestCase
  FULL_JSON = {
    "attention_bar" => nil,
    "stories" => [
      { "story_type" => "major", "position" => 1, "headline" => "Assassins Strike", "body" => "He said \"stop\" — with a { brace } in prose." },
      { "story_type" => "secondary", "position" => 2, "headline" => "Dockers Clash", "body" => "Short piece." },
      { "story_type" => "advertisement", "position" => 3, "headline" => "TONIC", "body" => "Buy it." }
    ],
    "comments" => [ { "character" => "Barb", "emoji" => "🍺", "body" => "Hm." } ]
  }.to_json

  test "yields each story exactly once across arbitrary chunk boundaries" do
    scanner = StoryStreamScanner.new
    yielded = []

    FULL_JSON.chars.each_slice(7) do |chunk|
      scanner.feed(chunk.join) { |story| yielded << story }
    end

    assert_equal 3, yielded.size
    assert_equal [ "Assassins Strike", "Dockers Clash", "TONIC" ], yielded.map { |s| s["headline"] }
    assert_equal "major", yielded.first["story_type"]
  end

  test "braces and quotes inside strings do not break extraction" do
    scanner = StoryStreamScanner.new
    yielded = []
    scanner.feed(FULL_JSON) { |story| yielded << story }

    assert_includes yielded.first["body"], "{ brace }"
  end

  test "yields nothing before the stories array appears" do
    scanner = StoryStreamScanner.new
    yielded = []
    scanner.feed('{"attention_bar": "SOMETHING BIG", "edition') { |story| yielded << story }

    assert_empty yielded
  end

  test "objects after the stories array close are not yielded" do
    scanner = StoryStreamScanner.new
    yielded = []
    scanner.feed(FULL_JSON) { |story| yielded << story }
    scanner.feed("") { |story| yielded << story }

    assert_equal 3, yielded.size
  end
end
