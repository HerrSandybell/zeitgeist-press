require "test_helper"

module Gm
  class SettingsControllerTest < ActionDispatch::IntegrationTest
    setup do
      @saved_env = ENV.slice("GM_USERNAME", "GM_PASSWORD")
      ENV["GM_USERNAME"] = "gm"
      ENV["GM_PASSWORD"] = "opensesame"
      Setting.delete_all
    end

    teardown do
      %w[GM_USERNAME GM_PASSWORD].each do |key|
        @saved_env.key?(key) ? ENV[key] = @saved_env[key] : ENV.delete(key)
      end
    end

    test "unauthenticated request gets 401" do
      get gm_settings_path
      assert_response :unauthorized
    end

    test "wrong credentials are rejected" do
      get gm_settings_path, headers: basic_auth("gm", "wrong")
      assert_response :unauthorized
    end

    test "authenticated request succeeds" do
      get gm_settings_path, headers: basic_auth("gm", "opensesame")
      assert_response :success
    end

    test "fails closed when no credentials are configured" do
      ENV.delete("GM_USERNAME")
      ENV.delete("GM_PASSWORD")
      get gm_settings_path, headers: basic_auth("gm", "opensesame")
      assert_response :unauthorized
    end

    test "updating the key persists it and never renders the plaintext back" do
      patch gm_settings_path,
        params: { setting: { anthropic_api_key: "sk-ant-mykey-9876" } },
        headers: basic_auth("gm", "opensesame")

      assert_redirected_to gm_settings_path
      assert_equal "sk-ant-mykey-9876", Setting.instance.anthropic_api_key

      follow_redirect!(headers: basic_auth("gm", "opensesame"))
      assert_no_match(/sk-ant-mykey-9876/, response.body)
      assert_match(/ends in/, response.body)
    end

    test "blank submission without the clear flag keeps the key and shows an error" do
      Setting.instance.update!(anthropic_api_key: "sk-keep")

      patch gm_settings_path,
        params: { setting: { anthropic_api_key: "", clear_api_key: "0" } },
        headers: basic_auth("gm", "opensesame")

      assert_response :unprocessable_entity
      assert_equal "sk-keep", Setting.instance.anthropic_api_key
    end

    test "explicit clear removes the key" do
      Setting.instance.update!(anthropic_api_key: "sk-old")

      patch gm_settings_path,
        params: { setting: { anthropic_api_key: "", clear_api_key: "1" } },
        headers: basic_auth("gm", "opensesame")

      assert_redirected_to gm_settings_path
      assert_not Setting.instance.api_key_configured?
    end

    test "api key parameter is covered by log filtering" do
      filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
      filtered = filter.filter({ "anthropic_api_key" => "sk-secret" })
      assert_equal "[FILTERED]", filtered["anthropic_api_key"]
    end

    private

    def basic_auth(name, password)
      { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials(name, password) }
    end
  end
end
