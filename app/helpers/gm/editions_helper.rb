module Gm
  module EditionsHelper
    # Mirrors the public page's story ordering: articles by type then
    # position, advertisements capped at four.
    def ordered_stories(edition)
      articles = edition.stories.reject(&:advertisement?)
        .sort_by { |s| [ Story.story_types[s.story_type], s.position.to_i ] }
      ads = edition.stories.select(&:advertisement?).sort_by { |s| s.position.to_i }.first(4)
      articles + ads
    end
  end
end
