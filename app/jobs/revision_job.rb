class RevisionJob < ApplicationJob
  queue_as :default

  # Test seam: swapped for a factory returning a fake engine.
  cattr_accessor :engine_factory, default: -> { RevisionEngine.new }

  def perform(edition_id, message_id)
    edition = Edition.find(edition_id)
    instruction = edition.chat_messages.find(message_id).body

    reply = self.class.engine_factory.call.run(edition, instruction)
    respond(edition, reply)
  rescue AnthropicClient::Error, EditionGenerator::Error, RevisionEngine::Error => e
    respond(edition, "Something went wrong: #{e.message}")
  end

  private

  def respond(edition, body)
    message = edition.chat_messages.create!(role: "assistant", body: body)
    Turbo::StreamsChannel.broadcast_append_to(
      [ edition, :generation ],
      target: "edition_#{edition.id}_chat_messages",
      partial: "gm/editions/chat_message",
      locals: { message: message }
    )
  end
end
