require "test_helper"

class RevisionEngineTest < ActiveSupport::TestCase
  Block = Struct.new(:type, :text, :id, :name, :input, keyword_init: true)
  Response = Struct.new(:content, :stop_reason, keyword_init: true)

  class FakeClient
    attr_reader :converse_requests, :generate_requests

    def initialize(script: [], generate_payloads: [])
      @script = script
      @generate_payloads = generate_payloads
      @converse_requests = []
      @generate_requests = []
    end

    def converse(request)
      @converse_requests << request
      @script.shift || (raise "converse script exhausted")
    end

    def generate(request)
      @generate_requests << request
      @generate_payloads.shift || (raise "no generate payload scripted")
    end
  end

  def text_block(text)
    Block.new(type: :text, text: text)
  end

  def tool_block(name, input, id: "tu_1")
    Block.new(type: :tool_use, id: id, name: name, input: input)
  end

  def done(text = "Done.")
    Response.new(content: [ text_block(text) ], stop_reason: :end_turn)
  end

  def build_draft(major_body: nil)
    edition = editions(:draft)
    edition.stories.create!(
      story_type: :major, position: 1, headline: "Old Headline",
      body: major_body || Array.new(380) { |i| "w#{i}" }.join(" ")
    )
    edition.stories.create!(
      story_type: :secondary, position: 2, headline: "Untouched Piece",
      body: Array.new(100) { |i| "x#{i}" }.join(" ")
    )
    edition
  end

  def story_payload(headline: "New Headline")
    {
      "story_type" => "major", "position" => 1, "headline" => headline,
      "body" => Array.new(380) { |i| "n#{i}" }.join(" "),
      "supertitle" => nil, "subtitle" => nil, "author" => "Kugel Schreiber",
      "quote" => nil, "quote_origin" => nil, "summary_ticker" => nil
    }
  end

  test "regenerate_story rewrites only the targeted story" do
    edition = build_draft
    client = FakeClient.new(
      script: [
        Response.new(content: [ tool_block("regenerate_story", { "position" => 1, "instruction" => "punchier" }) ], stop_reason: :tool_use),
        done("Headline reworked.")
      ],
      generate_payloads: [ story_payload ]
    )

    reply = RevisionEngine.new(client: client).run(edition, "Rework the main headline")

    assert_equal "Headline reworked.", reply
    assert_equal "New Headline", edition.stories.find_by(position: 1).headline
    assert_equal "Untouched Piece", edition.stories.find_by(position: 2).headline
  end

  test "covers AE1 resolution: regenerating a leaky story clears the blocking violation" do
    leaky_body = Array.new(376) { "word" }.join(" ") + " they call it Borne now"
    edition = build_draft(major_body: leaky_body)
    assert_not EditionLinter.new(edition, phase: edition.effective_phase).publishable?

    client = FakeClient.new(
      script: [
        Response.new(content: [ tool_block("regenerate_story", { "position" => 1, "instruction" => "remove the name" }) ], stop_reason: :tool_use),
        done
      ],
      generate_payloads: [ story_payload ]
    )
    RevisionEngine.new(client: client).run(edition, "Scrub the reserved name from story 1")

    assert EditionLinter.new(edition.reload, phase: edition.effective_phase).publishable?
  end

  test "unknown tools are rejected without touching the draft" do
    edition = build_draft
    original_headlines = edition.stories.order(:position).pluck(:headline)

    client = FakeClient.new(
      script: [
        Response.new(content: [ tool_block("delete_everything", {}) ], stop_reason: :tool_use),
        done("Understood.")
      ]
    )
    RevisionEngine.new(client: client).run(edition, "Do something odd")

    assert_equal original_headlines, edition.reload.stories.order(:position).pluck(:headline)
    tool_result = client.converse_requests.last[:messages].last[:content].first
    assert_match(/Unknown tool/, tool_result[:content])
  end

  test "update_edition_field enforces the whitelist" do
    edition = build_draft
    client = FakeClient.new(
      script: [
        Response.new(content: [ tool_block("update_edition_field", { "field" => "published", "value" => "true" }) ], stop_reason: :tool_use),
        done
      ]
    )
    RevisionEngine.new(client: client).run(edition, "Publish it for me")

    assert_not edition.reload.published
    tool_result = client.converse_requests.last[:messages].last[:content].first
    assert_match(/not editable/, tool_result[:content])
  end

  test "update_edition_field sets whitelisted masthead fields" do
    edition = build_draft
    client = FakeClient.new(
      script: [
        Response.new(content: [ tool_block("update_edition_field", { "field" => "attention_bar", "value" => "WAR OVER" }) ], stop_reason: :tool_use),
        done
      ]
    )
    RevisionEngine.new(client: client).run(edition, "Set the banner")

    assert_equal "WAR OVER", edition.reload.attention_bar
  end

  test "regenerate_comments replaces the comment set through character resolution" do
    edition = build_draft
    edition.comments.create!(character: characters(:harrow), body: "Old comment.")

    payload = { "comments" => [
      { "character" => "Barb", "emoji" => "🍺", "body" => "Fresh take." },
      { "character" => "Pell", "emoji" => "🐟", "body" => "Heard it already." },
      { "character" => "Marta Sholt", "emoji" => "🏭", "body" => "Nothing changes." },
      { "character" => "Constable Harrow", "emoji" => "🕵️", "body" => "Order holds." }
    ] }
    client = FakeClient.new(
      script: [
        Response.new(content: [ tool_block("regenerate_comments", { "instruction" => "fresh set" }) ], stop_reason: :tool_use),
        done
      ],
      generate_payloads: [ payload ]
    )
    RevisionEngine.new(client: client).run(edition, "Redo the comments")

    assert_equal 4, edition.reload.comments.count
    assert_not_includes edition.comments.map(&:body), "Old comment."
  end

  test "conversation carries prior chat history and the current edition state" do
    edition = build_draft
    edition.chat_messages.create!(role: "gm", body: "Earlier request about the ticker")
    edition.chat_messages.create!(role: "assistant", body: "Ticker adjusted.")

    client = FakeClient.new(script: [ done("Nothing to do.") ])
    RevisionEngine.new(client: client).run(edition, "Thoughts?")

    messages = client.converse_requests.first[:messages]
    assert_equal "Earlier request about the ticker", messages[0][:content]
    assert_equal "assistant", messages[1][:role]
    assert_match(/Old Headline/, messages.last[:content])
    assert_match(/phase 3/, messages.last[:content])
  end

  test "the tool loop stops at the turn limit" do
    edition = build_draft
    looping = Response.new(
      content: [ tool_block("update_edition_field", { "field" => "city", "value" => "Flint" }) ],
      stop_reason: :tool_use
    )
    client = FakeClient.new(script: [ looping, looping, looping, looping ])

    reply = RevisionEngine.new(client: client).run(edition, "Loop forever")

    assert_equal 4, client.converse_requests.size
    assert_match(/turn limit/, reply)
  end
end
