require "test_helper"

class PromptAssetsTest < ActiveSupport::TestCase
  test "shared assets load" do
    assert_match(/Lanjyr/, PromptAssets.setting_brief)
    assert_match(/Reserved Terms/, PromptAssets.reference)
  end

  test "voice resolution for known newspapers" do
    pryce = Newspaper.new(name: "Pryce of Progress")
    tribune = Newspaper.new(name: "Flint Tribune")

    assert_match(/Pryce of Progress/, PromptAssets.voice_for(pryce))
    assert_match(/Flint Tribune/, PromptAssets.voice_for(tribune))
  end

  test "unknown newspaper raises a clear error" do
    ghost = Newspaper.new(name: "The Slate Herald")
    error = assert_raises(PromptAssets::MissingVoice) { PromptAssets.voice_for(ghost) }
    assert_match(/Slate Herald/, error.message)
  end

  test "campaign data files parse and cover the documented shape" do
    timeline = YAML.load_file(Rails.root.join("config/campaign/timeline.yml"))
    assert_equal (1..7).to_a, timeline["phases"].map { |p| p["phase"] }

    terms = YAML.load_file(Rails.root.join("config/campaign/reserved_terms.yml"))
    assert terms["terms"].any? { |t| t["term"] == "Obscurati" }
    assert(terms["terms"].all? { |t| t["phase"].is_a?(Integer) && t["patterns"].any? })

    roster = YAML.load_file(Rails.root.join("config/campaign/roster.yml"))
    assert_equal 13, roster["characters"].size
    assert roster["characters"].any? { |c| c["street_level"] }
  end
end
