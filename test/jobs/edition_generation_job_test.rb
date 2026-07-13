require "test_helper"

class EditionGenerationJobTest < ActiveJob::TestCase
  class FakeGenerator
    def initialize(payload: nil, fail_times: 0, error: EditionGenerator::InvalidResponse)
      @payload = payload
      @fail_times = fail_times
      @error = error
      @calls = 0
    end

    attr_reader :calls

    def generate(_spec)
      @calls += 1
      raise @error, "schema-invalid response" if @calls <= @fail_times

      @payload["stories"].each { |story| yield story if block_given? }
      @payload
    end
  end

  setup do
    @newspaper = Newspaper.create!(name: "Flint Tribune")
  end

  teardown do
    EditionGenerationJob.generator_factory = -> { EditionGenerator.new }
  end

  def payload
    {
      "attention_bar" => "PEACE DECLARED", "edition_type" => "Morning Edition",
      "price" => "One Penny", "city" => "Flint",
      "stories" => [
        { "story_type" => "major", "position" => 1, "headline" => "Peace with Danor", "body" => "Prose here." },
        { "story_type" => "secondary", "position" => 2, "headline" => "Dockers March", "body" => "More prose." }
      ],
      "comments" => [
        { "character" => "Constable Harrow", "emoji" => "🕵️", "body" => "Order will hold." },
        { "character" => "Barb", "emoji" => "🍺", "body" => "Believe it when I see it." }
      ]
    }
  end

  def create_shell
    spec = EditionSpec.new(
      newspaper_id: @newspaper.id, year: 500, season: "autumn", day: 43,
      volume: 142, issue_number: 11_400,
      stories: [ { story_type: "major", prompt: "Peace summit" } ]
    )
    Edition.create!(
      newspaper: @newspaper, year: spec.year, season: spec.season, day: spec.day,
      volume: spec.volume, issue_number: spec.issue_number,
      generation_status: "pending", generation_spec: spec.to_h.to_json
    )
  end

  test "happy path persists the full draft and marks it ready" do
    EditionGenerationJob.generator_factory = -> { FakeGenerator.new(payload: payload) }
    edition = create_shell

    EditionGenerationJob.perform_now(edition.id)
    edition.reload

    assert_equal "ready", edition.generation_status
    assert_equal false, edition.published
    assert_equal 2, edition.stories.count
    assert_equal 2, edition.comments.count
    assert_equal "PEACE DECLARED", edition.attention_bar
    assert_equal "Morning Edition", edition.edition_type
  end

  test "characters resolve to existing records or are created with their emoji" do
    EditionGenerationJob.generator_factory = -> { FakeGenerator.new(payload: payload) }
    edition = create_shell
    existing = characters(:harrow)

    assert_difference "Character.count", 1 do
      EditionGenerationJob.perform_now(edition.id)
    end

    assert_includes edition.reload.comments.map(&:character_id), existing.id
    barb = Character.find_by!(name: "Barb")
    assert_equal "🍺", barb.emoji
  end

  test "persistent schema failure leaves a failed draft with no partial rows" do
    fake = FakeGenerator.new(payload: payload, fail_times: 99)
    EditionGenerationJob.generator_factory = -> { fake }
    edition = create_shell

    EditionGenerationJob.perform_now(edition.id)
    edition.reload

    assert_equal "failed", edition.generation_status
    assert_match(/schema-invalid/, edition.generation_error)
    assert_equal 0, edition.stories.count
    assert_equal 0, edition.comments.count
    assert_equal 3, fake.calls, "expected initial attempt plus two retries"
  end

  test "a transient failure is retried and succeeds" do
    fake = FakeGenerator.new(payload: payload, fail_times: 1)
    EditionGenerationJob.generator_factory = -> { fake }
    edition = create_shell

    EditionGenerationJob.perform_now(edition.id)

    assert_equal "ready", edition.reload.generation_status
    assert_equal 2, fake.calls
  end

  test "API errors are handled like generation errors" do
    fake = FakeGenerator.new(payload: payload, fail_times: 99, error: AnthropicClient::Error)
    EditionGenerationJob.generator_factory = -> { fake }
    edition = create_shell

    EditionGenerationJob.perform_now(edition.id)

    assert_equal "failed", edition.reload.generation_status
  end
end
