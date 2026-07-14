require "test_helper"

module Gm
  class EditionsControllerTest < ActionDispatch::IntegrationTest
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

    def valid_stories
      [
        { story_type: "major", prompt: "The Cauldron Hill disaster" },
        { story_type: "secondary", prompt: "Guild vote" },
        { story_type: "tertiary", prompt: "Weather" }
      ]
    end

    def valid_params(overrides = {})
      { edition_spec: {
        newspaper_id: @newspaper.id, year: 500, season: "autumn", day: 43,
        stories: valid_stories
      }.merge(overrides) }
    end

    test "every action requires auth" do
      get gm_editions_path
      assert_response :unauthorized
      get new_gm_edition_path
      assert_response :unauthorized
      post gm_editions_path, params: valid_params
      assert_response :unauthorized
      get gm_edition_path(editions(:draft))
      assert_response :unauthorized
      post publish_gm_edition_path(editions(:draft))
      assert_response :unauthorized
    end

    test "create with a valid spec enqueues generation and creates a pending shell" do
      assert_enqueued_with(job: EditionGenerationJob) do
        assert_difference "Edition.count", 1 do
          post gm_editions_path, params: valid_params, headers: auth
        end
      end

      edition = Edition.order(:id).last
      assert_equal "pending", edition.generation_status
      assert_equal false, edition.published
      assert_redirected_to gm_edition_path(edition)

      spec = JSON.parse(edition.generation_spec)
      assert_equal "major", spec["stories"].first["story_type"]
    end

    test "create derives volume and issue number from the paper and date" do
      post gm_editions_path, params: valid_params(year: 500, season: "autumn", day: 43), headers: auth

      edition = Edition.order(:id).last
      assert_equal @newspaper.volume_for(500), edition.volume
      assert_equal @newspaper.issue_number_for(500, "autumn", 43), edition.issue_number
    end

    test "create ignores any volume or issue number a client tries to submit" do
      post gm_editions_path, params: valid_params(volume: 999, issue_number: 999), headers: auth

      edition = Edition.order(:id).last
      assert_not_equal 999, edition.volume
      assert_not_equal 999, edition.issue_number
    end

    test "create with an invalid spec re-renders and enqueues nothing" do
      assert_no_enqueued_jobs do
        assert_no_difference "Edition.count" do
          post gm_editions_path, params: valid_params(stories: []), headers: auth
        end
      end
      assert_response :unprocessable_entity
    end

    test "a masthead error re-renders with step 1 active" do
      post gm_editions_path, params: valid_params(year: ""), headers: auth

      assert_response :unprocessable_entity
      assert_select ".gm-wizard[data-wizard-initial-step-value='0']"
    end

    test "a composition error with valid masthead re-renders with step 2 active" do
      two_majors = valid_stories + [ { story_type: "major", prompt: "Second lead" } ]
      post gm_editions_path, params: valid_params(stories: two_majors), headers: auth

      assert_response :unprocessable_entity
      assert_select ".gm-wizard[data-wizard-initial-step-value='1']"
    end

    test "errors on both steps land on step 1" do
      post gm_editions_path, params: valid_params(year: "", stories: []), headers: auth

      assert_response :unprocessable_entity
      assert_select ".gm-wizard[data-wizard-initial-step-value='0']"
    end

    test "a masthead error preserves the submitted story prompts and ad rows" do
      stories = valid_stories + [
        { story_type: "advertisement", prompt: "Buy Dr. Pell's Tonic" }
      ]
      post gm_editions_path, params: valid_params(year: "", stories: stories), headers: auth

      assert_response :unprocessable_entity
      assert_select "textarea", text: "The Cauldron Hill disaster"
      assert_select "textarea", text: "Buy Dr. Pell's Tonic"
      assert_select "[data-wizard-target='adRows'] [data-ad-row]", count: 1
    end

    test "phase override is carried into the stored spec" do
      post gm_editions_path, params: valid_params(year: 501, season: "spring", day: 11, phase_override: 3), headers: auth

      spec = JSON.parse(Edition.order(:id).last.generation_spec)
      assert_equal 3, spec["phase_override"]
    end

    test "derived_phase returns the timeline phase" do
      get derived_phase_gm_editions_path(year: 500, season: "autumn", day: 43), headers: auth
      assert_response :success
      assert_equal 3, JSON.parse(response.body)["phase"]
    end

    test "derived_phase reports out-of-range dates" do
      get derived_phase_gm_editions_path(year: 499, season: "spring", day: 1), headers: auth
      assert_response :unprocessable_entity
    end

    test "publish rejects a draft with blocking violations server-side" do
      draft = editions(:draft)
      draft.stories.create!(story_type: :major, position: 1, headline: "The Iron Giant",
        body: Array.new(380) { "word" }.join(" ") + " they call it Borne now")

      post publish_gm_edition_path(draft), headers: auth

      assert_redirected_to gm_edition_path(draft)
      assert_not draft.reload.published
    end

    test "publish succeeds on a clean draft and the edition goes public" do
      draft = editions(:draft)
      draft.stories.create!(story_type: :major, position: 1, headline: "Peace with Danor",
        body: Array.new(380) { |i| "word#{i}" }.join(" "))
      4.times do |i|
        character = Character.create!(name: [ "Barb", "Marta Sholt", "Pell", "Oswin Crabbe" ][i], emoji: "🍺")
        draft.comments.create!(character: character, body: "Comment #{i}.")
      end

      post publish_gm_edition_path(draft), headers: auth

      assert draft.reload.published
      assert_redirected_to newspaper_edition_path(draft.newspaper, draft)

      get newspaper_edition_path(draft.newspaper, draft)
      assert_response :success
    end

    test "publish rejects an empty draft" do
      post publish_gm_edition_path(editions(:draft)), headers: auth
      assert_not editions(:draft).reload.published
    end

    test "retry on a failed draft re-enqueues generation" do
      draft = editions(:draft)
      spec = { newspaper_id: @newspaper.id, year: 500, season: "autumn", day: 43,
               volume: 3, issue_number: 101,
               stories: [ { story_type: "major", prompt: "x" } ] }
      draft.update!(generation_status: "failed", generation_error: "boom",
                    generation_spec: EditionSpec.new(spec).to_h.to_json)

      assert_enqueued_with(job: EditionGenerationJob) do
        post retry_generation_gm_edition_path(draft), headers: auth
      end
      assert_equal "pending", draft.reload.generation_status
    end

    test "gm draft page renders for an unpublished edition" do
      get gm_edition_path(editions(:draft)), headers: auth
      assert_response :success
    end

    test "the workbench shows a generation-inputs section when a spec was recorded" do
      post gm_editions_path, params: valid_params, headers: auth
      edition = Edition.order(:id).last

      get gm_edition_path(edition), headers: auth
      assert_select "details.gm-inputs summary", text: /Generation inputs/
      assert_select ".gm-inputs__stories li", count: 3
    end

    test "the workbench omits the inputs section for an edition with no recorded spec" do
      get gm_edition_path(editions(:draft)), headers: auth
      assert_select "details.gm-inputs", count: 0
    end

    test "gm draft preview links overflow stories to the gm full-story route and hosts the overlay" do
      get gm_edition_path(editions(:draft_with_story)), headers: auth

      assert_response :success
      assert_select "a.story-continued-link[href=?]", full_gm_story_path(stories(:draft_story))
      assert_select ".overlay-frame turbo-frame#story-overlay"
    end

    test "new embeds a prefill suggestion from the paper's latest edition by recency" do
      paper = Newspaper.create!(name: "Test Ledger")
      paper.editions.create!(year: 500, season: "autumn", day: 10, volume: 4, issue_number: 20, published: true)
      paper.editions.create!(year: 501, season: "spring", day: 5, volume: 4, issue_number: 21, published: false)

      get new_gm_edition_path, headers: auth
      entry = suggestions_json[paper.id.to_s]

      assert_equal 501, entry["year"]
      assert_equal "spring", entry["season"]
      assert_equal 5, entry["day"]
      assert_match(/No\. 21/, entry["label"])
      assert_equal false, entry["published"]
    end

    test "a paper with no editions has no suggestion entry" do
      paper = Newspaper.create!(name: "Empty Times")
      get new_gm_edition_path, headers: auth
      assert_nil suggestions_json[paper.id.to_s]
    end

    test "new sets prefill-on-connect true, a failed create sets it false" do
      get new_gm_edition_path, headers: auth
      assert_select ".gm-wizard[data-wizard-prefill-on-connect-value='true']"

      post gm_editions_path, params: valid_params(year: ""), headers: auth
      assert_select ".gm-wizard[data-wizard-prefill-on-connect-value='false']"
    end

    private

    def suggestions_json
      JSON.parse(css_select(".gm-wizard").first["data-wizard-suggestions-value"])
    end
  end
end
