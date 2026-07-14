require "test_helper"

class ChatMessageTest < ActiveSupport::TestCase
  test "valid with a known role and body" do
    message = editions(:draft).chat_messages.build(role: "gm", body: "Rework it")
    assert_predicate message, :valid?
  end

  test "invalid with an unknown role" do
    message = editions(:draft).chat_messages.build(role: "narrator", body: "x")
    assert_not message.valid?
  end

  test "invalid without a body" do
    message = editions(:draft).chat_messages.build(role: "gm", body: "")
    assert_not message.valid?
  end
end
