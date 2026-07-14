class EditionGenerationJob < ApplicationJob
  queue_as :default

  # Test seam: swapped for a factory returning a fake generator.
  cattr_accessor :generator_factory, default: -> { EditionGenerator.new }

  MAX_ATTEMPTS = 3

  def perform(edition_id)
    edition = Edition.find(edition_id)
    spec = EditionSpec.from_h(JSON.parse(edition.generation_spec))

    edition.update!(generation_status: "generating", generation_error: nil)
    broadcast_status(edition)

    attempts = 0
    begin
      attempts += 1
      payload = self.class.generator_factory.call.generate(spec) do |story|
        broadcast_story(edition, story)
      end
      DraftPersister.persist!(edition, payload)
      edition.update!(generation_status: "ready")
      broadcast_status(edition)
      # Full-page refresh so the finished draft renders with lint results.
      Turbo::StreamsChannel.broadcast_refresh_to([ edition, :generation ])
    rescue EditionGenerator::Error, AnthropicClient::Error, ActiveRecord::RecordInvalid => e
      retry if attempts < MAX_ATTEMPTS

      edition.update!(generation_status: "failed", generation_error: e.message.truncate(255))
      broadcast_status(edition)
    end
  end

  private

  def broadcast_status(edition)
    Turbo::StreamsChannel.broadcast_replace_to(
      [ edition, :generation ],
      target: "edition_#{edition.id}_generation_status",
      partial: "gm/editions/generation_status",
      locals: { edition: edition }
    )
  end

  def broadcast_story(edition, payload)
    attributes = payload.slice(
      "story_type", "position", "headline", "body", "supertitle",
      "subtitle", "author", "quote", "quote_origin", "summary_ticker"
    )
    Turbo::StreamsChannel.broadcast_append_to(
      [ edition, :generation ],
      target: "edition_#{edition.id}_preview_stories",
      partial: "gm/editions/preview_story",
      locals: { story: Story.new(attributes) }
    )
  rescue StandardError => e
    # Live preview is best-effort; the persisted draft is authoritative.
    Rails.logger.warn("preview broadcast failed: #{e.message}")
  end
end
