require "test_helper"

module Gm
  class ImportsControllerTest < ActionDispatch::IntegrationTest
    setup do
      @saved_env = ENV.slice("GM_USERNAME", "GM_PASSWORD")
      ENV["GM_USERNAME"] = "gm"
      ENV["GM_PASSWORD"] = "opensesame"
      @newspaper = newspapers(:one)
    end

    teardown do
      %w[GM_USERNAME GM_PASSWORD].each do |key|
        @saved_env.key?(key) ? ENV[key] = @saved_env[key] : ENV.delete(key)
      end
    end

    def auth
      { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("gm", "opensesame") }
    end

    def desktop_payload(story_body: Array.new(380) { |i| "word#{i}" }.join(" "))
      {
        edition: {
          year: 500, season: "summer", day: 68, volume: 142, issue_number: 11_347,
          attention_bar: "PEACE TALKS ANNOUNCED",
          edition_type: "Morning Edition", price: "One Penny", city: "Flint",
          published: false,
          stories: [
            { story_type: "major", position: 1, supertitle: "Outrage at Bosum Strand",
              headline: "Assassins Strike at the Crown", subtitle: nil,
              author: "Kugel Schreiber", body: story_body,
              quote: nil, quote_origin: nil, summary_ticker: "His Majesty Unharmed" }
          ]
        },
        comments: [
          { character: "Barb", emoji: "🍺", body: "Papers say a lot of things." },
          { character: "Pell", emoji: "🐟", body: "I heard it first." }
        ]
      }.to_json
    end

    test "requires auth" do
      post gm_import_path, params: { import: { newspaper_id: @newspaper.id, payload: desktop_payload } }
      assert_response :unauthorized
    end

    test "a valid payload becomes an unpublished draft with mapped fields" do
      assert_difference "Edition.count", 1 do
        post gm_import_path, params: { import: { newspaper_id: @newspaper.id, payload: desktop_payload } }, headers: auth
      end

      edition = Edition.order(:id).last
      assert_redirected_to gm_edition_path(edition)
      assert_not edition.published
      assert_equal "Morning Edition", edition.edition_type
      assert_equal "One Penny", edition.price
      assert_equal "Flint", edition.city
      assert_equal "PEACE TALKS ANNOUNCED", edition.attention_bar
      assert_equal 1, edition.stories.count
      assert_equal 2, edition.comments.count
    end

    test "malformed JSON persists nothing and re-renders with an error" do
      assert_no_difference [ "Edition.count", "Story.count", "Comment.count" ] do
        post gm_import_path, params: { import: { newspaper_id: @newspaper.id, payload: "{not json" } }, headers: auth
      end
      assert_response :unprocessable_entity
      assert_match(/Import failed/, response.body)
    end

    test "a structurally invalid payload rolls the whole import back" do
      payload = { edition: { year: 500, season: "summer", day: 68 } }.to_json

      assert_no_difference "Edition.count" do
        post gm_import_path, params: { import: { newspaper_id: @newspaper.id, payload: payload } }, headers: auth
      end
      assert_response :unprocessable_entity
    end

    test "imports never bypass the lint: a reserved-term payload shows a blocking violation" do
      leaky = desktop_payload(story_body: Array.new(380) { "word" }.join(" ") + " the colossus is called Borne")

      post gm_import_path, params: { import: { newspaper_id: @newspaper.id, payload: leaky } }, headers: auth
      edition = Edition.order(:id).last

      get gm_edition_path(edition), headers: auth
      assert_match(/blocking/, response.body)
      assert_match(/Borne/, response.body)
    end
  end
end
