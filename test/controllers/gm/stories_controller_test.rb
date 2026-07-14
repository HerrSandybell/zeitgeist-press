require "test_helper"

module Gm
  class StoriesControllerTest < ActionDispatch::IntegrationTest
    setup do
      @saved_env = ENV.slice("GM_USERNAME", "GM_PASSWORD")
      ENV["GM_USERNAME"] = "gm"
      ENV["GM_PASSWORD"] = "opensesame"
    end

    teardown do
      %w[GM_USERNAME GM_PASSWORD].each do |key|
        @saved_env.key?(key) ? ENV[key] = @saved_env[key] : ENV.delete(key)
      end
    end

    test "renders the full-story cutout for a draft-edition story" do
      get full_gm_story_url(stories(:draft_story)), headers: auth

      assert_response :success
      assert_select "turbo-frame#story-overlay article.story-cutout"
    end

    test "the same draft story stays 404 on the public route" do
      get full_story_url(stories(:draft_story))
      assert_response :not_found
    end

    test "a published story still renders on the public route" do
      get full_story_url(stories(:one))
      assert_response :success
    end

    test "the gm route is challenged without credentials" do
      get full_gm_story_url(stories(:draft_story))
      assert_response :unauthorized
    end

    private

    def auth
      { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("gm", "opensesame") }
    end
  end
end
