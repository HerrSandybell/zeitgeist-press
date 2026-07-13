class StoriesController < ApplicationController
  def show_full
    # Orphan stories (no edition) stay reachable; stories attached to an
    # edition are visible only once that edition is published.
    visible = Story.left_joins(:edition)
      .where(editions: { published: true })
      .or(Story.left_joins(:edition).where(stories: { edition_id: nil }))

    @story = visible.find(params[:id])
    render :show_full, layout: false
  end
end
