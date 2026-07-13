require "test_helper"

class EditionGeneratorTest < ActiveSupport::TestCase
  class FakeClient
    attr_reader :last_request

    def initialize(payload:, stories_to_yield: [])
      @payload = payload
      @stories_to_yield = stories_to_yield
    end

    def generate(request)
      @last_request = request
      @stories_to_yield.each { |story| yield story if block_given? }
      @payload
    end
  end

  def payload
    {
      "attention_bar" => nil, "edition_type" => "Morning Edition", "price" => "One Penny", "city" => "Flint",
      "stories" => [
        { "story_type" => "major", "position" => 1, "headline" => "Fire at Parity Lake", "body" => "Prose." }
      ],
      "comments" => [ { "character" => "Barb", "emoji" => "🍺", "body" => "Hm." } ]
    }
  end

  def spec_for(newspaper, stories: nil)
    EditionSpec.new(
      newspaper_id: newspaper.id, year: 500, season: "autumn", day: 43,
      volume: 142, issue_number: 11_400,
      stories: stories || [ { story_type: "major", prompt: "The factory fire" } ]
    )
  end

  def tribune
    @tribune ||= Newspaper.create!(name: "Flint Tribune")
  end

  test "request carries voice, setting, and reference in stable order with a cache breakpoint last" do
    client = FakeClient.new(payload: payload)
    EditionGenerator.new(client: client).generate(spec_for(tribune))

    system_blocks = client.last_request.fetch(:system_)
    assert_equal 3, system_blocks.size
    assert_match(/Flint Tribune — Publication Voice/, system_blocks[0][:text])
    assert_match(/Setting & Style Brief/, system_blocks[1][:text])
    assert_match(/Reserved Terms/, system_blocks[2][:text])
    assert_equal({ type: "ephemeral" }, system_blocks[2][:cache_control])
    assert_nil system_blocks[0][:cache_control]
  end

  test "request constrains output to the edition schema" do
    client = FakeClient.new(payload: payload)
    EditionGenerator.new(client: client).generate(spec_for(tribune))

    format = client.last_request.dig(:output_config, :format)
    assert_equal "json_schema", format[:type]
    assert_equal EditionGenerator::EDITION_SCHEMA, format[:schema]
  end

  test "user prompt names the effective phase and the date" do
    client = FakeClient.new(payload: payload)
    EditionGenerator.new(client: client).generate(spec_for(tribune))

    prompt = client.last_request.fetch(:messages).first.fetch(:content)
    assert_match(/phase 3/, prompt)
    assert_match(/43rd of Autumn, 500/, prompt)
  end

  test "a promptless story slot carries the invent instruction" do
    stories = [ { story_type: "major", prompt: "The fire" }, { story_type: "advertisement", prompt: "" } ]
    client = FakeClient.new(payload: payload)
    EditionGenerator.new(client: client).generate(spec_for(tribune, stories: stories))

    prompt = client.last_request.fetch(:messages).first.fetch(:content)
    assert_match(/no prompt given: invent a setting-appropriate advertisement/, prompt)
  end

  test "digest includes up to three recent published editions of the same newspaper" do
    3.times do |i|
      edition = tribune.editions.create!(year: 500, season: :summer, day: 60 + i, volume: 142, issue_number: 11_300 + i, published: true)
      edition.stories.create!(story_type: :major, position: 1, headline: "Old Headline #{i}", body: "x")
    end
    tribune.editions.create!(year: 500, season: :summer, day: 70, volume: 142, issue_number: 11_390, published: false)

    client = FakeClient.new(payload: payload)
    EditionGenerator.new(client: client).generate(spec_for(tribune))

    prompt = client.last_request.fetch(:messages).first.fetch(:content)
    assert_match(/most recent editions/, prompt)
    assert_match(/Old Headline 2/, prompt)
  end

  test "no digest section when the newspaper has no published editions" do
    client = FakeClient.new(payload: payload)
    EditionGenerator.new(client: client).generate(spec_for(tribune))

    prompt = client.last_request.fetch(:messages).first.fetch(:content)
    assert_no_match(/most recent editions/, prompt)
  end

  test "per-story yields pass through to the caller" do
    yielded = []
    client = FakeClient.new(payload: payload, stories_to_yield: payload["stories"])
    EditionGenerator.new(client: client).generate(spec_for(tribune)) { |story| yielded << story }

    assert_equal [ "Fire at Parity Lake" ], yielded.map { |s| s["headline"] }
  end

  test "a payload without stories raises InvalidResponse" do
    client = FakeClient.new(payload: payload.merge("stories" => []))
    assert_raises(EditionGenerator::InvalidResponse) do
      EditionGenerator.new(client: client).generate(spec_for(tribune))
    end
  end

  test "a payload without comments raises InvalidResponse" do
    client = FakeClient.new(payload: payload.merge("comments" => []))
    assert_raises(EditionGenerator::InvalidResponse) do
      EditionGenerator.new(client: client).generate(spec_for(tribune))
    end
  end
end
