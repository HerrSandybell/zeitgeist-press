# Runs one revision-chat turn: a bounded tool loop where the model may only
# regenerate a story, regenerate the comments, or update a masthead field.
# The tool surface is the permission boundary — nothing else is reachable.
class RevisionEngine
  MAX_TURNS = 4
  UPDATABLE_FIELDS = %w[attention_bar edition_type price city].freeze

  Error = Class.new(StandardError)

  STORY_SCHEMA = {
    type: "object",
    additionalProperties: false,
    required: EditionGenerator::STORY_PROPERTIES.keys.map(&:to_s),
    properties: EditionGenerator::STORY_PROPERTIES
  }.freeze

  COMMENTS_SCHEMA = {
    type: "object",
    additionalProperties: false,
    required: %w[comments],
    properties: { comments: EditionGenerator::EDITION_SCHEMA[:properties][:comments] }
  }.freeze

  TOOLS = [
    {
      name: "regenerate_story",
      description: "Rewrite one story on the front page according to an instruction. Use for headline reworks, tone changes, or full story redos.",
      input_schema: {
        type: "object",
        additionalProperties: false,
        required: %w[position instruction],
        properties: {
          position: { type: "integer", description: "The story's position on the page" },
          instruction: { type: "string", description: "What to change, specifically" }
        }
      }
    },
    {
      name: "regenerate_comments",
      description: "Replace the edition's reader comments with a fresh set following the roster rules.",
      input_schema: {
        type: "object",
        additionalProperties: false,
        required: %w[instruction],
        properties: { instruction: { type: "string" } }
      }
    },
    {
      name: "update_edition_field",
      description: "Set a masthead field (attention_bar, edition_type, price, or city) directly.",
      input_schema: {
        type: "object",
        additionalProperties: false,
        required: %w[field value],
        properties: {
          field: { type: "string", enum: UPDATABLE_FIELDS },
          value: { type: %w[string null] }
        }
      }
    }
  ].freeze

  def initialize(client: nil)
    @client = client
  end

  def run(edition, instruction)
    messages = conversation_for(edition, instruction)
    base = {
      model: EditionGenerator::DEFAULT_MODEL,
      max_tokens: 8_000,
      system_: EditionGenerator.system_blocks(edition.newspaper),
      tools: TOOLS
    }

    MAX_TURNS.times do
      response = client.converse(base.merge(messages: messages))
      tool_uses = response.content.select { |block| block.type.to_sym == :tool_use }

      if tool_uses.empty?
        return response.content.select { |b| b.type.to_sym == :text }.map(&:text).join("\n").presence ||
          "Applied the requested changes."
      end

      messages << { role: "assistant", content: response.content.map { |b| serialize_block(b) } }
      results = tool_uses.map do |tool_use|
        { type: "tool_result", tool_use_id: tool_use.id, content: execute_tool(edition, tool_use) }
      end
      messages << { role: "user", content: results }
    end

    "Applied the requested changes (turn limit reached)."
  end

  private

  attr_reader :client_override

  def client
    @client ||= AnthropicClient.new
  end

  def conversation_for(edition, instruction)
    history = edition.chat_messages.order(:id).map do |message|
      { role: message.role == "gm" ? "user" : "assistant", content: message.body }
    end

    context = "Current draft edition of the #{edition.newspaper.name} (#{edition.label}), as JSON:\n" \
      "#{edition_context_json(edition)}\n\n" \
      "The campaign is in phase #{edition.effective_phase}; the Reserved Terms ledger applies.\n\n" \
      "GM request: #{instruction}\n\n" \
      "Use the tools to apply changes. Reply with a short summary when done."

    history + [ { role: "user", content: context } ]
  end

  def edition_context_json(edition)
    {
      attention_bar: edition.attention_bar,
      edition_type: edition.edition_type,
      price: edition.price,
      city: edition.city,
      stories: edition.stories.order(:position).map do |s|
        s.slice(:position, :story_type, :headline, :supertitle, :subtitle, :author, :body, :quote, :quote_origin, :summary_ticker)
      end,
      comments: edition.comments.includes(:character).map { |c| { character: c.character.name, body: c.body } }
    }.to_json
  end

  def execute_tool(edition, tool_use)
    input = tool_use.input.to_h.transform_keys(&:to_s)

    case tool_use.name.to_s
    when "regenerate_story" then regenerate_story(edition, input)
    when "regenerate_comments" then regenerate_comments(edition, input)
    when "update_edition_field" then update_edition_field(edition, input)
    else
      "Unknown tool #{tool_use.name} — no changes made."
    end
  rescue ActiveRecord::RecordInvalid => e
    "Change rejected: #{e.message}. No changes applied."
  end

  def regenerate_story(edition, input)
    story = edition.stories.find_by(position: input["position"])
    return "No story at position #{input['position']} — no changes made." unless story

    payload = client.generate(
      model: EditionGenerator::DEFAULT_MODEL,
      max_tokens: 4_000,
      system_: EditionGenerator.system_blocks(edition.newspaper),
      messages: [ { role: "user", content: story_rewrite_prompt(edition, story, input["instruction"]) } ],
      output_config: { format: { type: "json_schema", schema: STORY_SCHEMA } }
    )

    story.update!(
      headline: payload.fetch("headline"), body: payload.fetch("body"),
      supertitle: payload["supertitle"], subtitle: payload["subtitle"],
      author: payload["author"], quote: payload["quote"],
      quote_origin: payload["quote_origin"], summary_ticker: payload["summary_ticker"]
    )
    after_mutation(edition)
    "Story #{story.position} regenerated. #{lint_summary(edition)}"
  end

  def regenerate_comments(edition, input)
    payload = client.generate(
      model: EditionGenerator::DEFAULT_MODEL,
      max_tokens: 4_000,
      system_: EditionGenerator.system_blocks(edition.newspaper),
      messages: [ { role: "user", content: comments_rewrite_prompt(edition, input["instruction"]) } ],
      output_config: { format: { type: "json_schema", schema: COMMENTS_SCHEMA } }
    )

    Edition.transaction do
      edition.comments.destroy_all
      DraftPersister.write_comments!(edition, payload.fetch("comments"))
    end
    after_mutation(edition)
    "Comments regenerated. #{lint_summary(edition)}"
  end

  def update_edition_field(edition, input)
    field = input["field"].to_s
    return "Field #{field.inspect} is not editable — no changes made." unless UPDATABLE_FIELDS.include?(field)

    edition.update!(field => input["value"])
    after_mutation(edition)
    "#{field} updated. #{lint_summary(edition)}"
  end

  def story_rewrite_prompt(edition, story, instruction)
    "Current draft edition context:\n#{edition_context_json(edition)}\n\n" \
      "Rewrite only the story at position #{story.position}. Instruction: #{instruction}\n" \
      "Keep the story type (#{story.story_type}), the word budget for that type, continuity with the rest of the page, " \
      "and phase #{edition.effective_phase} spoiler discipline."
  end

  def comments_rewrite_prompt(edition, instruction)
    "Current draft edition context:\n#{edition_context_json(edition)}\n\n" \
      "Write a fresh set of 4-6 reader comments per the roster rules. Instruction: #{instruction}"
  end

  def after_mutation(edition)
    edition.reload
    Turbo::StreamsChannel.broadcast_refresh_to([ edition, :generation ])
  end

  def lint_summary(edition)
    linter = EditionLinter.new(edition.reload, phase: edition.effective_phase)
    "Lint: #{linter.blocking_violations.size} blocking, #{linter.warnings.size} warnings."
  end

  def serialize_block(block)
    case block.type.to_sym
    when :text then { type: "text", text: block.text }
    when :tool_use then { type: "tool_use", id: block.id, name: block.name, input: block.input.to_h }
    else { type: "text", text: "" }
    end
  end
end
