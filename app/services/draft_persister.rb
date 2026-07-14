# Writes a generated or imported edition payload onto a draft edition in one
# transaction. Idempotent for retries: existing stories/comments are replaced.
class DraftPersister
  def self.persist!(edition, payload)
    Edition.transaction do
      edition.stories.destroy_all
      edition.comments.destroy_all

      edition.update!(
        attention_bar: edition.attention_bar.presence || payload["attention_bar"],
        edition_type: payload["edition_type"],
        price: payload["price"],
        city: payload["city"],
        published: false
      )

      payload.fetch("stories").each_with_index do |story, index|
        edition.stories.create!(
          story_type: story.fetch("story_type"),
          position: story["position"] || index + 1,
          headline: story.fetch("headline"),
          body: story.fetch("body"),
          supertitle: story["supertitle"],
          subtitle: story["subtitle"],
          author: story["author"],
          quote: story["quote"],
          quote_origin: story["quote_origin"],
          summary_ticker: story["summary_ticker"]
        )
      end

      write_comments!(edition, payload.fetch("comments"))
    end

    edition
  end

  def self.write_comments!(edition, comments)
    comments.each do |comment|
      character = Character.find_or_create_by!(name: comment.fetch("character")) do |c|
        c.emoji = comment["emoji"].presence || "🗣️"
      end
      edition.comments.create!(character: character, body: comment.fetch("body"))
    end
  end
end
