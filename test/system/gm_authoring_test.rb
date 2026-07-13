require "application_system_test_case"

class GmAuthoringTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper

  class PassthroughStrategy
    def authenticate!(_controller)
      true
    end
  end

  class FakeGenerator
    def generate(_spec)
      payload = GmAuthoringTest.canned_payload
      payload["stories"].each { |story| yield story if block_given? }
      payload
    end
  end

  def self.canned_payload
    {
      "attention_bar" => nil,
      "edition_type" => "Morning Edition",
      "price" => "One Penny",
      "city" => "Flint",
      "stories" => [
        { "story_type" => "major", "position" => 1, "headline" => "Peace With Danor Announced",
          "body" => Array.new(380) { |i| "word#{i}" }.join(" "), "supertitle" => nil, "subtitle" => nil,
          "author" => "B. Pryce", "quote" => nil, "quote_origin" => nil, "summary_ticker" => nil },
        { "story_type" => "secondary", "position" => 2, "headline" => "Dockers March On Parity",
          "body" => Array.new(100) { |i| "w#{i}" }.join(" "), "supertitle" => nil, "subtitle" => nil,
          "author" => "Hettie Crow", "quote" => nil, "quote_origin" => nil, "summary_ticker" => nil }
      ],
      "comments" => [
        { "character" => "Barb", "emoji" => "🍺", "body" => "Believe it when I see it." },
        { "character" => "Marta Sholt", "emoji" => "🏭", "body" => "Peace does not feed us." },
        { "character" => "Thames Grimsley", "emoji" => "⚓", "body" => "The movement watches." },
        { "character" => "Pell", "emoji" => "🐟", "body" => "Heard it from a man who was right there." }
      ]
    }
  end

  setup do
    GmAuthentication.strategy = PassthroughStrategy.new
    EditionGenerationJob.generator_factory = -> { FakeGenerator.new }
  end

  teardown do
    GmAuthentication.strategy = nil
    EditionGenerationJob.generator_factory = -> { EditionGenerator.new }
  end

  test "GM generates, reviews, and publishes an edition through the wizard" do
    visit new_gm_edition_path

    select "Pryce of Progress", from: "Newspaper"
    fill_in "Year", with: 500
    select "Autumn", from: "Season"
    fill_in "Day", with: 43
    fill_in "Volume", with: 9
    fill_in "Issue number", with: 900

    click_on "Next: stories"

    find("select[name='edition_spec[stories][][story_type]']").select "major"
    find("textarea[name='edition_spec[stories][][prompt]']").set("The peace summit and its consequences")

    click_on "Generate edition"
    assert_current_path(%r{/gm/editions/\d+}, wait: 5)

    perform_enqueued_jobs
    visit current_path

    assert_text "Draft ready for review"
    assert_text(/peace with danor announced/i)
    assert_text(/readers respond \(preview\)/i)

    click_on "Publish edition"

    assert_current_path(%r{/newspapers/\d+/editions/\d+}, wait: 5)
    assert_text(/peace with danor announced/i)
    assert_text(/readers respond/i)
  end
end
