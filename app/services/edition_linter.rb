class EditionLinter
  Violation = Struct.new(:rule, :severity, :location, :message, keyword_init: true) do
    def blocking?
      severity == :blocking
    end
  end

  WORD_BUDGETS = {
    "major" => 350..420,
    "secondary" => 80..110,
    "tertiary" => 170..220
  }.freeze
  BUDGET_TOLERANCE = 0.2
  COMMENT_COUNT = 4..6
  COMMENT_MAX_LENGTH = 280
  STORY_PROSE_FIELDS = %i[headline body supertitle subtitle quote quote_origin summary_ticker].freeze

  def initialize(edition, phase:)
    @edition = edition
    @phase = phase
  end

  def violations
    @violations ||= [
      *reserved_term_violations,
      *word_budget_violations,
      *roster_violations,
      *structure_violations
    ]
  end

  def blocking_violations
    violations.select(&:blocking?)
  end

  def warnings
    violations.reject(&:blocking?)
  end

  def publishable?
    blocking_violations.empty?
  end

  private

  attr_reader :edition, :phase

  def reserved_term_violations
    active_terms = self.class.reserved_terms.select { |term| phase < term[:phase] }

    prose_surfaces.flat_map do |location, text|
      active_terms.filter_map do |term|
        next unless term[:regexps].any? { |re| re.match?(text) }

        Violation.new(
          rule: :reserved_term,
          severity: term[:severity],
          location: location,
          message: "#{location} mentions \"#{term[:term]}\" (reserved until phase #{term[:phase]}, effective phase #{phase})"
        )
      end
    end
  end

  def word_budget_violations
    edition.stories.filter_map do |story|
      budget = WORD_BUDGETS[story.story_type]
      next unless budget

      count = word_count(story.body)
      floor = (budget.min * (1 - BUDGET_TOLERANCE)).round
      ceiling = (budget.max * (1 + BUDGET_TOLERANCE)).round
      next if count.between?(floor, ceiling)

      Violation.new(
        rule: :word_budget,
        severity: :warning,
        location: story_location(story),
        message: "#{story_location(story)} runs #{count} words; #{story.story_type} stories target #{budget.min}-#{budget.max}"
      )
    end
  end

  def roster_violations
    violations = []
    comments = edition.comments.to_a

    unless COMMENT_COUNT.cover?(comments.size)
      violations << Violation.new(
        rule: :comment_count, severity: :warning, location: "comments",
        message: "edition has #{comments.size} comments; the roster convention is #{COMMENT_COUNT.min}-#{COMMENT_COUNT.max}"
      )
    end

    comments.each do |comment|
      if comment.body.to_s.length > COMMENT_MAX_LENGTH
        violations << Violation.new(
          rule: :comment_length, severity: :warning, location: "comment by #{character_name(comment)}",
          message: "comment by #{character_name(comment)} exceeds #{COMMENT_MAX_LENGTH} characters"
        )
      end
    end

    roster = self.class.roster
    names = comments.map { |c| character_name(c) }

    if comments.any? && names.none? { |name| roster[:street_level].include?(name) }
      violations << Violation.new(
        rule: :street_level, severity: :warning, location: "comments",
        message: "no street-level voice among the comments (expected one of: #{roster[:street_level].join(', ')})"
      )
    end

    (names - roster[:all]).each do |stranger|
      violations << Violation.new(
        rule: :roster, severity: :warning, location: "comment by #{stranger}",
        message: "#{stranger} is not in the campaign roster (config/campaign/roster.yml)"
      )
    end

    violations
  end

  def structure_violations
    return [] if edition.stories.any? { |s| s.story_type == "major" }

    [ Violation.new(
      rule: :structure, severity: :warning, location: "front page",
      message: "edition has no major story"
    ) ]
  end

  def prose_surfaces
    surfaces = []
    surfaces << [ "attention bar", edition.attention_bar ] if edition.attention_bar.present?

    edition.stories.each do |story|
      text = STORY_PROSE_FIELDS.filter_map { |field| story.public_send(field) }.join("\n")
      surfaces << [ story_location(story), text ]
    end

    edition.comments.each do |comment|
      surfaces << [ "comment by #{character_name(comment)}", comment.body.to_s ]
    end

    surfaces
  end

  def story_location(story)
    "story #{story.position} (#{story.story_type}: #{story.headline.to_s.truncate(40)})"
  end

  def character_name(comment)
    comment.character&.name.to_s
  end

  def word_count(text)
    text.to_s.split(/\s+/).size
  end

  class << self
    def reserved_terms
      @reserved_terms ||= YAML.load_file(Rails.root.join("config/campaign/reserved_terms.yml"))
        .fetch("terms")
        .map do |entry|
          options = entry["case_sensitive"] ? Regexp::MULTILINE : Regexp::IGNORECASE | Regexp::MULTILINE
          {
            term: entry.fetch("term"),
            phase: entry.fetch("phase"),
            severity: entry.fetch("severity", "blocking").to_sym,
            regexps: entry.fetch("patterns").map { |p| Regexp.new(p, options) }
          }
        end
    end

    def roster
      @roster ||= begin
        characters = YAML.load_file(Rails.root.join("config/campaign/roster.yml")).fetch("characters")
        {
          all: characters.map { |c| c.fetch("name") },
          street_level: characters.select { |c| c["street_level"] }.map { |c| c.fetch("name") }
        }
      end
    end
  end
end
