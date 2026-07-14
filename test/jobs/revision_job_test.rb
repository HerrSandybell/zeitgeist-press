require "test_helper"

class RevisionJobTest < ActiveJob::TestCase
  class FakeEngine
    def initialize(reply: "Reworked as asked.", error: nil)
      @reply = reply
      @error = error
    end

    def run(_edition, _instruction)
      raise @error, "upstream exploded" if @error

      @reply
    end
  end

  teardown do
    RevisionJob.engine_factory = -> { RevisionEngine.new }
  end

  def draft_with_message
    edition = editions(:draft)
    message = edition.chat_messages.create!(role: "gm", body: "Rework story 1")
    [ edition, message ]
  end

  test "a successful run records the assistant reply" do
    RevisionJob.engine_factory = -> { FakeEngine.new }
    edition, message = draft_with_message

    RevisionJob.perform_now(edition.id, message.id)

    assistant = edition.chat_messages.where(role: "assistant").last
    assert_equal "Reworked as asked.", assistant.body
  end

  test "an API failure surfaces as a visible chat error and changes nothing" do
    RevisionJob.engine_factory = -> { FakeEngine.new(error: AnthropicClient::Error) }
    edition, message = draft_with_message

    RevisionJob.perform_now(edition.id, message.id)

    assistant = edition.chat_messages.where(role: "assistant").last
    assert_match(/Something went wrong/, assistant.body)
    assert_equal 0, edition.reload.stories.count
  end
end
