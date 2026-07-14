# Builds the structured-output request for a complete edition and runs it
# through the API client. The only class that knows what the model is asked;
# AnthropicClient is the only class that knows how it is asked.
class EditionGenerator
  DEFAULT_MODEL = ENV.fetch("GENERATION_MODEL", "claude-opus-4-8")
  MAX_TOKENS = 16_000

  Error = Class.new(StandardError)
  InvalidResponse = Class.new(Error)

  STORY_PROPERTIES = {
    story_type: { type: "string", enum: EditionSpec::STORY_TYPES },
    position: { type: "integer" },
    headline: { type: "string" },
    body: { type: "string", description: "Plain prose with paragraph breaks. No HTML, no markdown." },
    supertitle: { type: %w[string null] },
    subtitle: { type: %w[string null], maxLength: 90, description: "A single short deck line — one clause, ~8-12 words. Not a chain of em-dash-joined phrases." },
    author: { type: %w[string null], description: "The reporter's name only, with no 'By' prefix." },
    quote: { type: %w[string null], description: "A pull quote lifted verbatim from the body, or null" },
    quote_origin: { type: %w[string null] },
    summary_ticker: { type: %w[string null], maxLength: 140, description: "Major story only. Two or three short em-dash fragments, ~15 words total — a bulletin strip, not a recap of the story." }
  }.freeze

  EDITION_SCHEMA = {
    type: "object",
    additionalProperties: false,
    required: %w[attention_bar edition_type price city stories comments],
    properties: {
      attention_bar: { type: %w[string null], description: "Bold banner across the top; null unless the news warrants it" },
      edition_type: { type: %w[string null], description: "Morning Edition, Evening Edition, or Extra Edition" },
      price: { type: %w[string null], description: "e.g. One Penny" },
      city: { type: %w[string null], description: "e.g. Flint" },
      stories: {
        type: "array",
        items: {
          type: "object",
          additionalProperties: false,
          required: STORY_PROPERTIES.keys.map(&:to_s),
          properties: STORY_PROPERTIES
        }
      },
      comments: {
        type: "array",
        items: {
          type: "object",
          additionalProperties: false,
          required: %w[character emoji body],
          properties: {
            character: { type: "string", description: "A roster character's name, exactly as listed in the voice document" },
            emoji: { type: "string", description: "That character's roster emoji" },
            body: { type: "string", description: "At most 280 characters" }
          }
        }
      }
    }
  }.freeze

  # The shared cache-first system prefix: stable blocks first, breakpoint on
  # the last one, so every generation and revision call reads the campaign
  # corpus at cache rates.
  def self.system_blocks(newspaper)
    [
      { type: "text", text: PromptAssets.voice_for(newspaper) },
      { type: "text", text: PromptAssets.setting_brief },
      { type: "text", text: PromptAssets.reference, cache_control: { type: "ephemeral" } }
    ]
  end

  def initialize(client: nil)
    @client = client
  end

  def generate(spec, &on_story)
    payload = client.generate(build_request(spec), &on_story)
    validate!(payload)
    payload
  rescue AnthropicClient::ParseError => e
    raise InvalidResponse, e.message
  end

  def build_request(spec)
    {
      model: DEFAULT_MODEL,
      max_tokens: MAX_TOKENS,
      system_: self.class.system_blocks(spec.newspaper),
      messages: [ { role: "user", content: user_prompt(spec) } ],
      output_config: { format: { type: "json_schema", schema: EDITION_SCHEMA } }
    }
  end

  private

  def client
    @client ||= AnthropicClient.new
  end

  def user_prompt(spec)
    [
      masthead_section(spec),
      spoiler_section(spec),
      stories_section(spec),
      deck_discipline_section,
      comments_section,
      recent_editions_digest(spec)
    ].compact.join("\n\n")
  end

  def deck_discipline_section
    "Keep the decks tight. A story's subtitle is one short line of about ten words — never a chain of em-dash clauses. " \
      "The major story's summary_ticker is a bulletin strip of two or three short fragments, about fifteen words total, " \
      "not a recap of the story. Prefer null over padding either field."
  end

  def masthead_section(spec)
    lines = [
      "Write a complete edition of the #{spec.newspaper.name} dated the #{spec.day.ordinalize} of #{spec.season.capitalize}, #{spec.year} A.O.V. (volume #{spec.volume}, issue #{spec.issue_number})."
    ]
    if spec.attention_bar.present?
      lines << "Use this attention bar verbatim: #{spec.attention_bar}"
    else
      lines << "Set attention_bar to null unless the day's news truly warrants a banner."
    end
    lines.join("\n")
  end

  def spoiler_section(spec)
    phase = spec.effective_phase
    "The campaign is in phase #{phase}. Apply the reference document's Reserved Terms ledger for phase #{phase} strictly: " \
      "terms not yet permitted must not appear in any form — use the ledger's workaround phrasings instead."
  end

  def stories_section(spec)
    slots = spec.stories.each_with_index.map do |story, index|
      if story.prompt.present?
        "#{index + 1}. #{story.story_type} — #{story.prompt}"
      else
        "#{index + 1}. #{story.story_type} — no prompt given: invent a setting-appropriate #{story.story_type} consistent with the paper's voice and the current phase."
      end
    end
    "Front page stories, in position order:\n#{slots.join("\n")}"
  end

  def comments_section
    "Then write 4-6 reader comments from the recurring cast per the voice document's roster rules: " \
      "at least one street-level voice, at least one comic relief, at least one carrying dramatic irony, " \
      "each 280 characters or fewer, each in that character's voice."
  end

  def recent_editions_digest(spec)
    recents = spec.newspaper.editions.where(published: true).order(id: :desc).limit(3).includes(:stories)
    return nil if recents.empty?

    entries = recents.map do |edition|
      headlines = edition.stories.sort_by { |s| s.position.to_i }.map do |story|
        line = "  - #{story.story_type}: #{story.headline}"
        line += " (#{story.summary_ticker})" if story.summary_ticker.present?
        line
      end
      "#{edition.label}:\n#{headlines.join("\n")}"
    end

    "For continuity, the paper's most recent editions ran these stories:\n#{entries.join("\n")}"
  end

  def validate!(payload)
    raise InvalidResponse, "response is not an object" unless payload.is_a?(Hash)

    stories = payload["stories"]
    raise InvalidResponse, "response has no stories" unless stories.is_a?(Array) && stories.any?

    stories.each do |story|
      unless EditionSpec::STORY_TYPES.include?(story["story_type"]) && story["headline"].present? && story["body"].present?
        raise InvalidResponse, "story is missing its type, headline, or body"
      end
    end

    raise InvalidResponse, "response has no comments" unless payload["comments"].is_a?(Array) && payload["comments"].any?
  end
end
