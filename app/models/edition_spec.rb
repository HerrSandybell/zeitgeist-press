# Form object carrying the GM's wizard input: edition metadata plus the
# requested story list. Serializable so it can travel through job arguments.
class EditionSpec
  include ActiveModel::Model
  include ActiveModel::Attributes

  STORY_TYPES = %w[major secondary tertiary advertisement].freeze

  StoryRequest = Struct.new(:story_type, :prompt, keyword_init: true)

  attribute :newspaper_id, :integer
  attribute :year, :integer
  attribute :season, :string
  attribute :day, :integer
  attribute :volume, :integer
  attribute :issue_number, :integer
  attribute :attention_bar, :string
  attribute :phase_override, :integer

  validates :newspaper_id, :year, :season, :day, :volume, :issue_number, presence: true
  validates :season, inclusion: { in: Edition.seasons.keys }, allow_blank: true
  validates :day, numericality: { in: 1..91 }, allow_blank: true
  validate :stories_are_present_and_typed

  def initialize(attributes = {})
    @stories = []
    super
  end

  attr_reader :stories

  def stories=(list)
    @stories = Array(list).filter_map do |attrs|
      attrs = attrs.to_h.symbolize_keys
      next if attrs[:story_type].blank? && attrs[:prompt].blank?

      StoryRequest.new(story_type: attrs[:story_type].to_s, prompt: attrs[:prompt].presence)
    end
  end

  def newspaper
    @newspaper ||= Newspaper.find(newspaper_id)
  end

  def derived_phase
    CampaignPhase.derive(year: year, season: season, day: day)
  end

  def effective_phase
    phase_override || derived_phase
  end

  def to_h
    {
      "newspaper_id" => newspaper_id, "year" => year, "season" => season, "day" => day,
      "volume" => volume, "issue_number" => issue_number, "attention_bar" => attention_bar,
      "phase_override" => phase_override,
      "stories" => stories.map { |s| { "story_type" => s.story_type, "prompt" => s.prompt } }
    }
  end

  def self.from_h(hash)
    hash = hash.to_h.stringify_keys
    new(hash.except("stories").merge(stories: hash["stories"]))
  end

  private

  def stories_are_present_and_typed
    errors.add(:stories, "must include at least one story") if stories.empty?

    stories.each do |story|
      unless STORY_TYPES.include?(story.story_type)
        errors.add(:stories, "has an unknown story type #{story.story_type.inspect}")
      end
    end
  end
end
