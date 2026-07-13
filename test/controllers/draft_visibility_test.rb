require "test_helper"

class DraftVisibilityTest < ActionDispatch::IntegrationTest
  test "an unpublished edition 404s on the public route" do
    draft = editions(:draft)
    get newspaper_edition_path(draft.newspaper, draft)
    assert_response :not_found
  end

  test "a published edition renders on the public route" do
    edition = editions(:one)
    get newspaper_edition_path(edition.newspaper, edition)
    assert_response :success
  end

  test "a story belonging to an unpublished edition 404s on the overlay route" do
    draft = editions(:draft)
    story = draft.stories.create!(story_type: :major, position: 1, headline: "Secret", body: "Hidden.")

    get full_story_path(story)
    assert_response :not_found
  end

  test "a story belonging to a published edition renders on the overlay route" do
    story = stories(:one)
    get full_story_path(story)
    assert_response :success
  end
end
