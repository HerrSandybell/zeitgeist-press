require "test_helper"

class CampaignPhaseTest < ActiveSupport::TestCase
  test "early summer 500 is phase 1" do
    assert_equal 1, CampaignPhase.derive(year: 500, season: :summer, day: 30)
  end

  test "the Coaltongue launch window (68th of Summer 500) is phase 2" do
    assert_equal 2, CampaignPhase.derive(year: 500, season: :summer, day: 68)
  end

  test "autumn 500 is phase 3" do
    assert_equal 3, CampaignPhase.derive(year: 500, season: :autumn, day: 43)
  end

  test "the Terror in Flint (Spring 11, 501) is phase 4" do
    assert_equal 4, CampaignPhase.derive(year: 501, season: :spring, day: 11)
  end

  test "summer 501 is phase 5" do
    assert_equal 5, CampaignPhase.derive(year: 501, season: :summer, day: 1)
  end

  test "winter 501 is phase 6" do
    assert_equal 6, CampaignPhase.derive(year: 501, season: :winter, day: 91)
  end

  test "spring 502 is phase 7" do
    assert_equal 7, CampaignPhase.derive(year: 502, season: :spring, day: 1)
  end

  test "phase boundaries are exact at the phase 1 to 2 transition" do
    assert_equal 1, CampaignPhase.derive(year: 500, season: :summer, day: 59)
    assert_equal 2, CampaignPhase.derive(year: 500, season: :summer, day: 60)
  end

  test "dates before the campaign start raise" do
    assert_raises(CampaignPhase::OutOfRange) do
      CampaignPhase.derive(year: 499, season: :winter, day: 91)
    end
  end

  test "dates past the documented timeline clamp to the final phase" do
    assert_equal 7, CampaignPhase.derive(year: 503, season: :spring, day: 1)
  end

  test "unknown season raises" do
    assert_raises(ArgumentError) do
      CampaignPhase.derive(year: 500, season: :monsoon, day: 1)
    end
  end
end
