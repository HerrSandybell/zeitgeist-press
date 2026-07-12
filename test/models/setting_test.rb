require "test_helper"

class SettingTest < ActiveSupport::TestCase
  setup do
    Setting.delete_all
  end

  test "instance returns the same record across calls" do
    first = Setting.instance
    assert_equal first.id, Setting.instance.id
  end

  test "instance creates a record on first access" do
    assert_difference "Setting.count", 1 do
      Setting.instance
    end
  end

  test "api key is encrypted at rest" do
    setting = Setting.create!(anthropic_api_key: "sk-ant-test-123")
    ciphertext = Setting.connection.select_value(
      "SELECT anthropic_api_key FROM settings WHERE id = #{setting.id}"
    )
    assert_not_equal "sk-ant-test-123", ciphertext
    assert_equal "sk-ant-test-123", setting.reload.anthropic_api_key
  end

  test "api_key_configured? reflects presence" do
    setting = Setting.new
    assert_not setting.api_key_configured?

    setting.anthropic_api_key = ""
    assert_not setting.api_key_configured?

    setting.anthropic_api_key = "sk-ant-x"
    assert setting.api_key_configured?
  end
end
