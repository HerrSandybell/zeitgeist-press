# Form object carrying the GM's wizard input: edition metadata plus the
# requested story list. Serializable so it can travel through job arguments.
class EditionSpec
  include ActiveModel::Model
  include ActiveModel::Attributes

  STORY_TYPES = %w[major secondary tertiary advertisement].freeze

  # The fixed front-page contract. One of each article type, up to five ads.
  # Single source of truth for both this validation and the wizard's slot UI.
  SLOT_LIMITS = {
    "major" => 1..1,
    "secondary" => 1..1,
    "tertiary" => 1..1,
    "advertisement" => 0..5
  }.freeze

  StoryRequest = Struct.new(:story_type, :prompt, keyword_init: true)

  attribute :newspaper_id, :integer
  attribute :year, :integer
  attribute :season, :string
  attribute :day, :integer
  attribute :volume, :integer
  attribute :issue_number, :integer
  attribute :attention_bar, :string
  attribute :phase_override, :integer

  # Volume and issue_number are derived from the paper and date at creation
  # (see Newspaper#volume_for / #issue_number_for), not collected from the GM.
  validates :newspaper_id, :year, :season, :day, presence: true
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
    unknown = stories.reject { |story| STORY_TYPES.include?(story.story_type) }
    unknown.each do |story|
      errors.add(:stories, "has an unknown story type #{story.story_type.inspect}")
    end

    counts = stories.group_by(&:story_type).transform_values(&:size)
    SLOT_LIMITS.each do |type, range|
      count = counts.fetch(type, 0)
      next if range.include?(count)

      errors.add(:stories, slot_violation_message(type, range, count))
    end
  end

  def slot_violation_message(type, range, count)
    allowed = range.min == range.max ? "exactly #{range.min}" : "#{range.min}-#{range.max}"
    "must include #{allowed} #{type} #{'story'.pluralize(range.max)} (has #{count})"
  end
end
