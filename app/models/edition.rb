class Edition < ApplicationRecord
  belongs_to :newspaper
  has_many :stories, dependent: :destroy
  has_many :comments, dependent: :destroy
  has_many :chat_messages, dependent: :destroy

  enum :season, { spring: 0, summer: 1, autumn: 2, winter: 3 }

  validates :year, :season, :day, :volume, :issue_number, presence: true
  validates :day, numericality: { in: 1..91 }

  def label
    "#{day.ordinalize} of #{season.capitalize}, #{year}"
  end

  # The phase the spoiler wall lints against: the GM's override when the
  # edition was generated from a spec, otherwise derived from the date.
  def effective_phase
    if generation_spec.present?
      EditionSpec.from_h(JSON.parse(generation_spec)).effective_phase
    else
      CampaignPhase.derive(year: year, season: season, day: day)
    end
  end
end
