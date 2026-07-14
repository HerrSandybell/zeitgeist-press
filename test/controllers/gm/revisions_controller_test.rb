require "test_helper"

module Gm
  class RevisionsControllerTest < ActionDispatch::IntegrationTest
    setup do
      @saved_env = ENV.slice("GM_USERNAME", "GM_PASSWORD")
      ENV["GM_USERNAME"] = "gm"
      ENV["GM_PASSWORD"] = "opensesame"
      @draft = editions(:draft)
    end

    teardown do
      %w[GM_USERNAME GM_PASSWORD].each do |key|
        @saved_env.key?(key) ? ENV[key] = @saved_env[key] : ENV.delete(key)
      end
    end

    def auth
      { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("gm", "opensesame") }
    end

    test "requires auth" do
      post gm_edition_revisions_path(@draft), params: { chat_message: { body: "x" } }
      assert_response :unauthorized
    end

    test "a revision request stores the GM message and enqueues the job" do
      assert_enqueued_with(job: RevisionJob) do
        assert_difference "ChatMessage.count", 1 do
          post gm_edition_revisions_path(@draft),
            params: { chat_message: { body: "Tighten the main headline" } }, headers: auth
        end
      end

      message = @draft.chat_messages.last
      assert_equal "gm", message.role
      assert_redirected_to gm_edition_path(@draft)
    end

    test "published editions reject revision requests" do
      published = editions(:one)

      assert_no_enqueued_jobs do
        assert_no_difference "ChatMessage.count" do
          post gm_edition_revisions_path(published),
            params: { chat_message: { body: "Change it" } }, headers: auth
        end
      end
    end

    test "blank requests are rejected" do
      assert_no_enqueued_jobs do
        assert_no_difference "ChatMessage.count" do
          post gm_edition_revisions_path(@draft),
            params: { chat_message: { body: "   " } }, headers: auth
        end
      end
    end
  end
end
