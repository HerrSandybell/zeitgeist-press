class ChatMessage < ApplicationRecord
  ROLES = %w[gm assistant].freeze

  belongs_to :edition

  validates :role, inclusion: { in: ROLES }
  validates :body, presence: true
end
