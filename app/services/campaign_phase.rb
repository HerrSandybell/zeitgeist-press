module CampaignPhase
  SEASONS = %w[spring summer autumn winter].freeze
  DAYS_PER_SEASON = 91

  OutOfRange = Class.new(ArgumentError)

  class << self
    def derive(year:, season:, day:)
      target = absolute_day(year, season.to_s, day)

      raise OutOfRange, "#{day} #{season} #{year} precedes the campaign start" if target < ranges.first[:from]

      ranges.each do |range|
        return range[:phase] if target.between?(range[:from], range[:to])
      end

      # Dates past the documented timeline stay in the final phase.
      ranges.last[:phase]
    end

    def phases
      ranges.map { |r| r[:phase] }
    end

    private

    def ranges
      @ranges ||= YAML.load_file(Rails.root.join("config/campaign/timeline.yml"))
        .fetch("phases")
        .map do |entry|
          {
            phase: entry.fetch("phase"),
            from: absolute_day(*entry.fetch("from").values_at("year", "season", "day")),
            to: absolute_day(*entry.fetch("to").values_at("year", "season", "day"))
          }
        end
        .sort_by { |r| r[:from] }
    end

    def absolute_day(year, season, day)
      season_index = SEASONS.index(season) or raise ArgumentError, "unknown season #{season.inspect}"
      (year * SEASONS.size + season_index) * DAYS_PER_SEASON + (day - 1)
    end
  end
end
