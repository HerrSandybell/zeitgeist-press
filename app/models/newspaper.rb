class Newspaper < ApplicationRecord
  has_many :editions, dependent: :destroy

  validates :name, presence: true

  VOICE_ROOT = Rails.root.join("app/prompts/voices")
  MINOR_WORDS = %w[of the and a an in on for to].freeze

  # Editions per in-world year — the cadence that turns a date into an issue
  # number. Tuned so the Flint Tribune (founded ~358) lands in its lore's
  # ~11,300–12,000 range and the young Pryce of Progress stays small.
  EDITIONS_PER_YEAR = 84

  # Volume advances one per year from the paper's founding, matching each
  # paper's masthead convention. Papers with no recorded founding fall back to
  # volume 1 rather than raising.
  def volume_for(year)
    return 1 unless founding_year

    year - founding_year
  end

  # A monotonic, date-derived issue number: volumes accumulate a year's worth
  # of editions, plus the edition's position within its own year.
  def issue_number_for(year, season, day)
    (volume_for(year) - 1) * EDITIONS_PER_YEAR + issue_within_year(season, day)
  end

  # Creates one Newspaper per voice file so the generator can always voice any
  # paper the wizard offers. Matches existing rows by slug (never duplicates or
  # renames) and derives a display name that parameterizes back to the filename.
  def self.sync_from_voice_files!
    existing = all.index_by(&:slug)

    VOICE_ROOT.glob("*.md").sort.each do |path|
      slug = path.basename(".md").to_s
      next if existing.key?(slug)

      create!(name: humanize_slug(slug))
    end
  end

  def self.humanize_slug(slug)
    slug.split("-").each_with_index.map do |word, index|
      index.positive? && MINOR_WORDS.include?(word) ? word : word.capitalize
    end.join(" ")
  end

  def slug
    name.parameterize
  end

  private

  def issue_within_year(season, day)
    index = Edition.seasons[season.to_s]
    return day unless index

    days_per_year = CampaignPhase::SEASONS.size * CampaignPhase::DAYS_PER_SEASON
    day_of_year = index * CampaignPhase::DAYS_PER_SEASON + day
    1 + (day_of_year - 1) * EDITIONS_PER_YEAR / days_per_year
  end
end
