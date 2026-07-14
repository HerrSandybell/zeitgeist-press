class StoryComponent < ViewComponent::Base
  # full_path overrides the "Continued on page" target. Defaults (nil) to the
  # public full-story route; the GM preview passes a gm-namespaced route that
  # can reach unpublished drafts.
  def initialize(story:, full_path: nil)
    @story = story
    @full_path = full_path
  end

  private

  def continued_link_path
    @full_path || full_story_path(@story)
  end

  def body_halves
    @body_halves ||= begin
      paragraphs = @story.body.split(/\n\n+/)
      midpoint   = (paragraphs.length / 2.0).ceil
      [
        paragraphs.first(midpoint).join("\n\n"),
        paragraphs.drop(midpoint).join("\n\n")
      ]
    end
  end
end
