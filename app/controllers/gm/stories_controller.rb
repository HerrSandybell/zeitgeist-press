module Gm
  class StoriesController < BaseController
    # The GM preview shows unpublished drafts, so unlike the public
    # StoriesController this finds stories unscoped. Access is gated by the
    # GM auth boundary inherited from BaseController.
    def show_full
      @story = Story.find(params[:id])
      render "stories/show_full", layout: false
    end
  end
end
